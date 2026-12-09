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

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chou_to_do_core/controller/app_controllers.dart';
import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:chou_to_do_core/controller/image_controller/image_asset_service.dart';
import 'package:chou_to_do_core/controller/video_controller/video_asset_service.dart';
import 'package:chou_to_do_core/controller/voice_controller/voice_audio_service.dart';
import 'package:chou_to_do_core/model/board/board_connection_map_codec.dart';
import 'package:chou_to_do_core/model/board/board_connection_model.dart';
import 'package:chou_to_do_core/model/user_model.dart';
import 'package:chou_to_do_core/repository/board_live_sync.dart';
import 'package:chou_to_do_core/repository/in_memory_workspace_repository.dart';
import 'package:chou_to_do_core/view/whiteboard_view.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_canvas.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_remote_cursors_layer.dart';

class FakeBoardLiveSync implements BoardLiveSync {
  final List<({double x, double y})> published = [];
  final List<BoardLiveConnectionPatch> publishedConnections = [];
  final _cursors = StreamController<List<BoardLiveCursor>>.broadcast(
    sync: true,
  );
  final _connections =
      StreamController<BoardLiveConnectionPatch>.broadcast(sync: true);

  void emitCursors(List<BoardLiveCursor> cursors) => _cursors.add(cursors);

  void emitConnection(BoardLiveConnectionPatch patch) => _connections.add(patch);

  void dispose() {
    unawaited(_cursors.close());
    unawaited(_connections.close());
  }

  @override
  Future<void> joinSession({
    required String workspaceId,
    required String uid,
    required String displayName,
    required String boardId,
  }) async {}

  @override
  Future<void> leaveSession() async {}

  @override
  Future<void> setSessionBoard(String boardId) async {}

  @override
  void publishItemPatch(BoardLiveItemPatch patch) {}

  @override
  void publishConnectionPatch(BoardLiveConnectionPatch patch) {
    publishedConnections.add(patch);
  }

  @override
  Stream<BoardLiveItemPatch> get onRemoteItemPatches => const Stream.empty();

  @override
  Stream<BoardLiveConnectionPatch> get onRemoteConnectionPatches =>
      _connections.stream;

  @override
  Stream<List<BoardLiveCursor>> get remoteCursors => _cursors.stream;

  @override
  void publishPresence({required double worldX, required double worldY}) {
    published.add((x: worldX, y: worldY));
  }
}

