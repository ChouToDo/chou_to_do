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

import 'package:flutter/material.dart';

import 'board_embed_surface_platform_stub.dart'
    if (dart.library.io) 'board_embed_surface_io.dart'
    if (dart.library.html) 'board_embed_surface_web.dart';

/// Builds the platform embed; overridden in widget tests.
typedef BoardEmbedSurfaceBuilder = Widget Function(
  BoardEmbedSurfaceParams params,
);

class BoardEmbedSurfaceParams {
  const BoardEmbedSurfaceParams({
    required this.url,
    required this.reloadGeneration,
    required this.onLoadFinished,
    required this.onLoadError,
  });

  final String url;
  final int reloadGeneration;
  final VoidCallback onLoadFinished;
  final ValueChanged<String> onLoadError;
}

/// Live website surface for [BoardEmbedWidget].
class BoardEmbedSurface extends StatelessWidget {
  const BoardEmbedSurface({
    super.key,
    required this.url,
    required this.reloadGeneration,
    this.onLoadFinished,
    this.onLoadError,
  });

  final String url;
  final int reloadGeneration;
  final VoidCallback? onLoadFinished;
  final ValueChanged<String>? onLoadError;

  /// When set, used instead of the real WebView (widget tests).
  static BoardEmbedSurfaceBuilder? testOverride;

  static bool get _useStub =>
      testOverride != null ||
      const bool.fromEnvironment('FLUTTER_TEST', defaultValue: false);

  @override
  Widget build(BuildContext context) {
    void onFinished() => onLoadFinished?.call();
    void onError(String message) => onLoadError?.call(message);

    final params = BoardEmbedSurfaceParams(
      url: url,
      reloadGeneration: reloadGeneration,
      onLoadFinished: onFinished,
      onLoadError: onError,
    );

    if (_useStub) {
      final builder = testOverride ?? _defaultStub;
      return builder(params);
    }

    return buildBoardEmbedPlatformSurface(params);
  }

  static Widget _defaultStub(BoardEmbedSurfaceParams params) {
    return ColoredBox(
      color: const Color(0xFFF7F6F2),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            params.url,
            textAlign: TextAlign.center,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF9E9C97),
            ),
          ),
        ),
      ),
    );
  }
}
