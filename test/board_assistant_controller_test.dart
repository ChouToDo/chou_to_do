// Copyright (C) 2026 Hanna Fahed and Leon Khalil
//
// This file is part of Chou To Do.
//
// Chou To Do is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, version 3 of the License.
//
// Chou To Do is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with Chou To Do. If not, see <https://www.gnu.org/licenses/>.

import 'dart:io';
import 'dart:typed_data';

import 'package:chou_to_do_core/assistant/board_assistant_chat_store.dart';
import 'package:chou_to_do_core/assistant/board_assistant_client.dart';
import 'package:chou_to_do_core/controller/board_assistant_controller/controller_board_assistant.dart';
import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:chou_to_do_core/controller/image_controller/image_asset_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _UnusedClient implements BoardAssistantClient {
  @override
  Future<String> complete({
    required String systemInstruction,
    required List<BoardAssistantTurn> history,
    required String userMessage,
  }) {
    fail('Gemini client should not be called without an API key');
  }

  @override
  Future<BoardAssistantGeneratedImage> generateImage({
    required String prompt,
  }) {
    fail('Image client should not be called without an API key');
  }
}

class _FakeClient implements BoardAssistantClient {
  _FakeClient({required this.completeBody});

  String completeBody;
  String? lastSystem;
  int generateCalls = 0;
  final List<String> prompts = [];

  @override
  Future<String> complete({
    required String systemInstruction,
    required List<BoardAssistantTurn> history,
    required String userMessage,
  }) async {
    lastSystem = systemInstruction;
    return completeBody;
  }

