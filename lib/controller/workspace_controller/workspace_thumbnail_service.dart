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

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// PNG thumbnails for workspace cards (local filesystem).
class WorkspaceThumbnailService {
  WorkspaceThumbnailService._();

  static final WorkspaceThumbnailService instance = WorkspaceThumbnailService._();

  static const _subdir = 'workspace_thumbnails';

  bool get _skipDisk {
    if (kIsWeb) return true;
    try {
      return WidgetsBinding.instance.runtimeType.toString().contains(
            'TestWidgets',
          );
    } catch (_) {
      return true;
    }
  }

  Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, _subdir));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  String _fileName(String workspaceId) => '$workspaceId.png';

  Future<void> save(String workspaceId, Uint8List pngBytes) async {
    if (_skipDisk) return;
    final file = File(p.join((await _dir()).path, _fileName(workspaceId)));
    await file.writeAsBytes(pngBytes, flush: true);
  }

  Future<Uint8List?> load(String workspaceId) async {
    if (_skipDisk) return null;
    final file = File(p.join((await _dir()).path, _fileName(workspaceId)));
    if (!await file.exists()) return null;
    return file.readAsBytes();
  }

  Future<void> delete(String workspaceId) async {
    if (_skipDisk) return;
    final file = File(p.join((await _dir()).path, _fileName(workspaceId)));
    if (await file.exists()) {
      await file.delete();
    }
  }
}