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
import 'package:chou_to_do_core/model/board/board_group_color_recents.dart';
import 'package:chou_to_do_core/model/board/board_item_model.dart';
import 'package:chou_to_do_core/model/board/board_kanban_model.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_color_edit_dialog.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';

/// Visual size of color chips and the custom picker (matches header toolbar).
const double _groupBarControlSize = 22;

/// Minimum hit target for group-bar actions (touch / pointer).
const double _groupBarMinTapExtent = 36;

/// Extra space reserved above the widget so the pill can receive hits.
const double boardItemGroupBarSlotTopExtra =
    _groupBarMinTapExtent + 10;

/// Group name pill floated above the widget top-right (selection only).
class BoardItemGroupBar extends ConsumerStatefulWidget {
  const BoardItemGroupBar({
    super.key,
    required this.item,
    required this.visible,
    required this.fontSize,
    required this.tapRegionGroupId,
  });

  final BoardItemModel item;
  final bool visible;
  final double fontSize;
  final Object tapRegionGroupId;

  @override
  ConsumerState<BoardItemGroupBar> createState() => _BoardItemGroupBarState();
}

class _BoardItemGroupBarState extends ConsumerState<BoardItemGroupBar> {
  final TextEditingController _controller = TextEditingController();
  late final FocusNode _focus;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _controller.text = widget.item.groupName;
    _focus = FocusNode()..addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant BoardItemGroupBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_editing && _controller.text != widget.item.groupName) {
      _controller.text = widget.item.groupName;
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChange);
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_focus.hasFocus || !_editing) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _focus.hasFocus) return;
      _stopEditing();
    });
  }

  ControllerBoard get _board => ref.read(boardController);

  int _defaultGroupColorArgb() {
    final recents = _board.recentGroupColorValues;
    if (recents.isNotEmpty) return recents.first;
    return BoardKanbanModel.cardAccentPalette.first;
  }

  void _commitName(String value) {
    final color = widget.item.groupColorValue;
    _board.updateItemGroup(
      widget.item.id,
      groupName: value,
      groupColorValue: color == null && value.trim().isNotEmpty
          ? _defaultGroupColorArgb()
          : null,
    );
  }

  Future<void> _openCustomColor(BuildContext context) async {
    final item = widget.item;
    final initial = item.groupColorValue != null
        ? Color(item.groupColorValue!)
        : CustomColors.signature;
    final result = await showDialog<BoardColorEditResult>(
      context: context,
      builder: (context) => BoardColorEditDialog(
        initialColor: initial,
        initialLabel: '',
      ),
    );
    if (result == null || !mounted) return;
    _board.updateItemGroup(
      item.id,
      groupColorValue: result.color.toARGB32(),
    );
  }

  void _startEditing() {
    if (!widget.visible) return;
    _controller.text = widget.item.groupName;
    setState(() => _editing = true);
    _focus.requestFocus();
  }

  void _stopEditing() {
    if (!_editing) return;
    _commitName(_controller.text);
    setState(() => _editing = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.visible) return const SizedBox.shrink();

    final board = ref.watch(boardController);
    final item = widget.item;
    final fontSize = widget.fontSize.clamp(12.0, 18.0);
    final controlSize = _groupBarControlSize;
    final recentColors = board.recentGroupColorValues
        .take(BoardGroupColorRecents.maxCount);
    final groupColor = item.groupColorValue != null
        ? Color(item.groupColorValue!)
        : null;
    final ink = groupColor != null ? CustomColors.background : CustomColors.text;
    final style = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w600,
      color: ink,
    );
    final hintStyle = style.copyWith(
      color: groupColor != null
          ? ink.withValues(alpha: 0.72)
          : CustomColors.textDimmed,
    );
    final empty = item.groupName.trim().isEmpty;
    final padH = fontSize * 0.5;
    final padV = fontSize * 0.2;

    return KeyedSubtree(
      key: ValueKey('item-group-bar-${item.id}'),
      child: Material(
        color: groupColor ?? CustomColors.cardSurface,
        elevation: 3,
        shadowColor: Colors.black38,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(
            color: groupColor != null
                ? Colors.white.withValues(alpha: 0.16)
                : BoardItemWidget.borderColor,
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(padH, padV, padH, padV),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final swatch in recentColors)
                _GroupColorChip(
                  itemId: item.id,
                  colorValue: swatch,
                  selected: item.groupColorValue == swatch,
                  size: controlSize,
                  onDark: groupColor != null,
                  onTap: () => board.updateItemGroup(
                    item.id,
                    groupColorValue: swatch,
                  ),
                ),
              _GroupCustomColorButton(
                key: ValueKey('item-group-color-custom-${item.id}'),
                size: controlSize,
                ink: ink,
                onDark: groupColor != null,
                onTap: () => _openCustomColor(context),
              ),
              if (item.hasGroupChrome)
                _GroupBarTapTarget(
                  key: ValueKey('item-group-clear-${item.id}'),
                  onTap: () => board.updateItemGroup(item.id, clear: true),
                  child: Icon(
                    Icons.close,
                    size: controlSize * 0.78,
                    color: ink.withValues(alpha: 0.85),
                  ),
                ),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: fontSize * 8),
                child: _GroupBarTapTarget(
                  key: ValueKey('item-group-name-hit-${item.id}'),
                  onTap: _startEditing,
                  padding: EdgeInsets.symmetric(horizontal: padH * 0.35),
                  child: _editing
                      ? SizedBox(
                          width: fontSize * 6,
                          child: TextField(
                            key: ValueKey('item-group-name-${item.id}'),
                            controller: _controller,
                            focusNode: _focus,
                            groupId: widget.tapRegionGroupId,
                            maxLines: 1,
                            textAlign: TextAlign.right,
                            style: style,
                            cursorColor: ink,
                            decoration: InputDecoration(
                              isCollapsed: true,
                              isDense: true,
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              hintText: 'Group',
                              hintStyle: hintStyle,
                            ),
                            onChanged: _commitName,
                            onSubmitted: (_) => _stopEditing(),
                            onTapOutside: (_) => _stopEditing(),
                          ),
                        )
                      : Text(
                          key: ValueKey('item-group-name-${item.id}'),
                          empty ? 'Group' : item.groupName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: empty ? hintStyle : style,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GroupBarTapTarget extends StatelessWidget {
  const _GroupBarTapTarget({
    super.key,
    required this.onTap,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  final VoidCallback onTap;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: padding,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: _groupBarMinTapExtent,
            minHeight: _groupBarMinTapExtent,
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _GroupColorChip extends StatelessWidget {
  const _GroupColorChip({
    required this.itemId,
    required this.colorValue,
    required this.selected,
    required this.size,
    required this.onDark,
    required this.onTap,
  });

  final String itemId;
  final int colorValue;
  final bool selected;
  final double size;
  final bool onDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _GroupBarTapTarget(
      key: ValueKey('item-group-color-$itemId-$colorValue'),
      onTap: onTap,
      padding: const EdgeInsets.only(right: 2),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Color(colorValue),
          shape: BoxShape.circle,
          border: Border.all(
            color: selected
                ? (onDark ? CustomColors.background : CustomColors.signature)
                : CustomColors.transparent,
            width: selected ? 2 : 0,
          ),
        ),
      ),
    );
  }
}

class _GroupCustomColorButton extends StatelessWidget {
  const _GroupCustomColorButton({
    super.key,
    required this.size,
    required this.ink,
    required this.onDark,
    required this.onTap,
  });

  final double size;
  final Color ink;
  final bool onDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final border = onDark
        ? ink.withValues(alpha: 0.55)
        : CustomColors.text.withValues(alpha: 0.35);
    return _GroupBarTapTarget(
      onTap: onTap,
      padding: const EdgeInsets.only(right: 2),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: border, width: 1.25),
        ),
        child: Icon(
          Icons.palette_outlined,
          size: size * 0.64,
          color: ink.withValues(alpha: 0.9),
        ),
      ),
    );
  }
}