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

import 'dart:typed_data';

import 'save_bytes_stub.dart'
    if (dart.library.io) 'save_bytes_io.dart'
    if (dart.library.html) 'save_bytes_web.dart'
    as platform;

Future<bool> canSaveFile() => platform.canSaveFile();

Future<String?> saveDownloadedBytes({
  required String fileName,
  required Uint8List bytes,
  required bool isTemporary,
}) {
  return platform.saveDownloadedBytes(
    fileName: fileName,
    bytes: bytes,
    isTemporary: isTemporary,
  );
}
