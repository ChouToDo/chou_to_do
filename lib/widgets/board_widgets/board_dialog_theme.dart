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

import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';

/// Active [CustomColors] for board modals (color picker, embed URL, etc.).
ThemeData boardDialogTheme(ThemeData base) {
  final scheme = ColorScheme.fromSeed(
    seedColor: CustomColors.signature,
    brightness: base.brightness,
    surface: CustomColors.foreground,
    onSurface: CustomColors.text,
    primary: CustomColors.signature,
    onPrimary: CustomColors.background,
  );
  return base.copyWith(
    colorScheme: scheme,
    dialogTheme: DialogThemeData(
      backgroundColor: CustomColors.foreground,
      surfaceTintColor: Colors.transparent,
    ),
    textTheme: base.textTheme.apply(
      bodyColor: CustomColors.text,
      displayColor: CustomColors.text,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: CustomColors.cardSurface,
      labelStyle: TextStyle(color: CustomColors.textDimmed),
      hintStyle: TextStyle(color: CustomColors.textDimmed),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: BoardItemWidget.borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: CustomColors.signature),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: CustomColors.signature,
        foregroundColor: CustomColors.background,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: CustomColors.signature),
    ),
  );
}