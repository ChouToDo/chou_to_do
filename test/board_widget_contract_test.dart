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

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chou_to_do_core/controller/app_controllers.dart';
import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:chou_to_do_core/controller/file_controller/file_asset_service.dart';
import 'package:chou_to_do_core/controller/voice_controller/voice_audio_service.dart';
import 'package:chou_to_do_core/controller/image_controller/image_asset_service.dart';
import 'package:chou_to_do_core/controller/video_controller/video_asset_service.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_link_model.dart';
import 'package:chou_to_do_core/model/board/board_map_model.dart';
import 'package:chou_to_do_core/model/board/board_task_model.dart';
import 'package:chou_to_do_core/view/whiteboard_view.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_embed_surface.dart';
import 'package:chou_to_do_core/view/board_file_text_view.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_file_preview_dialog.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_embed_url_dialog.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_map_coords_dialog.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_map_widget.dart';

const _boardSurfaceKey = Key('board-surface');

Future<void> pumpUntilImageReady(
  WidgetTester tester,
  String imageId,
) async {
  await tester.pump();
  for (var i = 0; i < 30; i++) {
    if (find.byKey(ValueKey('image-import-$imageId')).evaluate().isEmpty) {
      return;
    }
    await tester.pump(const Duration(milliseconds: 50));
  }
  fail('image file never became ready');
}

