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

import 'package:flutter/material.dart';

import 'package:chou_to_do_core/model/board/board_calendar_model.dart';
import 'package:chou_to_do_core/model/board/board_color_model.dart';
import 'package:chou_to_do_core/model/board/board_connection_geometry.dart';
import 'package:chou_to_do_core/model/board/board_connection_model.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_item_model.dart';
import 'package:chou_to_do_core/model/board/board_kanban_model.dart';
import 'package:chou_to_do_core/model/board/board_link_model.dart';
import 'package:chou_to_do_core/model/board/board_header_model.dart';
import 'package:chou_to_do_core/model/board/board_note_model.dart';
import 'package:chou_to_do_core/model/board/board_task_model.dart';

enum BoardArrangeRole { title, body, media, accent }

class BoardArrangeItem {
  const BoardArrangeItem({
    required this.id,
    required this.size,
    required this.role,
  });

  final String id;
  final Size size;
  final BoardArrangeRole role;

  bool get isAccent => role == BoardArrangeRole.accent;
}

class BoardArrangeConnection {
  const BoardArrangeConnection({
    required this.fromId,
    required this.toId,
    required this.fromSide,
    required this.toSide,
  });

  final String fromId;
  final String toId;
  final BoardConnectionSide fromSide;
  final BoardConnectionSide toSide;
}

class BoardArrangeResult {
  const BoardArrangeResult({
    required this.positions,
    required this.connections,
  });

  final Map<String, Offset> positions;
  final List<BoardArrangeConnection> connections;
}

BoardArrangeRole boardArrangeRoleFor(BoardItemModel item) {
  if (item is BoardHeaderModel ||
      item is BoardNoteModel ||
      item is BoardLinkModel) {
    return BoardArrangeRole.title;
  }
  if (item is BoardTaskModel ||
      item is BoardKanbanModel ||
      item is BoardCalendarModel) {
    return BoardArrangeRole.body;
  }
  if (item is BoardColorModel) return BoardArrangeRole.accent;
  return BoardArrangeRole.media;
}

/// Staggered group layout around [groupCenter], shifted off [occupied].
BoardArrangeResult arrangeBoardItems({
  required List<BoardArrangeItem> items,
  required Size viewport,
  required Offset groupCenter,
  required List<Rect> occupied,
  bool Function(String a, String b)? alreadyConnected,
}) {
  if (items.isEmpty) {
    return const BoardArrangeResult(positions: {}, connections: []);
  }
  final grid = BoardGeometryModel.gridFor(viewport);
  final relative = _relativePositions(items, viewport, grid);
  var bounds = _boundsOf(items, relative);
  var origin = BoardGeometryModel.snapToGrid(
    Offset(
      groupCenter.dx - bounds.width / 2,
      groupCenter.dy - bounds.height / 2,
    ),
    viewport,
  );

  Map<String, Offset> placedAt(Offset topLeft) {
    final delta = topLeft - bounds.topLeft;
    return {
      for (final entry in relative.entries)
        entry.key: BoardGeometryModel.snapToGrid(entry.value + delta, viewport),
    };
  }

  bool collides(Map<String, Offset> positions) {
    for (final item in items) {
      final position = positions[item.id]!;
      final rect = Rect.fromLTWH(
        position.dx,
        position.dy,
        item.size.width,
        item.size.height,
      );
      for (final other in occupied) {
        if (rect.overlaps(other)) return true;
      }
    }
    return false;
  }

  var positions = placedAt(origin);
  var tries = 0;
  while (collides(positions) && tries < 48) {
    origin = origin.translate(0, grid);
    positions = placedAt(origin);
    tries++;
  }

  final connections = proposeNeighborConnections(
    items: items,
    positions: positions,
    viewport: viewport,
    alreadyConnected: alreadyConnected,
  );
  return BoardArrangeResult(positions: positions, connections: connections);
}

