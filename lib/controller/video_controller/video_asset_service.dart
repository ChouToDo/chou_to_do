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

import 'package:chou_to_do_core/controller/video_controller/video_metadata.dart';
import 'package:chou_to_do_core/model/board/board_video_model.dart';

const List<String> videoImportExtensions = [
  'mp4',
  'mov',
  'm4v',
  'webm',
  'mkv',
  'avi',
];

bool videoImportPathAllowed(String path) {
  final ext = p.extension(path).toLowerCase();
  if (ext.isEmpty) return false;
  return videoImportExtensions.contains(ext.substring(1));
}

class VideoImportResult {
  const VideoImportResult({
    required this.path,
    required this.sourceAspectRatio,
    required this.durationMs,
    required this.pixelWidth,
    required this.pixelHeight,
  });

  final String path;
  final double sourceAspectRatio;
  final int durationMs;
  final int pixelWidth;
  final int pixelHeight;
}

abstract class VideoAssetService {
  Future<String> videoFilePath(String itemId, {String extension = '.mp4'});
  Future<void> deleteVideoFile(String itemId);
  Future<VideoImportResult> importVideoFromPath(
    String itemId,
    String sourcePath,
  );
}

class VideoAssetServiceImpl implements VideoAssetService {
  Directory? _videosDir;

  Future<Directory> _ensureVideosDir() async {
    if (_videosDir != null) return _videosDir!;
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'videos'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _videosDir = dir;
    return dir;
  }

  @override
  Future<String> videoFilePath(
    String itemId, {
    String extension = '.mp4',
  }) async {
    final dir = await _ensureVideosDir();
    final ext = extension.startsWith('.') ? extension : '.$extension';
    return p.join(dir.path, '$itemId$ext');
  }

  @override
  Future<void> deleteVideoFile(String itemId) async {
    final dir = await _ensureVideosDir();
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (name.startsWith('$itemId.')) {
        await entity.delete();
      }
    }
  }

  @override
  Future<VideoImportResult> importVideoFromPath(
    String itemId,
    String sourcePath,
  ) async {
    if (!videoImportPathAllowed(sourcePath)) {
      throw ArgumentError(
        'Unsupported video type. Use: ${videoImportExtensions.join(', ')}',
      );
    }
    await deleteVideoFile(itemId);
    final ext = p.extension(sourcePath);
    final safeExt = ext.isEmpty ? '.mp4' : ext.toLowerCase();
    final dir = await _ensureVideosDir();
    final dest = p.join(dir.path, '$itemId$safeExt');
    await File(sourcePath).copy(dest);
    final meta = await readVideoMetadata(dest);
    return VideoImportResult(
      path: dest,
      sourceAspectRatio: meta.aspectRatio,
      durationMs: meta.durationMs,
      pixelWidth: meta.width,
      pixelHeight: meta.height,
    );
  }
}

class FakeVideoAssetService implements VideoAssetService {
  @override
  Future<void> deleteVideoFile(String itemId) async {}

  @override
  Future<VideoImportResult> importVideoFromPath(
    String itemId,
    String sourcePath,
  ) async {
    return VideoImportResult(
      path: '/fake/videos/$itemId.mp4',
      sourceAspectRatio: BoardVideoModel.defaultSourceAspectRatio,
      durationMs: 120000,
      pixelWidth: 1280,
      pixelHeight: 720,
    );
  }

  @override
  Future<String> videoFilePath(
    String itemId, {
    String extension = '.mp4',
  }) async {
    return '/fake/videos/$itemId$extension';
  }
}