  @override
  Future<BoardAssistantGeneratedImage> generateImage({
    required String prompt,
  }) async {
    generateCalls++;
    prompts.add(prompt);
    return BoardAssistantGeneratedImage(
      bytes: Uint8List.fromList(const [1, 2, 3, 4]),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory docsDir;

  setUpAll(() {
    docsDir = Directory.systemTemp.createTempSync('chou-assistant');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getApplicationDocumentsDirectory') {
        return docsDir.path;
      }
      return null;
    });
  });

  tearDownAll(() {
    try {
      if (docsDir.existsSync()) {
        docsDir.deleteSync(recursive: true);
      }
    } on FileSystemException {
      // Windows can keep a handle on the temp directory until process exit.
    }
  });

  test('send without api key shows settings message', () async {
    final controller = ControllerBoardAssistant(
      client: _UnusedClient(),
      board: () => throw StateError('board unused'),
      apiKey: () => null,
      imageAssets: FakeImageAssetService.new,
    );

    await controller.send('hi');

    expect(controller.error, ControllerBoardAssistant.missingKeyMessage);
    expect(controller.messages, isEmpty);
    expect(controller.hasApiKey, isFalse);
  });

  test('userFacingError maps missing key', () {
    expect(
      ControllerBoardAssistant.userFacingError(MissingGeminiApiKeyException()),
      ControllerBoardAssistant.missingKeyMessage,
    );
  });

  test('Ask mode keeps the reply and drops mutations', () async {
    final board = ControllerBoard(enablePersistence: false);
    board.syncViewport(const Size(800, 600));
    final client = _FakeClient(
      completeBody:
          '{"reply":"Two notes.","creates":[{"type":"note","text":"Nope"}],"deletes":["task-1"]}',
    );
    final controller = ControllerBoardAssistant(
      client: client,
      board: () => board,
      apiKey: () => 'test-key',
      imageAssets: FakeImageAssetService.new,
    )..setMode(BoardAssistantMode.ask);

    await controller.send('What is on this board?');

    expect(client.lastSystem, boardAssistantAskSystemPrompt);
    expect(controller.messages.last.text, 'Two notes.');
    expect(controller.pending, isNull);
    expect(board.notes, isEmpty);
  });

  test('Agent mode keeps a proposal until apply', () async {
    final board = ControllerBoard(enablePersistence: false);
    board.syncViewport(const Size(800, 600));
    final client = _FakeClient(
      completeBody:
          '{"reply":"Added a note.","creates":[{"type":"note","text":"Hello"}]}',
    );
    final controller = ControllerBoardAssistant(
      client: client,
      board: () => board,
      apiKey: () => 'test-key',
      imageAssets: FakeImageAssetService.new,
    );

    await controller.send('Add a note');

    expect(client.lastSystem, boardAssistantSystemPrompt);
    expect(controller.pending, isNotNull);
    expect(board.notes, isEmpty);

    final applied = await controller.applyPending();
    expect(applied, isTrue);
    expect(controller.pending, isNull);
    expect(board.notes.single.text, 'Hello');
  });

  test('Agent apply deletes a widget from the board', () async {
    final board = ControllerBoard(enablePersistence: false);
    board.syncViewport(const Size(800, 600));
    board.addTask(const Size(800, 600));
    final taskId = board.tasks.single.id;
    final client = _FakeClient(
      completeBody:
          '{"reply":"Removed the task.","deletes":["$taskId"]}',
    );
    final controller = ControllerBoardAssistant(
      client: client,
      board: () => board,
      apiKey: () => 'test-key',
      imageAssets: FakeImageAssetService.new,
    );

    await controller.send('remove the task widget');
    expect(controller.pending, isNotNull);
    expect(controller.pending!.edit.deleteIds, [taskId]);
    expect(board.tasks, hasLength(1));

    final applied = await controller.applyPending();
    expect(applied, isTrue);
    expect(board.tasks, isEmpty);
  });

  test('switching to Ask discards a pending proposal', () async {
    final board = ControllerBoard(enablePersistence: false);
    board.syncViewport(const Size(800, 600));
    final client = _FakeClient(
      completeBody:
          '{"reply":"Added a note.","creates":[{"type":"note","text":"Hello"}]}',
    );
    final controller = ControllerBoardAssistant(
      client: client,
      board: () => board,
      apiKey: () => 'test-key',
      imageAssets: FakeImageAssetService.new,
    );

    await controller.send('Add a note');
    expect(controller.pending, isNotNull);

    controller.setMode(BoardAssistantMode.ask);
    expect(controller.mode, BoardAssistantMode.ask);
    expect(controller.pending, isNull);
  });

  test('Apply generates an image then places the card', () async {
    final board = ControllerBoard(enablePersistence: false);
    board.syncViewport(const Size(800, 600));
    final client = _FakeClient(
      completeBody:
          '{"reply":"Here is a photo.","creates":[{"type":"image","prompt":"a cat"}]}',
    );
    final controller = ControllerBoardAssistant(
      client: client,
      board: () => board,
      apiKey: () => 'test-key',
      imageAssets: FakeImageAssetService.new,
    );

    await controller.send('Generate a cat');
    expect(controller.pending, isNotNull);
    expect(controller.pending!.edit.unresolvedImagePromptCount, 1);

    final applied = await controller.applyPending();
    expect(applied, isTrue);
    expect(client.generateCalls, 1);
    expect(client.prompts, ['a cat']);
    expect(board.images, hasLength(1));
    expect(board.images.single.hasImage, isTrue);
    expect(board.images.single.imagePath, contains('/fake/images/'));
  });

  test('image generation failure keeps the proposal pending', () async {
    final board = ControllerBoard(enablePersistence: false);
    board.syncViewport(const Size(800, 600));
    final client = _FailingImageClient();
    final controller = ControllerBoardAssistant(
      client: client,
      board: () => board,
      apiKey: () => 'test-key',
      imageAssets: FakeImageAssetService.new,
    );

    await controller.send('Generate a cat');
    expect(controller.pending, isNotNull);

    final applied = await controller.applyPending();
    expect(applied, isFalse);
    expect(controller.pending, isNotNull);
    expect(controller.error, isNotNull);
    expect(board.images, isEmpty);
  });

  test('send persists chat and reloads it for the workspace', () async {
    final board = ControllerBoard(enablePersistence: false);
    board.syncViewport(const Size(800, 600));
    final store = MemoryBoardAssistantChatStore();
    const workspaceId = 'ws-1';
    final client = _FakeClient(completeBody: '{"reply":"Saved."}');
    ControllerBoardAssistant make() => ControllerBoardAssistant(
          client: client,
          board: () => board,
          apiKey: () => 'test-key',
          imageAssets: FakeImageAssetService.new,
          chatStore: store,
          workspaceId: () => workspaceId,
        );

    final first = make();
    await first.attachWorkspace(workspaceId);
    await first.send('hello');
    expect(store.threads['ws-1'], hasLength(2));
    expect(store.threads['ws-1']!.first.text, 'hello');
    expect(store.threads['ws-1']!.last.text, 'Saved.');

    final second = make();
    await second.attachWorkspace(workspaceId);
    expect(second.messages.map((m) => m.text), ['hello', 'Saved.']);

    await second.attachWorkspace('ws-2');
    expect(second.messages, isEmpty);

    await second.attachWorkspace('ws-1');
    expect(second.messages.map((m) => m.text), ['hello', 'Saved.']);
  });

  test('does not write chat when persist is disabled', () async {
    final board = ControllerBoard(enablePersistence: false);
    board.syncViewport(const Size(800, 600));
    final store = MemoryBoardAssistantChatStore();
    final client = _FakeClient(completeBody: '{"reply":"Hi."}');
    final controller = ControllerBoardAssistant(
      client: client,
      board: () => board,
      apiKey: () => 'test-key',
      imageAssets: FakeImageAssetService.new,
      chatStore: store,
      workspaceId: () => 'ws-1',
      canPersistChat: () => false,
    );

    await controller.attachWorkspace('ws-1');
    await controller.send('hello');
    expect(controller.messages, isNotEmpty);
    expect(store.threads, isEmpty);
  });
}

class _FailingImageClient implements BoardAssistantClient {
  @override
  Future<String> complete({
    required String systemInstruction,
    required List<BoardAssistantTurn> history,
    required String userMessage,
  }) async {
    return '{"reply":"Here is a photo.","creates":[{"type":"image","prompt":"a cat"}]}';
  }

  @override
  Future<BoardAssistantGeneratedImage> generateImage({
    required String prompt,
  }) async {
    throw const FormatException('Assistant returned an empty image.');
  }
}
