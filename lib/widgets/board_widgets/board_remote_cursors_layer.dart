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

import 'package:chou_to_do_core/repository/board_live_sync.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';

class BoardRemoteCursorsLayer extends StatelessWidget {
  const BoardRemoteCursorsLayer({
    super.key,
    required this.cursors,
    required this.worldToScreen,
  });

  final List<BoardLiveCursor> cursors;
  final Offset Function(Offset world) worldToScreen;

  @override
  Widget build(BuildContext context) {
    if (cursors.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          for (final cursor in cursors)
            _RemoteCursorMark(
              key: ValueKey('remote-cursor-${cursor.uid}'),
              cursor: cursor,
              screen: worldToScreen(Offset(cursor.x, cursor.y)),
            ),
        ],
      ),
    );
  }
}

class _RemoteCursorMark extends StatelessWidget {
  const _RemoteCursorMark({
    super.key,
    required this.cursor,
    required this.screen,
  });

  final BoardLiveCursor cursor;
  final Offset screen;

  @override
  Widget build(BuildContext context) {
    final color = _liveCursorColor(cursor.uid);
    return Positioned(
      left: screen.dx,
      top: screen.dy,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CustomPaint(
            size: const Size(14, 20),
            painter: _CursorArrowPainter(color),
          ),
          Transform.translate(
            offset: const Offset(10, -4),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  cursor.displayName,
                  style: TextStyle(
                    color: CustomColors.background,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Color _liveCursorColor(String uid) {
  final hsl = HSLColor.fromColor(CustomColors.signature);
  final shifted = (hsl.hue + (uid.hashCode.abs() % 360)) % 360.0;
  return hsl.withHue(shifted).toColor();
}

class _CursorArrowPainter extends CustomPainter {
  const _CursorArrowPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(0, size.height)
      ..lineTo(size.width * 0.38, size.height * 0.72)
      ..lineTo(size.width, size.height * 0.78)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..color = CustomColors.background
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _CursorArrowPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
