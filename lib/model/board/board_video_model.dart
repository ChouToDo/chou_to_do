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

import 'package:chou_to_do_core/model/board/board_item_model.dart';

class BoardVideoModel extends BoardItemModel {
  BoardVideoModel({
    required super.id,
    required super.position,
    required super.size,
    this.videoPath = '',
    this.sourceAspectRatio = defaultSourceAspectRatio,
    this.durationMs = 0,
    this.cropLeft = 0,
    this.cropTop = 0,
    this.cropWidth = 1,
    this.cropHeight = 1,
    this.trimStartRatio = 0,
    this.trimEndRatio = 1,
    super.zIndex,
  });

  /// Default empty-card aspect (~12×9 grid), width ÷ height.
  static const double defaultSourceAspectRatio = 4 / 3;

  String videoPath;
  double sourceAspectRatio;
  int durationMs;
  double cropLeft;
  double cropTop;
  double cropWidth;
  double cropHeight;
  /// Normalized trim in [0, 1] along the source timeline.
  double trimStartRatio;
  double trimEndRatio;

  bool get hasVideo => videoPath.isNotEmpty;

  double get cropContentAspectRatio {
    final cw = cropWidth.clamp(0.01, 1.0);
    final ch = cropHeight.clamp(0.01, 1.0);
    return (cw / ch) * sourceAspectRatio.clamp(0.001, 1000.0);
  }

  double get resizeAspectRatio => cropContentAspectRatio;

  int get trimStartMs {
    if (durationMs <= 0) return 0;
    return (trimStartRatio.clamp(0.0, 1.0) * durationMs).round();
  }

  int get trimEndMs {
    if (durationMs <= 0) return 0;
    final end = (trimEndRatio.clamp(0.0, 1.0) * durationMs).round();
    final start = trimStartMs;
    if (end <= start) return durationMs;
    return end.clamp(start + 1, durationMs);
  }

  int get trimmedDurationMs => (trimEndMs - trimStartMs).clamp(0, durationMs);
}
