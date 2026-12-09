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
import 'package:chou_to_do_core/model/board/board_connection_geometry.dart';
import 'package:chou_to_do_core/model/board/board_connection_map_codec.dart';
import 'package:chou_to_do_core/model/board/board_connection_model.dart';
import 'package:chou_to_do_core/model/board/board_document_model.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_note_model.dart';

void main() {
  group('BoardConnectionGeometry', () {
    test('anchorPoint uses edge midpoints with outward outset', () {
      const rect = Rect.fromLTWH(10, 20, 100, 50);
      expect(
        BoardConnectionGeometry.anchorPoint(rect, BoardConnectionSide.north),
        const Offset(60, 16),
      );
      expect(
        BoardConnectionGeometry.anchorPoint(rect, BoardConnectionSide.east),
        const Offset(114, 45),
      );
    });

    test('anchorPoint slides along edge when hint is provided', () {
      const rect = Rect.fromLTWH(0, 0, 100, 40);
      final westLow = BoardConnectionGeometry.anchorPoint(
        rect,
        BoardConnectionSide.west,
        hint: const Offset(0, 5),
      );
      expect(westLow, const Offset(-4, 5));
    });

    test('sideFacingPoint aims free end back toward source', () {
      expect(
        BoardConnectionGeometry.sideFacingPoint(
          const Offset(0, 50),
          const Offset(200, 50),
        ),
        BoardConnectionSide.west,
      );
    });

    test('connectionPath is non-empty', () {
      const from = Offset(0, 0);
      const to = Offset(200, 100);
      final path = BoardConnectionGeometry.connectionPath(
        from,
        to,
        BoardConnectionSide.east,
        BoardConnectionSide.west,
      );
      expect(path.getBounds().width, greaterThan(0));
    });

    test('hitTestConnection detects points near the curve', () {
      const from = Offset(0, 50);
      const to = Offset(200, 50);
      final path = BoardConnectionGeometry.connectionPath(
        from,
        to,
        BoardConnectionSide.east,
        BoardConnectionSide.west,
      );
      expect(
        BoardConnectionGeometry.hitTestConnection(const Offset(100, 50), path),
        isTrue,
      );
      expect(
        BoardConnectionGeometry.hitTestConnection(const Offset(100, 200), path),
        isFalse,
      );
    });

    test('bestSideForTarget picks facing edge', () {
      const source = Rect.fromLTWH(0, 0, 40, 40);
      const target = Rect.fromLTWH(200, 0, 40, 40);
      expect(
        BoardConnectionGeometry.bestSideForTarget(
          source,
          target,
          const Offset(210, 20),
        ),
        BoardConnectionSide.west,
      );
    });

    test('bestSideForTarget keeps the facing side at a wide card center', () {
      const source = Rect.fromLTWH(0, 0, 40, 40);
      const target = Rect.fromLTWH(200, 0, 240, 80);
      expect(
        BoardConnectionGeometry.bestSideForTarget(
          source,
          target,
          target.center,
        ),
        BoardConnectionSide.west,
      );
    });

    test('bestSideForTarget snaps to the side nearest the drop', () {
      const source = Rect.fromLTWH(0, 0, 40, 40);
      const target = Rect.fromLTWH(200, 0, 80, 80);
      expect(
        BoardConnectionGeometry.bestSideForTarget(
          source,
          target,
          const Offset(240, 4),
        ),
        BoardConnectionSide.north,
      );
    });

    test('snapOnSide anchors on the nearest edge and misses when far', () {
      const rect = Rect.fromLTWH(200, 0, 80, 80);
      final snap = BoardConnectionGeometry.snapOnSide(
        rect,
        const Offset(190, 40),
      );
      expect(snap, isNotNull);
      expect(snap!.side, BoardConnectionSide.west);
      expect(
        snap.anchor,
        BoardConnectionGeometry.anchorPoint(rect, BoardConnectionSide.west),
      );
      expect(
        BoardConnectionGeometry.snapOnSide(rect, const Offset(0, 0)),
        isNull,
      );
    });
    test('pathMidpoint samples curve center', () {
      const from = Offset(0, 50);
      const to = Offset(200, 50);
      final path = BoardConnectionGeometry.connectionPath(
        from,
        to,
        BoardConnectionSide.east,
        BoardConnectionSide.west,
      );
      final mid = BoardConnectionGeometry.pathMidpoint(path);
      expect(mid, isNotNull);
      expect(mid!.dx, closeTo(100, 5));
    });
  });

  test('connection map codec omits default style fields', () {
    final connection = BoardConnectionModel(
      id: 'c1',
      fromItemId: 'a',
      toItemId: 'b',
      fromSide: BoardConnectionSide.east,
      toSide: BoardConnectionSide.west,
    );
    final map = BoardConnectionMapCodec.connectionToMap(connection);
    expect(map.containsKey('color'), isFalse);
    expect(map.containsKey('strokeWidth'), isFalse);

    final styled = BoardConnectionModel(
      id: 'c2',
      fromItemId: 'a',
      toItemId: 'b',
      fromSide: BoardConnectionSide.east,
      toSide: BoardConnectionSide.west,
      colorArgb: 0xFFE53935,
      strokeWidth: 4,
    );
    final styledMap = BoardConnectionMapCodec.connectionToMap(styled);
    expect(styledMap['color'], 0xFFE53935);
    expect(styledMap['strokeWidth'], 4);

    final restored = BoardConnectionMapCodec.connectionFromMap(
      styledMap,
      id: 'c2',
    );
    expect(restored.colorArgb, 0xFFE53935);
    expect(restored.strokeWidth, 4);
  });

  test('updateConnection changes stroke width and color', () {
    final board = ControllerBoard(enablePersistence: false);
    board.syncViewport(const Size(800, 600));
    board.addNote(const Size(800, 600));
    board.addNote(const Size(800, 600), screenTopLeft: const Offset(280, 0));
    final notes = board.notes;
    board.addConnection(
      fromId: notes[0].id,
      fromSide: BoardConnectionSide.east,
      toId: notes[1].id,
      toSide: BoardConnectionSide.west,
    );
    final id = board.connections.single.id;
    board.updateConnection(id, strokeWidth: 6, colorArgb: 0xFF43A047);
    final updated = board.connectionById(id)!;
    expect(updated.strokeWidth, 6);
    expect(updated.colorArgb, 0xFF43A047);
  });

  test('board document roundtrip preserves connections', () {
    final doc = BoardDocumentModel(
      id: 'b1',
      workspaceId: 'ws',
      title: 'Board',
      camera: const BoardGeometryModel(pan: Offset.zero, scale: 1),
      items: [
        BoardNoteModel(
          id: 'n1',
          position: Offset.zero,
          size: const Size(120, 80),
          text: 'a',
        ),
        BoardNoteModel(
          id: 'n2',
          position: const Offset(200, 0),
          size: const Size(120, 80),
          text: 'b',
        ),
      ],
      connections: [
        BoardConnectionModel(
          id: 'c1',
          fromItemId: 'n1',
          toItemId: 'n2',
          fromSide: BoardConnectionSide.east,
          toSide: BoardConnectionSide.west,
        ),
      ],
    );

    final restored = BoardDocumentModel.fromMap(doc.toMap());
    expect(restored.connections, hasLength(1));
    expect(restored.connections.single.fromItemId, 'n1');
    expect(restored.connections.single.toSide, BoardConnectionSide.west);
  });

  test('removeItem drops connections referencing that item', () {
    final board = ControllerBoard(enablePersistence: false);
    board.syncViewport(const Size(800, 600));
    board.addNote(const Size(800, 600));
    board.addNote(const Size(800, 600));
    final notes = board.notes;
    board.addConnection(
      fromId: notes[0].id,
      fromSide: BoardConnectionSide.east,
      toId: notes[1].id,
      toSide: BoardConnectionSide.west,
    );
    expect(board.connections, hasLength(1));

    board.removeItem(notes[0].id);
    expect(board.connections, isEmpty);
  });

  test('drag draft commit over target creates one connection', () {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport, screenTopLeft: Offset.zero);
    board.addNote(viewport, screenTopLeft: const Offset(280, 0));
    final notes = board.notes;
    final targetCenter = notes[1].position + notes[1].size.center(Offset.zero);

    board.beginConnectionDraft(
      fromItemId: notes[0].id,
      fromSide: BoardConnectionSide.east,
      worldStart:
          notes[0].position +
          Offset(notes[0].size.width, notes[0].size.height / 2),
    );
    expect(board.isConnectionDraftActive, isTrue);
    board.updateConnectionDraft(targetCenter);
    board.commitConnectionDraftAt(targetCenter);
    expect(board.isConnectionDraftActive, isFalse);
    expect(board.connections, hasLength(1));
    expect(board.connections.single.fromItemId, notes[0].id);
    expect(board.connections.single.toItemId, notes[1].id);
  });

  test('drag draft just outside a card snaps onto that side', () {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport, screenTopLeft: Offset.zero);
    board.addNote(viewport, screenTopLeft: const Offset(280, 0));
    final notes = board.notes;
    final target = notes[1];
    final aboveTop = target.position + Offset(target.size.width / 2, -12);

    board.beginConnectionDraft(
      fromItemId: notes[0].id,
      fromSide: BoardConnectionSide.east,
      worldStart: notes[0].position,
    );
    board.commitConnectionDraftAt(aboveTop);

    expect(board.connections, hasLength(1));
    expect(board.connections.single.toItemId, target.id);
    expect(board.connections.single.toSide, BoardConnectionSide.north);
    final snap = board.connectionSnapAt(aboveTop, excludeId: notes[0].id);
    expect(snap?.side, BoardConnectionSide.north);
    expect(snap?.anchor.dy, lessThan(target.position.dy));
  });

  test('drag draft commit on empty board cancels', () {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport);
    board.addNote(viewport, screenTopLeft: const Offset(280, 0));
    final notes = board.notes;

    board.beginConnectionDraft(
      fromItemId: notes[0].id,
      fromSide: BoardConnectionSide.east,
      worldStart: Offset.zero,
    );
    board.commitConnectionDraftAt(const Offset(5000, 5000));
    expect(board.connections, isEmpty);
    expect(board.isConnectionDraftActive, isFalse);
  });

  test('connection hit test ignores points inside a card', () {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport, screenTopLeft: Offset.zero);
    board.addNote(viewport, screenTopLeft: const Offset(280, 0));
    final notes = board.notes;
    board.addConnection(
      fromId: notes[0].id,
      fromSide: BoardConnectionSide.east,
      toId: notes[1].id,
      toSide: BoardConnectionSide.west,
    );

    final insideCard = notes[0].position + const Offset(8, 8);
    expect(board.connectionIdAtWorldPoint(insideCard), isNull);
  });

  test('connection hit test yields to visible edge handle anchors', () {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport, screenTopLeft: Offset.zero);
    board.addNote(viewport, screenTopLeft: const Offset(280, 0));
    final notes = board.notes;
    board.addConnection(
      fromId: notes[0].id,
      fromSide: BoardConnectionSide.east,
      toId: notes[1].id,
      toSide: BoardConnectionSide.west,
    );
    board.selectOnly(notes[0].id);

    final fromRect = BoardConnectionGeometry.itemWorldRect(notes[0]);
    final eastAnchor = BoardConnectionGeometry.anchorPoint(
      fromRect,
      BoardConnectionSide.east,
    );
    expect(board.connectionIdAtWorldPoint(eastAnchor), isNull);

    board.clearItemSelection();
    expect(board.connectionIdAtWorldPoint(eastAnchor), isNotNull);
  });

  test('beginItemDrag on a selected card hides handles via draggingItemId', () {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport);
    final id = board.notes.single.id;
    board.pinItem(id);
    board.beginItemDrag(id);
    expect(board.draggingItemId, id);
    expect(board.pinnedItemId, id);
    board.clearItemDrag(id);
    expect(board.draggingItemId, isNull);
  });
}
