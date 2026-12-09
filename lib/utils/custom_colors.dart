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
import 'package:chou_to_do_core/utils/hexColor/hexColor.dart';

class CustomColors {
  CustomColors._internal();

  static final CustomColors _singleton = CustomColors._internal();

  factory CustomColors() => _singleton;

  static Color bgWhite = HexColor("#F5F5F5");
  static Color red = HexColor("#D64033");
  static Color lightAccentColor = HexColor("#D64033").withValues(alpha: 0.12);
  static Color purple = const Color(0xFF6E55E0);
  static Color lightPurple = const Color(0xFF6E55E0).withValues(alpha: 0.1);
  static Color grey = HexColor("#6B7280");
  static Color grey2 = HexColor("#E5E7EB");
  static Color linkColor = HexColor("#0000FF");
  static Color white = Colors.white;
  static Color black = Colors.black;
  static Color darkGrey = HexColor("#FF1F2937");
  static Color lightGrey = HexColor("#f3f4f6");
  static Color lightRed = Colors.red.shade100;
  static Color green = Colors.green;
  static Color transparent = Colors.transparent;

  /// ------- Main Dynamic Theme Colors ---------
  static Color background = HexColor("#0B1326");
  static Color foreground = HexColor("#111D38");
  static Color cardSurface = HexColor("#162040");
  static Color boardBackground = HexColor("#162040");
  static Color widgetBackground = HexColor("#FFFFFF");
  static Color text = HexColor("#DAE2FD");
  static Color textDimmed = HexColor("#DAE2FD").withValues(alpha: 0.5);
  static Color signature = HexColor("#4CD7F6");

  /// Warning Colors
  static Color warning = HexColor("#F59E0B");

  /// Preset Palettes
  static const Map<String, Color> darkPalette = {
    'background': Color(0xFF0B1326),
    'foreground': Color(0xFF111D38),
    'boardBackground': Color(0xFF162040),
    'text': Color(0xFFDAE2FD),
    'signature': Color(0xFF4CD7F6),
  };

  static const Map<String, Color> lightPalette = {
    'background': Color(0xFFF3F5FA),
    'foreground': Color(0xFFFFFFFF),
    'boardBackground': Color(0xFFE8EDF7),
    'text': Color(0xFF131B2E),
    'signature': Color(0xFF2563EB),
  };

  /// Curated Custom Theme Presets (Warm, Cold, Nature, Cyberpunk, Royal, Slate)
  static const List<ThemePreset> curatedPresets = [
    ThemePreset(
      id: 'warm',
      name: 'Warm',
      icon: '☕',
      background: Color(0xFF1A1412),
      foreground: Color(0xFF2B211D),
      boardBackground: Color(0xFF3D302A),
      text: Color(0xFFF5EBE6),
      signature: Color(0xFFF97316),
    ),
    ThemePreset(
      id: 'cold',
      name: 'Cold',
      icon: '❄️',
      background: Color(0xFF0A121A),
      foreground: Color(0xFF13202E),
      boardBackground: Color(0xFF1B2D40),
      text: Color(0xFFE0F2FE),
      signature: Color(0xFF38BDF8),
    ),
    ThemePreset(
      id: 'nature',
      name: 'Nature',
      icon: '🌿',
      background: Color(0xFF08140E),
      foreground: Color(0xFF11261C),
      boardBackground: Color(0xFF18382A),
      text: Color(0xFFE8F5E9),
      signature: Color(0xFF10B981),
    ),
    ThemePreset(
      id: 'cyberpunk',
      name: 'Cyberpunk',
      icon: '⚡',
      background: Color(0xFF0D0B1A),
      foreground: Color(0xFF181530),
      boardBackground: Color(0xFF241C47),
      text: Color(0xFFF5E6FF),
      signature: Color(0xFFFF2A85),
    ),
    ThemePreset(
      id: 'royal',
      name: 'Royal',
      icon: '👑',
      background: Color(0xFF110B22),
      foreground: Color(0xFF1E143B),
      boardBackground: Color(0xFF2D1E54),
      text: Color(0xFFF3E8FF),
      signature: Color(0xFFA855F7),
    ),
    ThemePreset(
      id: 'slate',
      name: 'Slate',
      icon: '🏔️',
      background: Color(0xFF0F172A),
      foreground: Color(0xFF1E293B),
      boardBackground: Color(0xFF334155),
      text: Color(0xFFF8FAFC),
      signature: Color(0xFF60A5FA),
    ),
  ];

  /// Apply all 5 main theme colors dynamically across the app.
  static void applyColors({
    required Color newBackground,
    required Color newForeground,
    required Color newBoardBackground,
    required Color newText,
    required Color newSignature,
  }) {
    background = newBackground;
    foreground = newForeground;
    cardSurface = newBoardBackground;
    boardBackground = newBoardBackground;
    text = newText;
    textDimmed = newText.withValues(alpha: 0.5);
    signature = newSignature;
  }
}

class ThemePreset {
  final String id;
  final String name;
  final String icon;
  final Color background;
  final Color foreground;
  final Color boardBackground;
  final Color text;
  final Color signature;

  const ThemePreset({
    required this.id,
    required this.name,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.boardBackground,
    required this.text,
    required this.signature,
  });
}
