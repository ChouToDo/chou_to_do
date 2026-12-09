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

import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_item_model.dart';

/// Milanote-style finite page: visible edges, pan/zoom stay on the paper,
/// and the paper grows when widgets need more room.
class BoardPageGeometry {
  BoardPageGeometry._();

  static const double minPageWidth = 2400;
  static const double minPageHeight = 1800;
  static const double defaultPageViewportFactor = 2.5;
  static const double overscrollFraction = 0.20;
  static const int paddingGridCells = 8;

  /// Matches [BoardWidgetBar.width] so pan clamp accounts for the palette.
  static const double widgetBarWidth = 80;

  static Size defaultPageSizeFor(Size viewport) {
    final hasViewport = viewport.width > 0 && viewport.height > 0;
    final w = hasViewport
        ? viewport.width * defaultPageViewportFactor
        : minPageWidth;
    final h = hasViewport
        ? viewport.height * defaultPageViewportFactor
        : minPageHeight;
    return Size(
      math.max(w, minPageWidth),
      math.max(h, minPageHeight),
    );
  }

  static Rect defaultPageBounds([Size viewport = Size.zero]) {
    final size = defaultPageSizeFor(viewport);
    return Rect.fromLTWH(0, 0, size.width, size.height);
  }

  static double paddingFor(Size viewport) {
    final size = viewport.width > 0 && viewport.height > 0
        ? viewport
        : BoardGeometryModel.referenceViewport;
    return BoardGeometryModel.gridFor(size) * paddingGridCells;
  }

  static Rect itemRect(BoardItemModel item) {
    return Rect.fromLTWH(
      item.position.dx,
      item.position.dy,
      item.size.width,
      item.size.height,
    );
  }

  static Rect itemUnionBounds(Iterable<BoardItemModel> items) {
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = double.negativeInfinity;
    var maxY = double.negativeInfinity;
    var any = false;
    for (final item in items) {
      any = true;
      final left = item.position.dx;
      final top = item.position.dy;
      final right = left + item.size.width;
      final bottom = top + item.size.height;
      if (left < minX) minX = left;
      if (top < minY) minY = top;
      if (right > maxX) maxX = right;
      if (bottom > maxY) maxY = bottom;
    }
    if (!any || !minX.isFinite || !maxX.isFinite) return Rect.zero;
    return Rect.fromLTRB(minX, minY, maxX, maxY);
  }

  /// Expand [page] so it covers [item] plus [padding]. Never shrinks.
  static Rect growPageToFit(Rect page, Rect item, double padding) {
    final needed = padding == 0 ? item : item.inflate(padding);
    if (_pageCovers(page, needed)) return page;
    return Rect.fromLTRB(
      math.min(page.left, needed.left),
      math.min(page.top, needed.top),
      math.max(page.right, needed.right),
      math.max(page.bottom, needed.bottom),
    );
  }

  static bool _pageCovers(Rect page, Rect inner) {
    return page.left <= inner.left &&
        page.top <= inner.top &&
        page.right >= inner.right &&
        page.bottom >= inner.bottom;
  }

  /// Build a page from an optional saved rect and every item (no outlier trim).
  static Rect resolvePage({
    required Rect? saved,
    required Iterable<BoardItemModel> items,
    required Size viewport,
  }) {
    final defaultPage = defaultPageBounds(viewport);
    final padding = paddingFor(viewport);
    final union = itemUnionBounds(items);
    var page = saved != null && saved.width > 0 && saved.height > 0
        ? saved
        : (union.isEmpty ? defaultPage : union.inflate(padding));
    if (!union.isEmpty) {
      page = growPageToFit(page, union, padding);
    }
    if (page.width < defaultPage.width || page.height < defaultPage.height) {
      page = Rect.fromLTWH(
        page.left,
        page.top,
        math.max(page.width, defaultPage.width),
        math.max(page.height, defaultPage.height),
      );
    }
    return page;
  }

  static double _canvasWidth(Size viewport, double canvasLeft) {
    return math.max(1.0, viewport.width - canvasLeft);
  }

  static double _canvasHeight(Size viewport, double canvasBottom) {
    return math.max(1.0, viewport.height - canvasBottom);
  }

  static double minScaleForPage({
    required Size viewport,
    required Rect page,
    double canvasLeft = widgetBarWidth,
    double canvasBottom = 0,
  }) {
    final pageW = page.width <= 0 ? minPageWidth : page.width;
    final pageH = page.height <= 0 ? minPageHeight : page.height;
    final canvasW = _canvasWidth(viewport, canvasLeft);
    final canvasH = _canvasHeight(viewport, canvasBottom);
    final usable = 1 - overscrollFraction;
    final fitX = canvasW * usable / pageW;
    final fitY = canvasH * usable / pageH;
    final fitted = math.min(fitX, fitY);
    return BoardGeometryModel.fit(
      fitted,
      BoardGeometryModel.minScale,
      BoardGeometryModel.maxScale,
    );
  }

  /// Whether any widget extends past the stored page (unreachable by pan).
  static bool anyItemOutsidePage(
    Rect page,
    Iterable<BoardItemModel> items,
  ) {
    for (final item in items) {
      if (!_pageCovers(page, itemRect(item))) return true;
    }
    return false;
  }

