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

import 'dart:typed_data';
import 'dart:ui' as ui show Image, ImageShader, PictureRecorder, TileMode;
import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';

class DotGridPainter extends CustomPainter {
  const DotGridPainter({required this.pan, required this.scale});

  static Color get background => CustomColors.boardBackground;
  static Color get dot => CustomColors.text.withValues(alpha: 0.18);

  final Offset pan;
  final double scale;

  /// Skip dots closer than this on screen so zoomed-out boards stay cheap.
  static const double minScreenSpacing = 16;

  static const int _maxFallbackPoints = 6000;

  /// One cached tile. Pan/zoom only scale and translate it — never [toImageSync].
  static const int _tilePx = 64;
  static const double _tileDotStroke = 3.2;

  static final Paint _fillPaint = Paint();
  static final Paint _pointPaint = Paint()
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;

  static ui.Image? _tile;
  static ui.ImageShader? _shader;
  static int _tileColor = 0;

  static Float32List _points = Float32List(0);
  static double _cachedSpacing = -1;
  static int _cachedColumns = 0;
  static int _cachedRows = 0;

  @override
  void paint(Canvas canvas, Size size) {
    if (!scale.isFinite || scale <= 0 || size.isEmpty) return;

    final spacing = BoardGeometryModel.gridFor(size) * scale;
    if (!spacing.isFinite || spacing <= 0) return;

    var drawSpacing = spacing;
    if (drawSpacing < minScreenSpacing) {
      drawSpacing *= (minScreenSpacing / drawSpacing).ceilToDouble();
    }
    drawSpacing = drawSpacing.roundToDouble();
    if (drawSpacing < 2) return;

    final color = dot;
    final originX = _positiveMod(pan.dx, drawSpacing);
    final originY = _positiveMod(pan.dy, drawSpacing);

    canvas.save();
    canvas.translate(originX, originY);
    if (_ensureTile(color)) {
      final tileScale = drawSpacing / _tilePx;
      canvas.scale(tileScale);
      _fillPaint.shader = _shader;
      canvas.drawRect(
        Rect.fromLTWH(
          -_tilePx.toDouble(),
          -_tilePx.toDouble(),
          (size.width + drawSpacing * 2) / tileScale,
          (size.height + drawSpacing * 2) / tileScale,
        ),
        _fillPaint,
      );
    } else {
      _fillPaint.shader = null;
      final diameter = BoardGeometryModel.fit(2.5 * scale, 1.6, 3.6);
      _paintFallbackPoints(
        canvas,
        size: size,
        spacing: drawSpacing,
        diameter: diameter,
        color: color,
      );
    }
    canvas.restore();
  }

  static bool _ensureTile(Color color) {
    final colorValue = color.toARGB32();
    if (_shader != null && _tile != null && colorValue == _tileColor) {
      return true;
    }
    _shader?.dispose();
    _shader = null;
    _tile?.dispose();
    _tile = null;

    try {
      final recorder = ui.PictureRecorder();
      final tileCanvas = Canvas(recorder);
      _pointPaint
        ..color = color
        ..strokeWidth = _tileDotStroke;
      tileCanvas.drawPoints(
        PointMode.points,
        const [Offset(_tileDotStroke, _tileDotStroke)],
        _pointPaint,
      );
      final picture = recorder.endRecording();
      final image = picture.toImageSync(_tilePx, _tilePx);
      picture.dispose();
      _tile = image;
      _shader = ui.ImageShader(
        image,
        ui.TileMode.repeated,
        ui.TileMode.repeated,
        Matrix4.identity().storage,
      );
      _tileColor = colorValue;
      return true;
    } catch (_) {
      return false;
    }
  }

  static void _paintFallbackPoints(
    Canvas canvas, {
    required Size size,
    required double spacing,
    required double diameter,
    required Color color,
  }) {
    var drawSpacing = spacing;
    var columns = (size.width / drawSpacing).ceil() + 1;
    var rows = (size.height / drawSpacing).ceil() + 1;
    var count = columns * rows;
    if (count > _maxFallbackPoints && columns > 0 && rows > 0) {
      final factor = (count / _maxFallbackPoints).ceilToDouble();
      drawSpacing *= factor;
      columns = (size.width / drawSpacing).ceil() + 1;
      rows = (size.height / drawSpacing).ceil() + 1;
      count = columns * rows;
    }
    if (columns <= 0 || rows <= 0) return;

    _ensureLattice(
      columns: columns,
      rows: rows,
      spacing: drawSpacing,
      count: count,
    );
    _pointPaint
      ..color = color
      ..strokeWidth = diameter;
    canvas.drawRawPoints(
      PointMode.points,
      Float32List.sublistView(_points, 0, count * 2),
      _pointPaint,
    );
  }

  static void _ensureLattice({
    required int columns,
    required int rows,
    required double spacing,
    required int count,
  }) {
    if (columns == _cachedColumns &&
        rows == _cachedRows &&
        spacing == _cachedSpacing &&
        _points.length >= count * 2) {
      return;
    }
    _cachedColumns = columns;
    _cachedRows = rows;
    _cachedSpacing = spacing;
    final needed = count * 2;
    if (_points.length < needed) {
      _points = Float32List(needed);
    }
    var index = 0;
    for (var row = 0; row < rows; row++) {
      final y = row * spacing;
      for (var column = 0; column < columns; column++) {
        _points[index++] = column * spacing;
        _points[index++] = y;
      }
    }
  }

  @override
  bool shouldRepaint(DotGridPainter oldDelegate) {
    return oldDelegate.pan != pan || oldDelegate.scale != scale;
  }
}

double _positiveMod(double value, double modulus) {
  if (modulus == 0) return 0;
  final result = value % modulus;
  return result < 0 ? result + modulus : result;
}
