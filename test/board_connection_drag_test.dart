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

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chou_to_do_core/controller/app_controllers.dart';
import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:chou_to_do_core/controller/voice_controller/voice_audio_service.dart';
import 'package:chou_to_do_core/controller/image_controller/image_asset_service.dart';
import 'package:chou_to_do_core/controller/video_controller/video_asset_service.dart';
import 'package:chou_to_do_core/model/board/board_connection_model.dart';
import 'package:chou_to_do_core/view/whiteboard_view.dart';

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

void main() {
  testWidgets('drag from edge handle onto second note links them', (tester) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport, screenTopLeft: const Offset(120, 120));
    board.addNote(viewport, screenTopLeft: const Offset(420, 120));
    await tester.pumpAndSettle();

    final notes = board.notes;
    expect(notes, hasLength(2));
    final from = notes[0];
    final to = notes[1];

    board.selectOnly(from.id);
    await tester.pumpAndSettle();

    final handle = find.byKey(
      ValueKey('connection-handle-${from.id}-${BoardConnectionSide.east.name}'),
    );
    expect(handle, findsOneWidget);

    final dropOnTarget = tester.getCenter(find.byKey(ValueKey(to.id)));
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await tester.pump();
    expect(board.isConnectionDraftActive, isTrue);

    await gesture.moveTo(dropOnTarget);
    await tester.pump();
    expect(board.connectionDraftWorldEnd, isNotNull);

    await gesture.up();
    await tester.pumpAndSettle();

    expect(board.isConnectionDraftActive, isFalse);
    expect(board.connections, hasLength(1));
    expect(board.connections.single.fromItemId, from.id);
    expect(board.connections.single.toItemId, to.id);
    expect(board.connections.single.fromSide, BoardConnectionSide.east);
  });

  testWidgets('drag handle to empty board cancels without a link', (tester) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport, screenTopLeft: const Offset(120, 120));
    await tester.pumpAndSettle();

    final note = board.notes.single;
    board.selectOnly(note.id);
    await tester.pumpAndSettle();

    final handle = find.byKey(
      ValueKey('connection-handle-${note.id}-${BoardConnectionSide.east.name}'),
    );
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await tester.pump();
    await gesture.moveTo(const Offset(20, 20));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(board.connections, isEmpty);
    expect(board.isConnectionDraftActive, isFalse);
  });

  testWidgets('connection draft rubber band updates while dragging', (tester) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport, screenTopLeft: const Offset(120, 120));
    await tester.pumpAndSettle();

    final note = board.notes.single;
    board.selectOnly(note.id);
    await tester.pumpAndSettle();

    final handle = find.byKey(
      ValueKey('connection-handle-${note.id}-${BoardConnectionSide.south.name}'),
    );
    final start = tester.getCenter(handle);
    final gesture = await tester.startGesture(start);
    await tester.pump();

    final firstEnd = board.connectionDraftWorldEnd;
    await gesture.moveTo(start + const Offset(0, 120));
    await tester.pump();

    final secondEnd = board.connectionDraftWorldEnd;
    expect(secondEnd, isNotNull);
    expect(firstEnd, isNotNull);
    expect((secondEnd! - firstEnd!).dy, greaterThan(40));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(board.connections, isEmpty);
  });

  testWidgets('pointer down on handle with existing links starts draft', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport, screenTopLeft: const Offset(120, 200));
    board.addNote(viewport, screenTopLeft: const Offset(420, 380));
    board.addNote(viewport, screenTopLeft: const Offset(120, 480));
    await tester.pumpAndSettle();

    final notes = board.notes;
    final from = notes[0];
    board.addConnection(
      fromId: from.id,
      fromSide: BoardConnectionSide.south,
      toId: notes[1].id,
      toSide: BoardConnectionSide.north,
    );
    board.addConnection(
      fromId: from.id,
      fromSide: BoardConnectionSide.south,
      toId: notes[2].id,
      toSide: BoardConnectionSide.north,
    );
    board.selectOnly(from.id);
    await tester.pumpAndSettle();

    expect(board.connections, hasLength(2));
    expect(board.selectedConnectionId, isNull);

    final handle = find.byKey(
      ValueKey('connection-handle-${from.id}-${BoardConnectionSide.south.name}'),
    );
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await tester.pump();

    expect(board.isConnectionDraftActive, isTrue);
    expect(board.selectedConnectionId, isNull);

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('tap connection stroke selects arrow and shows toolbar', (tester) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport, screenTopLeft: const Offset(120, 200));
    board.addNote(viewport, screenTopLeft: const Offset(420, 200));
    await tester.pumpAndSettle();

    final notes = board.notes;
    board.addConnection(
      fromId: notes[0].id,
      fromSide: BoardConnectionSide.east,
      toId: notes[1].id,
      toSide: BoardConnectionSide.west,
    );
    await tester.pumpAndSettle();

    final connId = board.connections.single.id;
    final world = board.connectionMidpointWorld(connId);
    expect(world, isNotNull);

    final screen = board.worldToScreen(world!);
    await tester.tapAt(screen);
    await tester.pumpAndSettle();

    expect(board.selectedConnectionId, connId);
    expect(find.byKey(const Key('board-connection-toolbar')), findsOneWidget);
  });
}
