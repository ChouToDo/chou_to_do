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

import 'package:video_player/video_player.dart';

class VideoMetadata {
  const VideoMetadata({
    required this.width,
    required this.height,
    required this.durationMs,
  });

  final int width;
  final int height;
  final int durationMs;

  double get aspectRatio => width / height;
}

Future<VideoMetadata> readVideoMetadata(String path) async {
  final file = File(path);
  if (!await file.exists()) {
    return const VideoMetadata(width: 4, height: 3, durationMs: 0);
  }
  final controller = VideoPlayerController.file(file);
  try {
    await controller.initialize();
    final size = controller.value.size;
    final duration = controller.value.duration;
    final w = size.width.round();
    final h = size.height.round();
    if (w <= 0 || h <= 0) {
      return VideoMetadata(
        width: 4,
        height: 3,
        durationMs: duration.inMilliseconds,
      );
    }
    return VideoMetadata(
      width: w,
      height: h,
      durationMs: duration.inMilliseconds,
    );
  } finally {
    await controller.dispose();
  }
}
