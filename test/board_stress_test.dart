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

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chou_to_do_core/controller/app_controllers.dart';
import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_page_geometry.dart';
import 'package:chou_to_do_core/model/board/board_link_model.dart';
import 'package:chou_to_do_core/view/whiteboard_view.dart';

void main() {
  Future<ProviderContainer> pumpBoard(WidgetTester tester) async {
    final container = ProviderContainer(
      overrides: [
        boardController.overrideWith(
          (ref) => ControllerBoard(enablePersistence: false),
        ),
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

  Future<void> longPressDrag(
    WidgetTester tester,
    Finder finder,
    Offset offset,
  ) async {
    final gesture = await tester.startGesture(tester.getCenter(finder));
    await tester.pump(kLongPressTimeout + kPressTimeout);
    await gesture.moveBy(offset);
    await gesture.up();
  }

  testWidgets(
    'seeded board survives pan, zoom, drag, and nested navigation',
    (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      final viewport = tester.getSize(find.byType(WhiteboardView));
      final center = Offset(viewport.width / 2, viewport.height / 2);
      const demoNotes = 0;

      board.seedCurrentBoard(
        viewport: viewport,
        noteCount: BoardStressCounts.widgetTestNotes,
        linkCount: BoardStressCounts.widgetTestLinks,
      );
      await tester.pump();

      final expectedItems =
          demoNotes +
          BoardStressCounts.widgetTestNotes +
          BoardStressCounts.widgetTestLinks;
      expect(board.items, hasLength(expectedItems));
      Finder itemSlots() => find.byWidgetPredicate(
        (w) => w.key is ValueKey && w.key.toString().contains('item-slot-'),
      );
      expect(itemSlots().evaluate().length, lessThan(expectedItems));

      board.setCamera(
        const BoardGeometryModel(pan: Offset(-1100, -80), scale: 1),
      );
      await tester.pump();
      expect(itemSlots(), findsWidgets);

      for (var i = 0; i < 80; i++) {
        board.panBy(const Offset(-24, 0));
        await tester.pump();
      }
      expect(itemSlots().evaluate().length, greaterThan(demoNotes));
      expect(tester.takeException(), isNull);

      for (var i = 0; i < 12; i++) {
        board.panBy(Offset(18.0 - i, -14.0 + i));
        await tester.pump();
      }
      expect(tester.takeException(), isNull);

      for (var i = 0; i < 50; i++) {
        board.zoomAt(center, 1 / 1.08);
        await tester.pump();
      }
      expect(
        board.camera.scale,
        closeTo(
          BoardPageGeometry.minScaleForPage(
            viewport: board.syncedViewport,
            page: board.pageBounds,
          ),
          0.0001,
        ),
      );
      expect(tester.takeException(), isNull);

      board.zoomAt(
        center,
        BoardGeometryModel.maxScale / board.camera.scale,
      );
      await tester.pump();
      expect(board.camera.scale, BoardGeometryModel.maxScale);
      expect(tester.takeException(), isNull);

      board.moveNote('note-1', const Offset(1300, 150));
      board.finishMoveNote('note-1');
      await tester.pump();

      final grid = BoardGeometryModel.gridFor(viewport);
      final position =
          board.notes.firstWhere((note) => note.id == 'note-1').position;
      expect(position.dx % grid, 0);
      expect(position.dy % grid, 0);
      expect(tester.takeException(), isNull);

      final link = board.items.whereType<BoardLinkModel>().first;
      board.openBoard(link.targetBoardId);
      await tester.pump();

      expect(board.currentBoardId, link.targetBoardId);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));

      expect(board.currentBoardId, ControllerBoard.rootBoardId);
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  testWidgets('debug FAB opens a drawer to summon and delete widgets', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);

    // expect(find.byKey(const Key('debug-fps-chip')), findsOneWidget);

    await tester.tap(find.byTooltip('Debug tools'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('debug-drawer')), findsOneWidget);
    expect(find.textContaining('FPS'), findsWidgets);
    expect(find.byKey(const Key('debug-memory')), findsOneWidget);
    expect(find.textContaining('Memory'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('debug-summon-notes-50')));
    await tester.tap(find.byKey(const Key('debug-summon-notes-50')));
    await tester.pump();

    expect(board.notes, hasLength(50));
    expect(find.text('Summoned 50 notes'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('debug-clear-items')));
    await tester.tap(find.byKey(const Key('debug-clear-items')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(board.items, isEmpty);
    expect(find.text('Deleted 50 widgets'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
