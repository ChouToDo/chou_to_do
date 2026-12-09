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

import 'package:get_storage/get_storage.dart';

/// Device-local Gemini Developer API key. Not synced to Firebase.
class BoardAssistantApiKeyStore {
  BoardAssistantApiKeyStore({GetStorage? box})
      : _box = box ?? GetStorage('localStorage');

  static const String storageKey = 'board_assistant_gemini_api_key';

  final GetStorage _box;

  String? read() {
    final value = _box.read<String>(storageKey)?.trim();
    if (value == null || value.isEmpty) return null;
    return value;
  }

  bool get hasKey => read() != null;

  Future<void> write(String key) => _box.write(storageKey, key.trim());

  Future<void> clear() => _box.remove(storageKey);
}
