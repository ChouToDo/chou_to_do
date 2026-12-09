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
import 'dart:ui' as ui;

import 'package:chou_to_do_core/model/board/board_image_model.dart';

class ImageDimensions {
  const ImageDimensions({required this.width, required this.height});

  final int width;
  final int height;

  double get aspectRatio => width / height;
}

/// Reads pixel width and height from a local image file.
Future<ImageDimensions> readImageDimensions(String path) async {
  final file = File(path);
  if (!await file.exists()) {
    return const ImageDimensions(width: 4, height: 3);
  }
  final bytes = await file.readAsBytes();
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  final w = frame.image.width;
  final h = frame.image.height;
  frame.image.dispose();
  if (w <= 0 || h <= 0) {
    return const ImageDimensions(width: 4, height: 3);
  }
  return ImageDimensions(width: w, height: h);
}

/// Reads width ÷ height from a local image file.
Future<double> readImageSourceAspectRatio(String path) async {
  final dims = await readImageDimensions(path);
  return dims.aspectRatio;
}