/// Named groups first (stable insertion order), then ungrouped widgets.
List<List<BoardItemModel>> partitionBoardItemsByGroup(
  List<BoardItemModel> items,
) {
  final named = <String, List<BoardItemModel>>{};
  final ungrouped = <BoardItemModel>[];
  for (final item in items) {
    final key = item.groupKey;
    if (key.isEmpty) {
      ungrouped.add(item);
    } else {
      (named[key] ??= []).add(item);
    }
  }
  return [
    ...named.values,
    if (ungrouped.isNotEmpty) ungrouped,
  ];
}

/// Arranges each cluster with [arrangeBoardItems], then places clusters in a
/// row around [groupCenter]. Neighbor arrows stay inside a cluster.
BoardArrangeResult arrangeBoardItemClusters({
  required List<List<BoardArrangeItem>> clusters,
  required Size viewport,
  required Offset groupCenter,
  required List<Rect> occupied,
  bool Function(String a, String b)? alreadyConnected,
}) {
  final nonempty = [
    for (final cluster in clusters)
      if (cluster.isNotEmpty) cluster,
  ];
  if (nonempty.isEmpty) {
    return const BoardArrangeResult(positions: {}, connections: []);
  }
  if (nonempty.length == 1) {
    return arrangeBoardItems(
      items: nonempty.single,
      viewport: viewport,
      groupCenter: groupCenter,
      occupied: occupied,
      alreadyConnected: alreadyConnected,
    );
  }

  final grid = BoardGeometryModel.gridFor(viewport);
  final gap = grid * 4;
  final layouts = <({BoardArrangeResult result, Rect bounds})>[];
  for (final cluster in nonempty) {
    final result = arrangeBoardItems(
      items: cluster,
      viewport: viewport,
      groupCenter: Offset.zero,
      occupied: const [],
      alreadyConnected: alreadyConnected,
    );
    layouts.add((result: result, bounds: _boundsOf(cluster, result.positions)));
  }

  var totalWidth = 0.0;
  var maxHeight = 0.0;
  for (final layout in layouts) {
    totalWidth += layout.bounds.width;
    maxHeight = math.max(maxHeight, layout.bounds.height);
  }
  totalWidth += gap * (layouts.length - 1);

  Map<String, Offset> placedAt(Offset topLeft) {
    final positions = <String, Offset>{};
    var x = topLeft.dx;
    for (final layout in layouts) {
      final dx = x - layout.bounds.left;
      final dy = topLeft.dy - layout.bounds.top;
      for (final entry in layout.result.positions.entries) {
        positions[entry.key] = BoardGeometryModel.snapToGrid(
          entry.value + Offset(dx, dy),
          viewport,
        );
      }
      x += layout.bounds.width + gap;
    }
    return positions;
  }

  var origin = BoardGeometryModel.snapToGrid(
    Offset(
      groupCenter.dx - totalWidth / 2,
      groupCenter.dy - maxHeight / 2,
    ),
    viewport,
  );

  final allItems = [for (final cluster in nonempty) ...cluster];

  bool collides(Map<String, Offset> positions) {
    for (final item in allItems) {
      final position = positions[item.id];
      if (position == null) continue;
      final rect = Rect.fromLTWH(
        position.dx,
        position.dy,
        item.size.width,
        item.size.height,
      );
      for (final other in occupied) {
        if (rect.overlaps(other)) return true;
      }
    }
    return false;
  }

  var positions = placedAt(origin);
  var tries = 0;
  while (collides(positions) && tries < 48) {
    origin = origin.translate(0, grid);
    positions = placedAt(origin);
    tries++;
  }

  return BoardArrangeResult(
    positions: positions,
    connections: [
      for (final layout in layouts) ...layout.result.connections,
    ],
  );
}

