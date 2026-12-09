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

import 'package:chou_to_do_core/model/board/board_connection_model.dart';
import 'package:chou_to_do_core/model/board/board_item_model.dart';

/// World-space geometry for board item connections.
class BoardConnectionGeometry {
  BoardConnectionGeometry._();

  static const double defaultStrokeWidth = 2.0;
  static const double hitTestStrokeWidth = 10.0;

  /// Tap target of edge connection handles (matches [BoardConnectionHandles]).
  static const double connectionHandleHitExtent = 28.0;
  static const double arrowLength = 10.0;
  static const double arrowHalfWidth = 5.0;

  /// Dots sit half outside the card; anchors match so lines are not hidden.
  static const double anchorOutset = 4.0;

  /// How far outside a card the free end still jumps onto that card's side.
  static const double sideSnapMargin = 28.0;

  static Rect itemWorldRect(
    BoardItemModel item, {
    Size? liveSize,
    Offset? livePosition,
  }) {
    final size = liveSize ?? item.size;
    final position = livePosition ?? item.position;
    return Rect.fromLTWH(position.dx, position.dy, size.width, size.height);
  }

  static Offset anchorPoint(
    Rect rect,
    BoardConnectionSide side, {
    Offset? hint,
  }) {
    final onEdge = switch (side) {
      BoardConnectionSide.north => Offset(
        hint != null ? hint.dx.clamp(rect.left, rect.right) : rect.center.dx,
        rect.top,
      ),
      BoardConnectionSide.east => Offset(
        rect.right,
        hint != null ? hint.dy.clamp(rect.top, rect.bottom) : rect.center.dy,
      ),
      BoardConnectionSide.south => Offset(
        hint != null ? hint.dx.clamp(rect.left, rect.right) : rect.center.dx,
        rect.bottom,
      ),
      BoardConnectionSide.west => Offset(
        rect.left,
        hint != null ? hint.dy.clamp(rect.top, rect.bottom) : rect.center.dy,
      ),
    };
    return onEdge + _sideNormal(side) * anchorOutset;
  }

  /// Edge normal at [point] that faces back toward [from] (rubber-band free end).
  static BoardConnectionSide sideFacingPoint(Offset from, Offset point) {
    final delta = from - point;
    if (delta.distanceSquared < 1e-6) {
      return BoardConnectionSide.west;
    }
    final u = delta / delta.distance;
    final dx = u.dx.abs();
    final dy = u.dy.abs();
    if (dx > dy) {
      return u.dx > 0 ? BoardConnectionSide.east : BoardConnectionSide.west;
    }
    return u.dy > 0 ? BoardConnectionSide.south : BoardConnectionSide.north;
  }

  static Offset _sideNormal(BoardConnectionSide side) {
    return switch (side) {
      BoardConnectionSide.north => const Offset(0, -1),
      BoardConnectionSide.east => const Offset(1, 0),
      BoardConnectionSide.south => const Offset(0, 1),
      BoardConnectionSide.west => const Offset(-1, 0),
    };
  }

  /// Side of [rect] that [point] is aimed at.
  ///
  /// The card is split along its diagonals, so a wide card's center still
  /// belongs to the left or right side. [tieBreak] wins on that center.
  static BoardConnectionSide sideNearestPoint(
    Rect rect,
    Offset point, {
    BoardConnectionSide? tieBreak,
  }) {
    final halfW = math.max(rect.width / 2, 1);
    final halfH = math.max(rect.height / 2, 1);
    final nx = (point.dx - rect.center.dx) / halfW;
    final ny = (point.dy - rect.center.dy) / halfH;
    if ((nx.abs() - ny.abs()).abs() <= 0.05 && tieBreak != null) {
      return tieBreak;
    }
    if (nx.abs() >= ny.abs()) {
      return nx >= 0 ? BoardConnectionSide.east : BoardConnectionSide.west;
    }
    return ny >= 0 ? BoardConnectionSide.south : BoardConnectionSide.north;
  }

  /// Anchor on the nearest side when [point] is on the card or within [margin].
  static ({BoardConnectionSide side, Offset anchor})? snapOnSide(
    Rect rect,
    Offset point, {
    double margin = sideSnapMargin,
    BoardConnectionSide? tieBreak,
  }) {
    if (!rect.inflate(margin).contains(point)) return null;
    final side = sideNearestPoint(rect, point, tieBreak: tieBreak);
    return (side: side, anchor: anchorPoint(rect, side));
  }

