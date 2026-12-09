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

class BoardMapModel extends BoardItemModel {
  BoardMapModel({
    required super.id,
    required super.position,
    required super.size,
    this.latitude = defaultLatitude,
    this.longitude = defaultLongitude,
    this.zoom = defaultZoom,
    super.zIndex,
  });

  static const double defaultLatitude = 48.8584;
  static const double defaultLongitude = 2.2945;
  static const double defaultZoom = 13;

  /// Default empty-card aspect (width ÷ height), matches video/image cards.
  static const double defaultAspectRatio = 4 / 3;

  double latitude;
  double longitude;
  double zoom;

  double get resizeAspectRatio => defaultAspectRatio;
}