List<BoardArrangeConnection> proposeNeighborConnections({
  required List<BoardArrangeItem> items,
  required Map<String, Offset> positions,
  required Size viewport,
  bool Function(String a, String b)? alreadyConnected,
}) {
  if (items.length < 2) return const [];
  final grid = BoardGeometryModel.gridFor(viewport);
  final minGap = grid;
  final maxGap = grid * 8;
  final ordered = [...items]..sort((a, b) {
      final pa = positions[a.id]!;
      final pb = positions[b.id]!;
      final top = pa.dy.compareTo(pb.dy);
      if (top != 0) return top;
      return pa.dx.compareTo(pb.dx);
    });

  Rect rectFor(BoardArrangeItem item) {
    final position = positions[item.id]!;
    return Rect.fromLTWH(
      position.dx,
      position.dy,
      item.size.width,
      item.size.height,
    );
  }

  final out = <BoardArrangeConnection>[];
  for (var i = 0; i < ordered.length - 1; i++) {
    final from = ordered[i];
    final to = ordered[i + 1];
    if (from.isAccent && to.isAccent) continue;
    if (alreadyConnected != null && alreadyConnected(from.id, to.id)) {
      continue;
    }
    final fromRect = rectFor(from);
    final toRect = rectFor(to);
    final sides = _facingSides(fromRect, toRect);
    final gap = _facingGap(fromRect, toRect, sides.from, sides.to);
    if (gap < minGap || gap > maxGap) continue;
    final others = [
      for (final item in items)
        if (item.id != from.id && item.id != to.id) rectFor(item),
    ];
    if (_pathCrossesRects(fromRect, toRect, sides.from, sides.to, others)) {
      continue;
    }
    out.add(
      BoardArrangeConnection(
        fromId: from.id,
        toId: to.id,
        fromSide: sides.from,
        toSide: sides.to,
      ),
    );
  }
  return out;
}

({BoardConnectionSide from, BoardConnectionSide to}) _facingSides(
  Rect from,
  Rect to,
) {
  final delta = to.center - from.center;
  if (delta.dx.abs() >= delta.dy.abs()) {
    if (delta.dx >= 0) {
      return (from: BoardConnectionSide.east, to: BoardConnectionSide.west);
    }
    return (from: BoardConnectionSide.west, to: BoardConnectionSide.east);
  }
  if (delta.dy >= 0) {
    return (from: BoardConnectionSide.south, to: BoardConnectionSide.north);
  }
  return (from: BoardConnectionSide.north, to: BoardConnectionSide.south);
}

double _facingGap(
  Rect from,
  Rect to,
  BoardConnectionSide fromSide,
  BoardConnectionSide toSide,
) {
  if (fromSide == BoardConnectionSide.east &&
      toSide == BoardConnectionSide.west) {
    return to.left - from.right;
  }
  if (fromSide == BoardConnectionSide.west &&
      toSide == BoardConnectionSide.east) {
    return from.left - to.right;
  }
  if (fromSide == BoardConnectionSide.south &&
      toSide == BoardConnectionSide.north) {
    return to.top - from.bottom;
  }
  if (fromSide == BoardConnectionSide.north &&
      toSide == BoardConnectionSide.south) {
    return from.top - to.bottom;
  }
  return (to.center - from.center).distance;
}

bool _pathCrossesRects(
  Rect from,
  Rect to,
  BoardConnectionSide fromSide,
  BoardConnectionSide toSide,
  List<Rect> others,
) {
  if (others.isEmpty) return false;
  final start = BoardConnectionGeometry.anchorPoint(from, fromSide);
  final end = BoardConnectionGeometry.anchorPoint(to, toSide);
  final path = BoardConnectionGeometry.connectionPath(
    start,
    end,
    fromSide,
    toSide,
  );
  for (final metric in path.computeMetrics()) {
    final length = metric.length;
    if (length <= 0) continue;
    const samples = 16;
    for (var i = 1; i < samples; i++) {
      final pos = metric.getTangentForOffset(length * i / samples)?.position;
      if (pos == null) continue;
      for (final rect in others) {
        if (rect.deflate(2).contains(pos)) return true;
      }
    }
  }
  return false;
}

