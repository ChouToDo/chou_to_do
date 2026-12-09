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
import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:chou_to_do_core/controller/voice_controller/voice_audio_service.dart';
import 'package:chou_to_do_core/controller/image_controller/image_asset_service.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_image_crop_dialog.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_item_model.dart';
import 'package:chou_to_do_core/model/board/board_link_model.dart';

void main() {
  test('fit stays inside an inverted range instead of throwing', () {
    expect(BoardGeometryModel.fit(36, 24, 16), 16);
    expect(BoardGeometryModel.fit(7, 8, 16), 8);
    expect(BoardGeometryModel.fit(30, 8, 64), 30);
    expect(BoardGeometryModel.fit(-4, 0, 10), 0);
  });

  test('snapToGrid rounds each axis to the nearest grid step', () {
    const viewport = BoardGeometryModel.referenceViewport;
    final grid = BoardGeometryModel.gridFor(viewport);
    expect(
      BoardGeometryModel.snapToGrid(const Offset(9, 11), viewport),
      Offset(0, grid),
    );
    expect(
      BoardGeometryModel.snapToGrid(const Offset(10, 30), viewport),
      Offset(grid, grid * 2),
    );
    expect(
      BoardGeometryModel.snapToGrid(const Offset(-9, -10), viewport),
      Offset(0, -grid),
    );
  });

  test('clampKanbanSize has no viewport max and honors column count', () {
    const viewport = BoardGeometryModel.referenceViewport;
    final huge = BoardGeometryModel.clampKanbanSize(
      const Size(4000, 3000),
      viewport,
      columnCount: 11,
    );
    expect(huge.width, 4000);
    expect(huge.height, 3000);

    final tooSmall = BoardGeometryModel.clampKanbanSize(
      const Size(10, 10),
      viewport,
      columnCount: 11,
    );
    final min = BoardGeometryModel.kanbanMinSizeFor(
      viewport,
      columnCount: 11,
    );
    expect(tooSmall, min);
    expect(min.width, greaterThan(viewport.width));
  });

  test('snapSizeToGrid rounds dimensions with a minimum grid step count', () {
    const viewport = BoardGeometryModel.referenceViewport;
    final grid = BoardGeometryModel.gridFor(viewport);
    expect(
      BoardGeometryModel.snapSizeToGrid(
        const Size(165, 175),
        viewport: viewport,
      ),
      Size(grid * 8, grid * 9),
    );
    expect(
      BoardGeometryModel.snapSizeToGrid(
        const Size(10, 10),
        viewport: viewport,
      ),
      BoardGeometryModel.minItemSizeFor(viewport),
    );
  });

  test('itemTextFontSizeAt scales with camera zoom', () {
    expect(
      BoardGeometryModel.itemTextFontSizeAt(1),
      BoardGeometryModel.itemTextFontSize,
    );
    expect(
      BoardGeometryModel.itemTextFontSizeAt(2),
      BoardGeometryModel.itemTextFontSize * 2,
    );
    expect(
      BoardGeometryModel.itemTextFontSizeAt(0.5),
      BoardGeometryModel.itemTextFontSize * 0.5,
    );
  });

  test('clampItemSize enforces min and max bounds', () {
    const viewport = BoardGeometryModel.referenceViewport;
    final min = BoardGeometryModel.minItemSizeFor(viewport);
    final max = BoardGeometryModel.maxItemSizeFor(viewport);

    expect(
      BoardGeometryModel.clampItemSize(const Size(1, 1), viewport),
      min,
    );
    expect(
      BoardGeometryModel.clampItemSize(Size(max.width * 2, max.height * 2), viewport),
      max,
    );
  });

  test('screen and world coordinates round trip', () {
    const geometry = BoardGeometryModel(pan: Offset(100, 50), scale: 2);
    const world = Offset(40, 80);

    expect(geometry.worldToScreen(world), const Offset(180, 210));
    expect(geometry.screenToWorld(const Offset(180, 210)), world);
  });

  test('itemVisibleOnScreen respects viewport and margin', () {
    const viewport = BoardGeometryModel.referenceViewport;
    const camera = BoardGeometryModel(pan: Offset.zero, scale: 1);
    const onScreen = Offset(40, 40);
    const offScreen = const Offset(2000, 2000);
    const size = Size(100, 80);

    expect(
      camera.itemVisibleOnScreen(
        position: onScreen,
        size: size,
        viewport: viewport,
      ),
      isTrue,
    );
    expect(
      camera.itemVisibleOnScreen(
        position: offScreen,
        size: size,
        viewport: viewport,
      ),
      isFalse,
    );
    expect(
      camera.itemVisibleOnScreen(
        position: offScreen,
        size: size,
        viewport: viewport,
        marginWorld: 5000,
      ),
      isTrue,
    );
  });

  test('zoomAt keeps the world point under the cursor', () {
    const geometry = BoardGeometryModel(pan: Offset.zero, scale: 1);
    const cursor = Offset(200, 100);
    final zoomed = geometry.zoomAt(cursor, 2);

    expect(zoomed.scale, 2);
    expect(zoomed.screenToWorld(cursor), cursor);
  });

  test('zoomAt does not pass the scale limits', () {
    const geometry = BoardGeometryModel(
      pan: Offset(12, 8),
      scale: BoardGeometryModel.maxScale,
    );
    final zoomed = geometry.zoomAt(const Offset(10, 10), 2);

    expect(zoomed.scale, BoardGeometryModel.maxScale);
    expect(zoomed.pan, const Offset(12, 8));
  });

  test('moveNote brings the note to the front of the stack', () {
    const viewport = BoardGeometryModel.referenceViewport;
    final board = ControllerBoard();
    board.addNote(viewport);
    board.addNote(viewport);
    board.addNote(viewport);
    expect(board.notes.last.id, 'note-3');

    board.bringNoteToFront('note-1');

    final topZ = board.notes
        .map((n) => n.zIndex)
        .reduce((a, b) => a > b ? a : b);
    expect(board.notes.firstWhere((n) => n.id == 'note-1').zIndex, topZ);
  });

  test('moveNote keeps raw position until finishMoveNote snaps', () {
    const viewport = BoardGeometryModel.referenceViewport;
    final board = ControllerBoard();
    board.addNote(viewport);
    board.moveNote('note-1', const Offset(70, 65));

    expect(
      board.notes.firstWhere((note) => note.id == 'note-1').position,
      const Offset(70, 65),
    );

    board.finishMoveNote('note-1');
    expect(
      board.notes.firstWhere((note) => note.id == 'note-1').position,
      const Offset(80, 60),
    );
  });

  test('resizeNote keeps raw size until finishResizeNote snaps', () {
    final board = ControllerBoard();
    const viewport = BoardGeometryModel.referenceViewport;
    final grid = BoardGeometryModel.gridFor(viewport);
    board.addNote(viewport);
    final note = board.notes.firstWhere((n) => n.id == 'note-1');
    final startPosition = note.position;

    board.resizeNote('note-1', const Size(200, 175));
    expect(note.size, const Size(200, 175));
    expect(note.position, startPosition);

    board.finishResizeNote('note-1');
    expect(note.size, Size(grid * 10, grid * 9));
  });

  test('addNote places the card on a grid point', () {
    final board = ControllerBoard();
    board.addNote(const Size(800, 600));
    final added = board.notes.last;

    final grid = BoardGeometryModel.gridFor(const Size(800, 600));
    expect(added.position.dx % grid, 0);
    expect(added.position.dy % grid, 0);
  });

  test('addNote at screenTopLeft snaps that corner to the grid', () {
    const viewport = Size(800, 600);
    final board = ControllerBoard();
    board.syncViewport(viewport);
    board.addNote(viewport, screenTopLeft: const Offset(71, 66));

    expect(board.notes.last.position, const Offset(80, 60));
  });

  test('addColor places the swatch on a grid point', () {
    const viewport = Size(800, 600);
    final board = ControllerBoard();
    board.addColor(viewport);
    final added = board.colors.last;

    final grid = BoardGeometryModel.gridFor(viewport);
    expect(added.position.dx % grid, 0);
    expect(added.position.dy % grid, 0);
    expect(added.size, BoardGeometryModel.colorItemSizeFor(viewport));
    expect(added.color, const Color(ControllerBoard.defaultColorValue));
  });

  test('updateColor changes the fill', () {
    const viewport = Size(800, 600);
    final board = ControllerBoard();
    board.addColor(viewport);
    board.updateColor('color-1', const Color(0xFF43A047));
    expect(board.colors.single.color, const Color(0xFF43A047));
  });

  test('updateColorLabel changes the footer name', () {
    const viewport = Size(800, 600);
    final board = ControllerBoard();
    board.addColor(viewport);
    board.updateColorLabel('color-1', 'Glacier');
    expect(board.colors.single.label, 'Glacier');
  });

  test('addCalendar places the card on a grid point', () {
    const viewport = Size(800, 600);
    final board = ControllerBoard();
    board.addCalendar(
      viewport,
      now: DateTime(2026, 10, 15),
    );
    final added = board.calendars.last;

    final grid = BoardGeometryModel.gridFor(viewport);
    expect(added.position.dx % grid, 0);
    expect(added.position.dy % grid, 0);
    expect(added.size, BoardGeometryModel.calendarItemSizeFor(viewport));
    expect(added.rangeStartYear, 2026);
    expect(added.rangeStartMonth, 9);
    expect(added.rangeStartDay, 28);
    expect(added.year, 2026);
    expect(added.month, 10);
  });

  test('addVoice places the player card on a grid point', () {
    const viewport = Size(800, 600);
    final board = ControllerBoard();
    board.syncViewport(viewport);
    board.addVoice(viewport);
    final added = board.voices.last;

    final grid = BoardGeometryModel.gridFor(viewport);
    expect(added.position.dx % grid, 0);
    expect(added.position.dy % grid, 0);
    expect(added.size, BoardGeometryModel.voiceItemSizeFor(viewport));
    expect(added.title, isEmpty);
    expect(added.hasRecording, isFalse);
  });

  test('imageItemSizeForImportedImage matches pixel aspect at default width', () {
    const viewport = Size(800, 600);
    final size = BoardGeometryModel.imageItemSizeForImportedImage(
      viewport: viewport,
      sourceAspectRatio: 1,
      pixelWidth: 512,
      pixelHeight: 512,
    );
    expect(size.width / size.height, closeTo(1, 0.001));
    expect(
      size.width,
      closeTo(BoardGeometryModel.imageItemSizeFor(viewport).width, 0.001),
    );
  });

  test('addImage places the photo card on a grid point', () {
    const viewport = Size(800, 600);
    final board = ControllerBoard();
    board.syncViewport(viewport);
    board.addImage(viewport);
    final added = board.images.last;

    final grid = BoardGeometryModel.gridFor(viewport);
    expect(added.position.dx % grid, 0);
    expect(added.position.dy % grid, 0);
    expect(added.size, BoardGeometryModel.imageItemSizeFor(viewport));
    expect(added.hasImage, isFalse);
    expect(added.cropWidth, 1);
  });

  test('updateImage resizes card to imported image aspect', () {
    const viewport = Size(800, 600);
    final board = ControllerBoard();
    board.syncViewport(viewport);
    board.addImage(viewport);
    final added = board.images.last;
    board.updateImage(
      added.id,
      imagePath: '/fake/path.png',
      sourceAspectRatio: 1,
      pixelWidth: 800,
      pixelHeight: 800,
    );
    expect(added.size.width / added.size.height, closeTo(1, 0.001));
    expect(
      added.size.width,
      closeTo(BoardGeometryModel.imageItemSizeFor(viewport).width, 1),
    );
  });

  test('voice import allows mpeg and related extensions', () {
    expect(voiceImportPathAllowed(r'C:\clips\memo.mpeg'), isTrue);
    expect(voiceImportPathAllowed(r'/tmp/track.MPEG'), isTrue);
    expect(voiceImportPathAllowed(r'clip.mpg'), isTrue);
    expect(voiceImportPathAllowed(r'clip.txt'), isFalse);
  });

  test('image import allows common photo extensions', () {
    expect(imageImportPathAllowed(r'C:\photos\shot.jpg'), isTrue);
    expect(imageImportPathAllowed(r'/tmp/pic.PNG'), isTrue);
    expect(imageImportPathAllowed(r'pic.webp'), isTrue);
    expect(imageImportPathAllowed(r'pic.txt'), isFalse);
  });

  test('proportionalResizeSize keeps full-image aspect ratio', () {
    const viewport = Size(800, 600);
    const start = Size(240, 180);
    const aspect = 4 / 3;
    final size = BoardGeometryModel.proportionalResizeSize(
      startSize: start,
      totalDelta: const Offset(60, 80),
      aspectRatio: aspect,
      viewport: viewport,
    );
    expect(size.width / size.height, closeTo(aspect, 0.001));
    expect(size.width, greaterThan(start.width));
  });

  test('snapSizeToGridPreservingAspect keeps aspect after snap', () {
    const viewport = Size(800, 600);
    const aspect = 4 / 3;
    final snapped = BoardGeometryModel.snapSizeToGridPreservingAspect(
      const Size(243, 182),
      aspectRatio: aspect,
      viewport: viewport,
    );
    expect(snapped.width / snapped.height, closeTo(aspect, 0.001));
    final grid = BoardGeometryModel.gridFor(viewport);
    expect(snapped.width % grid, closeTo(0, 0.001));
  });

  test('imageCropPreviewLayout uses source aspect for uniform scale', () {
    final layout = BoardGeometryModel.imageCropPreviewLayout(
      boxWidth: 400,
      boxHeight: 300,
      sourceAspectRatio: 4 / 3,
      cropWidth: 1,
      cropHeight: 1,
    );
    expect(layout.fullW, closeTo(400, 0.001));
    expect(layout.fullH, closeTo(300, 0.001));
    expect(layout.fullW / layout.fullH, closeTo(4 / 3, 0.001));
    expect(layout.padX, closeTo(0, 0.001));
    expect(layout.padY, closeTo(0, 0.001));
  });

  test('imageCardSizeForCrop matches crop content aspect', () {
    const viewport = Size(800, 600);
    const width = 240.0;
    final size = BoardGeometryModel.imageCardSizeForCrop(
      width: width,
      cropWidth: 0.25,
      cropHeight: 0.25,
      sourceAspectRatio: 1,
      viewport: viewport,
    );
    expect(size.width / size.height, closeTo(1, 0.02));
  });

  test('clampImageItemSizePreservingAspect allows thin crop strips', () {
    const viewport = Size(800, 600);
    const aspect = 8.0;
    final size = BoardGeometryModel.clampImageItemSizePreservingAspect(
      const Size(80, 10),
      aspect,
      viewport,
    );
    expect(size.width / size.height, closeTo(aspect, 0.001));
    expect(size.height, greaterThanOrEqualTo(BoardGeometryModel.imageMinShortEdgeFor(viewport)));
  });

  test('updateImageCrop resizes card to crop aspect', () {
    const viewport = Size(800, 600);
    final board = ControllerBoard();
    board.syncViewport(viewport);
    board.addImage(viewport);
    final image = board.images.single;
    board.updateImage(
      image.id,
      imagePath: '/fake.png',
      sourceAspectRatio: 1,
      pixelWidth: 512,
      pixelHeight: 512,
    );
    board.updateImageCrop(
      image.id,
      cropLeft: 0.5,
      cropTop: 0,
      cropWidth: 0.25,
      cropHeight: 0.25,
    );
    expect(image.size.width / image.size.height, closeTo(1, 0.02));
  });

  test('boardImageCropFromPixelRect normalizes image space', () {
    final result = boardImageCropFromPixelRect(
      cropInImage: const Rect.fromLTWH(100, 50, 200, 150),
      imageWidth: 400,
      imageHeight: 300,
    );
    expect(result.cropLeft, closeTo(0.25, 0.001));
    expect(result.cropTop, closeTo(50 / 300, 0.001));
    expect(result.cropWidth, closeTo(0.5, 0.001));
    expect(result.cropHeight, closeTo(0.5, 0.001));
  });

  test('shiftCalendarMonth changes displayed month', () {
    const viewport = Size(800, 600);
    final board = ControllerBoard();
    board.addCalendar(
      viewport,
      now: DateTime(2026, 10, 15),
    );
    final id = board.calendars.single.id;
    expect(board.calendars.single.month, 10);
    board.shiftCalendarMonth(id, 1);
    expect(board.calendars.single.month, 11);
    expect(board.calendars.single.year, 2026);
    board.shiftCalendarMonth(id, -1);
    expect(board.calendars.single.month, 10);
  });

  test('calendar events add update and remove', () {
    const viewport = Size(800, 600);
    final board = ControllerBoard();
    board.addCalendar(viewport, now: DateTime(2026, 10, 1));
    final id = board.calendars.single.id;

    expect(
      board.addCalendarEvent(
        id,
        year: 2026,
        month: 10,
        day: 15,
        title: '   ',
      ),
      isNull,
    );

    final added = board.addCalendarEvent(
      id,
      year: 2026,
      month: 10,
      day: 15,
      title: 'Meet',
    );
    expect(added, isNotNull);
    expect(board.calendars.single.eventsOn(2026, 10, 15), hasLength(1));
    expect(added!.colorValue, ControllerBoard.calendarEventPalette.first);

    board.updateCalendarEvent(id, added.id, 'Lunch');
    expect(board.calendars.single.events.single.title, 'Lunch');

    board.removeCalendarEvent(id, added.id);
    expect(board.calendars.single.events, isEmpty);
  });

  test('addNote creates a BoardItemModel with non-zero size', () {
    final board = ControllerBoard();
    board.addNote(const Size(800, 600));
    final added = board.notes.last;

    expect(added, isA<BoardItemModel>());
    expect(added.size.width, greaterThan(0));
    expect(added.size.height, greaterThan(0));
    expect(
      added.size.width,
      BoardGeometryModel.noteWidthFor(const Size(800, 600)),
    );
    expect(
      added.size.height,
      BoardGeometryModel.noteHeightFor(const Size(800, 600)),
    );
  });

  test('addTask places a compact card with one empty task', () {
    const viewport = Size(800, 600);
    final board = ControllerBoard();
    board.addTask(viewport);
    final added = board.tasks.last;

    final grid = BoardGeometryModel.gridFor(viewport);
    expect(added.position.dx % grid, 0);
    expect(added.position.dy % grid, 0);
    expect(added.size, BoardGeometryModel.taskItemSizeFor(viewport));
    expect(added.size.height, lessThan(BoardGeometryModel.noteHeightFor(viewport)));
    expect(added.size.width, lessThan(BoardGeometryModel.noteWidthFor(viewport)));
    expect(added.items, hasLength(1));
    expect(added.items.single.text, isEmpty);
  });

  test('addTask at screenTopLeft snaps that corner to the grid', () {
    const viewport = Size(800, 600);
    final board = ControllerBoard();
    board.syncViewport(viewport);
    board.addTask(viewport, screenTopLeft: const Offset(71, 66));

    expect(board.tasks.last.position, const Offset(80, 60));
  });

  test('task items can be added, toggled, renamed, and removed', () {
    final board = ControllerBoard();
    board.addTask(const Size(800, 600));
    final task = board.tasks.single;
    final startSize = task.size;
    final starterId = task.items.single.id;

    board.updateTaskItemText(task.id, starterId, 'Buy milk');
    expect(task.items, hasLength(1));
    expect(task.items.single.text, 'Buy milk');
    expect(task.items.single.done, isFalse);

    board.toggleTaskItem(task.id, starterId);
    expect(task.items.single.done, isTrue);

    board.updateTaskItemText(
      task.id,
      starterId,
      'Buy a lot of oat milk for everyone this week',
    );
    expect(task.items.single.text, 'Buy a lot of oat milk for everyone this week');
    expect(task.size.width, greaterThan(startSize.width));
    expect(
      task.size.width,
      lessThanOrEqualTo(BoardGeometryModel.taskMaxWidthFor(const Size(800, 600))),
    );

    final extraId = board.addTaskItem(task.id, text: 'Eggs');
    expect(task.items, hasLength(2));
    expect(task.size.height, greaterThan(startSize.height));

    board.removeTaskItem(task.id, extraId!);
    expect(task.items, hasLength(1));
    expect(task.items.single.id, starterId);
  });

  test('taskFittedSize grows width before wrapping a medium line', () {
    const viewport = Size(800, 600);
    final empty = BoardGeometryModel.taskFittedSize(
      const [''],
      viewport: viewport,
    );
    final digits = BoardGeometryModel.taskFittedSize(
      const ['123456789012345678901234567890'],
      viewport: viewport,
    );
    expect(digits.width, greaterThan(empty.width));
    expect(
      digits.width,
      lessThanOrEqualTo(BoardGeometryModel.taskMaxWidthFor(viewport)),
    );
    expect(digits.height, closeTo(empty.height, 1));
  });

  test('taskFittedSize wraps a long unbroken string at the fixed width', () {
    const viewport = Size(800, 600);
    final oneLine = BoardGeometryModel.taskFittedSize(
      const ['Milk'],
      viewport: viewport,
    );
    final wrapped = BoardGeometryModel.taskFittedSize(
      const [
        'hhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhh',
      ],
      viewport: viewport,
    );
    expect(wrapped.width, BoardGeometryModel.taskMaxWidthFor(viewport));
    expect(wrapped.width, greaterThan(oneLine.width));
    expect(wrapped.height, greaterThan(oneLine.height));
  });

  test('growTaskTo only increases size', () {
    final board = ControllerBoard();
    board.addTask(const Size(800, 600));
    final task = board.tasks.single;
    final start = task.size;

    board.growTaskTo(task.id, Size(start.width, start.height - 10));
    expect(task.size, start);

    board.growTaskTo(task.id, Size(start.width + 20, start.height + 12));
    expect(task.size.width, start.width + 20);
    expect(task.size.height, start.height + 12);
  });

  test('taskFittedSize grows with rows and long text', () {
    const viewport = Size(800, 600);
    final empty = BoardGeometryModel.taskFittedSize(const [], viewport: viewport);
    final one = BoardGeometryModel.taskFittedSize(
      const ['Milk'],
      viewport: viewport,
    );
    final long = BoardGeometryModel.taskFittedSize(
      const ['Milk', 'A much longer grocery item that needs more width'],
      viewport: viewport,
    );

    expect(empty.height, lessThan(one.height));
    expect(one.height, lessThan(long.height));
    expect(long.width, greaterThan(empty.width));
    expect(
      long.width,
      lessThanOrEqualTo(BoardGeometryModel.taskMaxWidthFor(viewport)),
    );

    final multiline = BoardGeometryModel.taskFittedSize(
      const ['Milk\nBread\nEggs'],
      viewport: viewport,
    );
    expect(one.height, lessThan(multiline.height));
  });

  test('addBoard places a link on a grid point and creates an empty child', () {
    final board = ControllerBoard();
    board.addBoard(const Size(800, 600));

    final link = board.items.last;
    expect(link, isA<BoardLinkModel>());
    final grid = BoardGeometryModel.gridFor(const Size(800, 600));
    expect(link.position.dx % grid, 0);
    expect(link.position.dy % grid, 0);
    expect(link.size, BoardGeometryModel.boardItemSizeFor(const Size(800, 600)));

    final targetId = (link as BoardLinkModel).targetBoardId;
    expect(board.titleForBoard(targetId), 'New Board');
    expect(board.itemCountForBoard(targetId), 0);
  });

  test('boardItemSizeFor follows the shorter note side on a tall phone', () {
    const phone = Size(411, 891);
    final size = BoardGeometryModel.boardItemSizeFor(phone);
    expect(size.width, BoardGeometryModel.noteWidthFor(phone));
    expect(size.width, lessThan(BoardGeometryModel.noteHeightFor(phone)));
    expect(size.height, greaterThan(size.width));
  });

  test('openBoard shows an empty child and addNote stays on that board', () {
    final board = ControllerBoard();
    board.addBoard(const Size(800, 600));
    final targetId = (board.items.last as BoardLinkModel).targetBoardId;
    final rootNoteCount = board.notes.length;

    board.openBoard(targetId);
    expect(board.currentBoardId, targetId);
    expect(board.items, isEmpty);
    expect(board.notes, isEmpty);
    expect(
      board.boardPath.map((s) => s.title).toList(),
      ['Board', 'New Board'],
    );

    board.addNote(const Size(800, 600));
    expect(board.notes, hasLength(1));
    expect(board.itemCountForBoard(targetId), 1);

    board.popBoard();
    expect(board.currentBoardId, ControllerBoard.rootBoardId);
    expect(board.notes, hasLength(rootNoteCount));
    expect(board.itemCountForBoard(targetId), 1);
  });

  test('nested addBoard then pop restores each parent', () {
    final board = ControllerBoard();
    board.addBoard(const Size(800, 600));
    final childId = (board.items.last as BoardLinkModel).targetBoardId;
    board.openBoard(childId);

    board.addBoard(const Size(800, 600));
    final nestedId = (board.items.last as BoardLinkModel).targetBoardId;
    board.openBoard(nestedId);
    expect(board.boardPath.map((s) => s.id).toList(), [
      ControllerBoard.rootBoardId,
      childId,
      nestedId,
    ]);

    board.popBoard();
    expect(board.currentBoardId, childId);
    board.popBoard();
    expect(board.currentBoardId, ControllerBoard.rootBoardId);
  });

  test('openBoardInPath jumps to an ancestor', () {
    final board = ControllerBoard();
    board.addBoard(const Size(800, 600));
    final childId = (board.items.last as BoardLinkModel).targetBoardId;
    board.openBoard(childId);
    board.addBoard(const Size(800, 600));
    final nestedId = (board.items.last as BoardLinkModel).targetBoardId;
    board.openBoard(nestedId);

    board.openBoardInPath(ControllerBoard.rootBoardId);
    expect(board.currentBoardId, ControllerBoard.rootBoardId);
    expect(board.canPopBoard, isFalse);
  });

  test('updateBoardTitleFor renames a child shown on the parent card', () {
    final board = ControllerBoard();
    board.addBoard(const Size(800, 600));
    final targetId = (board.items.last as BoardLinkModel).targetBoardId;

    board.updateBoardTitleFor(targetId, 'Work');
    expect(board.titleForBoard(targetId), 'Work');
  });

  test('seedCurrentBoard adds spread notes, links, and nested boards', () {
    const viewport = BoardGeometryModel.referenceViewport;
    final board = ControllerBoard();

    board.seedCurrentBoard(viewport: viewport, noteCount: 10, linkCount: 2);

    expect(board.items, hasLength(12));
    expect(board.notes, hasLength(10));

    final ids = board.items.map((i) => i.id).toSet();
    expect(ids.length, 12);

    final seededNotes = board.notes;
    expect(seededNotes, hasLength(10));
    expect(seededNotes.map((n) => n.position).toSet().length, greaterThan(1));

    final links = board.items.whereType<BoardLinkModel>().toList();
    expect(links, hasLength(2));
    for (final link in links) {
      expect(board.titleForBoard(link.targetBoardId), 'New Board');
      expect(board.itemCountForBoard(link.targetBoardId), 0);
    }
  });

  test('removeItem drops a link and its nested board', () {
    const viewport = BoardGeometryModel.referenceViewport;
    final board = ControllerBoard();
    board.addBoard(viewport);
    final link = board.items.whereType<BoardLinkModel>().single;
    final nestedId = link.targetBoardId;

    board.removeItem(link.id);

    expect(board.items, isEmpty);
    expect(board.titleForBoard(nestedId), isNull);
  });

  test('clearCurrentBoard removes items and nested boards', () {
    const viewport = BoardGeometryModel.referenceViewport;
    final board = ControllerBoard();
    board.seedCurrentBoard(viewport: viewport, noteCount: 10, linkCount: 2);
    final nestedId =
        board.items.whereType<BoardLinkModel>().first.targetBoardId;
    expect(board.titleForBoard(nestedId), isNotNull);

    board.clearCurrentBoard();

    expect(board.items, isEmpty);
    expect(board.notes, isEmpty);
    expect(board.titleForBoard(nestedId), isNull);
  });

  test('popBoard restores the parent camera', () {
    final board = ControllerBoard();
    board.panBy(const Offset(40, 20));
    final parentPan = board.camera.pan;

    board.addBoard(const Size(800, 600));
    final targetId = (board.items.last as BoardLinkModel).targetBoardId;
    board.openBoard(targetId);
    board.panBy(const Offset(80, 10));
    expect(board.camera.pan, isNot(parentPan));

    board.popBoard();
    expect(board.camera.pan, parentPan);
  });
}
