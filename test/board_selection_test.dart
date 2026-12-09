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
import 'package:chou_to_do_core/model/board/board_connection_model.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_member_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('itemIdsInWorldRect selects overlapping items', () {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport);
    board.addNote(viewport);
    final first = board.notes[0].id;
    final second = board.notes[1].id;
    board.moveItem(first, const Offset(0, 0), notify: false);
    board.moveItem(second, const Offset(400, 400), notify: false);

    final hit = board.itemIdsInWorldRect(
      const Rect.fromLTWH(-1, -1, 200, 200),
    );
    expect(hit, {first});
    expect(hit.contains(second), isFalse);
  });

  test('toggleSelected adds and removes ids', () {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.addNote(viewport);
    final id = board.notes.single.id;

    board.selectOnly(id);
    expect(board.selectedItemIds, {id});

    board.toggleSelected(id);
    expect(board.selectedItemIds, isEmpty);

    board.toggleSelected(id);
    expect(board.selectedItemIds, {id});
  });

  test('group move shifts every selected item by the same delta', () {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport);
    board.addNote(viewport);
    final a = board.notes[0].id;
    final b = board.notes[1].id;
    board.moveItem(a, const Offset(0, 0), notify: false);
    board.moveItem(b, const Offset(300, 100), notify: false);
    final posB = board.itemById(b)!.position;

    board.selectOnly(a);
    board.toggleSelected(b);
    board.beginItemDrag(a);
    board.moveItem(a, const Offset(10, 5), notify: false);

    expect(board.itemById(a)!.position, const Offset(10, 5));
    expect(board.itemById(b)!.position, posB + const Offset(10, 5));
  });

  test('deleteSelection removes every selected item in one step', () {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport);
    board.addNote(viewport);
    final a = board.notes[0].id;
    final b = board.notes[1].id;
    board.selectOnly(a);
    board.toggleSelected(b);
    expect(board.notes.length, 2);

    board.deleteSelection();

    expect(board.notes, isEmpty);
    expect(board.selectedItemIds, isEmpty);
    expect(board.canUndo, isTrue);
    board.undo();
    expect(board.notes.length, 2);
  });

  test('cutSelectedItems copies then removes the selection', () async {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport);
    board.addNote(viewport);
    final a = board.notes[0].id;
    final b = board.notes[1].id;
    board.selectOnly(a);
    board.toggleSelected(b);
    board.cutSelectedItems();

    expect(board.notes, isEmpty);
    expect(board.canPasteItems, isTrue);
    expect(board.canUndo, isTrue);

    await board.pasteItemsAt(const Offset(400, 300));
    expect(board.notes.length, 2);
    expect(board.notes.map((n) => n.id).toSet().contains(a), isFalse);
    expect(board.notes.map((n) => n.id).toSet().contains(b), isFalse);
  });

  test('copy and paste duplicates selected notes', () async {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport);
    final originalId = board.notes.single.id;
    board.selectOnly(originalId);
    board.copySelectedItems();
    expect(board.canPasteItems, isTrue);

    await board.pasteItemsAt(const Offset(400, 300));
    expect(board.items.length, 2);
    expect(board.notes.length, 2);
    expect(board.selectedItemIds.length, 1);
    expect(board.selectedItemIds.contains(originalId), isFalse);
  });

  test('commitMarquee selects items in screen rectangle', () {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.setCamera(
      BoardGeometryModel(
        pan: Offset.zero,
        scale: 1,
      ),
    );
    board.addNote(viewport);
    board.addNote(viewport);
    final first = board.notes[0].id;
    final second = board.notes[1].id;
    board.moveItem(first, const Offset(50, 50), notify: false);
    board.moveItem(second, const Offset(500, 500), notify: false);

    board.commitMarquee(
      const Rect.fromLTWH(40, 40, 200, 200),
      additive: false,
    );
    expect(board.selectedItemIds, {first});
    expect(board.selectedItemIds.contains(second), isFalse);
  });

  test('undo and redo restore added and deleted notes', () {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport);
    final id = board.notes.single.id;
    expect(board.canUndo, isTrue);

    board.undo();
    expect(board.notes, isEmpty);
    expect(board.canRedo, isTrue);

    board.redo();
    expect(board.notes.single.id, id);

    board.removeItem(id);
    expect(board.notes, isEmpty);
    board.undo();
    expect(board.notes.single.id, id);
  });

  test('a drag is a single undo step', () {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport);
    final id = board.notes.single.id;
    final start = board.itemById(id)!.position;

    board.beginItemDrag(id);
    board.moveItem(id, start + const Offset(40, 20), notify: false);
    board.moveItem(id, start + const Offset(80, 60), notify: false);
    board.finishMoveItem(id);

    expect(board.itemById(id)!.position, isNot(start));
    board.undo();
    expect(board.itemById(id)!.position, start);
    expect(board.notes, hasLength(1));
  });

  test('copy and paste duplicates connections between selected items', () async {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport);
    board.addNote(viewport);
    final a = board.notes[0].id;
    final b = board.notes[1].id;
    board.moveItem(b, const Offset(320, 40), notify: false);
    board.addConnection(
      fromId: a,
      fromSide: BoardConnectionSide.east,
      toId: b,
      toSide: BoardConnectionSide.west,
    );
    expect(board.connections, hasLength(1));

    board.selectOnly(a);
    board.toggleSelected(b);
    board.copySelectedItems();
    await board.pasteItemsAt(const Offset(500, 400));

    expect(board.notes.length, 4);
    expect(board.connections.length, 2);
    final pasted = board.connections.where(
      (c) => c.fromItemId != a && c.toItemId != b,
    );
    expect(pasted, hasLength(1));
    expect(
      pasted.single.fromSide,
      BoardConnectionSide.east,
    );
    expect(pasted.single.toSide, BoardConnectionSide.west);
  });

  test('undo restores pasted notes and does not revert pan', () async {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport);
    board.selectOnly(board.notes.single.id);
    board.copySelectedItems();
    await board.pasteItemsAt(const Offset(400, 300));
    expect(board.items, hasLength(2));

    board.panBy(const Offset(48, 36));
    final pan = board.camera.pan;

    board.undo();
    expect(board.items, hasLength(1));
    expect(board.camera.pan, pan);

    board.undo();
    expect(board.notes, isEmpty);
    expect(board.camera.pan, pan);
  });

  test('sortSelection arranges selected widgets, adds arrows, and undoes', () {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport);
    board.addTask(viewport);
    final note = board.notes.single;
    final task = board.tasks.single;
    board.moveItem(note.id, const Offset(0, 0));
    board.moveItem(task.id, const Offset(500, 400));
    final noteStart = note.position;
    final taskStart = task.position;
    expect(board.connections, isEmpty);

    board.selectOnly(note.id);
    board.toggleSelected(task.id);
    expect(board.sortSelection(), isTrue);

    expect(note.position, isNot(noteStart));
    expect(task.position, isNot(taskStart));
    expect(note.position.dy == task.position.dy, isFalse);
    expect(board.connections, isNotEmpty);
    expect(
      board.connections.any(
        (connection) =>
            (connection.fromItemId == note.id &&
                connection.toItemId == task.id) ||
            (connection.fromItemId == task.id &&
                connection.toItemId == note.id),
      ),
      isTrue,
    );

    board.undo();
    expect(board.itemById(note.id)!.position, noteStart);
    expect(board.itemById(task.id)!.position, taskStart);
    expect(board.connections, isEmpty);
  });

  test('updateItemGroup applies to the whole selection', () {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport);
    board.addTask(viewport);
    final note = board.notes.single;
    final task = board.tasks.single;
    board.selectOnly(note.id);
    board.toggleSelected(task.id);

    board.updateItemGroup(
      note.id,
      groupName: 'Work',
      groupColorValue: 0xFF4CD7F6,
    );
    expect(note.groupName, 'Work');
    expect(note.groupColorValue, 0xFF4CD7F6);
    expect(task.groupName, 'Work');
    expect(task.groupColorValue, 0xFF4CD7F6);

    board.undo();
    expect(board.itemById(note.id)!.groupName, isEmpty);
    expect(board.itemById(task.id)!.groupName, isEmpty);
  });

  test('organizeBoard arranges every widget when nothing is selected', () {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport);
    board.addTask(viewport);
    final note = board.notes.single;
    final task = board.tasks.single;
    board.moveItem(note.id, const Offset(0, 0));
    board.moveItem(task.id, const Offset(500, 400));
    final noteStart = note.position;
    final taskStart = task.position;
    board.clearItemSelection();

    expect(board.organizeBoard(), isTrue);
    expect(board.itemById(note.id)!.position, isNot(noteStart));
    expect(board.itemById(task.id)!.position, isNot(taskStart));
    expect(board.connections, isNotEmpty);

    board.undo();
    expect(board.itemById(note.id)!.position, noteStart);
    expect(board.itemById(task.id)!.position, taskStart);
    expect(board.connections, isEmpty);
  });

  test('viewer cannot move or add widgets', () async {
    final board = ControllerBoard(enablePersistence: false);
    addTearDown(board.dispose);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport, screenTopLeft: const Offset(120, 120));
    expect(board.notes, hasLength(1));
    final note = board.notes.single;
    final start = note.position;
    final startSize = note.size;

    board.debugSetMemberRole(WorkspaceMemberRole.viewer);
    expect(board.canEditWorkspaceContent, isFalse);

    board.moveItem(note.id, const Offset(400, 400));
    expect(note.position, start);

    board.resizeItem(note.id, const Size(400, 280));
    expect(note.size, startSize);

    board.beginItemDrag(note.id);
    expect(board.draggingItemId, isNull);

    board.updateText(note.id, 'should not stick');
    expect(note.text, isEmpty);

    board.addNote(viewport, screenTopLeft: const Offset(240, 240));
    expect(board.notes, hasLength(1));

    board.removeItem(note.id);
    expect(board.notes, hasLength(1));

    board.selectOnly(note.id);
    board.copySelectedItems();
    expect(board.canPasteItems, isFalse);

    board.cutSelectedItems();
    expect(board.notes, hasLength(1));

    await board.pasteItemsAt(const Offset(100, 100));
    expect(board.notes, hasLength(1));

    board.deleteSelection();
    expect(board.notes, hasLength(1));

    await board.renameWorkspaceTitle('Hijacked');
    expect(board.boardPath.last.title, isNot('Hijacked'));
  });
}
