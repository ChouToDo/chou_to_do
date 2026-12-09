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
import 'package:chou_to_do_core/model/board/board_assistant_layout.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_note_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const viewport = Size(800, 600);

  test('mixed widgets stagger instead of sharing one row', () {
    final result = arrangeBoardItems(
      items: const [
        BoardArrangeItem(
          id: 'note',
          size: Size(240, 160),
          role: BoardArrangeRole.title,
        ),
        BoardArrangeItem(
          id: 'task',
          size: Size(200, 180),
          role: BoardArrangeRole.body,
        ),
        BoardArrangeItem(
          id: 'image',
          size: Size(160, 120),
          role: BoardArrangeRole.media,
        ),
      ],
      viewport: viewport,
      groupCenter: const Offset(400, 300),
      occupied: const [],
    );

    final note = result.positions['note']!;
    final task = result.positions['task']!;
    final image = result.positions['image']!;
    expect(note.dy == task.dy && task.dy == image.dy, isFalse);

    final grid = BoardGeometryModel.gridFor(viewport);
    for (final position in result.positions.values) {
      expect(position.dx % grid, 0);
      expect(position.dy % grid, 0);
    }

    final rects = [
      Rect.fromLTWH(note.dx, note.dy, 240, 160),
      Rect.fromLTWH(task.dx, task.dy, 200, 180),
      Rect.fromLTWH(image.dx, image.dy, 160, 120),
    ];
    expect(rects[0].overlaps(rects[1]), isFalse);
    expect(rects[0].overlaps(rects[2]), isFalse);
    expect(rects[1].overlaps(rects[2]), isFalse);
  });

  test('close neighbors get an arrow', () {
    final connections = proposeNeighborConnections(
      items: const [
        BoardArrangeItem(
          id: 'a',
          size: Size(100, 80),
          role: BoardArrangeRole.title,
        ),
        BoardArrangeItem(
          id: 'b',
          size: Size(100, 80),
          role: BoardArrangeRole.title,
        ),
      ],
      positions: const {
        'a': Offset(0, 0),
        'b': Offset(140, 0),
      },
      viewport: viewport,
    );
    expect(connections, hasLength(1));
    expect(connections.single.fromId, 'a');
    expect(connections.single.toId, 'b');
  });

  test('a distant pair does not get an arrow', () {
    final connections = proposeNeighborConnections(
      items: const [
        BoardArrangeItem(
          id: 'a',
          size: Size(100, 80),
          role: BoardArrangeRole.title,
        ),
        BoardArrangeItem(
          id: 'b',
          size: Size(100, 80),
          role: BoardArrangeRole.title,
        ),
      ],
      positions: const {
        'a': Offset(0, 0),
        'b': Offset(400, 0),
      },
      viewport: viewport,
    );
    expect(connections, isEmpty);
  });

  test('named groups become separate side-by-side clusters', () {
    final workA = BoardNoteModel(
      id: 'a1',
      position: Offset.zero,
      size: const Size(80, 60),
      text: '',
    )..groupName = 'Work'
      ..groupColorValue = 0xFF4CD7F6;
    final workB = BoardNoteModel(
      id: 'a2',
      position: const Offset(10, 10),
      size: const Size(80, 60),
      text: '',
    )..groupName = 'Work'
      ..groupColorValue = 0xFF4CD7F6;
    final homeA = BoardNoteModel(
      id: 'b1',
      position: const Offset(400, 0),
      size: const Size(80, 60),
      text: '',
    )..groupName = 'Home'
      ..groupColorValue = 0xFF22C55E;
    final homeB = BoardNoteModel(
      id: 'b2',
      position: const Offset(410, 10),
      size: const Size(80, 60),
      text: '',
    )..groupName = 'Home'
      ..groupColorValue = 0xFF22C55E;

    final clusters = partitionBoardItemsByGroup([workA, workB, homeA, homeB]);
    expect(clusters, hasLength(2));

    final result = arrangeBoardItemClusters(
      clusters: [
        for (final cluster in clusters)
          [
            for (final item in cluster)
              BoardArrangeItem(
                id: item.id,
                size: item.size,
                role: BoardArrangeRole.title,
              ),
          ],
      ],
      viewport: viewport,
      groupCenter: const Offset(400, 300),
      occupied: const [],
    );

    double midX(String id) => result.positions[id]!.dx + 40;
    final workMid = (midX('a1') + midX('a2')) / 2;
    final homeMid = (midX('b1') + midX('b2')) / 2;
    expect((workMid - homeMid).abs(), greaterThan(80));
  });

  test('two color swatches are not connected', () {
    final connections = proposeNeighborConnections(
      items: const [
        BoardArrangeItem(
          id: 'c1',
          size: Size(80, 80),
          role: BoardArrangeRole.accent,
        ),
        BoardArrangeItem(
          id: 'c2',
          size: Size(80, 80),
          role: BoardArrangeRole.accent,
        ),
      ],
      positions: const {
        'c1': Offset(0, 0),
        'c2': Offset(140, 0),
      },
      viewport: viewport,
    );
    expect(connections, isEmpty);
  });

  test('an arrow that would cross a card is skipped', () {
    final connections = proposeNeighborConnections(
      items: const [
        BoardArrangeItem(
          id: 'a',
          size: Size(100, 40),
          role: BoardArrangeRole.title,
        ),
        BoardArrangeItem(
          id: 'b',
          size: Size(100, 40),
          role: BoardArrangeRole.title,
        ),
        BoardArrangeItem(
          id: 'blocker',
          size: Size(40, 40),
          role: BoardArrangeRole.media,
        ),
      ],
      positions: const {
        'a': Offset(0, 0),
        'b': Offset(300, 0),
        'blocker': Offset(120, 20),
      },
      viewport: viewport,
    );
    expect(
      connections.any(
        (connection) =>
            (connection.fromId == 'a' && connection.toId == 'b') ||
            (connection.fromId == 'b' && connection.toId == 'a'),
      ),
      isFalse,
    );
  });
}
