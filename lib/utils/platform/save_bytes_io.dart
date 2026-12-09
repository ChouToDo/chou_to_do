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

import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart' as path_provider;
import 'package:permission_handler/permission_handler.dart';

Future<bool> canSaveFile() async {
  if (Platform.isAndroid || Platform.isIOS) {
    final status = await Permission.storage.request();
    if (status.isDenied) return false;
  }
  return true;
}

Future<String?> saveDownloadedBytes({
  required String fileName,
  required Uint8List bytes,
  required bool isTemporary,
}) async {
  final Directory directory;
  if (isTemporary) {
    directory = await path_provider.getTemporaryDirectory();
  } else {
    directory = await path_provider.getApplicationDocumentsDirectory();
  }

  final filePath = path.join(directory.path, fileName);
  await File(filePath).writeAsBytes(bytes);
  return filePath;
}
