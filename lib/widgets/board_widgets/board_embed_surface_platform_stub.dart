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

import 'package:chou_to_do_core/widgets/board_widgets/board_embed_surface.dart';

Widget buildBoardEmbedPlatformSurface(BoardEmbedSurfaceParams params) {
  return buildFallbackEmbedSurface(params);
}

Widget buildFallbackEmbedSurface(
  BoardEmbedSurfaceParams params, {
  String? message,
}) {
  return ColoredBox(
    color: const Color(0xFFF7F6F2),
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (message != null) ...[
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF9E9C97),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 8),
            ],
            Text(
              params.url,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF9E9C97),
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
