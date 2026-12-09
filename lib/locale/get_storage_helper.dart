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

class GetStorageHelper {
  static final GetStorageHelper _singleton = GetStorageHelper._internal();

  factory GetStorageHelper() {
    return _singleton;
  }

  GetStorageHelper._internal();

  final GetStorage getStorage = GetStorage("localStorage");

  /// Read any value by key
  T? read<T>(String key) {
    return getStorage.read<T>(key);
  }

  /// Write any value by key
  Future<void> write(String key, dynamic value) async {
    await getStorage.write(key, value);
  }

  /// Remove key
  Future<void> remove(String key) async {
    await getStorage.remove(key);
  }

  /// Clear all data in container
  Future<void> erase() async {
    await getStorage.erase();
  }

  /// First entrance flag helper
  bool isFirstEntrance() {
    return getStorage.read<bool>("first_entrance") ?? true;
  }

  Future<void> setFirstEntranceCompleted() async {
    await getStorage.write("first_entrance", false);
  }
}
