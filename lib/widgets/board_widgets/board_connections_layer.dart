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
import 'package:flutter/rendering.dart';

import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:chou_to_do_core/model/board/board_connection_geometry.dart';
import 'package:chou_to_do_core/model/board/board_connection_model.dart';
import 'package:chou_to_do_core/model/board/board_item_model.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';

/// Milanote-style edge dots: drag to another card to connect.
class BoardConnectionHandles extends StatelessWidget {
  const BoardConnectionHandles({
    super.key,
    required this.item,
    required this.controller,
    required this.liveSize,
    required this.contentOffset,
    required this.onHandlePointerDown,
  });

  final BoardItemModel item;
  final ControllerBoard controller;
  final Size liveSize;
  final Offset contentOffset;
  final void Function(PointerDownEvent event, BoardConnectionSide side)
  onHandlePointerDown;

  static const double dotRadius = 8.0;
  static double get hitExtent => BoardConnectionGeometry.connectionHandleHitExtent;

  @override
  Widget build(BuildContext context) {
    final size = liveSize;
    final offset = contentOffset;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final side in BoardConnectionSide.values)
          _ConnectionHandleDot(
            key: ValueKey('connection-handle-${item.id}-${side.name}'),
            center: _anchorCenter(offset, size, side),
            highlighted:
                controller.isConnectionDraftActive &&
                controller.connectionDraftFromId == item.id &&
                controller.connectionDraftFromSide == side,
            onPointerDown: (event) => onHandlePointerDown(event, side),
          ),
      ],
    );
  }

  static Offset _anchorCenter(
    Offset contentOffset,
    Size size,
    BoardConnectionSide side,
  ) {
    final rect = Rect.fromLTWH(
      contentOffset.dx,
      contentOffset.dy,
      size.width,
      size.height,
    );
    return BoardConnectionGeometry.anchorPoint(rect, side);
  }
}

class _ConnectionHandleDot extends StatelessWidget {
  const _ConnectionHandleDot({
    super.key,
    required this.center,
    required this.onPointerDown,
    this.highlighted = false,
  });

  final Offset center;
  final void Function(PointerDownEvent event) onPointerDown;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final hit = BoardConnectionGeometry.connectionHandleHitExtent;
    const visual = BoardConnectionHandles.dotRadius;
    return Positioned(
      left: center.dx - hit / 2,
      top: center.dy - hit / 2,
      width: hit,
      height: hit,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: onPointerDown,
        child: MouseRegion(
          cursor: SystemMouseCursors.grab,
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color:
                    highlighted
                        ? BoardItemWidget.selectedBorderColor
                        : Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                  color: BoardItemWidget.selectedBorderColor,
                  width: highlighted ? 2 : 1.5,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x22000000),
                    blurRadius: 2,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
              child: SizedBox(width: visual * 2, height: visual * 2),
            ),
          ),
        ),
      ),
    );
  }
}

/// Committed connection arrows drawn under item cards (world space).
class BoardConnectionsLayer extends StatelessWidget {
  const BoardConnectionsLayer({
    super.key,
    required this.controller,
    required this.liveSizes,
  });

  final ControllerBoard controller;
  final Map<String, Size> liveSizes;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([controller, controller.liveDragPositions]),
      builder: (context, _) {
        return RepaintBoundary(
          child: CustomPaint(
            painter: _BoardConnectionsPainter(
              connections: controller.connections,
              selectedId: controller.selectedConnectionId,
              itemById: controller.itemById,
              liveSizes: liveSizes,
              livePositions: controller.liveDragPositions.value,
            ),
            child: const SizedBox.expand(),
          ),
        );
      },
    );
  }
}

class _BoardConnectionsPainter extends CustomPainter {
  _BoardConnectionsPainter({
    required this.connections,
    required this.selectedId,
    required this.itemById,
    required this.liveSizes,
    required this.livePositions,
  });

  final List<BoardConnectionModel> connections;
  final String? selectedId;
  final BoardItemModel? Function(String id) itemById;
  final Map<String, Size> liveSizes;
  final Map<String, Offset> livePositions;

  @override
  void paint(Canvas canvas, Size size) {
    for (final connection in connections) {
      final from = itemById(connection.fromItemId);
      final to = itemById(connection.toItemId);
      if (from == null || to == null) continue;

      final fromRect = BoardConnectionGeometry.itemWorldRect(
        from,
        liveSize: liveSizes[from.id],
        livePosition: livePositions[from.id],
      );
      final toRect = BoardConnectionGeometry.itemWorldRect(
        to,
        liveSize: liveSizes[to.id],
        livePosition: livePositions[to.id],
      );
      final fromPoint = BoardConnectionGeometry.anchorPoint(
        fromRect,
        connection.fromSide,
      );
      final toPoint = BoardConnectionGeometry.anchorPoint(
        toRect,
        connection.toSide,
      );
      final path = BoardConnectionGeometry.connectionPath(
        fromPoint,
        toPoint,
        connection.fromSide,
        connection.toSide,
      );

      final selected = connection.id == selectedId;
      final strokeWidth = connection.effectiveStrokeWidth;

      if (selected) {
        final haloPaint =
            Paint()
              ..color = BoardItemWidget.selectedBorderColor.withValues(
                alpha: 0.35,
              )
              ..style = PaintingStyle.stroke
              ..strokeWidth = strokeWidth + 6
              ..strokeCap = StrokeCap.round;
        canvas.drawPath(path, haloPaint);
      }

      final strokePaint =
          Paint()
            ..color = connection.displayColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeWidth
            ..strokeCap = StrokeCap.round;

      canvas.drawPath(path, strokePaint);

      final direction = BoardConnectionGeometry.tangentAtEnd(
        fromPoint,
        toPoint,
        connection.fromSide,
        connection.toSide,
      );
      BoardConnectionGeometry.paintArrowhead(
        canvas,
        toPoint,
        direction,
        strokePaint,
        strokeWidth: strokeWidth,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BoardConnectionsPainter oldDelegate) {
    return oldDelegate.connections != connections ||
        oldDelegate.selectedId != selectedId ||
        oldDelegate.liveSizes != liveSizes ||
        oldDelegate.livePositions != livePositions;
  }
}

/// Rubber-band preview and pointer capture while dragging from an edge handle.
class BoardConnectionDraftLayer extends StatelessWidget {
  const BoardConnectionDraftLayer({
    super.key,
    required this.controller,
    required this.liveSizes,
  });

  final ControllerBoard controller;
  final Map<String, Size> liveSizes;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.isConnectionDraftActive) {
          return const SizedBox.shrink();
        }
        return Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _BoardConnectionDraftPainter(
                controller: controller,
                liveSizes: liveSizes,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        );
      },
    );
  }
}

