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

import 'package:chou_to_do_core/controller/app_controllers.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_widget_bar.dart';

/// Arranges the current multi-selection into a staggered, connected group.
class BoardSortButton extends ConsumerWidget {
  const BoardSortButton({
    super.key,
    required this.viewport,
    required this.safePadding,
  });

  final Size viewport;
  final EdgeInsets safePadding;

  static const double _width = 40;
  static const double _height = 40;
  static const double _edgeInset = 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.read(boardController);
    return ListenableBuilder(
      listenable: Listenable.merge([
        board,
        board.cameraNotifier,
        board.liveDragPositions,
      ]),
      builder: (context, _) {
        if (!board.canEditWorkspaceContent) return const SizedBox.shrink();
        if (board.selectedItemIds.length < 2) return const SizedBox.shrink();
        if (board.draggingItemId != null) return const SizedBox.shrink();
        if (board.marqueeScreenRect != null) return const SizedBox.shrink();

        final bounds = board.selectionWorldBounds();
        if (bounds == null) return const SizedBox.shrink();

        final topCenter = board.worldToScreen(
          Offset(bounds.center.dx, bounds.top),
        );
        final minLeft = BoardWidgetBar.overlayInsetStart(context);
        final minTop = safePadding.top + _edgeInset + 56;
        final paletteBottom = BoardWidgetBar.canvasInsetBottom(context);
        final maxLeft = viewport.width - _width - _edgeInset;
        final maxTop = viewport.height -
            _height -
            safePadding.bottom -
            paletteBottom -
            _edgeInset;

        var left = topCenter.dx - _width / 2;
        var top = topCenter.dy - _height - 12;
        if (maxLeft < minLeft || maxTop < minTop) {
          return const SizedBox.shrink();
        }
        left = left.clamp(minLeft, maxLeft);
        if (top < minTop) {
          final below = board.worldToScreen(
            Offset(bounds.center.dx, bounds.bottom),
          );
          top = below.dy + 12;
        }
        top = top.clamp(minTop, maxTop);

        return SizedBox.expand(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: left,
                top: top,
                width: _width,
                height: _height,
                child: Material(
                  key: const Key('board-sort-selection'),
                  color: CustomColors.cardSurface,
                  elevation: 4,
                  shadowColor: CustomColors.background.withValues(alpha: 0.4),
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'Organize',
                    padding: EdgeInsets.zero,
                    onPressed: () => board.sortSelection(),
                    icon: Icon(
                      Icons.auto_fix_high,
                      size: 20,
                      color: CustomColors.signature,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
