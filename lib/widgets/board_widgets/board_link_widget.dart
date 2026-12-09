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
import 'package:chou_to_do_core/model/board/board_link_model.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';

class BoardLinkWidget extends BoardItemWidget<BoardLinkModel> {
  const BoardLinkWidget({
    super.key,
    required BoardLinkModel link,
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
    required this.title,
    required this.cardCount,
    required this.onTitleChanged,
    required this.onOpen,
    super.onEditingChanged,
    super.isBoardSelected,
    super.onSelectionTap,
  }) : super(item: link);

  BoardLinkModel get link => item;

  final String title;
  final int cardCount;
  final ValueChanged<String> onTitleChanged;
  final VoidCallback onOpen;

  static String cardCountLabel(int count) =>
      count == 1 ? '1 card' : '$count cards';

  @override
  BoardItemWidgetState<BoardLinkModel, BoardLinkWidget> createState() =>
      _BoardLinkWidgetState();
}

class _BoardLinkWidgetState
    extends BoardItemWidgetState<BoardLinkModel, BoardLinkWidget> {
  final TextEditingController _controller = TextEditingController();
  final GlobalKey _titleKey = GlobalKey();
  late final FocusNode _focusNode;
  bool _editing = false;
  bool _stoppingEdit = false;

  @override
  bool get isSelected => _editing;

  @override
  bool prepareForDrag() => allowsEditing && !_editing;

  @override
  Color get chromeColor => Colors.transparent;

  @override
  bool get showChromeBorder => false;

  @override
  double get chromeElevation => 0;

  @override
  bool get showSelectionGlow => false;

  @override
  Clip get chromeClip => Clip.none;

  @override
  void initState() {
    super.initState();
    _controller.text = widget.title;
    _focusNode = FocusNode();
    _focusNode.addListener(_onFocusChange);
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

  @override
  void onContentTapAt(Offset local) {
    if (_editing || isDragging) return;
    if (_hitTitle(local)) {
      _startEditing();
      return;
    }
    widget.onOpen();
  }

  bool _hitTitle(Offset local) {
    final titleContext = _titleKey.currentContext;
    if (titleContext == null) return false;
    final titleBox = titleContext.findRenderObject();
    final itemBox = context.findRenderObject();
    if (titleBox is! RenderBox || itemBox is! RenderBox || !titleBox.hasSize) {
      return false;
    }
    final origin = itemBox.globalToLocal(titleBox.localToGlobal(Offset.zero));
    return (origin & titleBox.size).inflate(8).contains(local);
  }

  void _startEditing() {
    if (!allowsEditing) return;
    if (_stoppingEdit || _editing) return;
    if (_controller.text != widget.title) {
      _controller.text = widget.title;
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
    final fontSize = BoardGeometryModel.itemTextFontSize;
    final titleStyle = TextStyle(
      fontSize: fontSize,
      height: 1.2,
      fontWeight: FontWeight.w600,
      color: CustomColors.text,
    );
    final hintStyle = TextStyle(
      fontSize: fontSize,
      height: 1.2,
      fontWeight: FontWeight.w600,
      color: CustomColors.textDimmed,
    );
    final countStyle = TextStyle(
      fontSize: fontSize * 0.85,
      height: 1.2,
      color: CustomColors.textDimmed,
    );
    final displayTitle = _editing ? _controller.text : widget.title;

    return Column(
      key: ValueKey('link-body-${widget.link.id}'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: cardWidth,
          height: cardWidth,
          child: _BoardTile(
            linkId: widget.link.id,
            side: cardWidth,
          ),
        ),
        SizedBox(height: fontSize * 0.35),
        if (_editing)
          TextField(
            controller: _controller,
            focusNode: _focusNode,
            groupId: tapRegionGroupId,
            maxLines: 1,
            textAlign: TextAlign.center,
            style: titleStyle,
            decoration: InputDecoration(
              isCollapsed: true,
              border: InputBorder.none,
              hintText: 'New Board',
              hintStyle: hintStyle,
            ),
            onTapOutside: (_) => _stopEditing(),
            onChanged: widget.onTitleChanged,
          )
        else
          KeyedSubtree(
            key: ValueKey('link-title-${widget.link.id}'),
            child: Text(
              key: _titleKey,
              displayTitle.isEmpty ? 'New Board' : displayTitle,
              style: displayTitle.isEmpty ? hintStyle : titleStyle,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        SizedBox(height: fontSize * 0.15),
        Text(
          key: ValueKey('link-count-${widget.link.id}'),
          BoardLinkWidget.cardCountLabel(widget.cardCount),
          style: countStyle,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

class _BoardTile extends StatelessWidget {
  const _BoardTile({
    required this.linkId,
    required this.side,
  });

  final String linkId;
  final double side;

  @override
  Widget build(BuildContext context) {
    final radius = BoardItemWidget.cornerRadiusFor(Size(side, side));
    final innerInset = (side * 0.075).clamp(6.0, 14.0);
    final innerRadius = (radius - innerInset).clamp(4.0, radius);
    final iconSize = side * 0.28;

    return Material(
      key: ValueKey('link-tile-$linkId'),
      color: CustomColors.foreground,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(
          color: BoardItemWidget.borderColor,
          strokeAlign: BorderSide.strokeAlignInside,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(innerInset),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: CustomColors.background,
            borderRadius: BorderRadius.circular(innerRadius),
          ),
          child: Center(
            child: Icon(
              Icons.dashboard_outlined,
              size: iconSize,
              color: CustomColors.signature,
            ),
          ),
        ),
      ),
    );
  }
}
