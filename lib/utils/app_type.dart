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

enum AppLayout { compact, medium, expanded }

/// Figma token scale for chrome UI (not whiteboard geometry).
class AppType {
  AppType.of(BuildContext context)
      : width = MediaQuery.sizeOf(context).width,
        textScaler = MediaQuery.textScalerOf(context).clamp(
          minScaleFactor: 0.85,
          maxScaleFactor: 1.35,
        );

  static const double compactMax = 600;
  static const double mediumMax = 1000;
  static const double designWidth = 390;

  final double width;
  final TextScaler textScaler;

  AppLayout get layout {
    if (width < compactMax) return AppLayout.compact;
    if (width < mediumMax) return AppLayout.medium;
    return AppLayout.expanded;
  }

  bool get isCompact => layout == AppLayout.compact;
  bool get isMedium => layout == AppLayout.medium;
  bool get isExpanded => layout == AppLayout.expanded;

  double get uiScale {
    if (layout == AppLayout.compact) {
      return (width / designWidth).clamp(0.94, 1.06);
    }
    return 1.0;
  }

  double get titleScale => switch (layout) {
        AppLayout.compact => uiScale,
        AppLayout.medium => 1.06,
        AppLayout.expanded => 1.10,
      };

  double get displayScale => switch (layout) {
        AppLayout.compact => uiScale,
        AppLayout.medium => 1.10,
        AppLayout.expanded => 1.18,
      };

  double sp(double designDp, {bool title = false, bool display = false}) {
    final scale = display
        ? displayScale
        : title
            ? titleScale
            : uiScale;
    return textScaler.scale(designDp * scale);
  }

  double get size12 => sp(12);
  double get size13 => sp(13);
  double get size14 => sp(14);
  double get size15 => sp(15);
  double get size16 => sp(16);
  double get size17 => sp(17);
  double get size18 => sp(18);

  double get size19 => sp(19, title: true);
  double get size20 => sp(20, title: true);
  double get size21 => sp(21, title: true);
  double get size22 => sp(22, title: true);
  double get size23 => sp(23, title: true);
  double get size24 => sp(24, title: true);

  double get size25 => sp(25, display: true);
  double get size26 => sp(26, display: true);
  double get size27 => sp(27, display: true);
  double get size28 => sp(28, display: true);
  double get size29 => sp(29, display: true);
  double get size30 => sp(30, display: true);
  double get size35 => sp(35, display: true);
  double get size38 => sp(38, display: true);
  double get size40 => sp(40, display: true);
  double get size42 => sp(42, display: true);
  double get size45 => sp(45, display: true);
  double get size50 => sp(50, display: true);
  double get size70 => sp(70, display: true);
}
