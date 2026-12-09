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
import 'dart:ui';

import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_item_model.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_widget_bar.dart';

/// Result of fitting board content for a workspace card screenshot.
class WorkspaceThumbnailFrame {
  const WorkspaceThumbnailFrame({
    required this.camera,
    required this.cropRect,
    required this.pixelRatio,
  });

  final BoardGeometryModel camera;
  /// Crop region in logical pixels (matches [RenderRepaintBoundary] coords).
  final Rect cropRect;
  final double pixelRatio;
}

/// FigJam-style thumbnail framing: trim outliers, fit ~90% of widgets, card aspect.
class WorkspaceThumbnailFraming {
  WorkspaceThumbnailFraming._();

  static const double minThumbnailScale = 0.05;
  static const double maxThumbnailScale = 2.5;
  /// Home card preview strip width : height (landscape).
  static const double previewAspectWidthOverHeight = 2.2;
  static const double outlierTrimFraction = 0.10;
  static const double paddingFraction = 0.10;

  /// Bounding box around the main cluster (drops farthest ~10% of items).
  static Rect robustWorldBounds(List<BoardItemModel> items) {
    if (items.isEmpty) return Rect.zero;

    final centers = <Offset>[];
    for (final item in items) {
      centers.add(
        item.position +
            Offset(item.size.width / 2, item.size.height / 2),
      );
    }

    final median = Offset(
      _median(centers.map((o) => o.dx).toList()),
      _median(centers.map((o) => o.dy).toList()),
    );

    final ranked = items.toList()
      ..sort((a, b) {
        final ca =
            a.position + Offset(a.size.width / 2, a.size.height / 2);
        final cb =
            b.position + Offset(b.size.width / 2, b.size.height / 2);
        final da = (ca - median).distanceSquared;
        final db = (cb - median).distanceSquared;
        return da.compareTo(db);
      });

    final dropCount = math.min(
      (items.length * outlierTrimFraction).round(),
      items.length - 1,
    );
    final kept = ranked.take(items.length - dropCount).toList();

    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = double.negativeInfinity;
    var maxY = double.negativeInfinity;
    for (final item in kept) {
      final l = item.position.dx;
      final t = item.position.dy;
      final r = l + item.size.width;
      final b = t + item.size.height;
      if (l < minX) minX = l;
      if (t < minY) minY = t;
      if (r > maxX) maxX = r;
      if (b > maxY) maxY = b;
    }

    final w = maxX - minX;
    final h = maxY - minY;
    final padX = w * paddingFraction;
    final padY = h * paddingFraction;
    return Rect.fromLTRB(
      minX - padX,
      minY - padY,
      maxX + padX,
      maxY + padY,
    );
  }

  static double _median(List<double> values) {
    if (values.isEmpty) return 0;
    final sorted = List<double>.from(values)..sort();
    final mid = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[mid];
    return (sorted[mid - 1] + sorted[mid]) / 2;
  }

  /// Card-aspect region inside the canvas (excludes the left widget bar).
  static Rect cropRectForWindow(Size windowViewport) {
    final canvasLeft = BoardWidgetBar.width;
    final canvasW = math.max(1.0, windowViewport.width - canvasLeft);
    final canvasH = math.max(1.0, windowViewport.height);

    var fitW = canvasW;
    var fitH = fitW / previewAspectWidthOverHeight;
    if (fitH > canvasH) {
      fitH = canvasH;
      fitW = fitH * previewAspectWidthOverHeight;
    }

    final left = canvasLeft + (canvasW - fitW) / 2;
    final top = (canvasH - fitH) / 2;
    return Rect.fromLTWH(left, top, fitW, fitH);
  }

  static WorkspaceThumbnailFrame frameForThumbnail({
    required List<BoardItemModel> items,
    required Size windowViewport,
    double pixelRatio = 2.0,
  }) {
    final crop = cropRectForWindow(windowViewport);
    if (items.isEmpty) {
      return WorkspaceThumbnailFrame(
        camera: const BoardGeometryModel(pan: Offset.zero, scale: 1),
        cropRect: crop,
        pixelRatio: pixelRatio,
      );
    }

    final bounds = robustWorldBounds(items);
    final worldW = bounds.width;
    final worldH = bounds.height;
    if (worldW <= 0 || worldH <= 0) {
      return WorkspaceThumbnailFrame(
        camera: const BoardGeometryModel(pan: Offset.zero, scale: 1),
        cropRect: crop,
        pixelRatio: pixelRatio,
      );
    }

    var scale = math.min(crop.width / worldW, crop.height / worldH);
    scale = scale.clamp(minThumbnailScale, maxThumbnailScale);

    final panX =
        crop.left + (crop.width - worldW * scale) / 2 - bounds.left * scale;
    final panY =
        crop.top + (crop.height - worldH * scale) / 2 - bounds.top * scale;

    return WorkspaceThumbnailFrame(
      camera: BoardGeometryModel(pan: Offset(panX, panY), scale: scale),
      cropRect: crop,
      pixelRatio: pixelRatio,
    );
  }
}