Map<String, Offset> _relativePositions(
  List<BoardArrangeItem> items,
  Size viewport,
  double grid,
) {
  final titles = [
    for (final item in items)
      if (item.role == BoardArrangeRole.title) item,
  ];
  final bodies = [
    for (final item in items)
      if (item.role == BoardArrangeRole.body) item,
  ];
  final media = [
    for (final item in items)
      if (item.role == BoardArrangeRole.media) item,
  ];
  final accents = [
    for (final item in items)
      if (item.role == BoardArrangeRole.accent) item,
  ];

  final gap = grid * 2;
  final stagger = grid;
  final wrapWidth = math.max(viewport.width * 0.9, grid * 16);
  final placer = _RowPlacer(
    gap: gap,
    stagger: stagger,
    wrapWidth: wrapWidth,
  );

  if (titles.isEmpty && bodies.isEmpty && media.isEmpty) {
    for (final accent in accents) {
      placer.place(accent);
    }
    return placer.positions;
  }

  for (final title in titles) {
    placer.place(title);
  }

  var mediaIndex = 0;
  if (bodies.isNotEmpty) {
    placer.newRow(indent: titles.isEmpty ? 0 : stagger);
    for (var i = 0; i < bodies.length; i++) {
      placer.place(bodies[i]);
      if (mediaIndex < media.length) {
        placer.place(media[mediaIndex]);
        mediaIndex++;
      }
    }
  }

  if (mediaIndex < media.length) {
    placer.newRow(indent: titles.isEmpty && bodies.isEmpty ? 0 : stagger);
    for (; mediaIndex < media.length; mediaIndex++) {
      placer.place(media[mediaIndex]);
    }
  }

  if (accents.isNotEmpty) {
    final placed = [
      for (final item in items)
        if (placer.positions.containsKey(item.id)) item,
    ];
    if (placed.isEmpty) {
      for (final accent in accents) {
        placer.place(accent);
      }
    } else {
      final bounds = _boundsOf(placed, placer.positions);
      var x = bounds.right + gap;
      var y = bounds.top - stagger;
      for (var i = 0; i < accents.length; i++) {
        final accent = accents[i];
        placer.positions[accent.id] = Offset(
          x,
          y + (i.isOdd ? stagger : 0),
        );
        x += accent.size.width + gap;
      }
    }
  }

  return placer.positions;
}

Rect _boundsOf(List<BoardArrangeItem> items, Map<String, Offset> positions) {
  var minX = double.infinity;
  var minY = double.infinity;
  var maxX = double.negativeInfinity;
  var maxY = double.negativeInfinity;
  for (final item in items) {
    final position = positions[item.id]!;
    minX = math.min(minX, position.dx);
    minY = math.min(minY, position.dy);
    maxX = math.max(maxX, position.dx + item.size.width);
    maxY = math.max(maxY, position.dy + item.size.height);
  }
  return Rect.fromLTRB(minX, minY, maxX, maxY);
}

class _RowPlacer {
  _RowPlacer({
    required this.gap,
    required this.stagger,
    required this.wrapWidth,
  });

  final double gap;
  final double stagger;
  final double wrapWidth;
  final Map<String, Offset> positions = {};
  double x = 0;
  double y = 0;
  double rowHeight = 0;
  double rowStartX = 0;
  int indexInRow = 0;

  void newRow({double indent = 0}) {
    if (positions.isNotEmpty) {
      y += rowHeight + gap;
    }
    x = indent;
    rowStartX = indent;
    rowHeight = 0;
    indexInRow = 0;
  }

  void place(BoardArrangeItem item) {
    var yOff = indexInRow.isOdd ? stagger : 0.0;
    if (indexInRow > 0 && x + item.size.width > wrapWidth) {
      y += rowHeight + gap;
      x = rowStartX;
      rowHeight = 0;
      indexInRow = 0;
      yOff = 0;
    }
    positions[item.id] = Offset(x, y + yOff);
    rowHeight = math.max(rowHeight, item.size.height + yOff);
    x += item.size.width + gap;
    indexInRow++;
  }
}
