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
import 'package:get_storage/get_storage.dart';

class ControllerLanguage extends ChangeNotifier {
  final _box = GetStorage();
  final _key = 'languageCode';

  Locale get currentLanguage {
    final code = _box.read<String>(_key);
    if (code != null) {
      return Locale(code);
    }
    // Default to english
    return const Locale('en');
  }

  void changeLanguage(String languageCode) {
    _box.write(_key, languageCode);
    notifyListeners();
  }

  void initLanguage() {
    // Read or initialize default language
    if (_box.read<String>(_key) == null) {
      _box.write(_key, 'en');
    }
  }
}
