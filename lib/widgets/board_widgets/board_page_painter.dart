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

import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/widgets/board_widgets/dot_grid_painter.dart';

/// Void around a finite page, with the dotted grid clipped to the paper.
class BoardPagePainter extends CustomPainter {
  BoardPagePainter({
    required this.camera,
    required this.page,
    required this.voidColor,
    required this.pageColor,
    required this.borderColor,
  });

  final BoardGeometryModel camera;
  final Rect page;
  final Color voidColor;
  final Color pageColor;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    // Paint the entire viewport with the same board surface color and
    // continuous dot grid so the board visually appears infinite while
    // keeping the underlying pageBounds expansion & camera system unchanged.
    canvas.drawRect(Offset.zero & size, Paint()..color = pageColor);
    if (!camera.scale.isFinite) {
      return;
    }

    DotGridPainter(pan: camera.pan, scale: camera.scale).paint(canvas, size);
  }

  @override
  bool shouldRepaint(BoardPagePainter oldDelegate) {
    return oldDelegate.camera.pan != camera.pan ||
        oldDelegate.camera.scale != camera.scale ||
        oldDelegate.page != page ||
        oldDelegate.voidColor != voidColor ||
        oldDelegate.pageColor != pageColor ||
        oldDelegate.borderColor != borderColor;
  }
}
