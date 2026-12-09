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

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:chou_to_do_core/assistant/board_assistant_chat_store.dart';
import 'package:chou_to_do_core/assistant/board_assistant_client.dart';
import 'package:chou_to_do_core/assistant/board_assistant_message.dart';
import 'package:chou_to_do_core/assistant/board_assistant_parser.dart';
import 'package:chou_to_do_core/assistant/board_assistant_snapshot.dart';
import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:chou_to_do_core/controller/image_controller/image_asset_service.dart';
import 'package:chou_to_do_core/model/board/board_assistant_edit.dart';

export 'package:chou_to_do_core/assistant/board_assistant_message.dart';

enum BoardAssistantMode { ask, agent }

const String boardAssistantAskSystemPrompt = '''
You are the Chou To Do whiteboard assistant in Ask mode.
Answer questions about this board. Return a single JSON object (no markdown) with:
- "reply": string shown to the user
Do not include creates, updates, moves, deletes, or contentSorts. You cannot change the board in Ask mode.
''';

const String boardAssistantSystemPrompt = '''
You are the Chou To Do whiteboard assistant in Agent mode.
Return a single JSON object (no markdown) with:
- "reply": string shown to the user
- "creates": widgets to add. Each has "type":
  header: "text" (large heading)
  note: "title", "text"
  task: "title", "description", "items" (string array)
  kanban: "columns": [{ "title", "cards": [strings] }]
  calendar: "year", "month", "events": [{ "year", "month", "day", "title" }]
  color: "label", "color" (hex like "#75A4BE")
  map: "latitude", "longitude", "zoom"
  embed: "url"
  board: "title" (nested board)
  image: "prompt" (text to generate). Never include image bytes.
  voice: "title" (empty recording card)
  file, video: empty cards only. Do not invent files or videos.
  Any widget may also have "group" (name) and "groupColor" (hex) for a group bar.
- "updates": edits to existing widgets. Each has "id" from the board snapshot.
  Optional fields match the widget: text, title, description, label, color, url,
  latitude, longitude, zoom, year, month, prompt (regenerate image),
  group, groupColor.
  task items: "items": [{ "id", "text", "done", "remove" }]. Omit id to add.
  kanban: "columns": [{ "id", "title", "remove", "cards": [{ "id", "title", "remove" }] }]
  calendar events: "events": [{ "id", "year", "month", "day", "title", "remove" }]
- "moves": existing item ids, in the order they should sit. Keep widgets that
  share the same group name and groupColor together in that list.
- "deletes": existing item ids to remove from the board
- "contentSorts": reorder insides of existing widgets:
  task: { "id", "itemIds": [...] }
  kanban: { "id", "columns": [{ "columnId", "cardIds": [...] }] }

When the user asks to delete, remove, or clear a widget, put its snapshot id in "deletes".
Omit creates, updates, moves, deletes, and contentSorts when the user only wants a chat answer.
Use only ids from the board snapshot for updates, moves, deletes, and contentSorts.
Do not invent world coordinates.
''';

class ControllerBoardAssistant extends ChangeNotifier {
  ControllerBoardAssistant({
    required BoardAssistantClient client,
    required ControllerBoard Function() board,
    required String? Function() apiKey,
    required ImageAssetService Function() imageAssets,
    BoardAssistantChatStore? chatStore,
    String? Function()? workspaceId,
    bool Function()? canPersistChat,
  })  : _client = client,
        _board = board,
        _apiKey = apiKey,
        _imageAssets = imageAssets,
        _chatStore = chatStore,
        _workspaceIdOf = workspaceId,
        _canPersistChat = canPersistChat;

  final BoardAssistantClient _client;
  final ControllerBoard Function() _board;
  final String? Function() _apiKey;
  final ImageAssetService Function() _imageAssets;
  final BoardAssistantChatStore? _chatStore;
  final String? Function()? _workspaceIdOf;
  final bool Function()? _canPersistChat;

  final List<BoardAssistantMessage> _messages = [];
  BoardAssistantProposal? _pending;
  BoardAssistantMode _mode = BoardAssistantMode.agent;
  bool _loading = false;
  String? _error;
  String? _workspaceId;
  bool _hasLoaded = false;
  int _loadGen = 0;

