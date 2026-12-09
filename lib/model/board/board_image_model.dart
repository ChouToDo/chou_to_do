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

class BoardImageModel extends BoardItemModel {
  BoardImageModel({
    required super.id,
    required super.position,
    required super.size,
    this.imagePath = '',
    this.sourceAspectRatio = defaultSourceAspectRatio,
    this.cropLeft = 0,
    this.cropTop = 0,
    this.cropWidth = 1,
    this.cropHeight = 1,
    super.zIndex,
  });

  /// Default empty-card aspect (~12×9 grid), width ÷ height.
  static const double defaultSourceAspectRatio = 4 / 3;

  String imagePath;
  /// Full imported image width ÷ height; drives proportional resize.
  double sourceAspectRatio;
  double cropLeft;
  double cropTop;
  double cropWidth;
  double cropHeight;

  bool get hasImage => imagePath.isNotEmpty;

  /// Aspect ratio (width ÷ height) of the visible crop in pixel space.
  double get cropContentAspectRatio {
    final cw = cropWidth.clamp(0.01, 1.0);
    final ch = cropHeight.clamp(0.01, 1.0);
    return (cw / ch) * sourceAspectRatio.clamp(0.001, 1000.0);
  }

  /// Aspect locked while resizing the card (matches crop framing when cropped).
  double get resizeAspectRatio => cropContentAspectRatio;
}
