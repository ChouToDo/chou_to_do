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
import 'package:chou_to_do_core/model/board/board_header_model.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_color_edit_dialog.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_widget_bar.dart';

/// Text color controls for a selected board heading.
class BoardHeaderToolbar extends ConsumerWidget {
  const BoardHeaderToolbar({
    super.key,
    required this.viewport,
    required this.safePadding,
  });

  final Size viewport;
  final EdgeInsets safePadding;

  static const double _toolbarHeight = 40;
  static const double _edgeInset = 8;

  static List<({Color color, bool isDefault})> get _presetColors => [
    (color: CustomColors.text, isDefault: true),
    (color: CustomColors.signature, isDefault: false),
    (color: CustomColors.warning, isDefault: false),
    (color: CustomColors.red, isDefault: false),
    (color: CustomColors.green, isDefault: false),
    (color: CustomColors.purple, isDefault: false),
  ];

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
        if (board.pinnedItemId != null) return const SizedBox.shrink();
        if (board.selectedItemIds.length != 1) return const SizedBox.shrink();

        final selectedId = board.selectedItemIds.first;
        final item = board.itemById(selectedId);
        if (item is! BoardHeaderModel) return const SizedBox.shrink();

        final live = board.liveDragPositions.value[selectedId];
        final worldTop = live ?? item.position;
        final anchor = board.worldToScreen(
          Offset(worldTop.dx + item.size.width / 2, worldTop.dy),
        );

        const swatchCount = 6;
        const customButton = 1;
        const paddingH = 16.0;
        const swatchWidth = 26.0;
        final toolbarWidth =
            paddingH * 2 + (swatchCount + customButton) * swatchWidth;

        final minLeft = BoardWidgetBar.overlayInsetStart(context);
        final minTop = safePadding.top + _edgeInset + 56;
        final paletteBottom = BoardWidgetBar.canvasInsetBottom(context);
        final maxLeft = viewport.width - toolbarWidth - _edgeInset;
        final maxTop = viewport.height -
            _toolbarHeight -
            safePadding.bottom -
            paletteBottom -
            _edgeInset;

        var left = anchor.dx - toolbarWidth / 2;
        var top = anchor.dy - _toolbarHeight - 10;
        left = left.clamp(minLeft, maxLeft);
        top = top.clamp(minTop, maxTop);

        final displayInk = item.textColor ?? CustomColors.text;

        return SizedBox.expand(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: left,
                top: top,
                width: toolbarWidth,
                height: _toolbarHeight,
                child: Material(
                  key: const Key('board-header-toolbar'),
                  color: CustomColors.foreground,
                  elevation: 3,
                  shadowColor: Colors.black26,
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (final preset in _presetColors)
                          _HeaderColorSwatch(
                            color: preset.color,
                            selected: preset.isDefault
                                ? item.textColorValue == null
                                : item.textColorValue ==
                                    preset.color.toARGB32(),
                            onTap: () {
                              board.updateHeaderTextColor(
                                selectedId,
                                preset.isDefault ? null : preset.color.toARGB32(),
                              );
                            },
                          ),
                        _HeaderCustomColorButton(
                          onTap: () => _openCustomColor(
                            context,
                            board,
                            selectedId,
                            displayInk,
                          ),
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
    Color current,
  ) async {
    final result = await showDialog<BoardColorEditResult>(
      context: context,
      builder: (context) => BoardColorEditDialog(
        initialColor: current,
        initialLabel: '',
      ),
    );
    if (result == null) return;
    board.updateHeaderTextColor(selectedId, result.color.toARGB32());
  }
}

class _HeaderColorSwatch extends StatelessWidget {
  const _HeaderColorSwatch({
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
      padding: const EdgeInsets.symmetric(horizontal: 2),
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

class _HeaderCustomColorButton extends StatelessWidget {
  const _HeaderCustomColorButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2),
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
          child: Icon(
            Icons.palette_outlined,
            size: 14,
            color: CustomColors.text,
          ),
        ),
      ),
    );
  }
}