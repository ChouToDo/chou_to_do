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

/// A positioned object on the whiteboard in world space.
abstract class BoardItemModel {
  BoardItemModel({
    required this.id,
    required this.position,
    required this.size,
    this.zIndex = 0,
    this.groupName = '',
    this.groupColorValue,
  });

  final String id;
  Offset position;
  Size size;
  int zIndex;

  /// User-facing group label shown on the widget group bar.
  String groupName;

  /// ARGB color for the group bar. Null means no color is set.
  int? groupColorValue;

  bool get hasGroupName => groupName.trim().isNotEmpty;

  bool get hasGroupChrome => hasGroupName || groupColorValue != null;

  /// Cluster key for Organize / assistant layout. Empty when ungrouped.
  String get groupKey {
    final name = groupName.trim().toLowerCase();
    if (name.isEmpty) return '';
    return '$name|${groupColorValue ?? ''}';
  }
}