  /// Picks the target edge nearest the drop, so the arrow lands on that side.
  static BoardConnectionSide bestSideForTarget(
    Rect source,
    Rect target,
    Offset dropPoint,
  ) {
    return sideNearestPoint(
      target,
      dropPoint,
      tieBreak: sideFacingPoint(source.center, target.center),
    );
  }

  static BoardConnectionSide sideForAnchorPoint(Rect rect, Offset worldPoint) {
    final center = rect.center;
    final local = worldPoint - center;
    final dx = local.dx.abs();
    final dy = local.dy.abs();
    if (dx > dy) {
      return local.dx > 0 ? BoardConnectionSide.east : BoardConnectionSide.west;
    }
    return local.dy > 0 ? BoardConnectionSide.south : BoardConnectionSide.north;
  }

  static double _controlDistance(Offset from, Offset to) {
    final distance = (to - from).distance;
    if (distance < 1e-3) return 24;
    return math.min(distance * 0.5, math.max(24, distance * 0.4));
  }

  static Path connectionPath(
    Offset from,
    Offset to,
    BoardConnectionSide fromSide,
    BoardConnectionSide toSide,
  ) {
    final controlDist = _controlDistance(from, to);
    final cp1 = from + _sideNormal(fromSide) * controlDist;
    final cp2 = to + _sideNormal(toSide) * controlDist;
    return Path()
      ..moveTo(from.dx, from.dy)
      ..cubicTo(cp1.dx, cp1.dy, cp2.dx, cp2.dy, to.dx, to.dy);
  }

  static Path connectionPathForItems({
    required BoardItemModel fromItem,
    required BoardItemModel toItem,
    required BoardConnectionSide fromSide,
    required BoardConnectionSide toSide,
    Size? fromLiveSize,
    Size? toLiveSize,
    Offset? fromLivePosition,
    Offset? toLivePosition,
  }) {
    final fromRect = itemWorldRect(
      fromItem,
      liveSize: fromLiveSize,
      livePosition: fromLivePosition,
    );
    final toRect = itemWorldRect(
      toItem,
      liveSize: toLiveSize,
      livePosition: toLivePosition,
    );
    final from = anchorPoint(fromRect, fromSide);
    final to = anchorPoint(toRect, toSide);
    return connectionPath(from, to, fromSide, toSide);
  }

  static Offset tangentAtEnd(
    Offset from,
    Offset to,
    BoardConnectionSide fromSide,
    BoardConnectionSide toSide,
  ) {
    final controlDist = _controlDistance(from, to);
    final cp2 = to + _sideNormal(toSide) * controlDist;
    final delta = to - cp2;
    if (delta.distanceSquared < 1e-6) {
      return _sideNormal(toSide) * -1;
    }
    return delta / delta.distance;
  }

  static void paintArrowhead(
    Canvas canvas,
    Offset tip,
    Offset direction,
    Paint paint, {
    double strokeWidth = defaultStrokeWidth,
  }) {
    final scale = strokeWidth / defaultStrokeWidth;
    final arrowLength = BoardConnectionGeometry.arrowLength * scale;
    final arrowHalfWidth = BoardConnectionGeometry.arrowHalfWidth * scale;
    final dir =
        direction.distanceSquared < 1e-6
            ? const Offset(-1, 0)
            : direction / direction.distance;
    final base = tip - dir * arrowLength;
    final perp = Offset(-dir.dy, dir.dx);
    final path =
        Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo(
            base.dx + perp.dx * arrowHalfWidth,
            base.dy + perp.dy * arrowHalfWidth,
          )
          ..lineTo(
            base.dx - perp.dx * arrowHalfWidth,
            base.dy - perp.dy * arrowHalfWidth,
          )
          ..close();
    canvas.drawPath(path, paint..style = PaintingStyle.fill);
  }

  static Offset? pathMidpoint(Path path) {
    for (final metric in path.computeMetrics()) {
      final length = metric.length;
      if (length <= 0) continue;
      return metric.getTangentForOffset(length / 2)?.position;
    }
    return null;
  }

  static double hitStrokeWidthForConnection(double connectionStrokeWidth) {
    return math.max(hitTestStrokeWidth, connectionStrokeWidth + 8);
  }

  static bool hitTestConnection(
    Offset worldPoint,
    Path path, {
    double strokeWorld = hitTestStrokeWidth,
  }) {
    for (final metric in path.computeMetrics()) {
      final length = metric.length;
      if (length <= 0) continue;
      const samples = 96;
      for (var i = 0; i <= samples; i++) {
        final t = length * i / samples;
        final pos = metric.getTangentForOffset(t)?.position;
        if (pos == null) continue;
        if ((pos - worldPoint).distance <= strokeWorld / 2) {
          return true;
        }
      }
    }
    return false;
  }
}