class _BoardConnectionDraftPainter extends CustomPainter {
  _BoardConnectionDraftPainter({
    required this.controller,
    required this.liveSizes,
  });

  final ControllerBoard controller;
  final Map<String, Size> liveSizes;

  @override
  void paint(Canvas canvas, Size size) {
    final fromId = controller.connectionDraftFromId;
    final fromSide = controller.connectionDraftFromSide;
    final end = controller.connectionDraftWorldEnd;
    if (fromId == null || fromSide == null || end == null) return;

    final fromItem = controller.itemById(fromId);
    if (fromItem == null) return;

    final fromRect = BoardConnectionGeometry.itemWorldRect(
      fromItem,
      liveSize: liveSizes[fromId],
      livePosition: controller.liveDragPositions.value[fromId],
    );
    final fromPoint = BoardConnectionGeometry.anchorPoint(fromRect, fromSide);

    final snap = controller.connectionSnapAt(
      end,
      excludeId: fromId,
      liveSizes: liveSizes,
      sourceRect: fromRect,
    );
    final Offset toPoint;
    final BoardConnectionSide toSide;
    if (snap != null) {
      toPoint = snap.anchor;
      toSide = snap.side;
    } else {
      toPoint = end;
      toSide = BoardConnectionGeometry.sideFacingPoint(fromPoint, end);
    }

    final path = BoardConnectionGeometry.connectionPath(
      fromPoint,
      toPoint,
      fromSide,
      toSide,
    );

    final paint =
        Paint()
          ..color = BoardItemWidget.selectedBorderColor.withValues(alpha: 0.9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = BoardConnectionGeometry.defaultStrokeWidth
          ..strokeCap = StrokeCap.round;

    canvas.drawPath(path, paint);

    if (snap != null) {
      canvas.drawCircle(toPoint, 5, Paint()..color = Colors.white);
      canvas.drawCircle(
        toPoint,
        5,
        Paint()
          ..color = BoardItemWidget.selectedBorderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    final direction = BoardConnectionGeometry.tangentAtEnd(
      fromPoint,
      toPoint,
      fromSide,
      toSide,
    );
    BoardConnectionGeometry.paintArrowhead(canvas, toPoint, direction, paint);
  }

  @override
  bool shouldRepaint(covariant _BoardConnectionDraftPainter oldDelegate) =>
      true;
}

/// Captures taps on visible connection strokes without blocking item hits.
class BoardConnectionSelectLayer extends StatelessWidget {
  const BoardConnectionSelectLayer({
    super.key,
    required this.controller,
    required this.liveSizes,
  });

  final ControllerBoard controller;
  final Map<String, Size> liveSizes;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return _ConnectionSelectHitBox(
          controller: controller,
          liveSizes: liveSizes,
        );
      },
    );
  }
}

class _ConnectionSelectHitBox extends LeafRenderObjectWidget {
  const _ConnectionSelectHitBox({
    required this.controller,
    required this.liveSizes,
  });

  final ControllerBoard controller;
  final Map<String, Size> liveSizes;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderConnectionSelectHitBox(
      controller: controller,
      liveSizes: liveSizes,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderConnectionSelectHitBox renderObject,
  ) {
    renderObject
      ..controller = controller
      ..liveSizes = liveSizes;
  }
}

/// Full-size overlay that only claims a hit when the pointer is on a stroke.
class _RenderConnectionSelectHitBox extends RenderBox {
  _RenderConnectionSelectHitBox({
    required ControllerBoard controller,
    required Map<String, Size> liveSizes,
  }) : _controller = controller,
       _liveSizes = liveSizes;

  ControllerBoard _controller;
  Map<String, Size> _liveSizes;

  set controller(ControllerBoard value) {
    if (_controller == value) return;
    _controller = value;
  }

  set liveSizes(Map<String, Size> value) {
    _liveSizes = value;
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_controller.isConnectionDraftActive) return false;
    final hitId = _controller.connectionIdAtWorldPoint(
      position,
      liveSizes: _liveSizes,
    );
    if (hitId == null) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  @override
  void handleEvent(PointerEvent event, covariant HitTestEntry entry) {
    if (event is! PointerDownEvent) return;
    if (_controller.isConnectionDraftActive) return;
    final hitId = _controller.connectionIdAtWorldPoint(
      event.localPosition,
      liveSizes: _liveSizes,
    );
    if (hitId != null) {
      _controller.selectConnection(hitId);
    }
  }
}