  List<BoardAssistantMessage> get messages =>
      List<BoardAssistantMessage>.unmodifiable(_messages);
  BoardAssistantProposal? get pending => _pending;
  BoardAssistantMode get mode => _mode;
  bool get loading => _loading;
  String? get error => _error;
  bool get hasApiKey => (_apiKey()?.trim() ?? '').isNotEmpty;

  static const int _historyCap = 8;
  static const String missingKeyMessage =
      'Add your Gemini API key in Settings.';

  void notifyApiKeyChanged() => notifyListeners();

  String? get _activeWorkspaceId =>
      _workspaceIdOf?.call() ?? _board().workspaceId;

  bool get _persistEnabled =>
      _chatStore != null && (_canPersistChat?.call() ?? true);

  /// Loads the assistant thread for [workspaceId], replacing the in-memory
  /// chat when switching workspaces.
  Future<void> attachWorkspace(
    String? workspaceId, {
    bool force = false,
  }) async {
    if (!force && workspaceId == _workspaceId && _hasLoaded) return;
    final switching =
        _hasLoaded && _workspaceId != null && _workspaceId != workspaceId;
    _workspaceId = workspaceId;
    _hasLoaded = false;
    if (switching) {
      _messages.clear();
      _pending = null;
      notifyListeners();
    }
    await _loadCurrentWorkspace();
  }

  Future<void> _loadCurrentWorkspace() async {
    final workspaceId = _workspaceId;
    final store = _chatStore;
    if (workspaceId == null || store == null || !_persistEnabled) {
      _hasLoaded = true;
      return;
    }
    final gen = ++_loadGen;
    try {
      final loaded = await store.load(workspaceId);
      if (gen != _loadGen || _workspaceId != workspaceId) return;
      final extras = [
        for (final message in _messages)
          if (loaded.every((existing) => existing.id != message.id)) message,
      ];
      _messages
        ..clear()
        ..addAll(loaded)
        ..addAll(extras);
      _hasLoaded = true;
      notifyListeners();
      for (final extra in extras) {
        await _persist(extra);
      }
    } catch (e, st) {
      debugPrint('Board assistant chat load failed: $e\n$st');
      if (gen == _loadGen) _hasLoaded = true;
    }
  }

  Future<void> _persist(BoardAssistantMessage message) async {
    final workspaceId = _workspaceId ?? _activeWorkspaceId;
    final store = _chatStore;
    if (workspaceId == null || store == null || !_persistEnabled) return;
    try {
      await store.append(workspaceId, message);
    } catch (e, st) {
      debugPrint('Board assistant chat save failed: $e\n$st');
    }
  }

  void setMode(BoardAssistantMode mode) {
    if (_mode == mode) return;
    _mode = mode;
    if (mode == BoardAssistantMode.ask) {
      _pending = null;
    }
    notifyListeners();
  }

  static String userFacingError(Object error) {
    if (error is MissingGeminiApiKeyException) {
      return missingKeyMessage;
    }
    final message = error.toString();
    final lower = message.toLowerCase();
    if (error is GeminiHttpException) {
      if (error.statusCode == 400 ||
          error.statusCode == 403 ||
          lower.contains('api key not valid') ||
          lower.contains('api_key_invalid')) {
        return 'That Gemini API key was rejected. Check it in Settings.';
      }
      if (error.statusCode == 429 || lower.contains('quota')) {
        return 'Gemini quota exceeded. Wait a bit or use another API key.';
      }
    }
    if (lower.contains('socket') ||
        lower.contains('failed host lookup') ||
        lower.contains('network')) {
      return 'Could not reach Gemini. Check your connection and try again.';
    }
    if (message.contains('empty response')) {
      return 'The assistant returned an empty response. Try again in a moment.';
    }
    if (message.contains('empty image')) {
      return 'The assistant could not generate that image. Try a different prompt.';
    }
    return 'The assistant could not complete that request.';
  }

