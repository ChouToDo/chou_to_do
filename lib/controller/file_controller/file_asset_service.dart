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

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Maximum size allowed when importing a file onto a file card.
const int boardFileImportMaxBytes = 100 * 1024 * 1024;

class FileImportResult {
  const FileImportResult({
    required this.path,
    required this.fileName,
    required this.fileSizeBytes,
  });

  final String path;
  final String fileName;
  final int fileSizeBytes;
}

/// Whether [name] is a stored attachment file for board item [itemId].
bool boardItemStorageFileName(String name, String itemId) {
  return name == itemId || name.startsWith('$itemId.');
}

/// Local file copy/delete for board file items. Use [FakeFileAssetService] in tests.
abstract class FileAssetService {
  Future<void> deleteFile(String itemId);
  Future<FileImportResult> importFileFromPath(
    String itemId,
    String sourcePath, {
    required String displayName,
  });
}

class FileAssetServiceImpl implements FileAssetService {
  Directory? _filesDir;

  Future<Directory> _ensureFilesDir() async {
    if (_filesDir != null) return _filesDir!;
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'files'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _filesDir = dir;
    return dir;
  }

  @override
  Future<void> deleteFile(String itemId) async {
    final dir = await _ensureFilesDir();
    final toDelete = <File>[];
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (boardItemStorageFileName(name, itemId)) {
        toDelete.add(entity);
      }
    }
    await _deleteFilesBestEffort(toDelete);
  }

  @override
  Future<FileImportResult> importFileFromPath(
    String itemId,
    String sourcePath, {
    required String displayName,
  }) async {
    final source = File(sourcePath);
    if (!await source.exists()) {
      throw ArgumentError('Source file not found');
    }
    final size = await source.length();
    if (size > boardFileImportMaxBytes) {
      throw ArgumentError('File exceeds maximum size');
    }
    await deleteFile(itemId);
    final ext = p.extension(sourcePath);
    final safeExt = ext.isEmpty ? '' : ext.toLowerCase();
    final dir = await _ensureFilesDir();
    final dest = p.join(dir.path, '$itemId$safeExt');
    await source.copy(dest);
    final name = displayName.trim().isEmpty
        ? p.basename(sourcePath)
        : displayName.trim();
    return FileImportResult(
      path: dest,
      fileName: name,
      fileSizeBytes: size,
    );
  }
}

Future<void> _deleteFilesBestEffort(List<File> files) async {
  for (final file in files) {
    await _deleteFileBestEffort(file);
  }
}

Future<void> _deleteFileBestEffort(File file) async {
  const attempts = 6;
  for (var i = 0; i < attempts; i++) {
    try {
      if (!await file.exists()) return;
      await file.delete();
      return;
    } on FileSystemException {
      if (i == attempts - 1) return;
      await Future<void>.delayed(Duration(milliseconds: 80 * (i + 1)));
    }
  }
}

class FakeFileAssetService implements FileAssetService {
  @override
  Future<void> deleteFile(String itemId) async {}

  @override
  Future<FileImportResult> importFileFromPath(
    String itemId,
    String sourcePath, {
    required String displayName,
  }) async {
    return FileImportResult(
      path: '/fake/files/$itemId.pdf',
      fileName: displayName.isEmpty ? 'file.pdf' : displayName,
      fileSizeBytes: 1024,
    );
  }
}
