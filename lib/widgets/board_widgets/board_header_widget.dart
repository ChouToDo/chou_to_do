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
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_header_model.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';

class BoardHeaderWidget extends BoardItemWidget<BoardHeaderModel> {
  const BoardHeaderWidget({
    super.key,
    required BoardHeaderModel header,
    required super.cameraScale,
    required super.onMove,
    required super.onMoveStart,
    required super.onMoveEnd,
    required super.onDelete,
    super.onContextSelect,
    super.onCopy,
    super.onCut,
    super.onPaste,
    super.canPaste,
    super.onDragGlobalMove,
    super.onLiveMove,
    super.onResize,
    super.onResizeStart,
    super.onResizeEnd,
    super.onResizeLiveSize,
    required this.onTextChanged,
    super.onEditingChanged,
    super.isBoardSelected,
    super.onSelectionTap,
  }) : super(item: header);

  BoardHeaderModel get header => item;

  final ValueChanged<String> onTextChanged;

  @override
  BoardItemWidgetState<BoardHeaderModel, BoardHeaderWidget> createState() =>
      _BoardHeaderWidgetState();
}

class _BoardHeaderWidgetState
    extends BoardItemWidgetState<BoardHeaderModel, BoardHeaderWidget> {
  final TextEditingController _controller = TextEditingController();
  late final FocusNode _focusNode;
  bool _editing = false;
  bool _stoppingEdit = false;

  @override
  bool get isSelected => _editing;

  @override
  bool prepareForDrag() => allowsEditing && !_editing;

  @override
  VoidCallback? get onContentTap => _startEditing;

  @override
  Color get chromeColor =>
      isSelected || widget.isBoardSelected || isDragging
          ? CustomColors.cardSurface.withValues(alpha: 0.92)
          : CustomColors.cardSurface.withValues(alpha: 0);

  @override
  bool get showChromeBorder =>
      isSelected || widget.isBoardSelected || isDragging || isResizing;

  @override
  double get chromeElevation => isDragging ? 2 : 0;

  @override
  void initState() {
    super.initState();
    _controller.text = widget.header.text;
    _focusNode = FocusNode();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(BoardHeaderWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_editing && _controller.text != widget.header.text) {
      _controller.text = widget.header.text;
    }
  }

  void _onFocusChange() {
    if (_stoppingEdit || !_editing) return;
    if (_focusNode.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _stoppingEdit) return;
      if (!_editing || _focusNode.hasFocus) return;
      _stopEditing();
    });
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _startEditing() {
    if (!allowsEditing) return;
    if (_stoppingEdit || _editing) return;
    if (_controller.text != widget.header.text) {
      _controller.text = widget.header.text;
    }
    setState(() => _editing = true);
    widget.onEditingChanged?.call(true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editing) _focusNode.requestFocus();
    });
  }

  void _stopEditing() {
    if (_stoppingEdit || !_editing) return;
    _stoppingEdit = true;
    if (_focusNode.hasFocus) {
      _focusNode.unfocus();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _stoppingEdit = false;
        return;
      }
      if (_editing) {
        setState(() => _editing = false);
        widget.onEditingChanged?.call(false);
      }
      _stoppingEdit = false;
    });
  }

  @override
  Widget buildContent(
    BuildContext context,
    double cardWidth,
    double cardHeight,
  ) {
    final fontSize = BoardGeometryModel.headerFontSize;
    final pad = BoardGeometryModel.headerContentPadding;
    final ink = widget.header.textColor ?? CustomColors.text;
    final textStyle = BoardGeometryModel.headerTextStyleFor(
      MediaQuery.sizeOf(context),
    ).copyWith(color: ink);
    final hintStyle = textStyle.copyWith(
      color: CustomColors.textDimmed.withValues(
        alpha: ink == CustomColors.text ? 0.5 : 0.65,
      ),
    );
    final text = widget.header.text;

    return Padding(
      key: ValueKey('header-body-${widget.header.id}'),
      padding: EdgeInsets.symmetric(horizontal: pad, vertical: pad * 0.65),
      child: _editing
          ? TextField(
              controller: _controller,
              focusNode: _focusNode,
              groupId: tapRegionGroupId,
              minLines: 1,
              maxLines: null,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.multiline,
              style: textStyle,
              decoration: InputDecoration(
                isCollapsed: true,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                hintText: BoardGeometryModel.headerPlaceholder,
                hintStyle: hintStyle,
              ),
              onTapOutside: (_) => _stopEditing(),
              onChanged: widget.onTextChanged,
            )
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _startEditing,
              child: Text(
                key: ValueKey('header-text-${widget.header.id}'),
                text.isEmpty
                    ? BoardGeometryModel.headerPlaceholder
                    : text,
                textAlign: TextAlign.center,
                style: text.isEmpty ? hintStyle : textStyle,
              ),
            ),
    );
  }
}