void main() {
  test('preferredDisplayName uses profile then email local-part', () {
    expect(
      UserModel(
        uid: 'u1',
        email: 'alex@example.com',
        displayName: 'Alex',
        photoUrl: '',
      ).preferredDisplayName,
      'Alex',
    );
    expect(
      UserModel(
        uid: 'u1',
        email: 'alex@example.com',
        displayName: '',
        photoUrl: '',
      ).preferredDisplayName,
      'alex',
    );
    expect(
      UserModel(
        uid: 'u1',
        email: 'alex@example.com',
        displayName: 'Guest',
        photoUrl: '',
      ).preferredDisplayName,
      'alex',
    );
  });

  Future<ProviderContainer> pumpBoard(WidgetTester tester) async {
    final container = ProviderContainer(
      overrides: [
        boardController.overrideWith(
          (ref) => ControllerBoard(enablePersistence: false),
        ),
        voiceAudioServiceProvider.overrideWithValue(FakeVoiceAudioService()),
        imageAssetServiceProvider.overrideWithValue(FakeImageAssetService()),
        videoAssetServiceProvider.overrideWithValue(FakeVideoAssetService()),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: WhiteboardView()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1));
    return container;
  }

  testWidgets('remote cursor label is painted', (tester) async {
    final fake = FakeBoardLiveSync();
    addTearDown(fake.dispose);
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    board.attachLiveSync(fake);
    fake.emitCursors(const [
      BoardLiveCursor(uid: 'u2', displayName: 'Alex', x: 120, y: 140),
    ]);
    expect(board.remoteCursors.value, isNotEmpty);
    await tester.pump();

    expect(find.byType(BoardRemoteCursorsLayer), findsOneWidget);
    expect(find.byKey(const ValueKey('remote-cursor-u2')), findsOneWidget);
    expect(find.text('Alex'), findsOneWidget);
  });

  testWidgets('pointer move publishes presence at most once per throttle', (
    tester,
  ) async {
    final fake = FakeBoardLiveSync();
    addTearDown(fake.dispose);
    final container = await pumpBoard(tester);
    container.read(boardController).attachLiveSync(fake);
    final origin = tester.getCenter(find.byType(BoardCanvas));
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: origin);
    addTearDown(gesture.removePointer);
    await gesture.moveBy(const Offset(40, 0));
    await gesture.moveBy(const Offset(40, 0));

    expect(fake.published, hasLength(1));

    await tester.pump(const Duration(milliseconds: 80));
    expect(fake.published, hasLength(2));
  });

  testWidgets('publishCursor ignores sub-threshold movement', (tester) async {
    final board = ControllerBoard(enablePersistence: false);
    addTearDown(board.dispose);
    final fake = FakeBoardLiveSync();
    addTearDown(fake.dispose);
    board.attachLiveSync(fake);

    board.publishCursor(const Offset(0, 0));
    board.publishCursor(const Offset(1, 0));
    expect(fake.published, hasLength(1));
    await tester.pump(const Duration(milliseconds: 80));
    expect(fake.published, hasLength(1));
  });

  test('drawing an arrow publishes a live connection patch', () async {
    final repository = InMemoryWorkspaceRepository(fixedUserId: 'user-a');
    final uid = await repository.getOrCreateLocalUserId();
    final workspace = await repository.createWorkspace(
      uid: uid,
      title: 'Live arrows',
    );
    final board = ControllerBoard(
      repository: repository,
      enablePersistence: true,
    );
    addTearDown(board.dispose);
    await board.loadWorkspace(workspaceId: workspace.id, userId: uid);
    final fake = FakeBoardLiveSync();
    addTearDown(fake.dispose);
    board.attachLiveSync(fake);

    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport, screenTopLeft: const Offset(120, 120));
    board.addNote(viewport, screenTopLeft: const Offset(420, 120));
    final notes = board.notes;
    board.addConnection(
      fromId: notes[0].id,
      fromSide: BoardConnectionSide.east,
      toId: notes[1].id,
      toSide: BoardConnectionSide.west,
    );

    expect(fake.publishedConnections, hasLength(1));
    expect(fake.publishedConnections.single.deleted, isFalse);
    expect(fake.publishedConnections.single.payload['fromItemId'], notes[0].id);
    expect(fake.publishedConnections.single.payload['toItemId'], notes[1].id);
  });

  test('remote connection patch appears on the board', () async {
    final repository = InMemoryWorkspaceRepository(fixedUserId: 'user-b');
    final uid = await repository.getOrCreateLocalUserId();
    final workspace = await repository.createWorkspace(
      uid: uid,
      title: 'Remote arrows',
    );
    final board = ControllerBoard(
      repository: repository,
      enablePersistence: true,
    );
    addTearDown(board.dispose);
    await board.loadWorkspace(workspaceId: workspace.id, userId: uid);
    final fake = FakeBoardLiveSync();
    addTearDown(fake.dispose);
    board.attachLiveSync(fake);

    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport, screenTopLeft: const Offset(120, 120));
    board.addNote(viewport, screenTopLeft: const Offset(420, 120));
    final notes = board.notes;

    fake.emitConnection(
      BoardLiveConnectionPatch(
        workspaceId: workspace.id,
        boardId: board.currentBoardId,
        connectionId: 'conn-remote',
        payload: BoardConnectionMapCodec.connectionToMap(
          BoardConnectionModel(
            id: 'conn-remote',
            fromItemId: notes[0].id,
            toItemId: notes[1].id,
            fromSide: BoardConnectionSide.east,
            toSide: BoardConnectionSide.west,
          ),
        ),
      ),
    );

    expect(board.connections, hasLength(1));
    expect(board.connections.single.fromItemId, notes[0].id);
    expect(board.connections.single.toItemId, notes[1].id);
  });
}
