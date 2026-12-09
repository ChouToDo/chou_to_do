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

import 'package:chou_to_do_core/locale/get_storage_helper.dart';

/// Last [maxCount] group-bar accent colors, most recent first.
class BoardGroupColorRecents {
  BoardGroupColorRecents({GetStorageHelper? storage})
      : _storage = storage ?? GetStorageHelper();

  static const String storageKey = 'board_group_recent_colors';
  static const int maxCount = 4;

  final GetStorageHelper _storage;
  List<int> _cache = <int>[];
  bool _loaded = false;

  List<int> get values {
    if (!_loaded) {
      _load();
    }
    return List<int>.unmodifiable(_cache);
  }

  void _load() {
    _loaded = true;
    final raw = _storage.read<List<dynamic>>(storageKey);
    if (raw == null || raw.isEmpty) {
      _cache = <int>[];
      return;
    }
    _cache = raw
        .map((e) => e is int ? e : (e as num).toInt())
        .take(maxCount)
        .toList();
  }

  Future<void> record(int argb) async {
    if (!_loaded) {
      _load();
    }
    _cache.remove(argb);
    _cache.insert(0, argb);
    if (_cache.length > maxCount) {
      _cache = _cache.sublist(0, maxCount);
    }
    await _storage.write(storageKey, _cache);
  }
}