  Future<void> send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _loading) return;
    if (!hasApiKey) {
      _error = missingKeyMessage;
      notifyListeners();
      return;
    }
    _error = null;
    final userMessage = BoardAssistantMessage(fromUser: true, text: trimmed);
    _messages.add(userMessage);
    _workspaceId ??= _activeWorkspaceId;
    _loading = true;
    notifyListeners();
    await _persist(userMessage);
    try {
      final history = _messages
          .take(_messages.length - 1)
          .toList()
          .reversed
          .take(_historyCap)
          .toList()
          .reversed
          .map(
            (message) => BoardAssistantTurn(
              fromUser: message.fromUser,
              text: message.text,
            ),
          )
          .toList();
      final snapshot = boardAssistantSnapshot(_board());
      final prompt = '$trimmed\n\nBoard:\n${jsonEncode(snapshot)}';
      final raw = await _client.complete(
        systemInstruction: _mode == BoardAssistantMode.ask
            ? boardAssistantAskSystemPrompt
            : boardAssistantSystemPrompt,
        history: history,
        userMessage: prompt,
      );
      final proposal = parseBoardAssistantResponse(raw);
      final reply = BoardAssistantMessage(
        fromUser: false,
        text: proposal.reply,
      );
      _messages.add(reply);
      await _persist(reply);
      _pending = _mode == BoardAssistantMode.agent && proposal.hasEdits
          ? proposal
          : null;
    } catch (e, st) {
      debugPrint('Board assistant send failed: $e\n$st');
      _error = userFacingError(e);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> applyPending() async {
    final pending = _pending;
    if (pending == null || !pending.hasEdits || _loading) return false;
    _error = null;
    _loading = true;
    notifyListeners();
    try {
      final resolved = await _resolveImages(pending.edit);
      final applied = _board().applyAssistantEdit(resolved);
      _pending = null;
      if (!applied) {
        _error = 'Nothing on the board could be changed.';
      }
      return applied;
    } catch (e, st) {
      debugPrint('Board assistant apply failed: $e\n$st');
      _error = userFacingError(e);
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void discardPending() {
    _pending = null;
    notifyListeners();
  }

  Future<BoardAssistantEdit> _resolveImages(BoardAssistantEdit edit) async {
    if (edit.unresolvedImagePromptCount == 0) return edit;
    final imageAssets = _imageAssets();
    final board = _board();
    final creates = <BoardAssistantCreate>[];
    for (final create in edit.creates) {
      if (create.type != BoardAssistantWidgetType.image ||
          create.prompt.trim().isEmpty ||
          create.imagePath.isNotEmpty) {
        creates.add(create);
        continue;
      }
      final generated =
          await _client.generateImage(prompt: create.prompt.trim());
      final id = create.id?.trim().isNotEmpty == true
          ? create.id!.trim()
          : board.newAssistantItemId('image-');
      final imported = await imageAssets.importImageBytes(
        id,
        generated.bytes,
        extension: generated.extension,
      );
      creates.add(
        create.copyWith(
          id: id,
          imagePath: imported.path,
          sourceAspectRatio: imported.sourceAspectRatio,
          pixelWidth: imported.pixelWidth,
          pixelHeight: imported.pixelHeight,
        ),
      );
    }
    final updates = <BoardAssistantUpdate>[];
    for (final update in edit.updates) {
      final prompt = update.prompt?.trim() ?? '';
      if (prompt.isEmpty ||
          (update.imagePath != null && update.imagePath!.isNotEmpty)) {
        updates.add(update);
        continue;
      }
      final generated = await _client.generateImage(prompt: prompt);
      final imported = await imageAssets.importImageBytes(
        update.id,
        generated.bytes,
        extension: generated.extension,
      );
      updates.add(
        update.copyWith(
          imagePath: imported.path,
          sourceAspectRatio: imported.sourceAspectRatio,
          pixelWidth: imported.pixelWidth,
          pixelHeight: imported.pixelHeight,
        ),
      );
    }
    return BoardAssistantEdit(
      layout: edit.layout,
      creates: creates,
      updates: updates,
      moveIds: edit.moveIds,
      deleteIds: edit.deleteIds,
      contentSorts: edit.contentSorts,
    );
  }
}
