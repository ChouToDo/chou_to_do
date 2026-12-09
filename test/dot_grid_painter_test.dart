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

import 'dart:ui' show PictureRecorder;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/widgets/board_widgets/dot_grid_painter.dart';

void main() {
  Canvas _canvas() => Canvas(PictureRecorder());

  test('paint accepts extreme cameras without throwing', () {
    const size = Size(1080, 2400);
    final canvas = _canvas();
    const cases = [
      DotGridPainter(pan: Offset.zero, scale: 1),
      DotGridPainter(
        pan: Offset(-4321.5, 9876.25),
        scale: BoardGeometryModel.minScale,
      ),
      DotGridPainter(pan: Offset(80000, -12000), scale: BoardGeometryModel.maxScale),
      DotGridPainter(pan: Offset(12, 12), scale: 0.001),
      DotGridPainter(pan: Offset.zero, scale: double.nan),
    ];

    for (final painter in cases) {
      painter.paint(canvas, size);
    }
  });

  test('a zoomed-out phone frame stays inside the paint budget', () {
    const size = Size(1080, 2400);
    final canvas = _canvas();
    const warmup = DotGridPainter(
      pan: Offset(-4321.5, 9876.25),
      scale: BoardGeometryModel.minScale,
    );
    warmup.paint(canvas, size);

    final watch = Stopwatch()..start();
    const frames = 12;
    for (var i = 0; i < frames; i++) {
      DotGridPainter(
        pan: Offset(-4000 + i * 23, 9000 - i * 17),
        scale: BoardGeometryModel.minScale,
      ).paint(canvas, size);
    }
    watch.stop();

    expect(
      watch.elapsedMilliseconds,
      lessThan(750),
      reason: '12 zoomed-out frames took ${watch.elapsedMilliseconds}ms',
    );
  });

  test('panning a desktop frame stays inside the paint budget', () {
    const size = Size(1920, 1080);
    final canvas = _canvas();
    const warmup = DotGridPainter(pan: Offset.zero, scale: 1);
    warmup.paint(canvas, size);

    final watch = Stopwatch()..start();
    const frames = 30;
    for (var i = 0; i < frames; i++) {
      DotGridPainter(
        pan: Offset(i * 18.0, i * -11.0),
        scale: 1,
      ).paint(canvas, size);
    }
    watch.stop();

    expect(
      watch.elapsedMilliseconds,
      lessThan(250),
      reason: '30 pan frames took ${watch.elapsedMilliseconds}ms',
    );
  });

  test('zooming a desktop frame stays inside the paint budget', () {
    const size = Size(1920, 1080);
    final canvas = _canvas();
    const warmup = DotGridPainter(pan: Offset(120, -80), scale: 1);
    warmup.paint(canvas, size);

    final watch = Stopwatch()..start();
    const frames = 30;
    for (var i = 0; i < frames; i++) {
      final t = i / (frames - 1);
      DotGridPainter(
        pan: Offset(120 + i * 4.0, -80 - i * 3.0),
        scale: 0.2 + t * 2.0,
      ).paint(canvas, size);
    }
    watch.stop();

    expect(
      watch.elapsedMilliseconds,
      lessThan(250),
      reason: '30 zoom frames took ${watch.elapsedMilliseconds}ms',
    );
  });
}
