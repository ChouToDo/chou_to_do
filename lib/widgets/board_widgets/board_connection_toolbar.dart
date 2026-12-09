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
import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:chou_to_do_core/model/board/board_connection_model.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_color_edit_dialog.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_widget_bar.dart';

/// Style controls for the selected card-to-card connection arrow.
class BoardConnectionToolbar extends ConsumerWidget {
  const BoardConnectionToolbar({
    super.key,
    required this.viewport,
    required this.safePadding,
  });

  final Size viewport;
  final EdgeInsets safePadding;

  static const List<double> widthOptions = [1, 2, 3, 4, 6];

  static List<({Color color, bool isDefault})> get _presetColors => [
    (color: const Color(BoardConnectionModel.defaultColorArgb), isDefault: true),
    (color: BoardItemWidget.selectedBorderColor, isDefault: false),
    (color: const Color(0xFF2C2C2C), isDefault: false),
    (color: const Color(0xFFE53935), isDefault: false),
    (color: const Color(0xFF43A047), isDefault: false),
    (color: const Color(0xFF8E24AA), isDefault: false),
  ];

  static const double _toolbarWidth = 400;
  static const double _toolbarHeight = 44;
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
        final selectedId = board.selectedConnectionId;
        if (selectedId == null) return const SizedBox.shrink();

        final connection = board.connectionById(selectedId);
        if (connection == null) return const SizedBox.shrink();

        final midpoint = board.connectionMidpointWorld(selectedId);
        if (midpoint == null) return const SizedBox.shrink();

        final screen = board.worldToScreen(midpoint);
        final minLeft = BoardWidgetBar.overlayInsetStart(context);
        final minTop = safePadding.top + _edgeInset + 56;
        final paletteBottom = BoardWidgetBar.canvasInsetBottom(context);
        final maxLeft = viewport.width - _toolbarWidth - _edgeInset;
        final maxTop = viewport.height -
            _toolbarHeight -
            safePadding.bottom -
            paletteBottom -
            _edgeInset;

        var left = screen.dx - _toolbarWidth / 2;
        var top = screen.dy - _toolbarHeight - 12;
        left = left.clamp(minLeft, maxLeft);
        top = top.clamp(minTop, maxTop);

        return SizedBox.expand(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
              left: left,
              top: top,
              width: _toolbarWidth,
              height: _toolbarHeight,
              child: Material(
                key: const Key('board-connection-toolbar'),
                color: CustomColors.foreground,
                elevation: 3,
                shadowColor: Colors.black26,
                borderRadius: BorderRadius.circular(22),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      for (final preset in _presetColors)
                        _ColorSwatch(
                          color: preset.color,
                          selected: preset.isDefault
                              ? connection.colorArgb == null
                              : connection.displayColor == preset.color,
                          onTap: () {
                            if (preset.isDefault) {
                              board.updateConnection(
                                selectedId,
                                resetColor: true,
                              );
                            } else {
                              board.updateConnection(
                                selectedId,
                                colorArgb: preset.color.toARGB32(),
                              );
                            }
                          },
                        ),
                      _CustomColorButton(
                        onTap: () => _openCustomColor(context, board, selectedId, connection),
                      ),
                      const VerticalDivider(width: 12, indent: 10, endIndent: 10),
                      for (final w in widthOptions)
                        _WidthChip(
                          width: w,
                          selected: (connection.strokeWidth - w).abs() < 0.01,
                          onTap: () => board.updateConnection(
                            selectedId,
                            strokeWidth: w,
                          ),
                        ),
                      const Spacer(),
                      IconButton(
                        key: const Key('board-connection-delete'),
                        tooltip: 'Delete connection',
                        icon: Icon(Icons.delete_outline, size: 20, color: CustomColors.text),
                        visualDensity: VisualDensity.compact,
                        onPressed: board.deleteSelectedConnection,
                      ),
                    ],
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

  Future<void> _openCustomColor(
    BuildContext context,
    ControllerBoard board,
    String selectedId,
    BoardConnectionModel connection,
  ) async {
    final result = await showDialog<BoardColorEditResult>(
      context: context,
      builder: (context) => BoardColorEditDialog(
        initialColor: connection.displayColor,
        initialLabel: '',
      ),
    );
    if (result == null) return;
    board.updateConnection(
      selectedId,
      colorArgb: result.color.toARGB32(),
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            border: Border.all(
              color: selected
                  ? BoardItemWidget.selectedBorderColor
                  : BoardItemWidget.borderColor,
              width: selected ? 2 : 1,
            ),
          ),
        ),
      ),
    );
  }
}

class _CustomColorButton extends StatelessWidget {
  const _CustomColorButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: BoardItemWidget.borderColor),
          ),
          child: Icon(Icons.palette_outlined, size: 14, color: CustomColors.text),
        ),
      ),
    );
  }
}

class _WidthChip extends StatelessWidget {
  const _WidthChip({
    required this.width,
    required this.selected,
    required this.onTap,
  });

  final double width;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 2),
      child: Material(
        color: selected
            ? BoardItemWidget.selectedBorderColor.withValues(alpha: 0.12)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            width: 22,
            height: 28,
            child: Center(
              child: Container(
                width: 14,
                height: width.clamp(1, 6),
                decoration: BoxDecoration(
                  color: CustomColors.text,
                  borderRadius: BorderRadius.circular(width),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
