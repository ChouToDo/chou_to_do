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
import 'package:flutter/services.dart';
import 'package:get_storage/get_storage.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/utils/hexColor/hexColor.dart';

class ControllerTheme extends ChangeNotifier {
  final _box = GetStorage();

  static const String keyThemeMode = 'theme_selected_mode'; // 'dark', 'light', 'custom'
  static const String keyCustomBg = 'custom_bg';
  static const String keyCustomFg = 'custom_fg';
  static const String keyCustomBoardBg = 'custom_board_bg';
  static const String keyCustomText = 'custom_text';
  static const String keyCustomSignature = 'custom_signature';
  static const String keyOnboardingCompleted = 'has_completed_theme_onboarding';

  String get currentThemeMode => _box.read<String>(keyThemeMode) ?? 'dark';

  bool get hasCompletedOnboarding =>
      _box.read<bool>(keyOnboardingCompleted) ?? false;

  ThemeMode get themeMode {
    if (currentThemeMode == 'light') return ThemeMode.light;
    return ThemeMode.dark;
  }

  bool get isDarkMode => currentThemeMode != 'light';

  void initTheme() {
    final mode = currentThemeMode;
    if (mode == 'light') {
      _applyLightPalette();
    } else if (mode == 'custom') {
      _applyCustomPaletteFromStorage();
    } else {
      _applyDarkPalette();
    }
    _updateSystemUI();
  }

  void selectDarkTheme() {
    _box.write(keyThemeMode, 'dark');
    _applyDarkPalette();
    _updateSystemUI();
    notifyListeners();
  }

  void selectLightTheme() {
    _box.write(keyThemeMode, 'light');
    _applyLightPalette();
    _updateSystemUI();
    notifyListeners();
  }

  void selectCustomTheme({
    required Color background,
    required Color foreground,
    required Color boardBackground,
    required Color text,
    required Color signature,
  }) {
    _box.write(keyThemeMode, 'custom');
    _box.write(keyCustomBg, _colorToHex(background));
    _box.write(keyCustomFg, _colorToHex(foreground));
    _box.write(keyCustomBoardBg, _colorToHex(boardBackground));
    _box.write(keyCustomText, _colorToHex(text));
    _box.write(keyCustomSignature, _colorToHex(signature));

    CustomColors.applyColors(
      newBackground: background,
      newForeground: foreground,
      newBoardBackground: boardBackground,
      newText: text,
      newSignature: signature,
    );

    _updateSystemUI();
    notifyListeners();
  }

  void markOnboardingComplete() {
    _box.write(keyOnboardingCompleted, true);
    notifyListeners();
  }

  Map<String, Color> getCustomColors() {
    final bgHex = _box.read<String>(keyCustomBg);
    final fgHex = _box.read<String>(keyCustomFg);
    final boardBgHex = _box.read<String>(keyCustomBoardBg);
    final textHex = _box.read<String>(keyCustomText);
    final signatureHex = _box.read<String>(keyCustomSignature);

    if (bgHex != null &&
        fgHex != null &&
        boardBgHex != null &&
        textHex != null &&
        signatureHex != null) {
      return {
        'background': HexColor(bgHex),
        'foreground': HexColor(fgHex),
        'boardBackground': HexColor(boardBgHex),
        'text': HexColor(textHex),
        'signature': HexColor(signatureHex),
      };
    }

    return Map<String, Color>.from(CustomColors.darkPalette);
  }

  void _applyDarkPalette() {
    CustomColors.applyColors(
      newBackground: CustomColors.darkPalette['background']!,
      newForeground: CustomColors.darkPalette['foreground']!,
      newBoardBackground: CustomColors.darkPalette['boardBackground']!,
      newText: CustomColors.darkPalette['text']!,
      newSignature: CustomColors.darkPalette['signature']!,
    );
  }

  void _applyLightPalette() {
    CustomColors.applyColors(
      newBackground: CustomColors.lightPalette['background']!,
      newForeground: CustomColors.lightPalette['foreground']!,
      newBoardBackground: CustomColors.lightPalette['boardBackground']!,
      newText: CustomColors.lightPalette['text']!,
      newSignature: CustomColors.lightPalette['signature']!,
    );
  }

  void _applyCustomPaletteFromStorage() {
    final colors = getCustomColors();
    CustomColors.applyColors(
      newBackground: colors['background']!,
      newForeground: colors['foreground']!,
      newBoardBackground: colors['boardBackground']!,
      newText: colors['text']!,
      newSignature: colors['signature']!,
    );
  }

  String _colorToHex(Color color) {
    return '#${color.toARGB32().toRadixString(16).padLeft(8, '0')}';
  }

  void _updateSystemUI() {
    final dark = isDarkMode;
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: CustomColors.background,
        systemNavigationBarIconBrightness:
            dark ? Brightness.light : Brightness.dark,
      ),
    );
  }
}