Future<ProviderContainer> pumpBoard(WidgetTester tester) async {
  final container = ProviderContainer(
    overrides: [
      boardController.overrideWith(
        (ref) => ControllerBoard(enablePersistence: false),
      ),
      voiceAudioServiceProvider.overrideWithValue(FakeVoiceAudioService()),
      imageAssetServiceProvider.overrideWithValue(FakeImageAssetService()),
      videoAssetServiceProvider.overrideWithValue(FakeVideoAssetService()),
      fileAssetServiceProvider.overrideWithValue(FakeFileAssetService()),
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

void expectPointerHits(WidgetTester tester, Finder finder) {
  final target = tester.renderObject(finder);
  final offset = tester.getCenter(finder);
  final result = HitTestResult();
  tester.binding.hitTestInView(result, offset, tester.view.viewId);
  final path = result.path.map((entry) => entry.target).toList();
  expect(
    path.contains(target),
    isTrue,
    reason: 'Pointer at $offset should hit $finder',
  );
}

Future<void> longPressDrag(
  WidgetTester tester,
  Finder finder,
  Offset offset,
) async {
  expectPointerHits(tester, finder);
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

Future<void> doubleTapPump(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

void drainLayoutOverflow(WidgetTester tester) {
  Object? error;
  while ((error = tester.takeException()) != null) {
    expect(
      error.toString(),
      contains('overflowed'),
      reason: 'Unexpected exception: $error',
    );
  }
}

Future<void> selectThenTap(
  WidgetTester tester,
  Finder drag,
  Finder inner,
) async {
  await tester.tap(drag);
  await tester.pump();
  await tester.tap(inner);
  await tester.pumpAndSettle();
}

void expectNoteScreenAligned(
  WidgetTester tester,
  ControllerBoard board,
  String noteId,
) {
  final note = board.notes.firstWhere((n) => n.id == noteId);
  final expected = board.camera.worldToScreen(note.position);
  final topLeft = tester.getTopLeft(find.byKey(ValueKey(noteId)));
  expect(topLeft.dx, moreOrLessEquals(expected.dx));
  expect(topLeft.dy, moreOrLessEquals(expected.dy));
}

Future<void> contractNoteEditAndDrag(
  WidgetTester tester,
  ProviderContainer container,
  String noteId,
) async {
  final board = container.read(boardController);
  final drag = find.byKey(ValueKey('item-drag-$noteId'));
  final resize = find.byKey(ValueKey('item-resize-$noteId'));

  expectPointerHits(tester, drag);
  expect(find.byKey(ValueKey('item-slot-$noteId')), findsOneWidget);

  await doubleTap(tester, drag);
  expect(find.byType(TextField), findsOneWidget);

  await tester.enterText(find.byType(TextField), 'contract-$noteId');
  await tester.pump();
  expect(
    board.notes.firstWhere((n) => n.id == noteId).text,
    'contract-$noteId',
  );

  await tester.tapAt(const Offset(700, 520));
  await tester.pumpAndSettle();
  expect(find.byType(TextField), findsNothing);

  final startPos = board.notes.firstWhere((n) => n.id == noteId).position;
  final startSize = board.notes.firstWhere((n) => n.id == noteId).size;
  final panBefore = board.camera.pan;

  await longPressDrag(tester, drag, const Offset(48, 36));
  await tester.pump();

  final moved = board.notes.firstWhere((n) => n.id == noteId);
  final grid = BoardGeometryModel.gridFor(
    tester.getSize(find.byType(WhiteboardView)),
  );
  expect(moved.position.dx, greaterThan(startPos.dx));
  expect(moved.position.dx % grid, 0);
  expect(moved.position.dy % grid, 0);

  expectPointerHits(tester, resize);
  await tester.drag(resize, const Offset(40, 50));
  await tester.pump();

  final resized = board.notes.firstWhere((n) => n.id == noteId);
  expect(resized.position, moved.position);
  expect(resized.size.width, greaterThan(startSize.width));
  expect(resized.size.height, greaterThan(startSize.height));
  expect(board.camera.pan, panBefore);
}

Future<void> contractTaskEditAndDrag(
  WidgetTester tester,
  ProviderContainer container,
  String taskId,
) async {
  final board = container.read(boardController);
  final drag = find.byKey(ValueKey('item-drag-$taskId'));

  expectPointerHits(tester, drag);
  expect(find.byKey(ValueKey('item-slot-$taskId')), findsOneWidget);
  expect(find.byKey(ValueKey('task-body-$taskId')), findsOneWidget);
  expect(find.byKey(ValueKey('item-resize-$taskId')), findsNothing);

  final task = board.tasks.firstWhere((item) => item.id == taskId);
  expect(task.items, isNotEmpty);
  final startSize = task.size;
  final firstId = task.items.first.id;

  await selectThenTap(
    tester,
    drag,
    find.byKey(ValueKey('task-text-$firstId')),
  );
  expect(find.byType(TextField), findsOneWidget);

  await tester.enterText(
    find.byType(TextField),
    'contract-$taskId\nsecond line',
  );
  await tester.pump();

  expect(task.items.first.text, 'contract-$taskId\nsecond line');
  expect(task.size.height, greaterThan(startSize.height));

  await tester.tapAt(const Offset(700, 520));
  await tester.pumpAndSettle();
  expect(find.byType(TextField), findsNothing);

  await tester.tap(drag);
  await tester.pump();
  final item = task.items.first;
  final check = find.byKey(ValueKey('task-check-${item.id}'));
  expectPointerHits(tester, check);
  expect(item.done, isFalse);
  await tester.tap(check);
  await tester.pump();
  expect(item.done, isTrue);

  final startPos = board.tasks.firstWhere((n) => n.id == taskId).position;
  final sizeAfterEdit = board.tasks.firstWhere((n) => n.id == taskId).size;
  final panBefore = board.camera.pan;

  await longPressDrag(tester, drag, const Offset(48, 36));
  await tester.pump();

  final moved = board.tasks.firstWhere((n) => n.id == taskId);
  final grid = BoardGeometryModel.gridFor(
    tester.getSize(find.byType(WhiteboardView)),
  );
  expect(moved.position.dx, greaterThan(startPos.dx));
  expect(moved.position.dx % grid, 0);
  expect(moved.position.dy % grid, 0);
  expect(moved.size, sizeAfterEdit);
  expect(find.byKey(ValueKey('item-resize-$taskId')), findsNothing);
  expect(board.camera.pan, panBefore);
}

Future<void> contractLink(
  WidgetTester tester,
  ProviderContainer container,
  BoardLinkModel link,
) async {
  final board = container.read(boardController);
  final drag = find.byKey(ValueKey('item-drag-${link.id}'));
  final title = find.byKey(ValueKey('link-title-${link.id}'));

  expect(find.byKey(ValueKey('item-resize-${link.id}')), findsNothing);
  expectPointerHits(tester, drag);

  await doubleTap(tester, drag);
  expect(board.currentBoardId, link.targetBoardId);

  await tester.tap(find.byTooltip('Back'));
  await tester.pump();
  expect(board.currentBoardId, ControllerBoard.rootBoardId);

  await tester.tapAt(tester.getCenter(title));
  await tester.pump();
  await tester.tapAt(tester.getCenter(title));
  await tester.pumpAndSettle();
  expect(find.byType(TextField), findsOneWidget);
  await tester.enterText(find.byType(TextField), 'Renamed board');
  await tester.pump();
  expect(board.titleForBoard(link.targetBoardId), 'Renamed board');

  await tester.tapAt(const Offset(700, 520));
  await tester.pumpAndSettle();

  final start = link.position;
  await longPressDrag(tester, drag, const Offset(55, 45));
  await tester.pump();
  expect(link.position, isNot(start));
}

void main() {
  setUp(() {
    WidgetController.hitTestWarningShouldBeFatal = true;
  });

  group('demo note-1', () {
    testWidgets('hits pointer, edits, drags, and resizes', (tester) async {
      final container = await pumpBoard(tester);
      final viewport = tester.getSize(find.byType(WhiteboardView));
      container.read(boardController).addNote(viewport);
      await tester.pump();
      await contractNoteEditAndDrag(tester, container, 'note-1');
      expect(tester.takeException(), isNull);
    });
  });

  group('FAB-created note', () {
    testWidgets('at default camera hits pointer and behaves like note-1', (
      tester,
    ) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);

      await tester.tap(find.byTooltip('Add note'));
      await tester.pump();

      final added = board.notes.single;
      expect(added.id, 'note-1');
      await contractNoteEditAndDrag(tester, container, added.id);
      expect(tester.takeException(), isNull);
    });

    testWidgets('after pan and zoom stays aligned and interactive', (
      tester,
    ) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);

      await tester.dragFrom(const Offset(700, 520), const Offset(-420, 80));
      await tester.pump();

      board.zoomAt(const Offset(200, 160), 1.5);
      await tester.pump();

      await tester.tap(find.byTooltip('Add note'));
      await tester.pump();

      final added = board.notes.last;
      expect(find.byKey(ValueKey('item-drag-${added.id}')), findsOneWidget);
      expectNoteScreenAligned(tester, board, added.id);
      expectPointerHits(
        tester,
        find.byKey(ValueKey('item-drag-${added.id}')),
      );

      await contractNoteEditAndDrag(tester, container, added.id);
      expect(tester.takeException(), isNull);
    });
  });

  group('FAB-created task', () {
    testWidgets('hits pointer, checks, edits, drags, and auto-sizes', (
      tester,
    ) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);

      await tester.tap(find.byTooltip('Add task'));
      await tester.pump();

      final added = board.tasks.last;
      expect(added, isA<BoardTaskModel>());
      await contractTaskEditAndDrag(tester, container, added.id);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'unfocusing the editor does not dispose FocusNode during notifyListeners',
      (tester) async {
        final disposeDuringNotify = <String>[];
        final previous = FlutterError.onError;
        FlutterError.onError = (details) {
          final message = details.exceptionAsString();
          if (message.contains('dispose()') &&
              message.contains('notifyListeners()')) {
            disposeDuringNotify.add(message);
          }
          previous?.call(details);
        };
        addTearDown(() => FlutterError.onError = previous);

        final container = await pumpBoard(tester);
        await tester.tap(find.byTooltip('Add task'));
        await tester.pump();

        final task = container.read(boardController).tasks.last;
        final firstId = task.items.first.id;
        await selectThenTap(
          tester,
          find.byKey(ValueKey('item-drag-${task.id}')),
          find.byKey(ValueKey('task-text-$firstId')),
        );
        expect(find.byType(TextField), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'line one\nline two');
        await tester.pump();
        await tester.tapAt(const Offset(700, 520));
        await tester.pumpAndSettle();

        expect(find.byType(TextField), findsNothing);
        expect(task.items.first.text, 'line one\nline two');
        expect(disposeDuringNotify, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('pressing inside a selected task does not unselect it', (
      tester,
    ) async {
      final container = await pumpBoard(tester);
      await tester.tap(find.byTooltip('Add task'));
      await tester.pump();

      final task = container.read(boardController).tasks.single;
      final firstId = task.items.first.id;
      await selectThenTap(
        tester,
        find.byKey(ValueKey('item-drag-${task.id}')),
        find.byKey(ValueKey('task-text-$firstId')),
      );
      expect(find.byType(TextField), findsOneWidget);

      await tester.tap(find.byKey(ValueKey('task-check-$firstId')));
      await tester.pump();
      expect(find.byType(TextField), findsOneWidget);
      expect(task.items.first.done, isTrue);

      final chrome = tester.getTopLeft(
        find.byKey(ValueKey('item-chrome-${task.id}')),
      );
      await tester.tapAt(chrome + const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('arrow keys move editing between task items', (tester) async {
      final container = await pumpBoard(tester);
      await tester.tap(find.byTooltip('Add task'));
      await tester.pump();

      final board = container.read(boardController);
      final task = board.tasks.single;
      board.updateTaskItemText(task.id, task.items.first.id, 'first');
      board.addTaskItem(task.id, text: 'second');
      board.addTaskItem(task.id, text: 'third');
      await tester.pump();

      final firstId = task.items[0].id;
      final secondId = task.items[1].id;
      final thirdId = task.items[2].id;

      Finder editing(String itemId) => find.descendant(
        of: find.byKey(ValueKey('task-item-$itemId')),
        matching: find.byType(TextField),
      );

      await selectThenTap(
        tester,
        find.byKey(ValueKey('item-drag-${task.id}')),
        find.byKey(ValueKey('task-text-$firstId')),
      );
      expect(editing(firstId), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(editing(secondId), findsOneWidget);
      expect(editing(firstId), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(editing(thirdId), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(editing(secondId), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(editing(firstId), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'arrow down stays in a task until the cursor is on the last line',
      (tester) async {
        final container = await pumpBoard(tester);
        await tester.tap(find.byTooltip('Add task'));
        await tester.pump();

        final board = container.read(boardController);
        final task = board.tasks.single;
        board.updateTaskItemText(task.id, task.items.first.id, 'line one');
        board.addTaskItem(task.id, text: 'next');
        await tester.pump();

        final firstId = task.items[0].id;
        final secondId = task.items[1].id;
        await selectThenTap(
          tester,
          find.byKey(ValueKey('item-drag-${task.id}')),
          find.byKey(ValueKey('task-text-$firstId')),
        );

        await tester.enterText(find.byType(TextField), 'line one\nline two');
        await tester.pump();
        await tester.tap(find.byType(TextField));
        await tester.pump();

        final editable = tester.state<EditableTextState>(
          find.byType(EditableText),
        );
        editable.widget.controller.selection = const TextSelection.collapsed(
          offset: 0,
        );
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(ValueKey('task-item-$firstId')),
            matching: find.byType(TextField),
          ),
          findsOneWidget,
        );

        editable.widget.controller.selection = TextSelection.collapsed(
          offset: editable.widget.controller.text.length,
        );
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(ValueKey('task-item-$secondId')),
            matching: find.byType(TextField),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('digits stay on one line until the wrap width', (tester) async {
      final container = await pumpBoard(tester);
      await tester.tap(find.byTooltip('Add task'));
      await tester.pump();

      final task = container.read(boardController).tasks.single;
      final firstId = task.items.first.id;
      await selectThenTap(
        tester,
        find.byKey(ValueKey('item-drag-${task.id}')),
        find.byKey(ValueKey('task-text-$firstId')),
      );

      final startSize = task.size;
      await tester.enterText(
        find.byType(TextField),
        '123456789012345678901234567890',
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(task.size.width, greaterThan(startSize.width));
      expect(
        task.size.width,
        lessThan(BoardGeometryModel.taskMaxWidthFor(const Size(800, 600))),
      );
      expect(task.size.height, closeTo(startSize.height, 8));
    });

    testWidgets('wrapping task text does not overflow the card', (tester) async {
      final container = await pumpBoard(tester);
      await tester.tap(find.byTooltip('Add task'));
      await tester.pump();

      final task = container.read(boardController).tasks.single;
      await selectThenTap(
        tester,
        find.byKey(ValueKey('item-drag-${task.id}')),
        find.byKey(ValueKey('task-add-${task.id}')),
      );
      expect(find.byType(TextField), findsOneWidget);

      const wrapping =
          'hhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhh';
      final startSize = task.size;
      await tester.enterText(find.byType(TextField), wrapping);
      await tester.pump();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(task.items.last.text, wrapping);
      expect(
        find.byKey(ValueKey('task-body-${task.id}')),
        findsOneWidget,
      );
      final chrome = tester.getSize(
        find.byKey(ValueKey('item-chrome-${task.id}')),
      );
      final column = tester.getSize(
        find.descendant(
          of: find.byKey(ValueKey('task-body-${task.id}')),
          matching: find.byType(Column),
        ),
      );
      expect(task.size.width, greaterThan(startSize.width));
      expect(
        task.size.width,
        lessThanOrEqualTo(
          startSize.width * BoardGeometryModel.taskMaxWidthFactor + 1,
        ),
      );
      expect(task.size.height, greaterThan(startSize.height));
      expect(chrome.width, moreOrLessEquals(task.size.width));
      expect(chrome.height, moreOrLessEquals(task.size.height));
      expect(
        chrome.height + 0.5,
        greaterThanOrEqualTo(
          column.height + BoardGeometryModel.itemContentPadding * 2,
        ),
      );
    });

    testWidgets('wrapped text on a narrow board stays inside the card', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = await pumpBoard(tester);
      await tester.tap(find.byTooltip('Add task'));
      await tester.pump();

      final task = container.read(boardController).tasks.single;
      await selectThenTap(
        tester,
        find.byKey(ValueKey('item-drag-${task.id}')),
        find.byKey(ValueKey('task-add-${task.id}')),
      );

      await tester.enterText(
        find.byType(TextField),
        'hhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhh',
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final chrome = tester.getSize(
        find.byKey(ValueKey('item-chrome-${task.id}')),
      );
      final column = tester.getSize(
        find.descendant(
          of: find.byKey(ValueKey('task-body-${task.id}')),
          matching: find.byType(Column),
        ),
      );
      expect(
        chrome.height + 0.5,
        greaterThanOrEqualTo(
          column.height + BoardGeometryModel.itemContentPadding * 2,
        ),
      );
    });

    testWidgets('can add several empty tasks without filling the last one', (
      tester,
    ) async {
      final container = await pumpBoard(tester);
      await tester.tap(find.byTooltip('Add task'));
      await tester.pump();

      final task = container.read(boardController).tasks.single;
      expect(task.items, hasLength(1));
      expect(task.items.single.text, isEmpty);

      final add = find.byKey(ValueKey('task-add-${task.id}'));
      await tester.tap(find.byKey(ValueKey('item-drag-${task.id}')));
      await tester.pump();
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(task.items, hasLength(2));
      expect(task.items.every((item) => item.text.isEmpty), isTrue);

      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(task.items, hasLength(3));
      expect(task.items.every((item) => item.text.isEmpty), isTrue);
      expect(find.byType(TextField), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('after pan and zoom stays aligned and interactive', (
      tester,
    ) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);

      await tester.dragFrom(const Offset(700, 520), const Offset(-420, 80));
      await tester.pump();

      board.zoomAt(const Offset(200, 160), 1.5);
      await tester.pump();

      await tester.tap(find.byTooltip('Add task'));
      await tester.pump();

      final added = board.tasks.last;
      expect(find.byKey(ValueKey('item-drag-${added.id}')), findsOneWidget);
      expectPointerHits(
        tester,
        find.byKey(ValueKey('item-drag-${added.id}')),
      );

      await contractTaskEditAndDrag(tester, container, added.id);
      expect(tester.takeException(), isNull);
    });
  });

  group('FAB-created calendar', () {
    testWidgets('hits pointer, drags, shifts month, and selects days', (
      tester,
    ) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addCalendar(
        const Size(800, 600),
        now: DateTime(2026, 10, 15),
      );
      await tester.pump();

      final calendar = board.calendars.single;
      final drag = find.byKey(ValueKey('item-drag-${calendar.id}'));

      expectPointerHits(tester, drag);
      expect(find.byKey(ValueKey('item-resize-${calendar.id}')), findsNothing);
      expect(find.byKey(ValueKey('item-slot-${calendar.id}')), findsOneWidget);
      expect(find.text('October 2026'), findsOneWidget);

      final start = calendar.position;
      final panBefore = board.camera.pan;
      await longPressDrag(tester, drag, const Offset(55, 45));
      await tester.pump();
      expect(board.calendars.single.position, isNot(start));
      expect(board.camera.pan, panBefore);

      final dayA = find.byKey(
        ValueKey('calendar-day-${calendar.id}-15-2026-10-13'),
      );
      final dayB = find.byKey(
        ValueKey('calendar-day-${calendar.id}-16-2026-10-14'),
      );
      expect(dayA, findsOneWidget);
      expect(dayB, findsOneWidget);
      await tester.tap(dayA);
      await tester.pump();
      expect(find.text('Add event · Oct 13'), findsOneWidget);
      await tester.tap(dayB);
      await tester.pump();
      expect(find.text('Add event · Oct 14'), findsOneWidget);

      await tester.tap(find.byKey(ValueKey('calendar-next-${calendar.id}')));
      await tester.pump();
      expect(board.calendars.single.month, 11);

      await tester.tap(find.byKey(ValueKey('calendar-prev-${calendar.id}')));
      await tester.pump();
      expect(board.calendars.single.month, 10);

      expect(tester.takeException(), isNull);
    });

    testWidgets('palette add calendar tooltip places a card', (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final container = await pumpBoard(tester);
      await tester.scrollUntilVisible(
        find.byTooltip('Add calendar'),
        80,
        scrollable: find.descendant(
          of: find.byKey(const Key('board-widget-bar')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(find.byTooltip('Add calendar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));

      final calendar = container.read(boardController).calendars.single;
      expect(find.byKey(ValueKey('calendar-body-${calendar.id}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('selects on tap and adds a day event inline', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addCalendar(
        const Size(800, 600),
        now: DateTime(2026, 10, 15),
      );
      await tester.pump();

      final calendar = board.calendars.single;
      final id = calendar.id;

      Color chromeBorderColor() {
        final chrome = tester.widget<Widget>(
          find.byKey(ValueKey('item-chrome-$id')),
        );
        return ((chrome as Material).shape! as RoundedRectangleBorder)
            .side
            .color;
      }

      await tester.tap(find.byKey(ValueKey('item-drag-$id')));
      await tester.pump();
      expect(chromeBorderColor(), BoardItemWidget.selectedBorderColor);

      await tester.tapAt(const Offset(700, 520));
      await tester.pump();
      expect(chromeBorderColor(), BoardItemWidget.borderColor);

      await tester.tap(find.byKey(ValueKey('item-drag-$id')));
      await tester.pump();
      await tester.tap(
        find.byKey(ValueKey('calendar-day-$id-17-2026-10-15')),
      );
      await tester.pump();

      await tester.tap(find.byKey(ValueKey('calendar-add-$id')));
      await tester.pump();
      expect(find.byKey(const Key('calendar-event-field')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('calendar-event-field')),
        'Party',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(calendar.eventsOn(2026, 10, 15), hasLength(1));
      expect(find.text('Party'), findsOneWidget);
      expect(find.text('Oct 15'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('FAB-created color swatch', () {
    testWidgets('hits pointer, drags, and resizes', (tester) async {
      final container = await pumpBoard(tester);
      await tester.scrollUntilVisible(
        find.byTooltip('Add color'),
        80,
        scrollable: find.descendant(
          of: find.byKey(const Key('board-widget-bar')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(find.byTooltip('Add color'));
      await tester.pump();

      final board = container.read(boardController);
      final colorItem = board.colors.single;
      final drag = find.byKey(ValueKey('item-drag-${colorItem.id}'));
      final resize = find.byKey(ValueKey('item-resize-${colorItem.id}'));

      expectPointerHits(tester, drag);
      expect(find.byKey(ValueKey('item-slot-${colorItem.id}')), findsOneWidget);

      final start = colorItem.position;
      await longPressDrag(tester, drag, const Offset(55, 45));
      await tester.pump();
      expect(
        board.colors.single.position,
        isNot(start),
      );

      final sizeStart = board.colors.single.size;
      final gesture = await tester.startGesture(tester.getCenter(resize));
      await gesture.moveBy(const Offset(36, 36));
      await gesture.up();
      await tester.pump();
      expect(board.colors.single.size.width, greaterThan(sizeStart.width));

      expect(tester.takeException(), isNull);
    });
  });

  group('FAB-created board link', () {
    testWidgets('tile opens, title edits, drags, and has no resize grip', (
      tester,
    ) async {
      final container = await pumpBoard(tester);
      await tester.tap(find.byTooltip('Add board'));
      await tester.pump();

      final link = container
          .read(boardController)
          .items
          .whereType<BoardLinkModel>()
          .single;
      await contractLink(tester, container, link);
      expect(tester.takeException(), isNull);
    });

    testWidgets('after pan still hit-tests and opens nested board', (
      tester,
    ) async {
      final container = await pumpBoard(tester);

      await tester.dragFrom(const Offset(700, 520), const Offset(-380, 60));
      await tester.pump();

      await tester.tap(find.byTooltip('Add board'));
      await tester.pump();

      final board = container.read(boardController);
      final link = board.items.whereType<BoardLinkModel>().single;
      final drag = find.byKey(ValueKey('item-drag-${link.id}'));
      expectPointerHits(tester, drag);

      await doubleTap(tester, drag);
      expect(board.currentBoardId, link.targetBoardId);
      expect(tester.takeException(), isNull);
    });
  });

  group('canvas', () {
    testWidgets('empty surface pans without moving notes', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      final viewport = tester.getSize(find.byType(WhiteboardView));
      board.addNote(viewport);
      await tester.pump();
      final noteStart =
          board.notes.firstWhere((n) => n.id == 'note-1').position;

      final surfaceTopLeft = tester.getTopLeft(find.byKey(_boardSurfaceKey));
      await tester.dragFrom(
        surfaceTopLeft + const Offset(200, 120),
        const Offset(48, 36),
      );
      await tester.pump();

      expect(board.camera.pan.dx, greaterThan(20));
      expect(
        board.notes.firstWhere((n) => n.id == 'note-1').position,
        noteStart,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('pan and zoom keep created note hittable and aligned', (
      tester,
    ) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);

      await tester.tap(find.byTooltip('Add note'));
      await tester.pump();
      final id = board.notes.last.id;

      for (var i = 0; i < 6; i++) {
        board.panBy(const Offset(30, -20));
        await tester.pump();
        expectPointerHits(tester, find.byKey(ValueKey('item-drag-$id')));
        expectNoteScreenAligned(tester, board, id);
      }

      board.zoomAt(const Offset(300, 240), 1.25);
      await tester.pump();
      expectPointerHits(tester, find.byKey(ValueKey('item-drag-$id')));
      expectNoteScreenAligned(tester, board, id);
      expect(tester.takeException(), isNull);
    });
  });

  group('FAB-created voice memo', () {
    Future<void> scrollToVoicePalette(WidgetTester tester) async {
      final barScroll = find.descendant(
        of: find.byKey(const Key('board-widget-bar')),
        matching: find.byType(Scrollable),
      );
      await tester.drag(barScroll, const Offset(0, -280));
      await tester.pump();
    }

    testWidgets('palette add voice tooltip places a card with record control', (
      tester,
    ) async {
      final container = await pumpBoard(tester);
      await scrollToVoicePalette(tester);
      await tester.tap(find.text('Voice'));
      await tester.pump();

      final voice = container.read(boardController).voices.single;
      expect(find.byKey(ValueKey('voice-body-${voice.id}')), findsOneWidget);
      expect(find.byKey(ValueKey('voice-play-${voice.id}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hits pointer, drags, and edits title', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addVoice(const Size(800, 600));
      await tester.pump();

      final voice = board.voices.single;
      final drag = find.byKey(ValueKey('item-drag-${voice.id}'));
      expectPointerHits(tester, drag);

      final start = voice.position;
      await longPressDrag(tester, drag, const Offset(55, 45));
      await tester.pump();
      expect(board.voices.single.position, isNot(start));

      await tester.tap(drag);
      await tester.pump();
      await tester.tap(find.byKey(ValueKey('voice-title-${voice.id}')));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Standup');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(voice.title, 'Standup');
      expect(tester.takeException(), isNull);
    });

    testWidgets('empty state shows import control', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addVoice(const Size(800, 600));
      await tester.pump();

      final voice = board.voices.single;
      expect(find.byKey(ValueKey('voice-import-${voice.id}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('clear returns to empty mic state', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addVoice(const Size(800, 600));
      board.updateVoiceRecording(
        board.voices.single.id,
        audioPath: '/fake/voices/rec.m4a',
        durationMs: 60000,
        waveform: List<double>.generate(48, (_) => 0.5),
        recordedAt: DateTime(2026, 10, 29),
      );
      await tester.pump();

      final voice = board.voices.single;
      expect(find.byKey(ValueKey('voice-clear-${voice.id}')), findsOneWidget);

      await tester.tap(find.byKey(ValueKey('item-drag-${voice.id}')));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey('voice-clear-${voice.id}')));
      await tester.pumpAndSettle();

      expect(voice.hasRecording, isFalse);
      expect(find.byKey(ValueKey('voice-import-${voice.id}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('FAB-created image card', () {
    Future<void> scrollToImagePalette(WidgetTester tester) async {
      final barScroll = find.descendant(
        of: find.byKey(const Key('board-widget-bar')),
        matching: find.byType(Scrollable),
      );
      await tester.drag(barScroll, const Offset(0, -360));
      await tester.pump();
    }

    testWidgets('palette add image places an empty card with import control', (
      tester,
    ) async {
      final container = await pumpBoard(tester);
      await scrollToImagePalette(tester);
      await tester.tap(find.text('Image'));
      await tester.pump();

      final image = container.read(boardController).images.single;
      expect(find.byKey(ValueKey('image-body-${image.id}')), findsOneWidget);
      expect(find.byKey(ValueKey('image-import-${image.id}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hits pointer and drags on grid', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addImage(const Size(800, 600));
      await tester.pump();

      final image = board.images.single;
      final drag = find.byKey(ValueKey('item-drag-${image.id}'));
      expectPointerHits(tester, drag);

      final start = image.position;
      await longPressDrag(tester, drag, const Offset(55, 45));
      await tester.pump();
      expect(board.images.single.position, isNot(start));
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows resize grip when selected with image', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addImage(const Size(800, 600));
      final image = board.images.single;
      final byteData = await rootBundle.load('assets/images/logo/logo_512x512.png');
      final tempDir = Directory.systemTemp.createTempSync('board_image_test');
      final file = File('${tempDir.path}/logo.png');
      file.writeAsBytesSync(byteData.buffer.asUint8List());
      board.updateImage(image.id, imagePath: file.path);
      await tester.pump();
      await pumpUntilImageReady(tester, image.id);

      await tester.tap(find.byKey(ValueKey('item-drag-${image.id}')));
      await tester.pump();
      expect(find.byKey(ValueKey('item-resize-${image.id}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('resize keeps source aspect ratio on grid', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addImage(const Size(800, 600));
      final image = board.images.single;
      final byteData = await rootBundle.load('assets/images/logo/logo_512x512.png');
      final tempDir = Directory.systemTemp.createTempSync('board_image_test');
      final file = File('${tempDir.path}/logo.png');
      file.writeAsBytesSync(byteData.buffer.asUint8List());
      board.updateImage(
        image.id,
        imagePath: file.path,
        sourceAspectRatio: 1.0,
      );
      await pumpUntilImageReady(tester, image.id);

      await tester.tap(find.byKey(ValueKey('item-drag-${image.id}')));
      await tester.pump();

      final resize = find.byKey(ValueKey('item-resize-${image.id}'));
      await tester.drag(resize, const Offset(50, 50));
      await tester.pumpAndSettle();

      final aspect = image.resizeAspectRatio;
      expect(image.size.width / image.size.height, closeTo(aspect, 0.02));
      expect(tester.takeException(), isNull);
    });

    testWidgets('filled state shows crop control when selected', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addImage(const Size(800, 600));
      final image = board.images.single;
      final byteData = await tester.runAsync(() async {
        return rootBundle.load('assets/images/logo/logo_512x512.png');
      });
      expect(byteData, isNotNull);
      final tempDir = await tester.runAsync(Directory.systemTemp.createTemp);
      expect(tempDir, isNotNull);
      final file = File('${tempDir!.path}/logo.png');
      await tester.runAsync(() async {
        await file.writeAsBytes(byteData!.buffer.asUint8List());
      });
      board.updateImage(image.id, imagePath: file.path);
      await pumpUntilImageReady(tester, image.id);

      await tester.tap(find.byKey(ValueKey('item-drag-${image.id}')));
      await tester.pump();
      expect(find.byKey(ValueKey('image-edit-${image.id}')), findsOneWidget);
      expect(find.byKey(ValueKey('image-clear-${image.id}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('clear returns to empty import state', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addImage(const Size(800, 600));
      final image = board.images.single;
      final byteData = await rootBundle.load('assets/images/logo/logo_512x512.png');
      final tempDir = Directory.systemTemp.createTempSync('board_image_test');
      final file = File('${tempDir.path}/logo.png');
      file.writeAsBytesSync(byteData.buffer.asUint8List());
      board.updateImage(image.id, imagePath: file.path);
      await tester.pump();
      await pumpUntilImageReady(tester, image.id);

      await tester.tap(find.byKey(ValueKey('item-drag-${image.id}')));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey('image-clear-${image.id}')));
      await tester.pumpAndSettle();

      expect(image.hasImage, isFalse);
      expect(find.byKey(ValueKey('image-import-${image.id}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('FAB-created video card', () {
    Future<void> scrollToVideoPalette(WidgetTester tester) async {
      await tester.scrollUntilVisible(
        find.text('Video'),
        80,
        scrollable: find.descendant(
          of: find.byKey(const Key('board-widget-bar')),
          matching: find.byType(Scrollable),
        ),
      );
    }

    testWidgets('palette add video places an empty card with import control', (
      tester,
    ) async {
      final container = await pumpBoard(tester);
      await scrollToVideoPalette(tester);
      await tester.tap(find.text('Video'));
      await tester.pump();

      final video = container.read(boardController).videos.single;
      expect(find.byKey(ValueKey('video-body-${video.id}')), findsOneWidget);
      expect(find.byKey(ValueKey('video-import-${video.id}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hits pointer and drags on grid', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addVideo(const Size(800, 600));
      await tester.pump();

      final video = board.videos.single;
      final drag = find.byKey(ValueKey('item-drag-${video.id}'));
      expectPointerHits(tester, drag);

      final start = video.position;
      await longPressDrag(tester, drag, const Offset(55, 45));
      await tester.pump();
      expect(board.videos.single.position, isNot(start));
      expect(tester.takeException(), isNull);
    });
  });

  group('FAB-created embed card', () {
    Future<void> scrollToEmbedPalette(WidgetTester tester) async {
      await tester.scrollUntilVisible(
        find.text('Web'),
        80,
        scrollable: find.descendant(
          of: find.byKey(const Key('board-widget-bar')),
          matching: find.byType(Scrollable),
        ),
      );
    }

    testWidgets('palette add embed places empty card with add control', (
      tester,
    ) async {
      final container = await pumpBoard(tester);
      await scrollToEmbedPalette(tester);
      await tester.tap(find.text('Web'));
      await tester.pump();

      final embed = container.read(boardController).embeds.single;
      expect(find.byKey(ValueKey('embed-body-${embed.id}')), findsOneWidget);
      expect(find.byKey(ValueKey('embed-add-${embed.id}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hits pointer and drags on grid', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addEmbed(const Size(800, 600));
      await tester.pump();

      final embed = board.embeds.single;
      final drag = find.byKey(ValueKey('item-drag-${embed.id}'));
      expectPointerHits(tester, drag);

      final start = embed.position;
      await longPressDrag(tester, drag, const Offset(55, 45));
      await tester.pump();
      expect(board.embeds.single.position, isNot(start));
      expect(tester.takeException(), isNull);
    });
  });

  group('FAB-created kanban', () {
    testWidgets('palette add kanban places a board card', (tester) async {
      final container = await pumpBoard(tester);
      await tester.tap(find.byTooltip('Add kanban'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      final kanban = container.read(boardController).kanbans.single;
      expect(find.byKey(ValueKey('kanban-body-${kanban.id}')), findsOneWidget);
      expect(find.text('To Do'), findsOneWidget);
      expect(find.text('Doing'), findsOneWidget);
      expect(find.text('WIP: 0'), findsOneWidget);
      drainLayoutOverflow(tester);
    });

    testWidgets('activates and adds a card from the column', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addKanban(const Size(800, 600));
      await tester.pump();

      final kanban = board.kanbans.single;
      await doubleTap(tester, find.byKey(ValueKey('item-drag-${kanban.id}')));

      final firstCol = kanban.columnsSorted.first.id;
      final addCard = find.byKey(
        ValueKey('kanban-add-card-${kanban.id}-$firstCol'),
      );
      await tester.ensureVisible(addCard);
      await tester.tap(addCard);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(board.kanbans.single.cards, isNotEmpty);
      drainLayoutOverflow(tester);
    });

    testWidgets('adds a card and drags the whole widget when idle', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addKanban(const Size(800, 600));
      await tester.pump();

      final kanban = board.kanbans.single;
      final firstCol = kanban.columnsSorted.first.id;
      board.addKanbanCard(kanban.id, firstCol);
      await tester.pump();

      expect(board.kanbans.single.cards, isNotEmpty);

      final drag = find.byKey(ValueKey('item-drag-${kanban.id}'));
      expectPointerHits(tester, drag);
      final start = kanban.position;
      await longPressDrag(tester, drag, const Offset(60, 40));
      await tester.pump();
      expect(board.kanbans.single.position, isNot(start));
      drainLayoutOverflow(tester);
    });

    testWidgets('drags a card by its body into another column', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addKanban(const Size(800, 600));
      await tester.pump();

      final kanban = board.kanbans.single;
      final fromCol = kanban.columnsSorted.first;
      final toCol = kanban.columnsSorted[1];
      final cardId = board.addKanbanCard(kanban.id, fromCol.id)!;
      board.updateKanbanCard(kanban.id, cardId, title: 'Move me');
      await tester.pump();

      await doubleTap(tester, find.byKey(ValueKey('item-drag-${kanban.id}')));

      final card = find.byKey(ValueKey('kanban-card-${kanban.id}-$cardId'));
      final gesture = await tester.startGesture(tester.getCenter(card));
      await tester.pump();
      await gesture.moveBy(const Offset(155, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(
        board.kanbans.single.cards.single.columnId,
        toCol.id,
      );
      drainLayoutOverflow(tester);
    });

    testWidgets('reorders a column from the header handle', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addKanban(const Size(800, 600));
      await tester.pump();

      final kanban = board.kanbans.single;
      await doubleTap(tester, find.byKey(ValueKey('item-drag-${kanban.id}')));

      final first = kanban.columnsSorted.first;
      final columnMenu = find.descendant(
        of: find.byKey(ValueKey('kanban-column-${kanban.id}-${first.id}')),
        matching: find.byIcon(Icons.more_horiz),
      );
      await tester.tap(columnMenu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move right').last);
      await tester.pump();
      await tester.tap(columnMenu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move right').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      expect(
        board.kanbans.single.columnsSorted.last.id,
        first.id,
      );
      drainLayoutOverflow(tester);
    });

    testWidgets('deletes a column from the column menu', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addKanban(const Size(800, 600));
      await tester.pump();

      final kanban = board.kanbans.single;
      expect(kanban.columns, hasLength(3));
      await doubleTapPump(tester, find.byKey(ValueKey('item-drag-${kanban.id}')));
      drainLayoutOverflow(tester);

      final first = kanban.columnsSorted.first;
      final columnMenu = find.descendant(
        of: find.byKey(ValueKey('kanban-column-${kanban.id}-${first.id}')),
        matching: find.byIcon(Icons.more_horiz),
      );
      await tester.tap(columnMenu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete column'));
      await tester.pump();
      drainLayoutOverflow(tester);

      expect(board.kanbans.single.columns, hasLength(2));
      expect(
        board.kanbans.single.columns.map((c) => c.id),
        isNot(contains(first.id)),
      );
    });

    testWidgets('removes a selected card', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addKanban(const Size(800, 600));
      await tester.pump();

      final kanban = board.kanbans.single;
      final firstCol = kanban.columnsSorted.first.id;
      final cardId = board.addKanbanCard(kanban.id, firstCol)!;
      board.updateKanbanCard(kanban.id, cardId, title: 'Drop me');
      await tester.pump();

      await doubleTapPump(tester, find.byKey(ValueKey('item-drag-${kanban.id}')));
      drainLayoutOverflow(tester);
      await tester.tap(find.byKey(ValueKey('kanban-card-${kanban.id}-$cardId')));
      await tester.pump();
      drainLayoutOverflow(tester);
      expect(find.text('Delete'), findsOneWidget);
      board.removeKanbanCard(kanban.id, cardId);
      await tester.pump();

      expect(board.kanbans.single.cards, isEmpty);
    });

    testWidgets('resize grip changes kanban size', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addKanban(const Size(800, 600));
      await tester.pump();

      final kanban = board.kanbans.single;
      final startSize = kanban.size;
      final resize = find.byKey(ValueKey('item-resize-${kanban.id}'));
      expectPointerHits(tester, resize);
      await tester.drag(resize, const Offset(80, 60));
      await tester.pump();
      drainLayoutOverflow(tester);

      expect(board.kanbans.single.size, isNot(startSize));
    });

    testWidgets('columns fill the board and keep titles visible', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addKanban(const Size(800, 600));
      await tester.pump();

      final kanban = board.kanbans.single;

      void expectTitlesVisible() {
        expect(find.text('To Do'), findsOneWidget);
        expect(find.text('Doing'), findsOneWidget);
        expect(find.text('Done'), findsOneWidget);
      }

      void expectColumnsFillBoard() {
        final bodySize =
            tester.getSize(find.byKey(ValueKey('kanban-body-${kanban.id}')));
        final columns = kanban.columnsSorted
            .map(
              (column) => tester.getSize(
                find.byKey(
                  ValueKey('kanban-column-${kanban.id}-${column.id}'),
                ),
              ),
            )
            .toList();
        final usedWidth = columns.fold<double>(0, (sum, size) => sum + size.width) +
            BoardGeometryModel.kanbanColumnGap * (columns.length - 1);
        final innerWidth =
            bodySize.width - BoardGeometryModel.itemContentPadding * 2;
        expect(usedWidth, moreOrLessEquals(innerWidth, epsilon: 2));
        expectTitlesVisible();
      }

      expectColumnsFillBoard();

      final resize = find.byKey(ValueKey('item-resize-${kanban.id}'));
      await tester.drag(resize, const Offset(120, 80));
      await tester.pump();
      drainLayoutOverflow(tester);
      expectColumnsFillBoard();

      await tester.drag(resize, const Offset(-160, -90));
      await tester.pump();
      drainLayoutOverflow(tester);
      expectColumnsFillBoard();
    });

    testWidgets('adding a column grows the board instead of shrinking columns',
        (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addKanban(const Size(800, 600));
      await tester.pump();

      final kanban = board.kanbans.single;
      final startWidth = kanban.size.width;
      double columnWidth() => tester.getSize(
            find.byKey(
              ValueKey(
                'kanban-column-${kanban.id}-${kanban.columnsSorted.first.id}',
              ),
            ),
          ).width;

      final startColumnWidth = columnWidth();
      expect(
        startColumnWidth,
        greaterThanOrEqualTo(BoardGeometryModel.kanbanColumnWidth - 1),
      );

      await doubleTap(tester, find.byKey(ValueKey('item-drag-${kanban.id}')));
      await tester.tap(find.byKey(ValueKey('kanban-add-column-${kanban.id}')));
      await tester.pump();
      drainLayoutOverflow(tester);

      expect(kanban.size.width, greaterThan(startWidth));
      expect(
        columnWidth(),
        moreOrLessEquals(startColumnWidth, epsilon: 2),
      );
      expect(find.text('New column'), findsOneWidget);
    });

    testWidgets('resize can grow the kanban past the viewport', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addKanban(const Size(800, 600));
      await tester.pump();

      final kanban = board.kanbans.single;
      board.resizeKanban(kanban.id, const Size(1200, 900));
      await tester.pump();
      drainLayoutOverflow(tester);

      expect(board.kanbans.single.size.width, 1200);
      expect(board.kanbans.single.size.height, 900);
      expect(find.text('To Do'), findsOneWidget);
      expect(find.text('Doing'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
    });
  });

  group('FAB-created map card', () {
    setUp(() {
      BoardMapWidget.testTileProvider = _SilentMapTileProvider();
    });
    tearDown(() {
      BoardMapWidget.testTileProvider = null;
    });

    Future<void> revealMapPalette(WidgetTester tester) async {
      await tester.scrollUntilVisible(
        find.byTooltip('Add map'),
        80,
        scrollable: find.descendant(
          of: find.byKey(const Key('board-widget-bar')),
          matching: find.byType(Scrollable),
        ),
      );
    }

    testWidgets('palette add map places a card with default coordinates', (
      tester,
    ) async {
      final container = await pumpBoard(tester);
      await revealMapPalette(tester);
      await tester.tap(find.byTooltip('Add map'));
      await tester.pump();

      final mapItem = container
          .read(boardController)
          .items
          .whereType<BoardMapModel>()
          .single;
      expect(find.byKey(ValueKey('map-body-${mapItem.id}')), findsOneWidget);
      expect(
        find.text(
          '${BoardMapModel.defaultLatitude.toStringAsFixed(5)}, '
          '${BoardMapModel.defaultLongitude.toStringAsFixed(5)}',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('hits pointer and drags on grid', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addMap(const Size(800, 600));
      await tester.pump();

      final mapItem = board.items.whereType<BoardMapModel>().single;
      final drag = find.byKey(ValueKey('item-drag-${mapItem.id}'));
      expectPointerHits(tester, drag);

      final start = mapItem.position;
      await longPressDrag(tester, drag, const Offset(55, 45));
      await tester.pump();
      expect(
        board.items.whereType<BoardMapModel>().single.position,
        isNot(start),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('resize grip changes map size', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addMap(const Size(800, 600));
      await tester.pump();

      final mapItem = board.items.whereType<BoardMapModel>().single;
      final startSize = mapItem.size;
      final resize = find.byKey(ValueKey('item-resize-${mapItem.id}'));
      expectPointerHits(tester, resize);
      await tester.drag(resize, const Offset(40, 50));
      await tester.pump();

      expect(
        board.items.whereType<BoardMapModel>().single.size,
        isNot(startSize),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('footer edit coordinates applies a new pin', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addMap(const Size(800, 600));
      await tester.pump();

      final mapItem = board.items.whereType<BoardMapModel>().single;
      expect(find.byTooltip('Edit coordinates'), findsOneWidget);

      final dialog = showBoardMapCoordsDialog(
        tester.element(find.byType(WhiteboardView)),
        initialLatitude: mapItem.latitude,
        initialLongitude: mapItem.longitude,
      );
      await tester.pump();
      expect(find.text('Map coordinates'), findsOneWidget);

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '40.71280');
      await tester.enterText(fields.at(1), '-74.00600');
      await tester.tap(find.text('Apply'));
      await tester.pump();
      final result = await dialog;
      board.updateMapCoordinates(
        mapItem.id,
        latitude: result!.latitude,
        longitude: result.longitude,
      );
      await tester.pump();

      expect(mapItem.latitude, closeTo(40.71280, 0.00001));
      expect(mapItem.longitude, closeTo(-74.00600, 0.00001));
      expect(find.text('40.71280, -74.00600'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('FAB-created file card', () {
    Future<void> revealFilePalette(WidgetTester tester) async {
      await tester.scrollUntilVisible(
        find.byTooltip('Add file'),
        80,
        scrollable: find.descendant(
          of: find.byKey(const Key('board-widget-bar')),
          matching: find.byType(Scrollable),
        ),
      );
    }

    testWidgets('palette add file places an empty card with import control', (
      tester,
    ) async {
      final container = await pumpBoard(tester);
      await revealFilePalette(tester);
      await tester.tap(find.byTooltip('Add file'));
      await tester.pump();

      final file = container.read(boardController).files.single;
      expect(find.byKey(ValueKey('file-body-${file.id}')), findsOneWidget);
      expect(find.byKey(ValueKey('file-import-${file.id}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hits pointer and drags on grid', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addFile(const Size(800, 600));
      await tester.pump();

      final file = board.files.single;
      final drag = find.byKey(ValueKey('item-drag-${file.id}'));
      expectPointerHits(tester, drag);

      final start = file.position;
      await longPressDrag(tester, drag, const Offset(55, 45));
      await tester.pump();
      expect(board.files.single.position, isNot(start));
      expect(tester.takeException(), isNull);
    });

    testWidgets('imported text file shows name and clears', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addFile(const Size(800, 600));
      await tester.pump();

      final file = board.files.single;
      final temp = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}board-file-${file.id}.txt',
      );
      temp.writeAsStringSync('hello from file widget');
      addTearDown(() {
        try {
          if (temp.existsSync()) temp.deleteSync();
        } on FileSystemException {
          // Still open on Windows during teardown.
        }
      });

      board.updateFile(
        file.id,
        filePath: temp.path,
        fileName: 'hello.txt',
        fileSizeBytes: temp.lengthSync(),
      );
      await tester.pump();

      expect(find.text('hello.txt'), findsWidgets);

      board.clearFile(file.id);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(board.files.single.filePath, isEmpty);
      expect(find.byKey(ValueKey('file-import-${file.id}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('text preview dialog shows file contents', (tester) async {
      final temp = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}board-file-preview.txt',
      );
      temp.writeAsStringSync('hello from file widget');
      addTearDown(() {
        try {
          if (temp.existsSync()) temp.deleteSync();
        } on FileSystemException {
          // Still open on Windows during teardown.
        }
      });

      await tester.pumpWidget(
        MaterialApp(
          home: BoardFilePreviewDialog(
            path: temp.path,
            fileName: 'hello.txt',
          ),
        ),
      );
      await tester.pump();
      expect(find.text('hello.txt'), findsOneWidget);
      expect(find.byType(BoardFileTextContent), findsOneWidget);
    });
  });

  group('FAB-created video card extras', () {
    testWidgets('dummy file shows clear control and resize grip', (
      tester,
    ) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addVideo(const Size(800, 600));
      await tester.pump();

      final video = board.videos.single;
      final temp = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}board-video-${video.id}.mp4',
      );
      temp.writeAsBytesSync(const [0, 0, 0, 0]);
      addTearDown(() {
        if (temp.existsSync()) temp.deleteSync();
      });

      board.updateVideo(
        video.id,
        videoPath: temp.path,
        sourceAspectRatio: 16 / 9,
        durationMs: 1000,
        resizeCardToVideo: false,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tap(find.byKey(ValueKey('item-drag-${video.id}')));
      await tester.pump();

      expect(find.byKey(ValueKey('video-clear-${video.id}')), findsOneWidget);

      final startSize = board.videos.single.size;
      final resize = find.byKey(ValueKey('item-resize-${video.id}'));
      expectPointerHits(tester, resize);
      await tester.drag(resize, const Offset(40, 50));
      await tester.pump();
      expect(board.videos.single.size, isNot(startSize));

      await tester.tap(find.byKey(ValueKey('video-clear-${video.id}')));
      await tester.pump();
      expect(board.videos.single.videoPath, isEmpty);
      expect(find.byKey(ValueKey('video-import-${video.id}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('FAB-created embed card extras', () {
    setUp(() {
      BoardEmbedSurface.testOverride = (params) => Text(
            params.url,
            key: const Key('embed-stub-url'),
          );
    });
    tearDown(() {
      BoardEmbedSurface.testOverride = null;
    });

    testWidgets('URL dialog saves and stub shows the link', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addEmbed(const Size(800, 600));
      await tester.pump();

      final embed = board.embeds.single;
      expect(find.byKey(ValueKey('embed-add-${embed.id}')), findsOneWidget);

      final dialog = showBoardEmbedUrlDialog(
        tester.element(find.byType(WhiteboardView)),
      );
      await tester.pump();
      expect(find.text('Website link'), findsOneWidget);
      await tester.enterText(
        find.byType(TextField).last,
        'https://example.com',
      );
      await tester.tap(find.text('Save'));
      await tester.pump();
      final url = await dialog;
      board.updateEmbedUrl(embed.id, url: url!);
      await tester.pump();

      expect(board.embeds.single.url, 'https://example.com');
      expect(find.byKey(const Key('embed-stub-url')), findsOneWidget);
      expect(find.text('https://example.com'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('resize grip changes embed size', (tester) async {
      final container = await pumpBoard(tester);
      final board = container.read(boardController);
      board.addEmbed(const Size(800, 600));
      await tester.pump();

      final embed = board.embeds.single;
      final startSize = embed.size;
      final resize = find.byKey(ValueKey('item-resize-${embed.id}'));
      expectPointerHits(tester, resize);
      await tester.drag(resize, const Offset(40, 50));
      await tester.pump();

      expect(board.embeds.single.size, isNot(startSize));
      expect(tester.takeException(), isNull);
    });
  });
}

class _SilentMapTileProvider extends TileProvider {
  static final Uint8List _png = Uint8List.fromList(const [
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
    0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
    0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
    0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
    0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
    0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
  ]);

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return MemoryImage(_png);
  }
}
