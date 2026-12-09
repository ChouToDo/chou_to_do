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

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'package:chou_to_do_core/widgets/board_widgets/board_embed_surface.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_embed_surface_mobile.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_embed_surface_platform_stub.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_embed_surface_windows.dart';

Widget buildBoardEmbedPlatformSurface(BoardEmbedSurfaceParams params) {
  switch (defaultTargetPlatform) {
    case TargetPlatform.windows:
      return buildWindowsEmbedSurface(params);
    case TargetPlatform.linux:
      return buildFallbackEmbedSurface(
        params,
        message: 'In-app embed is not available on Linux yet.',
      );
    case TargetPlatform.android:
    case TargetPlatform.iOS:
    case TargetPlatform.macOS:
      return buildMobileEmbedSurface(params);
    case TargetPlatform.fuchsia:
      return buildFallbackEmbedSurface(params);
  }
}
