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
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:chou_to_do_core/controller/workspace_controller/workspace_thumbnail_service.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';

const _capturePixelRatio = 2.0;

/// Covers the live canvas while a fitted thumbnail is captured underneath.
final ValueNotifier<ui.Image?> workspaceThumbnailFreezeOverlay =
    ValueNotifier<ui.Image?>(null);

bool _thumbnailCaptureInFlight = false;

/// Fits the root board cluster, captures the canvas, crops to card aspect.
/// Returns whether a PNG was written.
Future<bool> captureAndSaveWorkspaceThumbnail({
  required GlobalKey boundaryKey,
  required ControllerBoard board,
}) async {
  if (_thumbnailCaptureInFlight) return false;
  final workspaceId = board.workspaceId;
  if (workspaceId == null || !board.isOnWorkspaceRoot) return false;

  final boundary = boundaryKey.currentContext?.findRenderObject();
  if (boundary is! RenderRepaintBoundary) return false;

  _thumbnailCaptureInFlight = true;
  ui.Image? freeze;
  var overlayShown = false;
  try {
    freeze = await boundary.toImage(pixelRatio: 1.0);
    workspaceThumbnailFreezeOverlay.value = freeze;
    overlayShown = true;
    await SchedulerBinding.instance.endOfFrame;

    final frame = board.thumbnailFrameForCapture(pixelRatio: _capturePixelRatio);
    final saved = board.camera;
    board.setCamera(
      frame.camera,
      schedulePersist: false,
      forceNotify: true,
      clampToPage: false,
    );

    for (var i = 0; i < 3; i++) {
      await SchedulerBinding.instance.endOfFrame;
    }

    try {
      final image = await boundary.toImage(pixelRatio: _capturePixelRatio);
      final cropped = await _cropUiImage(
        image,
        _cropRectPhysical(frame.cropRect, _capturePixelRatio),
      );
      image.dispose();
      if (cropped == null) return false;

      final data = await cropped.toByteData(format: ui.ImageByteFormat.png);
      cropped.dispose();
      if (data == null) return false;
      await WorkspaceThumbnailService.instance.save(
        workspaceId,
        data.buffer.asUint8List(),
      );
      return true;
    } catch (_) {
      return false;
    } finally {
      if (_camerasEqual(board.camera, frame.camera)) {
        board.setCamera(
          saved,
          schedulePersist: false,
          forceNotify: true,
          clampToPage: false,
        );
      }
    }
  } catch (_) {
    return false;
  } finally {
    if (overlayShown) {
      workspaceThumbnailFreezeOverlay.value = null;
      await SchedulerBinding.instance.endOfFrame;
    }
    freeze?.dispose();
    _thumbnailCaptureInFlight = false;
  }
}

bool _camerasEqual(BoardGeometryModel a, BoardGeometryModel b) {
  return a.pan == b.pan && a.scale == b.scale;
}

Rect _cropRectPhysical(Rect logical, double pixelRatio) {
  return Rect.fromLTWH(
    logical.left * pixelRatio,
    logical.top * pixelRatio,
    logical.width * pixelRatio,
    logical.height * pixelRatio,
  );
}

Future<ui.Image?> _cropUiImage(ui.Image source, Rect srcPhysical) async {
  if (srcPhysical.width < 1 || srcPhysical.height < 1) return null;
  final w = srcPhysical.width.round();
  final h = srcPhysical.height.round();
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawImageRect(
    source,
    srcPhysical,
    Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    ui.Paint(),
  );
  final picture = recorder.endRecording();
  final cropped = await picture.toImage(w, h);
  picture.dispose();
  return cropped;
}
