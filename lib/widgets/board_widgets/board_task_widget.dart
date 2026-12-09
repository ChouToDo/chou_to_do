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
import 'package:flutter/services.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_task_model.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';

class BoardTaskWidget extends BoardItemWidget<BoardTaskModel> {
  const BoardTaskWidget({
    super.key,
    required BoardTaskModel task,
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
    required this.onToggleItem,
    required this.onItemTextChanged,
    this.onTitleChanged,
    this.onDescriptionChanged,
    required this.onAddItem,
    required this.onFitSize,
    required this.onContentHeight,
    super.onEditingChanged,
    super.isBoardSelected,
    super.onSelectionTap,
  }) : super(item: task);

  BoardTaskModel get task => item;

  final ValueChanged<String> onToggleItem;
  final void Function(String itemId, String text) onItemTextChanged;
  final ValueChanged<String>? onTitleChanged;
  final ValueChanged<String>? onDescriptionChanged;
  final String? Function() onAddItem;
  final VoidCallback onFitSize;
  final ValueChanged<double> onContentHeight;

  @override
  BoardItemWidgetState<BoardTaskModel, BoardTaskWidget> createState() =>
      _BoardTaskWidgetState();
}

class _BoardTaskWidgetState
    extends BoardItemWidgetState<BoardTaskModel, BoardTaskWidget> {
  static Color get _accent => CustomColors.signature;
  static Color get _ink => CustomColors.text;
  static Color get _muted => CustomColors.textDimmed;

  static const String _titleSlotId = '__task_title__';
  static const String _descSlotId = '__task_desc__';

  final TextEditingController _controller = TextEditingController();
  final GlobalKey _editorKey = GlobalKey();
  final GlobalKey _bodyColumnKey = GlobalKey();
  late final FocusNode _focusNode;
  String? _editingItemId;
  bool _stoppingEdit = false;
  bool _measureScheduled = false;

  @override
  bool get isSelected => _editingItemId != null;

  @override
  bool prepareForDrag() => allowsEditing && _editingItemId == null;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode(onKeyEvent: _onEditorKeyEvent);
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void reassemble() {
    super.reassemble();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onFitSize();
      _scheduleMeasure();
    });
  }

  void _scheduleMeasure() {
    if (_measureScheduled) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      _measureAndGrow();
    });
  }

  void _measureAndGrow() {
    if (!mounted) return;
    final box = _bodyColumnKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    widget.onContentHeight(box.size.height);
  }

  void _onFocusChange() {
    if (_stoppingEdit || _editingItemId == null) return;
    if (_focusNode.hasFocus) return;
    // FocusNode notifies listeners while unfocusing. Wait a frame so the
    // field is not removed during notifyListeners() / AXTree updates.
    final itemId = _editingItemId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _stoppingEdit) return;
      if (_editingItemId != itemId) return;
      if (_focusNode.hasFocus) return;
      _stopEditing();
    });
  }

  void _bindItem(String itemId, {int? cursorOffset}) {
    final String text;
    if (itemId == _titleSlotId) {
      text = widget.task.title;
    } else if (itemId == _descSlotId) {
      text = widget.task.description;
    } else {
      text = widget.task.items
              .where((item) => item.id == itemId)
              .map((item) => item.text)
              .firstOrNull ??
          '';
    }
    final offset = (cursorOffset ?? text.length).clamp(0, text.length);
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
  }

  KeyEventResult _onEditorKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      if (_isCursorOnLastLine() && _moveEditing(1)) {
        return KeyEventResult.handled;
      }
    } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      if (_isCursorOnFirstLine() && _moveEditing(-1)) {
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  bool _isCursorOnFirstLine() {
    final offset = _controller.selection.extentOffset;
    if (offset <= 0) return true;
    return !_controller.text.substring(0, offset).contains('\n');
  }

  bool _isCursorOnLastLine() {
    final text = _controller.text;
    final offset = _controller.selection.extentOffset;
    if (offset < 0 || offset >= text.length) return true;
    return !text.substring(offset).contains('\n');
  }

  bool _moveEditing(int delta) {
    final items = widget.task.items;
    final index = items.indexWhere((item) => item.id == _editingItemId);
    if (index < 0) return false;
    final next = index + delta;
    if (next < 0 || next >= items.length) return false;
    final cursorOffset = delta < 0 ? items[next].text.length : 0;
    _startEditing(items[next].id, cursorOffset: cursorOffset);
    return true;
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _startEditing(String itemId, {int? cursorOffset}) {
    if (!allowsEditing) return;
    if (_stoppingEdit) return;
    if (_editingItemId == itemId) return;
    final alreadyEditing = _editingItemId != null;
    _bindItem(itemId, cursorOffset: cursorOffset ?? 0);
    setState(() => _editingItemId = itemId);
    if (!alreadyEditing) {
      widget.onEditingChanged?.call(true);
    }
    widget.onFitSize();
    _scheduleMeasure();
    if (!alreadyEditing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _editingItemId == itemId) _focusNode.requestFocus();
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _editingItemId == itemId && !_focusNode.hasFocus) {
          _focusNode.requestFocus();
        }
      });
    }
  }

  void _stopEditing() {
    if (_stoppingEdit) return;
    if (_editingItemId == null) return;
    _stoppingEdit = true;
    if (_focusNode.hasFocus) {
      _focusNode.unfocus();
    }
    // Drop the field on the next frame so the accessibility tree can
    // detach the focused node before it leaves the widget tree.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _stoppingEdit = false;
        return;
      }
      if (_editingItemId != null) {
        setState(() => _editingItemId = null);
        widget.onEditingChanged?.call(false);
        widget.onFitSize();
        _scheduleMeasure();
      }
      _stoppingEdit = false;
    });
  }

  void _addAndEdit() {
    if (!allowsEditing || isDragging) return;
    final id = widget.onAddItem();
    if (id == null) return;
    _startEditing(id);
  }

  void _toggle(String itemId) {
    if (!allowsEditing || isDragging) return;
    widget.onToggleItem(itemId);
    setState(() {});
  }

  Widget _checkbox(BoardTaskItem item, double side) {
    return GestureDetector(
      key: ValueKey('task-check-${item.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: isDragging ? null : () => _toggle(item.id),
      child: SizedBox(
        width: side,
        height: side,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: item.done
                ? _accent.withValues(alpha: 0.10)
                : Colors.transparent,
            shape: BoxShape.circle,
            border: Border.all(
              color: item.done ? _accent : _muted.withValues(alpha: 0.65),
              width: (side * 0.095).clamp(1.5, 2.8),
            ),
          ),
          child: item.done
              ? Icon(Icons.check_rounded, size: side * 0.68, color: _accent)
              : null,
        ),
      ),
    );
  }

  Widget _headerSection(double font) {
    final editingTitle = _editingItemId == _titleSlotId;
    final titleText = widget.task.title;
    final titleStyle = TextStyle(
      fontSize: font * 1.12,
      fontWeight: FontWeight.w700,
      height: BoardGeometryModel.taskTextHeightFactor,
      color: _ink,
    );
    final titleHintStyle = titleStyle.copyWith(
      color: _muted.withValues(alpha: 0.55),
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(
          Icons.drag_indicator,
          size: font * 1.12,
          color: _muted.withValues(alpha: 0.72),
        ),
        SizedBox(width: font * 0.25),
        Expanded(
          child: editingTitle
              ? TextField(
                  key: _editorKey,
                  controller: _controller,
                  focusNode: _focusNode,
                  groupId: tapRegionGroupId,
                  maxLines: null,
                  minLines: 1,
                  style: titleStyle,
                  cursorWidth: 1,
                  scrollPadding: EdgeInsets.zero,
                  decoration: InputDecoration(
                    isCollapsed: true,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                    hintText: 'Title',
                    hintStyle: titleHintStyle,
                  ),
                  onTapOutside: (_) => _stopEditing(),
                  onChanged: (text) {
                    widget.onTitleChanged?.call(text);
                    widget.onFitSize();
                    _scheduleMeasure();
                  },
                )
              : GestureDetector(
                  key: ValueKey('task-title-${widget.task.id}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: isDragging
                      ? null
                      : () => _startEditing(
                            _titleSlotId,
                            cursorOffset: titleText.length,
                          ),
                  child: Text(
                    titleText.isEmpty ? 'Title' : titleText,
                    style: titleText.isEmpty ? titleHintStyle : titleStyle,
                  ),
                ),
        ),
        SizedBox(width: font * 0.4),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: isDragging
              ? null
              : () => _startEditing(
                    _titleSlotId,
                    cursorOffset: titleText.length,
                  ),
          child: Icon(
            Icons.more_horiz_rounded,
            size: font * 1.20,
            color: _muted.withValues(alpha: 0.78),
          ),
        ),
      ],
    );
  }

  Widget _descriptionSection(double font) {
    final editingDesc = _editingItemId == _descSlotId;
    final descText = widget.task.description;
    final descStyle = TextStyle(
      fontSize: font * 0.92,
      height: BoardGeometryModel.taskTextHeightFactor,
      color: _ink.withValues(alpha: 0.72),
    );
    final descHintStyle = descStyle.copyWith(
      color: _muted.withValues(alpha: 0.50),
    );

    return Padding(
      padding: EdgeInsets.only(top: font * 0.45),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: editingDesc
                ? TextField(
                    key: _editorKey,
                    controller: _controller,
                    focusNode: _focusNode,
                    groupId: tapRegionGroupId,
                    maxLines: null,
                    minLines: 1,
                    style: descStyle,
                    cursorWidth: 1,
                    scrollPadding: EdgeInsets.zero,
                    decoration: InputDecoration(
                      isCollapsed: true,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                      hintText: 'Description',
                      hintStyle: descHintStyle,
                    ),
                    onTapOutside: (_) => _stopEditing(),
                    onChanged: (text) {
                      widget.onDescriptionChanged?.call(text);
                      widget.onFitSize();
                      _scheduleMeasure();
                    },
                  )
                : GestureDetector(
                    key: ValueKey('task-desc-${widget.task.id}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: isDragging
                        ? null
                        : () => _startEditing(
                              _descSlotId,
                              cursorOffset: descText.length,
                            ),
                    child: Text(
                      descText.isEmpty ? 'Description' : descText,
                      style: descText.isEmpty ? descHintStyle : descStyle,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _compactTopDots(double font) {
    return Padding(
      padding: EdgeInsets.only(bottom: font * 0.55),
      child: Row(
        children: [
          GestureDetector(
            key: ValueKey('task-more-${widget.task.id}'),
            behavior: HitTestBehavior.opaque,
            onTap: isDragging
                ? null
                : () => _startEditing(
                      _titleSlotId,
                      cursorOffset: widget.task.title.length,
                    ),
            child: Icon(
              Icons.more_horiz_rounded,
              size: font * 1.25,
              color: _muted.withValues(alpha: 0.78),
            ),
          ),
        ],
      ),
    );
  }

  Widget _itemRow(
    BoardTaskItem item,
    TextStyle textStyle,
    TextStyle hintStyle, {
    required double checkboxSide,
    required double checkboxGap,
    required double itemSpacing,
    required double topPad,
  }) {
    final editing = _editingItemId == item.id;
    final display = item.text;
    final doneStyle = textStyle.copyWith(
      color: _muted.withValues(alpha: 0.92),
      decoration: TextDecoration.lineThrough,
      decorationColor: _muted.withValues(alpha: 0.78),
    );
    final uncheckedStyle = textStyle.copyWith(
      color: _ink.withValues(alpha: 0.70),
    );

    return Padding(
      key: ValueKey('task-item-${item.id}'),
      padding: EdgeInsets.only(bottom: itemSpacing),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: topPad),
            child: _checkbox(item, checkboxSide),
          ),
          SizedBox(width: checkboxGap),
          Expanded(
            child: editing
                ? TextField(
                    key: _editorKey,
                    controller: _controller,
                    focusNode: _focusNode,
                    groupId: tapRegionGroupId,
                    maxLines: null,
                    minLines: 1,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                    textAlignVertical: TextAlignVertical.top,
                    cursorWidth: 1,
                    scrollPadding: EdgeInsets.zero,
                    style: textStyle,
                    decoration: InputDecoration(
                      isCollapsed: true,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                      hintText: BoardGeometryModel.taskItemHint,
                      hintStyle: hintStyle,
                    ),
                    onTapOutside: (_) => _stopEditing(),
                    onChanged: (text) {
                      widget.onItemTextChanged(item.id, text);
                      widget.onFitSize();
                      _scheduleMeasure();
                    },
                  )
                : GestureDetector(
                    onTap: isDragging ? null : () => _startEditing(item.id),
                    behavior: HitTestBehavior.opaque,
                    child: Text(
                      key: ValueKey('task-text-${item.id}'),
                      display.isEmpty
                          ? BoardGeometryModel.taskItemHint
                          : display,
                      style: display.isEmpty
                          ? hintStyle
                          : (item.done ? doneStyle : uncheckedStyle),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _addRow(
    TextStyle hintStyle, {
    required double checkboxSide,
    required double checkboxGap,
  }) {
    return GestureDetector(
      key: ValueKey('task-add-${widget.task.id}'),
      onTap: isDragging ? null : _addAndEdit,
      behavior: HitTestBehavior.opaque,
      child: Row(
        children: [
          Icon(
            Icons.add,
            size: checkboxSide,
            color: _muted,
          ),
          SizedBox(width: checkboxGap),
          Expanded(
            child: Text(
              BoardGeometryModel.taskAddLabel,
              style: hintStyle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget buildContent(
    BuildContext context,
    double cardWidth,
    double cardHeight,
  ) {
    final viewport = MediaQuery.sizeOf(context);
    final font = BoardGeometryModel.taskFontFor(viewport);
    final pad = BoardGeometryModel.taskPaddingFor(viewport);
    final checkboxSide = BoardGeometryModel.taskCheckboxExtentFor(viewport);
    final checkboxGap = BoardGeometryModel.taskCheckboxGapFor(viewport);
    final itemSpacing = BoardGeometryModel.taskItemSpacingFor(viewport);
    final topPad = BoardGeometryModel.taskCheckboxTopPadFor(viewport);
    final baseStyle = BoardGeometryModel.taskTextStyleFor(viewport);
    final textStyle = baseStyle.copyWith(color: _ink);
    final hintStyle = baseStyle.copyWith(color: _muted);
    final items = widget.task.items;
    final addRow = _addRow(
      hintStyle,
      checkboxSide: checkboxSide,
      checkboxGap: checkboxGap,
    );
    final isEditing = _editingItemId != null;
    final showFullHeader = isEditing ||
        widget.task.title.trim().isNotEmpty ||
        widget.task.description.trim().isNotEmpty;
    final showDescription =
        isEditing || widget.task.description.trim().isNotEmpty;

    return Padding(
      key: ValueKey('task-body-${widget.task.id}'),
      padding: EdgeInsets.all(pad),
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          key: _bodyColumnKey,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showFullHeader) ...[
              _headerSection(font),
              if (showDescription) _descriptionSection(font),
              SizedBox(height: font * 0.70),
            ] else
              _compactTopDots(font),
            for (final item in items)
              _itemRow(
                item,
                textStyle,
                hintStyle,
                checkboxSide: checkboxSide,
                checkboxGap: checkboxGap,
                itemSpacing: itemSpacing,
                topPad: topPad,
              ),
            if (allowsEditing) addRow,
          ],
        ),
      ),
    );
  }
}