  /// Frames every widget on screen (full union, no outlier trim).
  static BoardGeometryModel cameraFittingContent({
    required Iterable<BoardItemModel> items,
    required Size viewport,
    double canvasLeft = widgetBarWidth,
    double canvasBottom = 0,
    double paddingFraction = 0.12,
  }) {
    final union = itemUnionBounds(items);
    if (union.isEmpty) {
      return cameraFittingPage(
        viewport: viewport,
        page: defaultPageBounds(viewport),
        canvasLeft: canvasLeft,
        canvasBottom: canvasBottom,
      );
    }

    final gridPad = paddingFor(viewport);
    final padX = math.max(union.width * paddingFraction, gridPad);
    final padY = math.max(union.height * paddingFraction, gridPad);
    final bounds = Rect.fromLTRB(
      union.left - padX,
      union.top - padY,
      union.right + padX,
      union.bottom + padY,
    );
    final worldW = bounds.width;
    final worldH = bounds.height;
    final canvasW = _canvasWidth(viewport, canvasLeft);
    final canvasH = _canvasHeight(viewport, canvasBottom);
    final usable = 1 - overscrollFraction;
    var scale = math.min(canvasW * usable / worldW, canvasH * usable / worldH);
    scale = BoardGeometryModel.fit(
      scale,
      BoardGeometryModel.minScale,
      BoardGeometryModel.maxScale,
    );
    final panX =
        canvasLeft + (canvasW - worldW * scale) / 2 - bounds.left * scale;
    final panY = (canvasH - worldH * scale) / 2 - bounds.top * scale;
    return BoardGeometryModel(pan: Offset(panX, panY), scale: scale);
  }

  static bool widgetsNeedCameraRecovery({
    required BoardGeometryModel camera,
    required Size viewport,
    required Rect page,
    required Iterable<BoardItemModel> items,
  }) {
    final list = items.toList();
    if (list.isEmpty) return false;
    if (anyItemOutsidePage(page, list)) return true;
    if (!cameraShowsAnyItem(
      camera: camera,
      viewport: viewport,
      items: list,
    )) {
      return true;
    }
    return false;
  }

  static BoardGeometryModel cameraFittingPage({
    required Size viewport,
    required Rect page,
    double canvasLeft = widgetBarWidth,
    double canvasBottom = 0,
  }) {
    final scale = minScaleForPage(
      viewport: viewport,
      page: page,
      canvasLeft: canvasLeft,
      canvasBottom: canvasBottom,
    );
    final canvasW = _canvasWidth(viewport, canvasLeft);
    final canvasH = _canvasHeight(viewport, canvasBottom);
    final panX =
        canvasLeft + (canvasW - page.width * scale) / 2 - page.left * scale;
    final panY = (canvasH - page.height * scale) / 2 - page.top * scale;
    return BoardGeometryModel(pan: Offset(panX, panY), scale: scale);
  }

  /// Keeps [camera] on [page]: zoom-out floor plus pan limits with void margin.
  static BoardGeometryModel clampToPage({
    required BoardGeometryModel camera,
    required Size viewport,
    required Rect page,
    double canvasLeft = widgetBarWidth,
    double canvasBottom = 0,
  }) {
    if (page.width <= 0 || page.height <= 0) return camera;
    final canvasW = _canvasWidth(viewport, canvasLeft);
    final canvasH = _canvasHeight(viewport, canvasBottom);
    final minScale = minScaleForPage(
      viewport: viewport,
      page: page,
      canvasLeft: canvasLeft,
      canvasBottom: canvasBottom,
    );

    var result = camera;
    if (result.scale < minScale) {
      final focal = Offset(canvasLeft + canvasW / 2, canvasH / 2);
      result = result.zoomAround(
        previousFocal: focal,
        nextFocal: focal,
        nextScale: minScale,
      );
    }

    final scale = result.scale;
    final overscrollX = canvasW * overscrollFraction;
    final overscrollY = canvasH * overscrollFraction;
    final pageScreenW = page.width * scale;
    final pageScreenH = page.height * scale;

    final double panX;
    if (pageScreenW <= canvasW) {
      panX = canvasLeft + (canvasW - pageScreenW) / 2 - page.left * scale;
    } else {
      final minPanX = viewport.width - overscrollX - page.right * scale;
      final maxPanX = canvasLeft + overscrollX - page.left * scale;
      panX = BoardGeometryModel.fit(result.pan.dx, minPanX, maxPanX);
    }

    final double panY;
    if (pageScreenH <= canvasH) {
      panY = (canvasH - pageScreenH) / 2 - page.top * scale;
    } else {
      final minPanY = canvasH - overscrollY - page.bottom * scale;
      final maxPanY = overscrollY - page.top * scale;
      panY = BoardGeometryModel.fit(result.pan.dy, minPanY, maxPanY);
    }

    if (panX == result.pan.dx &&
        panY == result.pan.dy &&
        scale == camera.scale) {
      return result;
    }
    return BoardGeometryModel(pan: Offset(panX, panY), scale: scale);
  }

  static bool cameraShowsPage({
    required BoardGeometryModel camera,
    required Size viewport,
    required Rect page,
  }) {
    if (page.isEmpty) return true;
    return camera.visibleWorldRect(viewport).overlaps(page);
  }

  static bool cameraShowsAnyItem({
    required BoardGeometryModel camera,
    required Size viewport,
    required Iterable<BoardItemModel> items,
  }) {
    for (final item in items) {
      if (camera.itemVisibleOnScreen(
        position: item.position,
        size: item.size,
        viewport: viewport,
      )) {
        return true;
      }
    }
    return false;
  }
}
