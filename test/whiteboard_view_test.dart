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

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chou_to_do_core/controller/app_controllers.dart';
import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:chou_to_do_core/controller/voice_controller/voice_audio_service.dart';
import 'package:chou_to_do_core/controller/image_controller/image_asset_service.dart';
import 'package:chou_to_do_core/controller/video_controller/video_asset_service.dart';
import 'package:chou_to_do_core/model/board/board_connection_model.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_page_geometry.dart';
import 'package:chou_to_do_core/model/board/board_link_model.dart';
import 'package:chou_to_do_core/model/board/board_kanban_model.dart';
import 'package:chou_to_do_core/model/board/board_task_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_member_model.dart';
import 'package:chou_to_do_core/utils/navigation_service.dart';
import 'package:chou_to_do_core/view/home_view.dart';
import 'package:chou_to_do_core/view/whiteboard_view.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_widget_bar.dart';

void main() {
  Future<ProviderContainer> pumpBoard(
    WidgetTester tester, {
    bool seedNote = true,
  }) async {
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
    if (seedNote) {
      final viewport = tester.getSize(find.byType(WhiteboardView));
      container.read(boardController).addNote(viewport);
      await tester.pump();
    }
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

  Future<void> doubleTap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Offset canvasTapPoint(WidgetTester tester) {
    final element = tester.element(find.byType(WhiteboardView));
    final size = tester.getSize(find.byType(WhiteboardView));
    final paletteBottom = BoardWidgetBar.canvasInsetBottom(element);
    final y = math.max(120.0, size.height - paletteBottom - 80);
    return Offset(size.width * 0.65, y);
  }

  Future<void> openBoardOverlayMenuIfNeeded(WidgetTester tester) async {
    final mobile = BoardWidgetBar.usesBottomLayout(
      tester.element(find.byType(WhiteboardView)),
    );
    if (!mobile) return;
    await tester.tap(find.byKey(const Key('board-overlay-actions-menu')));
    await tester.pumpAndSettle();
  }

  Future<void> revealPaletteTooltip(WidgetTester tester, String tooltip) async {
    final bar = find.byKey(const Key('board-widget-bar'));
    final target = find.byTooltip(tooltip);
    final scrollable = find.descendant(
      of: bar,
      matching: find.byType(Scrollable),
    );
    final horizontal =
        BoardWidgetBar.usesBottomLayout(tester.element(bar));
    if (!horizontal) {
      await tester.scrollUntilVisible(target, 80, scrollable: scrollable);
      return;
    }
    var attempts = 0;
    while (tester.getTopLeft(target).dx < 0 && attempts < 40) {
      await tester.drag(scrollable, const Offset(-120, 0));
      await tester.pumpAndSettle();
      attempts++;
    }
  }

  Future<void> revealPaletteInBar(WidgetTester tester, String tooltip) async {
    final horizontal = BoardWidgetBar.usesBottomLayout(
      tester.element(find.byType(WhiteboardView)),
    );
    final barScroll = find.descendant(
      of: find.byKey(const Key('board-widget-bar')),
      matching: find.byType(Scrollable),
    );
    if (horizontal) {
      await tester.drag(barScroll, const Offset(-320, 0));
    } else {
      await tester.drag(barScroll, const Offset(0, -280));
    }
    await tester.pump();
    await revealPaletteTooltip(tester, tooltip);
  }

  testWidgets('note follows raw position then snaps when drag finishes', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    final viewport = tester.getSize(find.byType(WhiteboardView));
    final grid = BoardGeometryModel.gridFor(viewport);
    const raw = Offset(71, 66);

    board.moveNote('note-1', raw);
    await tester.pump();

    expect(board.notes.firstWhere((n) => n.id == 'note-1').position, raw);
    expect(raw.dx % grid, isNot(0));
    expect(raw.dy % grid, isNot(0));

    final midScreen = board.camera.worldToScreen(raw);
    final topLeft = tester.getTopLeft(find.byKey(const ValueKey('note-1')));
    expect(topLeft.dx, moreOrLessEquals(midScreen.dx));
    expect(topLeft.dy, moreOrLessEquals(midScreen.dy));

    board.finishMoveNote('note-1');
    await tester.pump();

    final snapped =
        board.notes.firstWhere((n) => n.id == 'note-1').position;
    expect(snapped.dx % grid, 0);
    expect(snapped.dy % grid, 0);
    expect(snapped, const Offset(80, 60));
  });

  testWidgets('dragging a note snaps it to the grid and does not pan', (
    tester,
  ) async {
    final container = await pumpBoard(tester);

    await longPressDrag(
      tester,
      find.byKey(const ValueKey('item-drag-note-1')),
      const Offset(55, 45),
    );
    await tester.pump();

    final board = container.read(boardController);
    final position =
        board.notes.firstWhere((note) => note.id == 'note-1').position;

    final grid = BoardGeometryModel.gridFor(
      tester.getSize(find.byType(WhiteboardView)),
    );
    expect(position.dx % grid, 0);
    expect(position.dy % grid, 0);
    expect(position.dx, greaterThan(40));
    expect(position.dy, greaterThan(40));
    expect(board.camera.pan, Offset.zero);
  });

  testWidgets('dragging note body moves the note without panning the board', (
    tester,
  ) async {
    final container = await pumpBoard(tester);

    await longPressDrag(
      tester,
      find.byKey(const ValueKey('note-body-note-1')),
      const Offset(40, 30),
    );
    await tester.pump();

    final board = container.read(boardController);
    final position =
        board.notes.firstWhere((note) => note.id == 'note-1').position;
    expect(position.dx, greaterThan(40));
    expect(board.camera.pan, Offset.zero);
  });

  testWidgets('after panning the camera a note still taps and drags', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    final startPan = board.camera.pan;

    board.panBy(const Offset(-180, -120));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('item-drag-note-1')));
    await tester.pump();
    expect(board.selectedItemIds, contains('note-1'));
    expect(board.camera.pan, startPan + const Offset(-180, -120));

    await longPressDrag(
      tester,
      find.byKey(const ValueKey('item-drag-note-1')),
      const Offset(48, 36),
    );
    await tester.pump();

    final position =
        board.notes.firstWhere((note) => note.id == 'note-1').position;
    expect(position.dx, greaterThan(40));
    expect(board.camera.pan, startPan + const Offset(-180, -120));
  });

  testWidgets('after zooming a note still taps without a hit-test assert', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);

    board.zoomAt(const Offset(200, 160), 0.4);
    await tester.pump();
    expect(board.camera.scale, lessThan(1));

    await tester.tap(find.byKey(const ValueKey('item-drag-note-1')));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(board.selectedItemIds, contains('note-1'));
  });

  testWidgets('note text size stays proportional to the card while zooming', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);

    Text noteText() {
      return tester.widget<Text>(
        find.byKey(const ValueKey('note-text-note-1')),
      );
    }

    expect(
      noteText().style!.fontSize,
      BoardGeometryModel.itemTextFontSize,
    );

    board.zoomAt(const Offset(200, 160), 2);
    await tester.pump();

    expect(board.camera.scale, 2);
    expect(noteText().style!.fontSize, BoardGeometryModel.itemTextFontSize);

    board.zoomAt(const Offset(200, 160), 0.25);
    await tester.pump();

    expect(noteText().style!.fontSize, BoardGeometryModel.itemTextFontSize);
  });

  testWidgets('dragging without a long press does not move the note', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final start =
        container.read(boardController).notes
            .firstWhere((n) => n.id == 'note-1')
            .position;

    await tester.drag(
      find.byKey(const ValueKey('item-drag-note-1')),
      const Offset(55, 45),
    );
    await tester.pump();

    expect(
      container.read(boardController).notes
          .firstWhere((n) => n.id == 'note-1')
          .position,
      start,
    );
  });

  testWidgets('mouse drag moves the note without a long press', (tester) async {
    final container = await pumpBoard(tester);

    await tester.drag(
      find.byKey(const ValueKey('item-drag-note-1')),
      const Offset(55, 45),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();

    final board = container.read(boardController);
    final position =
        board.notes.firstWhere((note) => note.id == 'note-1').position;
    expect(position.dx, greaterThan(40));
    expect(position.dy, greaterThan(40));
    expect(board.camera.pan, Offset.zero);
  });

  testWidgets('single tap selects a note and shows connection arrows', (
    tester,
  ) async {
    final container = await pumpBoard(tester);

    await tester.tap(find.byKey(const ValueKey('item-drag-note-1')));
    await tester.pumpAndSettle();

    expect(container.read(boardController).selectedItemIds, contains('note-1'));
    expect(find.byType(TextField), findsNothing);
    expect(
      find.byKey(
        ValueKey(
          'connection-handle-note-1-${BoardConnectionSide.east.name}',
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('double tap opens editor and saves text', (tester) async {
    final container = await pumpBoard(tester);

    await doubleTap(tester, find.byKey(const ValueKey('item-drag-note-1')));

    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Hello board');
    await tester.pump();

    expect(
      container.read(boardController).notes
          .firstWhere((n) => n.id == 'note-1')
          .text,
      'Hello board',
    );
  });

  testWidgets('empty note title stays hidden until the note is selected', (
    tester,
  ) async {
    await pumpBoard(tester);

    expect(find.byKey(const ValueKey('note-title-note-1')), findsNothing);
    expect(find.text('Title'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('item-drag-note-1')));
    await tester.pump();

    expect(find.byKey(const ValueKey('note-title-note-1')), findsOneWidget);
    expect(find.text('Title'), findsOneWidget);
  });

  testWidgets('double tap on the title edits the note title', (tester) async {
    final container = await pumpBoard(tester);

    await tester.tap(find.byKey(const ValueKey('item-drag-note-1')));
    await tester.pump();
    final titleCenter = tester.getCenter(
      find.byKey(const ValueKey('note-title-note-1')),
    );

    await tester.tapAt(titleCenter);
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Ideas');
    await tester.pump();

    final note = container
        .read(boardController)
        .notes
        .firstWhere((n) => n.id == 'note-1');
    expect(note.title, 'Ideas');
    expect(note.text, isEmpty);
  });

  testWidgets('tapping outside the note exits the editor', (tester) async {
    await pumpBoard(tester);

    await doubleTap(tester, find.byKey(const ValueKey('item-drag-note-1')));
    expect(find.byType(TextField), findsOneWidget);

    await tester.tapAt(const Offset(700, 520));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('tapping padding of a selected note keeps it selected', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    await tester.tap(find.byTooltip('Add note'));
    await tester.pump();

    final added = container.read(boardController).notes.last;
    await doubleTap(tester, find.byKey(ValueKey('item-drag-${added.id}')));
    expect(find.byType(TextField), findsOneWidget);

    final rect = tester.getRect(find.byKey(ValueKey('item-chrome-${added.id}')));
    await tester.tapAt(Offset(rect.center.dx, rect.bottom - 4));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('editing a note uses a selected border color', (tester) async {
    await pumpBoard(tester);

    Color chromeBorderColor() {
      final widget = tester.widget<Widget>(
        find.byKey(const ValueKey('item-chrome-note-1')),
      );
      if (widget is Material) {
        return (widget.shape! as RoundedRectangleBorder).side.color;
      }
      final decoration = (widget as DecoratedBox).decoration! as BoxDecoration;
      return decoration.border!.top.color;
    }

    expect(chromeBorderColor(), BoardItemWidget.borderColor);

    await doubleTap(tester, find.byKey(const ValueKey('item-drag-note-1')));

    expect(chromeBorderColor(), BoardItemWidget.selectedBorderColor);

    await tester.tapAt(canvasTapPoint(tester));
    await tester.pumpAndSettle();

    expect(chromeBorderColor(), BoardItemWidget.borderColor);
  });

  testWidgets('while editing, dragging on the text does not move the note', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final start =
        container.read(boardController).notes
            .firstWhere((n) => n.id == 'note-1')
            .position;

    await doubleTap(tester, find.byKey(const ValueKey('item-drag-note-1')));
    expect(find.byType(TextField), findsOneWidget);

    await tester.drag(find.byType(TextField), const Offset(30, 30));
    await tester.pump();

    expect(
      container.read(boardController).notes
          .firstWhere((n) => n.id == 'note-1')
          .position,
      start,
    );
  });

  testWidgets('notes have a resize handle; board links do not', (tester) async {
    final container = await pumpBoard(tester);
    expect(find.byKey(const ValueKey('item-resize-note-1')), findsOneWidget);

    await tester.tap(find.byTooltip('Add board'));
    await tester.pump();

    final link = container.read(boardController).items.whereType<BoardLinkModel>().single;
    expect(find.byKey(ValueKey('item-resize-${link.id}')), findsNothing);
  });

  testWidgets('resizing the grip changes size and keeps position', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    final note = board.notes.firstWhere((n) => n.id == 'note-1');
    final startPosition = note.position;
    final startSize = note.size;

    await tester.drag(
      find.byKey(const ValueKey('item-resize-note-1')),
      const Offset(40, 50),
    );
    await tester.pump();

    final resized = board.notes.firstWhere((n) => n.id == 'note-1');
    expect(resized.position, startPosition);
    expect(resized.size.width, greaterThan(startSize.width));
    expect(resized.size.height, greaterThan(startSize.height));
    expect(board.camera.pan, Offset.zero);
  });

  testWidgets('resize handle stays a fixed size after the note grows', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    const grip = ValueKey('item-resize-note-1');
    final startGrip = tester.getSize(find.byKey(grip));
    final startNote = container
        .read(boardController)
        .notes
        .firstWhere((n) => n.id == 'note-1')
        .size;

    await tester.drag(find.byKey(grip), const Offset(120, 90));
    await tester.pump();

    final note = container
        .read(boardController)
        .notes
        .firstWhere((n) => n.id == 'note-1');
    expect(note.size.width, greaterThan(startNote.width));
    expect(tester.getSize(find.byKey(grip)), startGrip);
  });

  testWidgets('resize drag ends with a snapped size on the grid', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final size = tester.getSize(find.byType(WhiteboardView));
    final grid = BoardGeometryModel.gridFor(size);

    await tester.drag(
      find.byKey(const ValueKey('item-resize-note-1')),
      const Offset(37, 43),
    );
    await tester.pump();

    final released =
        container.read(boardController).notes
            .firstWhere((n) => n.id == 'note-1')
            .size;
    expect(released.width % grid, 0);
    expect(released.height % grid, 0);
    final min = BoardGeometryModel.minItemSizeFor(size);
    expect(released.width, greaterThanOrEqualTo(min.width));
    expect(released.height, greaterThanOrEqualTo(min.height));
  });

  testWidgets('dragging empty canvas pans', (tester) async {
    final container = await pumpBoard(tester);

    final panStart = canvasTapPoint(tester);
    await tester.dragFrom(panStart, const Offset(48, 36));
    await tester.pump();

    final pan = container.read(boardController).camera.pan;
    expect(pan.dx, greaterThan(20));
    expect(pan.dy, greaterThan(10));
  });

  testWidgets('zooming keeps the note aligned to the camera', (tester) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    const cursor = Offset(200, 160);

    board.zoomAt(cursor, 2);
    await tester.pump();

    final note = board.notes.firstWhere((item) => item.id == 'note-1');
    final expected = board.camera.worldToScreen(note.position);
    final topLeft = tester.getTopLeft(find.byKey(const ValueKey('note-1')));

    expect(topLeft.dx, moreOrLessEquals(expected.dx));
    expect(topLeft.dy, moreOrLessEquals(expected.dy));
    expect(board.camera.screenToWorld(cursor), cursor);
  });

  testWidgets('pinch on a note zooms even when the canvas is covered', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final startScale = container.read(boardController).camera.scale;
    final center = tester.getCenter(find.byKey(const ValueKey('item-drag-note-1')));

    final first = await tester.startGesture(center + const Offset(-24, 0));
    final second = await tester.startGesture(center + const Offset(24, 0));
    await first.moveBy(const Offset(-48, 0));
    await second.moveBy(const Offset(48, 0));
    await tester.pump();

    expect(container.read(boardController).camera.scale, greaterThan(startScale));

    await first.up();
    await second.up();
  });

  testWidgets('trackpad pinch zooms around the cursor', (tester) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    final cursor = tester.getCenter(find.byKey(const ValueKey('item-drag-note-1')));
    final world = board.camera.screenToWorld(cursor);
    final gesture = await tester.createGesture(kind: PointerDeviceKind.trackpad);

    await gesture.panZoomStart(cursor);
    await gesture.panZoomUpdate(cursor, scale: 1.5);
    await tester.pump();

    expect(board.camera.scale, moreOrLessEquals(1.5));
    expect(board.camera.screenToWorld(cursor).dx, moreOrLessEquals(world.dx));
    expect(board.camera.screenToWorld(cursor).dy, moreOrLessEquals(world.dy));

    await gesture.panZoomEnd();
  });

  testWidgets('wheel pans, shift pans sideways, ctrl zooms', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    final cursor = tester.getCenter(find.byType(WhiteboardView));
    final startPan = board.camera.pan;
    final startScale = board.camera.scale;

    await tester.sendEventToBinding(
      PointerScrollEvent(
        kind: PointerDeviceKind.mouse,
        position: cursor,
        scrollDelta: const Offset(0, -40),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(board.camera.scale, startScale);
    expect(board.camera.pan.dx, moreOrLessEquals(startPan.dx));
    expect(board.camera.pan.dy, moreOrLessEquals(startPan.dy + 16));

    final afterVertical = board.camera.pan;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendEventToBinding(
      PointerScrollEvent(
        kind: PointerDeviceKind.mouse,
        position: cursor,
        scrollDelta: const Offset(0, 24),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

    expect(board.camera.scale, startScale);
    expect(board.camera.pan.dx, moreOrLessEquals(afterVertical.dx - 9.6));
    expect(board.camera.pan.dy, moreOrLessEquals(afterVertical.dy));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendEventToBinding(
      PointerScrollEvent(
        kind: PointerDeviceKind.mouse,
        position: cursor,
        scrollDelta: const Offset(0, -40),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);

    final expectedZoom = math.exp(
      40 * (math.log(1.12) / 120),
    );
    expect(board.camera.scale, moreOrLessEquals(startScale * expectedZoom));
  });

  testWidgets('trackpad two-finger scroll pans, pinch still zooms', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    final cursor = tester.getCenter(find.byType(WhiteboardView));
    final startPan = board.camera.pan;
    final startScale = board.camera.scale;
    final gesture = await tester.createGesture(kind: PointerDeviceKind.trackpad);

    await gesture.panZoomStart(cursor);
    await gesture.panZoomUpdate(cursor, pan: const Offset(0, -40));
    await tester.pump();

    expect(board.camera.scale, startScale);
    expect(board.camera.pan.dy, moreOrLessEquals(startPan.dy - 40));

    await gesture.panZoomEnd();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendEventToBinding(
      PointerScrollEvent(
        kind: PointerDeviceKind.trackpad,
        position: cursor,
        scrollDelta: const Offset(0, 20),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);

    expect(
      board.camera.scale,
      moreOrLessEquals(startScale * math.exp(-20 / 200)),
    );
  });

  testWidgets('home button opens the whiteboard and back returns home', (
    tester,
  ) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: appContainer,
        child: MaterialApp(
          navigatorKey: NavigationService.navigatorKey,
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          initialRoute: '/HomeView',
          routes: {
            '/HomeView': (_) => const HomeView(),
            '/WhiteboardView': (_) => const WhiteboardView(),
          },
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(find.text('New Workspace').first);
    await tester.pumpAndSettle();
    expect(find.byType(WhiteboardView), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(WhiteboardView), findsNothing);
    expect(find.text('Workspaces'), findsOneWidget);
  });

  testWidgets('zooming to the minimum on a phone does not throw', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(411, 891));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    final size = tester.getSize(find.byType(WhiteboardView));
    final center = Offset(size.width / 2, size.height / 2);

    final boardView = tester.element(find.byType(WhiteboardView));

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
          canvasLeft: BoardWidgetBar.canvasInsetStart(boardView),
          canvasBottom: BoardWidgetBar.canvasInsetBottom(boardView),
        ),
        0.0001,
      ),
    );
    expect(tester.takeException(), isNull);

    for (var i = 0; i < 8; i++) {
      await tester.sendEventToBinding(
        PointerScrollEvent(position: center, scrollDelta: const Offset(0, 40)),
      );
      await tester.pump();
    }
    expect(
      board.camera.scale,
      closeTo(
        BoardPageGeometry.minScaleForPage(
          viewport: board.syncedViewport,
          page: board.pageBounds,
          canvasLeft: BoardWidgetBar.canvasInsetStart(boardView),
          canvasBottom: BoardWidgetBar.canvasInsetBottom(boardView),
        ),
        0.0001,
      ),
    );
    expect(tester.takeException(), isNull);

    await longPressDrag(
      tester,
      find.byKey(const ValueKey('item-drag-note-1')),
      const Offset(48, 36),
    );
    await tester.pump();
    final position =
        board.notes.firstWhere((note) => note.id == 'note-1').position;
    final grid = BoardGeometryModel.gridFor(size);
    expect(position.dx % grid, 0);
    expect(position.dy % grid, 0);

    board.panBy(const Offset(-3500, 4200));
    await tester.pump();
    board.zoomAt(
      center,
      BoardGeometryModel.maxScale / board.camera.scale,
    );
    await tester.pump();
    expect(board.camera.scale, BoardGeometryModel.maxScale);
    expect(tester.takeException(), isNull);

    board.addNote(size);
    final added = board.notes.last.position;
    expect(added.dx % grid, 0);
    expect(added.dy % grid, 0);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a note added after panning can be edited and dragged', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);

    await tester.dragFrom(canvasTapPoint(tester), const Offset(-420, 80));
    await tester.pump();

    await tester.tap(find.byTooltip('Add note'));
    await tester.pump();

    final added = board.notes.last;
    expect(added.id, isNot('note-1'));
    expect(find.byKey(ValueKey('item-drag-${added.id}')), findsOneWidget);

    await doubleTap(tester, find.byKey(ValueKey('item-drag-${added.id}')));
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Created note');
    await tester.pump();
    expect(
      board.notes.firstWhere((note) => note.id == added.id).text,
      'Created note',
    );

    await tester.tapAt(canvasTapPoint(tester));
    await tester.pumpAndSettle();

    final start = added.position;
    await longPressDrag(
      tester,
      find.byKey(ValueKey('item-drag-${added.id}')),
      const Offset(55, 45),
    );
    await tester.pump();

    final moved = board.notes.firstWhere((note) => note.id == added.id);
    expect(moved.position.dx, greaterThan(start.dx));
    expect(board.camera.pan, isNot(Offset.zero));
  });

  testWidgets('whiteboard starts with an empty board', (tester) async {
    final container = await pumpBoard(tester, seedNote: false);
    expect(container.read(boardController).items, isEmpty);
    expect(find.byKey(const ValueKey('item-drag-note-1')), findsNothing);
  });

  testWidgets('add board card opens a nested board and back restores root', (
    tester,
  ) async {
    final container = await pumpBoard(tester, seedNote: false);
    expect(find.byKey(const Key('board-path')), findsOneWidget);
    expect(find.byKey(const Key('board-widget-bar')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('board-path')),
        matching: find.text('Board'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Add board'));
    await tester.pump();

    final board = container.read(boardController);
    final link = board.items.whereType<BoardLinkModel>().single;
    final viewport = tester.getSize(find.byType(WhiteboardView));
    expect(find.text('New Board'), findsOneWidget);
    expect(find.text('0 cards'), findsOneWidget);

    final tileBox = tester.getRect(find.byKey(ValueKey('link-tile-${link.id}')));
    final titleBox = tester.getRect(find.byKey(ValueKey('link-title-${link.id}')));
    expect(titleBox.top, greaterThan(tileBox.bottom));
    expect(titleBox.center.dx, moreOrLessEquals(tileBox.center.dx, epsilon: 12));
    expect(tileBox.width, lessThan(viewport.width * 0.45));

    await doubleTap(tester, find.byKey(ValueKey('item-drag-${link.id}')));

    expect(board.currentBoardId, link.targetBoardId);
    expect(board.items, isEmpty);
    expect(find.text('New Board'), findsWidgets);

    await tester.tap(find.byTooltip('Back'));
    await tester.pump();

    expect(board.currentBoardId, ControllerBoard.rootBoardId);
    expect(board.items, hasLength(1));
    expect(find.text('New Board'), findsOneWidget);
  });

  testWidgets('double tap on board title opens the editor', (tester) async {
    final container = await pumpBoard(tester);
    await tester.tap(find.byTooltip('Add board'));
    await tester.pump();

    final link = container
        .read(boardController)
        .items
        .whereType<BoardLinkModel>()
        .single;
    await tester.tapAt(tester.getCenter(find.byKey(ValueKey('link-title-${link.id}'))));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byKey(ValueKey('link-title-${link.id}'))));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('long pressing a board widget moves it', (tester) async {
    final container = await pumpBoard(tester);
    await tester.tap(find.byTooltip('Add board'));
    await tester.pump();

    final board = container.read(boardController);
    final link = board.items.whereType<BoardLinkModel>().single;
    final start = link.position;

    await longPressDrag(
      tester,
      find.byKey(ValueKey('item-drag-${link.id}')),
      const Offset(55, 45),
    );
    await tester.pump();

    expect(link.position, isNot(start));
    expect(board.camera.pan, Offset.zero);
  });

  testWidgets('widget bar is flush with the left edge', (tester) async {
    await pumpBoard(tester);
    expect(tester.getTopLeft(find.byKey(const Key('board-widget-bar'))).dx, 0);
  });

  testWidgets('hovering a palette item shows its label to the right', (
    tester,
  ) async {
    await pumpBoard(tester);
    final item = find.byTooltip('Add note');
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await tester.pump();
    await gesture.moveTo(tester.getCenter(item));
    await tester.pump(const Duration(milliseconds: 400));

    final tip = find.byKey(const Key('widget-bar-hover-tooltip'));
    expect(tip, findsOneWidget);
    expect(find.text('Add note'), findsOneWidget);
    final tipRect = tester.getRect(tip);
    final itemRect = tester.getRect(item);
    final horizontal = BoardWidgetBar.usesBottomLayout(
      tester.element(find.byType(WhiteboardView)),
    );
    if (horizontal) {
      expect(tipRect.bottom, lessThan(itemRect.top));
    } else {
      expect(tipRect.left, greaterThan(itemRect.right));
    }
    expect(tipRect.width, lessThan(itemRect.width * 4));
    expect(
      tipRect.width,
      lessThan(tester.getSize(find.byType(WhiteboardView)).width / 2),
    );
  });

  testWidgets('palette drag feedback matches a tapped note size', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    final viewport = tester.getSize(find.byType(WhiteboardView));

    await tester.tap(find.byTooltip('Add note'));
    await tester.pump();
    final tapped = board.notes.last;
    final tappedSize = tester.getSize(
      find.byKey(ValueKey('item-chrome-${tapped.id}')),
    );

    final expected = BoardWidgetBar.itemScreenSize(
      item: BoardPaletteItem.note,
      viewport: viewport,
      cameraScale: board.camera.scale,
    );
    expect(tappedSize.width, moreOrLessEquals(expected.width));
    expect(tappedSize.height, moreOrLessEquals(expected.height));

    final gesture = await tester.startGesture(
      tester.getCenter(find.byTooltip('Add note')),
    );
    await tester.pump(BoardWidgetBar.dragHoldDelay + kPressTimeout);
    await tester.pump();

    final feedbackSize = tester.getSize(
      find.byKey(const Key('palette-drag-feedback')),
    );
    expect(feedbackSize.width, moreOrLessEquals(tappedSize.width));
    expect(feedbackSize.height, moreOrLessEquals(tappedSize.height));

    await gesture.up();
    await tester.pump();
  });

  testWidgets('long pressing a palette note drops it on the canvas', (
    tester,
  ) async {
    final container = await pumpBoard(tester, seedNote: false);
    final board = container.read(boardController);
    final before = board.notes.length;
    final drop = tester.getCenter(find.byKey(const Key('board-surface')));

    final gesture = await tester.startGesture(
      tester.getCenter(find.byTooltip('Add note')),
    );
    await tester.pump(BoardWidgetBar.dragHoldDelay + kPressTimeout);
    await gesture.moveTo(drop);
    await tester.pump();
    await gesture.up();
    await tester.pump();

    expect(board.notes.length, before + 1);
    final added = board.notes.last;
    final screen = board.camera.worldToScreen(added.position);
    expect(screen.dx, closeTo(drop.dx - added.size.width / 2, 20));
    expect(screen.dy, closeTo(drop.dy - added.size.height / 2, 20));
  });

  testWidgets('long pressing a palette task drops it on the canvas', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    expect(board.tasks, isEmpty);
    final drop = tester.getCenter(find.byKey(const Key('board-surface')));

    final gesture = await tester.startGesture(
      tester.getCenter(find.byTooltip('Add task')),
    );
    await tester.pump(BoardWidgetBar.dragHoldDelay + kPressTimeout);
    await gesture.moveTo(drop);
    await tester.pump();
    await gesture.up();
    await tester.pump();

    expect(board.tasks, hasLength(1));
    final added = board.tasks.single;
    final screen = board.camera.worldToScreen(added.position);
    expect(screen.dx, closeTo(drop.dx - added.size.width / 2, 20));
    expect(screen.dy, closeTo(drop.dy - added.size.height / 2, 20));
  });

  testWidgets('tapping add task places a checklist with one task', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    await tester.tap(find.byTooltip('Add task'));
    await tester.pump();

    final board = container.read(boardController);
    final task = board.items.whereType<BoardTaskModel>().single;
    expect(find.byKey(ValueKey('task-body-${task.id}')), findsOneWidget);
    expect(task.items, hasLength(1));
    expect(task.items.single.text, isEmpty);
    expect(
      find.descendant(
        of: find.byKey(ValueKey('task-body-${task.id}')),
        matching: find.text('Task'),
      ),
      findsOneWidget,
    );
    expect(find.text('Add a task'), findsOneWidget);
  });

  testWidgets('tapping add color places a solid color swatch', (tester) async {
    final container = await pumpBoard(tester, seedNote: false);
    await revealPaletteTooltip(tester, 'Add color');
    await tester.tap(find.byTooltip('Add color'));
    await tester.pump();

    final board = container.read(boardController);
    final colorItem = board.colors.single;
    expect(colorItem.color, const Color(ControllerBoard.defaultColorValue));
    expect(find.byKey(ValueKey('color-body-${colorItem.id}')), findsOneWidget);
  });

  testWidgets('tapping add calendar places a five-week month card', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = await pumpBoard(tester, seedNote: false);
    await revealPaletteTooltip(tester, 'Add calendar');
    await tester.tap(find.byTooltip('Add calendar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));

    final board = container.read(boardController);
    final calendar = board.calendars.single;
    expect(find.byKey(ValueKey('calendar-body-${calendar.id}')), findsOneWidget);
  });

  testWidgets('tapping add voice places a voice player card', (tester) async {
    final container = await pumpBoard(tester, seedNote: false);
    await revealPaletteInBar(tester, 'Add voice');
    await tester.tap(find.byTooltip('Add voice'));
    await tester.pump();

    final board = container.read(boardController);
    final voice = board.voices.single;
    expect(find.byKey(ValueKey('voice-body-${voice.id}')), findsOneWidget);
  });

  testWidgets('tapping add image places an image card', (tester) async {
    final container = await pumpBoard(tester, seedNote: false);
    await revealPaletteInBar(tester, 'Add image');
    await tester.tap(find.byTooltip('Add image'));
    await tester.pump();

    final board = container.read(boardController);
    final image = board.images.single;
    expect(find.byKey(ValueKey('image-body-${image.id}')), findsOneWidget);
    expect(find.byKey(ValueKey('image-import-${image.id}')), findsOneWidget);
  });

  testWidgets('long pressing a palette voice drops it on the canvas', (
    tester,
  ) async {
    final container = await pumpBoard(tester, seedNote: false);
    final board = container.read(boardController);
    expect(board.voices, isEmpty);
    final drop = tester.getCenter(find.byKey(const Key('board-surface')));
    await revealPaletteInBar(tester, 'Add voice');

    final gesture = await tester.startGesture(
      tester.getCenter(find.byTooltip('Add voice')),
    );
    await tester.pump(BoardWidgetBar.dragHoldDelay + kPressTimeout);
    await gesture.moveTo(drop);
    await tester.pump();
    await gesture.up();
    await tester.pump();

    expect(board.voices, hasLength(1));
    final added = board.voices.single;
    final screen = board.camera.worldToScreen(added.position);
    expect(screen.dx, closeTo(drop.dx - added.size.width / 2, 20));
  });

  testWidgets('long pressing a palette calendar drops it on the canvas', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = await pumpBoard(tester, seedNote: false);
    final board = container.read(boardController);
    expect(board.calendars, isEmpty);
    final drop = tester.getCenter(find.byKey(const Key('board-surface')));

    await revealPaletteTooltip(tester, 'Add calendar');
    final gesture = await tester.startGesture(
      tester.getCenter(find.byTooltip('Add calendar')),
    );
    await tester.pump(BoardWidgetBar.dragHoldDelay + kPressTimeout);
    await gesture.moveTo(drop);
    await tester.pump();
    await gesture.up();
    await tester.pump();

    expect(board.calendars, hasLength(1));
    final added = board.calendars.single;
    final screen = board.camera.worldToScreen(added.position);
    expect(screen.dx, closeTo(drop.dx - added.size.width / 2, 20));
    expect(screen.dy, closeTo(drop.dy - added.size.height / 2, 20));
  });

  testWidgets('long pressing a palette color drops it on the canvas', (
    tester,
  ) async {
    final container = await pumpBoard(tester, seedNote: false);
    final board = container.read(boardController);
    expect(board.colors, isEmpty);
    final drop = tester.getCenter(find.byKey(const Key('board-surface')));

    await revealPaletteTooltip(tester, 'Add color');
    final gesture = await tester.startGesture(
      tester.getCenter(find.byTooltip('Add color')),
    );
    await tester.pump(BoardWidgetBar.dragHoldDelay + kPressTimeout);
    await gesture.moveTo(drop);
    await tester.pump();
    await gesture.up();
    await tester.pump();

    expect(board.colors, hasLength(1));
    final added = board.colors.single;
    final screen = board.camera.worldToScreen(added.position);
    expect(screen.dx, closeTo(drop.dx - added.size.width / 2, 20));
    expect(screen.dy, closeTo(drop.dy - added.size.height / 2, 20));
  });

  testWidgets('single tap selects color card, footer tap renames', (tester) async {
    final container = await pumpBoard(tester, seedNote: false);
    await revealPaletteTooltip(tester, 'Add color');
    await tester.tap(find.byTooltip('Add color'));
    await tester.pump();

    final board = container.read(boardController);
    final id = board.colors.single.id;

    Color chromeBorderColor() {
      final widget = tester.widget<Widget>(
        find.byKey(ValueKey('item-chrome-$id')),
      );
      return ((widget as Material).shape! as RoundedRectangleBorder).side.color;
    }

    await tester.tap(find.byKey(ValueKey('item-drag-$id')));
    await tester.pump();
    expect(chromeBorderColor(), BoardItemWidget.selectedBorderColor);
    expect(find.byKey(const Key('color-edit-dialog')), findsNothing);

    await tester.tapAt(tester.getCenter(find.byKey(ValueKey('color-footer-$id'))));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byKey(ValueKey('color-footer-$id'))));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('color-label-field-$id')), findsOneWidget);

    await tester.enterText(
      find.byKey(ValueKey('color-label-field-$id')),
      'Glacier',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(board.colors.single.label, 'Glacier');
    expect(find.text('Glacier'), findsOneWidget);
  });

  testWidgets('double tap on swatch opens color editor', (tester) async {
    final container = await pumpBoard(tester, seedNote: false);
    await revealPaletteTooltip(tester, 'Add color');
    await tester.tap(find.byTooltip('Add color'));
    await tester.pump();

    final board = container.read(boardController);
    final id = board.colors.single.id;
    final swatch = find.byKey(ValueKey('color-swatch-$id'));

    await tester.tapAt(tester.getCenter(swatch));
    await tester.pump();
    await tester.tapAt(tester.getCenter(swatch));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('color-edit-dialog')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('color-edit-r')), '67');
    await tester.enterText(find.byKey(const Key('color-edit-g')), '160');
    await tester.enterText(find.byKey(const Key('color-edit-b')), '71');
    await tester.tap(find.byKey(const Key('color-edit-ok')));
    await tester.pumpAndSettle();

    expect(board.colors.single.color, const Color(0xFF43A047));
    expect(find.byKey(const Key('color-edit-dialog')), findsNothing);
  });

  testWidgets('dragging a color swatch snaps to the grid', (tester) async {
    final container = await pumpBoard(tester, seedNote: false);
    await revealPaletteTooltip(tester, 'Add color');
    await tester.tap(find.byTooltip('Add color'));
    await tester.pump();

    final board = container.read(boardController);
    final id = board.colors.single.id;
    final grid = BoardGeometryModel.gridFor(
      tester.getSize(find.byType(WhiteboardView)),
    );

    await longPressDrag(
      tester,
      find.byKey(ValueKey('item-drag-$id')),
      const Offset(55, 45),
    );
    await tester.pump();

    final position = board.colors.single.position;
    expect(position.dx % grid, 0);
    expect(position.dy % grid, 0);
  });

  testWidgets('resizing a color swatch snaps to the grid', (tester) async {
    final container = await pumpBoard(tester, seedNote: false);
    await revealPaletteTooltip(tester, 'Add color');
    await tester.tap(find.byTooltip('Add color'));
    await tester.pump();

    final board = container.read(boardController);
    final id = board.colors.single.id;
    final grid = BoardGeometryModel.gridFor(
      tester.getSize(find.byType(WhiteboardView)),
    );
    final startSize = board.colors.single.size;

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(ValueKey('item-resize-$id'))),
    );
    await gesture.moveBy(const Offset(40, 40));
    await gesture.up();
    await tester.pump();

    final size = board.colors.single.size;
    expect(size.width, greaterThan(startSize.width));
    expect(size.width % grid, 0);
    expect(size.height % grid, 0);
  });

  testWidgets('long pressing a palette board drops it on the canvas', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    expect(board.items.whereType<BoardLinkModel>(), isEmpty);
    final drop = tester.getCenter(find.byKey(const Key('board-surface')));

    final gesture = await tester.startGesture(
      tester.getCenter(find.byTooltip('Add board')),
    );
    await tester.pump(BoardWidgetBar.dragHoldDelay + kPressTimeout);
    await gesture.moveTo(drop);
    await tester.pump();
    await gesture.up();
    await tester.pump();

    final links = board.items.whereType<BoardLinkModel>();
    expect(links, hasLength(1));
    final added = links.single;
    final screen = board.camera.worldToScreen(added.position);
    expect(screen.dx, closeTo(drop.dx - added.size.width / 2, 20));
    expect(screen.dy, closeTo(drop.dy - added.size.height / 2, 20));
  });

  testWidgets('tapping a path ancestor returns to that board', (tester) async {
    final container = await pumpBoard(tester, seedNote: false);
    await tester.tap(find.byTooltip('Add board'));
    await tester.pump();

    final board = container.read(boardController);
    final link = board.items.whereType<BoardLinkModel>().single;
    await doubleTap(tester, find.byKey(ValueKey('item-drag-${link.id}')));

    await tester.tap(find.byKey(const ValueKey('board-path-root')));
    await tester.pump();

    expect(board.currentBoardId, ControllerBoard.rootBoardId);
    expect(board.items, hasLength(1));
  });

  testWidgets('space-drag over a note pans the camera', (tester) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    final start = board.notes.single.position;
    final center = tester.getCenter(
      find.byKey(const ValueKey('item-drag-note-1')),
    );

    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.pump();
    await tester.dragFrom(center, const Offset(48, 36));
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pump();

    expect(board.camera.pan.dx, greaterThan(20));
    expect(board.camera.pan.dy, greaterThan(10));
    expect(board.notes.single.position, start);
  });

  testWidgets('middle-mouse drag over a note pans the camera', (tester) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    final start = board.notes.single.position;
    final center = tester.getCenter(
      find.byKey(const ValueKey('item-drag-note-1')),
    );
    final gesture = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
      buttons: kMiddleMouseButton,
    );

    await gesture.down(center);
    await gesture.moveBy(const Offset(48, 36));
    await tester.pump();
    await gesture.up();
    await tester.pump();

    expect(board.camera.pan.dx, greaterThan(20));
    expect(board.camera.pan.dy, greaterThan(10));
    expect(board.notes.single.position, start);
  });

  testWidgets('ctrl+x cuts selection and ctrl+v pastes it', (tester) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    final originalId = board.notes.single.id;
    board.selectOnly(originalId);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(board.notes, isEmpty);
    expect(board.canPasteItems, isTrue);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(board.notes, hasLength(1));
    expect(board.notes.single.id, isNot(originalId));
  });

  testWidgets('ctrl+c and ctrl+v duplicate selection via keyboard', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    board.selectOnly(board.notes.single.id);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(board.canPasteItems, isTrue);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(board.notes.length, 2);
  });

  testWidgets('ctrl+z restores a deleted note', (tester) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    final id = board.notes.single.id;
    board.removeItem(id);
    await tester.pump();
    expect(board.notes, isEmpty);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();

    expect(board.notes.single.id, id);
  });

  testWidgets('right-click cut removes a note and leaves it pasteable', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    expect(board.notes, hasLength(1));

    final center = tester.getCenter(
      find.byKey(const ValueKey('item-drag-note-1')),
    );
    await tester.sendEventToBinding(
      PointerDownEvent(
        position: center,
        buttons: kSecondaryMouseButton,
        pointer: 2,
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendEventToBinding(PointerUpEvent(position: center, pointer: 2));
    await tester.pumpAndSettle();

    expect(find.text('Cut'), findsOneWidget);
    expect(find.text('Ctrl X'), findsOneWidget);
    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('Ctrl C'), findsOneWidget);
    expect(find.text('Paste'), findsOneWidget);
    expect(find.text('Ctrl V'), findsOneWidget);

    await tester.tap(find.text('Cut'));
    await tester.pumpAndSettle();

    expect(board.notes, isEmpty);
    expect(board.canPasteItems, isTrue);
    expect(find.byKey(const ValueKey('item-drag-note-1')), findsNothing);
  });

  testWidgets('right-click copy copies a note', (tester) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    expect(board.canPasteItems, isFalse);

    final center = tester.getCenter(
      find.byKey(const ValueKey('item-drag-note-1')),
    );
    await tester.sendEventToBinding(
      PointerDownEvent(
        position: center,
        buttons: kSecondaryMouseButton,
        pointer: 2,
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendEventToBinding(PointerUpEvent(position: center, pointer: 2));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();

    expect(board.canPasteItems, isTrue);
    expect(find.byKey(const ValueKey('item-drag-note-1')), findsOneWidget);
  });

  testWidgets('right-click delete removes a note', (tester) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    expect(board.notes, hasLength(1));

    final center = tester.getCenter(
      find.byKey(const ValueKey('item-drag-note-1')),
    );
    await tester.sendEventToBinding(
      PointerDownEvent(
        position: center,
        buttons: kSecondaryMouseButton,
        pointer: 2,
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendEventToBinding(PointerUpEvent(position: center, pointer: 2));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(board.notes, isEmpty);
    expect(find.byKey(const ValueKey('item-drag-note-1')), findsNothing);
  });

  testWidgets('tapping delete bin removes selected note', (tester) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    final id = board.notes.single.id;

    await tester.tap(find.byKey(ValueKey('item-drag-$id')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('board-delete-bin')));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(board.notes, isEmpty);
  });

  testWidgets('Backspace edits note text while the field is focused', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
  final board = container.read(boardController);
  final id = board.notes.single.id;
  board.updateText(id, 'hello', notify: false);

  await doubleTap(tester, find.byKey(ValueKey('item-drag-$id')));

  await tester.sendKeyDownEvent(LogicalKeyboardKey.backspace);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.backspace);
  await tester.pump();

  expect(board.notes.single.text, 'hell');
  });

  testWidgets('Backspace deletes selected note when canvas has focus', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    final id = board.notes.single.id;
    board.selectOnly(id);
    await tester.pump();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.backspace);
    await tester.pumpAndSettle();

    expect(board.notes, isEmpty);
  });

  testWidgets('dragging a note onto the delete bin removes it', (tester) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    final binCenter = tester.getCenter(find.byKey(const Key('board-delete-bin')));

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('item-drag-note-1'))),
    );
    await tester.pump(kLongPressTimeout + kPressTimeout);
    await gesture.moveTo(binCenter);
    await tester.pump();
    await gesture.up();
    await tester.pump();
    expect(board.notes, isEmpty);

    await tester.pumpAndSettle();
    expect(find.byKey(const Key('board-delete-bin')), findsOneWidget);
  });

  testWidgets('dragging a note away from the bin still snaps to the grid', (
    tester,
  ) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    final grid = BoardGeometryModel.gridFor(
      tester.getSize(find.byType(WhiteboardView)),
    );

    await longPressDrag(
      tester,
      find.byKey(const ValueKey('item-drag-note-1')),
      const Offset(55, 45),
    );
    await tester.pump();

    final position =
        board.notes.firstWhere((note) => note.id == 'note-1').position;
    expect(position.dx % grid, 0);
    expect(position.dy % grid, 0);
    expect(board.notes, hasLength(1));
  });

  testWidgets('deleting a board link removes its nested board', (tester) async {
    final container = await pumpBoard(tester, seedNote: false);
    final board = container.read(boardController);
    final viewport = tester.getSize(find.byType(WhiteboardView));

    board.addBoard(viewport);
    await tester.pump();
    final link = board.items.whereType<BoardLinkModel>().single;
    final nestedId = link.targetBoardId;

    board.removeItem(link.id);
    expect(board.items, isEmpty);
    expect(board.titleForBoard(nestedId), isNull);
  });

  testWidgets('sort button appears for a multi-selection and arranges it', (
    tester,
  ) async {
    final container = await pumpBoard(tester, seedNote: false);
    final board = container.read(boardController);
    final viewport = tester.getSize(find.byType(WhiteboardView));
    board.addNote(viewport);
    board.addTask(viewport);
    await tester.pump();

    expect(find.byKey(const Key('board-sort-selection')), findsNothing);

    board.selectOnly(board.notes.single.id);
    board.toggleSelected(board.tasks.single.id);
    await tester.pump();

    expect(find.byKey(const Key('board-sort-selection')), findsOneWidget);
    await tester.tap(find.byKey(const Key('board-sort-selection')));
    await tester.pump();

    expect(board.connections, isNotEmpty);
  });

  testWidgets('organize button arranges the board without a selection', (
    tester,
  ) async {
    final container = await pumpBoard(tester, seedNote: false);
    final board = container.read(boardController);
    final viewport = tester.getSize(find.byType(WhiteboardView));
    board.addNote(viewport);
    board.addTask(viewport);
    board.moveItem(board.notes.single.id, const Offset(0, 0));
    board.moveItem(board.tasks.single.id, const Offset(500, 400));
    await tester.pump();

    await openBoardOverlayMenuIfNeeded(tester);
    expect(find.byKey(const Key('board-organize')), findsOneWidget);
    await tester.tap(find.byKey(const Key('board-organize')));
    await tester.pump();

    expect(board.connections, isNotEmpty);
  });

  testWidgets('empty group bar stays hidden until the widget is selected', (
    tester,
  ) async {
    await pumpBoard(tester);
    expect(find.byKey(const ValueKey('item-group-bar-note-1')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('item-drag-note-1')));
    await tester.pump();
    expect(find.byKey(const ValueKey('item-group-bar-note-1')), findsOneWidget);
  });

  testWidgets('selected note names and colors its group bar', (tester) async {
    final container = await pumpBoard(tester);
    final board = container.read(boardController);
    await tester.tap(find.byKey(const ValueKey('item-drag-note-1')));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('item-group-name-hit-note-1')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('item-group-name-note-1')),
      'Work',
    );
    await tester.pump();
    expect(board.notes.single.groupName, 'Work');

    final color = BoardKanbanModel.cardAccentPalette.first;
    await tester.tap(find.byKey(ValueKey('item-group-color-note-1-$color')));
    await tester.pump();
    expect(board.notes.single.groupColorValue, color);

    board.clearItemSelection();
    await tester.pump();
    expect(find.byKey(const ValueKey('item-group-bar-note-1')), findsNothing);
  });

  testWidgets(
      'viewer cannot move, edit text, rename, copy, cut, paste, or delete widgets',
      (tester) async {
    final container = await pumpBoard(tester, seedNote: false);
    final board = container.read(boardController);
    final viewport = tester.getSize(find.byType(WhiteboardView));
    board.addNote(viewport, screenTopLeft: const Offset(160, 120));
    board.addTask(viewport, screenTopLeft: const Offset(460, 120));
    final note = board.notes.single;
    final task = board.tasks.single;
    board.updateText(note.id, 'Locked text');
    board.moveItem(note.id, const Offset(100, 100));
    await tester.pump();

    board.debugSetMemberRole(WorkspaceMemberRole.viewer);
    board.clearItemSelection();
    await tester.pump();

    // Cannot add new widgets: widget palette is hidden.
    expect(find.byType(BoardWidgetBar), findsNothing);

    // Cannot move via mouse drag.
    final startPos = note.position;
    final dragGesture = await tester.startGesture(
      tester.getCenter(find.byKey(ValueKey('item-drag-${note.id}'))),
      kind: PointerDeviceKind.mouse,
    );
    await dragGesture.moveBy(const Offset(140, 80));
    await dragGesture.up();
    await tester.pump();
    expect(note.position, startPos);

    // Selecting and double-tapping does not open text editor.
    await doubleTap(tester, find.byKey(ValueKey('item-drag-${note.id}')));
    expect(find.byType(TextField), findsNothing);
    expect(note.text, 'Locked text');

    // Selecting task card and tapping checkbox cannot toggle it.
    await tester.tap(find.byKey(ValueKey('item-drag-${task.id}')));
    await tester.pump();
    final taskItem = task.items.first;
    await tester.tap(find.byKey(ValueKey('task-check-${taskItem.id}')));
    await tester.pump();
    expect(taskItem.done, isFalse);

    // Keyboard shortcuts Ctrl+C, Ctrl+X, Ctrl+V, Delete are blocked.
    await tester.tap(find.byKey(ValueKey('item-drag-${note.id}')));
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pump();

    expect(board.canPasteItems, isFalse);
    expect(board.notes, hasLength(1));

    // Right-click menu disables Cut, Copy, Paste, and Delete.
    final contextGesture = await tester.startGesture(
      tester.getCenter(find.byKey(ValueKey('item-drag-${note.id}'))),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await contextGesture.up();
    await tester.pumpAndSettle();

    final copyMenuItem = tester.widget<PopupMenuItem<String>>(
      find.ancestor(
        of: find.text('Copy'),
        matching: find.byType(PopupMenuItem<String>),
      ),
    );
    final cutMenuItem = tester.widget<PopupMenuItem<String>>(
      find.ancestor(
        of: find.text('Cut'),
        matching: find.byType(PopupMenuItem<String>),
      ),
    );
    final pasteMenuItem = tester.widget<PopupMenuItem<String>>(
      find.ancestor(
        of: find.text('Paste'),
        matching: find.byType(PopupMenuItem<String>),
      ),
    );
    final deleteMenuItem = tester.widget<PopupMenuItem<String>>(
      find.ancestor(
        of: find.text('Delete'),
        matching: find.byType(PopupMenuItem<String>),
      ),
    );
    expect(copyMenuItem.enabled, isFalse);
    expect(cutMenuItem.enabled, isFalse);
    expect(pasteMenuItem.enabled, isFalse);
    expect(deleteMenuItem.enabled, isFalse);
  });
}
