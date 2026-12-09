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

import 'package:chou_to_do_core/model/board/board_connection_geometry.dart';

/// Edge anchor for a connection between two board items.
enum BoardConnectionSide {
  north,
  east,
  south,
  west,
}

extension BoardConnectionSideCodec on BoardConnectionSide {
  String get storageKey => switch (this) {
        BoardConnectionSide.north => 'north',
        BoardConnectionSide.east => 'east',
        BoardConnectionSide.south => 'south',
        BoardConnectionSide.west => 'west',
      };

  static BoardConnectionSide fromStorage(String? raw) {
    return switch (raw) {
      'north' => BoardConnectionSide.north,
      'east' => BoardConnectionSide.east,
      'south' => BoardConnectionSide.south,
      'west' => BoardConnectionSide.west,
      _ => BoardConnectionSide.east,
    };
  }
}

/// A visual arrow linking two items on the same board.
class BoardConnectionModel {
  BoardConnectionModel({
    required this.id,
    required this.fromItemId,
    required this.toItemId,
    required this.fromSide,
    required this.toSide,
    this.colorArgb,
    this.strokeWidth = BoardConnectionGeometry.defaultStrokeWidth,
  });

  static const int defaultColorArgb = 0xFFB0AEA8;

  final String id;
  final String fromItemId;
  final String toItemId;
  final BoardConnectionSide fromSide;
  final BoardConnectionSide toSide;

  /// When null, uses [defaultColorArgb].
  final int? colorArgb;
  final double strokeWidth;

  Color get displayColor => Color(colorArgb ?? defaultColorArgb);

  double get effectiveStrokeWidth => strokeWidth;

  bool matchesEndpoints({
    required String fromId,
    required BoardConnectionSide fromSide,
    required String toId,
    required BoardConnectionSide toSide,
  }) {
    return fromItemId == fromId &&
        this.fromSide == fromSide &&
        toItemId == toId &&
        this.toSide == toSide;
  }

  bool referencesItem(String itemId) =>
      fromItemId == itemId || toItemId == itemId;
}
