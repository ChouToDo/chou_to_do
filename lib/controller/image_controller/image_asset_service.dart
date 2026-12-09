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

import 'package:chou_to_do_core/controller/image_controller/image_aspect.dart';
import 'package:chou_to_do_core/model/board/board_image_model.dart';

/// Extensions accepted when importing images onto an image card.
const List<String> imageImportExtensions = [
  'jpg',
  'jpeg',
  'png',
  'gif',
  'webp',
  'bmp',
  'heic',
];

bool imageImportPathAllowed(String path) {
  final ext = p.extension(path).toLowerCase();
  if (ext.isEmpty) return false;
  return imageImportExtensions.contains(ext.substring(1));
}

class ImageImportResult {
  const ImageImportResult({
    required this.path,
    required this.sourceAspectRatio,
    required this.pixelWidth,
    required this.pixelHeight,
  });

  final String path;
  final double sourceAspectRatio;
  final int pixelWidth;
  final int pixelHeight;
}

/// Local file copy/delete for board image items. Use [FakeImageAssetService] in tests.
abstract class ImageAssetService {
  Future<String> imageFilePath(String itemId, {String extension = '.jpg'});
  Future<void> deleteImageFile(String itemId);
  Future<ImageImportResult> importImageFromPath(String itemId, String sourcePath);
  Future<ImageImportResult> importImageBytes(
    String itemId,
    List<int> bytes, {
    String extension = '.png',
  });
}

class ImageAssetServiceImpl implements ImageAssetService {
  Directory? _imagesDir;

  Future<Directory> _ensureImagesDir() async {
    if (_imagesDir != null) return _imagesDir!;
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'images'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _imagesDir = dir;
    return dir;
  }

  @override
  Future<String> imageFilePath(String itemId, {String extension = '.jpg'}) async {
    final dir = await _ensureImagesDir();
    final ext = extension.startsWith('.') ? extension : '.$extension';
    return p.join(dir.path, '$itemId$ext');
  }

  @override
  Future<void> deleteImageFile(String itemId) async {
    final dir = await _ensureImagesDir();
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (name.startsWith('$itemId.')) {
        await entity.delete();
      }
    }
  }

  @override
  Future<ImageImportResult> importImageFromPath(
    String itemId,
    String sourcePath,
  ) async {
    if (!imageImportPathAllowed(sourcePath)) {
      throw ArgumentError(
        'Unsupported image type. Use: ${imageImportExtensions.join(', ')}',
      );
    }
    await deleteImageFile(itemId);
    final ext = p.extension(sourcePath);
    final safeExt = ext.isEmpty ? '.jpg' : ext.toLowerCase();
    final dir = await _ensureImagesDir();
    final dest = p.join(dir.path, '$itemId$safeExt');
    await File(sourcePath).copy(dest);
    final dims = await readImageDimensions(dest);
    return ImageImportResult(
      path: dest,
      sourceAspectRatio: dims.aspectRatio,
      pixelWidth: dims.width,
      pixelHeight: dims.height,
    );
  }

  @override
  Future<ImageImportResult> importImageBytes(
    String itemId,
    List<int> bytes, {
    String extension = '.png',
  }) async {
    await deleteImageFile(itemId);
    final ext = extension.startsWith('.') ? extension : '.$extension';
    final dir = await _ensureImagesDir();
    final dest = p.join(dir.path, '$itemId$ext');
    await File(dest).writeAsBytes(bytes, flush: true);
    final dims = await readImageDimensions(dest);
    return ImageImportResult(
      path: dest,
      sourceAspectRatio: dims.aspectRatio,
      pixelWidth: dims.width,
      pixelHeight: dims.height,
    );
  }
}

class FakeImageAssetService implements ImageAssetService {
  @override
  Future<void> deleteImageFile(String itemId) async {}

  @override
  Future<ImageImportResult> importImageFromPath(
    String itemId,
    String sourcePath,
  ) async {
    return ImageImportResult(
      path: '/fake/images/$itemId.jpg',
      sourceAspectRatio: BoardImageModel.defaultSourceAspectRatio,
      pixelWidth: 1600,
      pixelHeight: 1200,
    );
  }

  @override
  Future<String> imageFilePath(String itemId, {String extension = '.jpg'}) async {
    return '/fake/images/$itemId$extension';
  }

  @override
  Future<ImageImportResult> importImageBytes(
    String itemId,
    List<int> bytes, {
    String extension = '.png',
  }) async {
    final ext = extension.startsWith('.') ? extension : '.$extension';
    return ImageImportResult(
      path: '/fake/images/$itemId$ext',
      sourceAspectRatio: BoardImageModel.defaultSourceAspectRatio,
      pixelWidth: 1600,
      pixelHeight: 1200,
    );
  }
}
