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
import 'package:chou_to_do_core/model/board/board_note_model.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';

class BoardNoteWidget extends BoardItemWidget<BoardNoteModel> {
  const BoardNoteWidget({
    super.key,
    required BoardNoteModel note,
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
    required this.onTitleChanged,
    required this.onTextChanged,
    super.onEditingChanged,
    super.isBoardSelected,
    super.onSelectionTap,
  }) : super(item: note);

  BoardNoteModel get note => item;

  final ValueChanged<String> onTitleChanged;
  final ValueChanged<String> onTextChanged;

  @override
  BoardItemWidgetState<BoardNoteModel, BoardNoteWidget> createState() =>
      _BoardNoteWidgetState();
}

enum _NoteEditSlot { none, title, body }

class _BoardNoteWidgetState
    extends BoardItemWidgetState<BoardNoteModel, BoardNoteWidget> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();
  final GlobalKey _titleKey = GlobalKey();
  late final FocusNode _titleFocus;
  late final FocusNode _bodyFocus;
  _NoteEditSlot _slot = _NoteEditSlot.none;
  bool _stoppingEdit = false;

  bool get _editing => _slot != _NoteEditSlot.none;

  @override
  bool get isSelected => _editing;

  @override
  bool prepareForDrag() => allowsEditing && !_editing;

  @override
  void initState() {
    super.initState();
    _titleController.text = widget.note.title;
    _bodyController.text = widget.note.text;
    _titleFocus = FocusNode()..addListener(_onTitleFocusChange);
    _bodyFocus = FocusNode()..addListener(_onBodyFocusChange);
  }

  @override
  void didUpdateWidget(BoardNoteWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_slot != _NoteEditSlot.title &&
        _titleController.text != widget.note.title) {
      _titleController.text = widget.note.title;
    }
    if (_slot != _NoteEditSlot.body &&
        _bodyController.text != widget.note.text) {
      _bodyController.text = widget.note.text;
    }
  }

  void _onTitleFocusChange() =>
      _onFocusLost(_NoteEditSlot.title, _titleFocus);

  void _onBodyFocusChange() => _onFocusLost(_NoteEditSlot.body, _bodyFocus);

  void _onFocusLost(_NoteEditSlot slot, FocusNode node) {
    if (_stoppingEdit || _slot != slot) return;
    if (node.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _stoppingEdit) return;
      if (_slot != slot || node.hasFocus) return;
      _stopEditing();
    });
  }

  @override
  void dispose() {
    _titleFocus.removeListener(_onTitleFocusChange);
    _bodyFocus.removeListener(_onBodyFocusChange);
    _titleController.dispose();
    _bodyController.dispose();
    _titleFocus.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  @override
  void onContentTapAt(Offset local) {
    if (_editing || isDragging) return;
    _startEditing(_hitTitle(local) ? _NoteEditSlot.title : _NoteEditSlot.body);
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
    return (origin & titleBox.size).inflate(6).contains(local);
  }

  void _startEditing(_NoteEditSlot slot) {
    if (!allowsEditing) return;
    if (_stoppingEdit || slot == _NoteEditSlot.none || _slot == slot) return;
    if (slot == _NoteEditSlot.title) {
      if (_titleController.text != widget.note.title) {
        _titleController.text = widget.note.title;
      }
    } else if (_bodyController.text != widget.note.text) {
      _bodyController.text = widget.note.text;
    }
    setState(() => _slot = slot);
    widget.onEditingChanged?.call(true);
    final node = slot == _NoteEditSlot.title ? _titleFocus : _bodyFocus;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _slot == slot) node.requestFocus();
    });
  }

  void _stopEditing() {
    if (_stoppingEdit || !_editing) return;
    _stoppingEdit = true;
    final node = _slot == _NoteEditSlot.title ? _titleFocus : _bodyFocus;
    if (node.hasFocus) {
      node.unfocus();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _stoppingEdit = false;
        return;
      }
      if (_editing) {
        setState(() => _slot = _NoteEditSlot.none);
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
    final scale = (cardWidth / 240.0).clamp(1.0, 2.5);
    final fontSize = BoardGeometryModel.itemTextFontSize * scale;
    final pad = BoardGeometryModel.itemContentPadding * scale;
    final titleStyle = TextStyle(
      fontSize: fontSize * 1.08,
      height: 1.25,
      fontWeight: FontWeight.w700,
      color: CustomColors.text,
    );
    final titleHintStyle = titleStyle.copyWith(color: CustomColors.textDimmed);
    final textStyle = TextStyle(
      fontSize: fontSize,
      height: 1.3,
      color: CustomColors.text,
    );
    final hintStyle = TextStyle(
      fontSize: fontSize,
      color: CustomColors.textDimmed,
    );

    final showTitle = showsOptionalTitle(widget.note.title);
    return Padding(
      key: ValueKey('note-body-${widget.note.id}'),
      padding: EdgeInsets.all(pad),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final gap = (pad * 0.55).clamp(0.0, constraints.maxHeight * 0.12);
          final maxTitle = constraints.maxHeight - gap;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showTitle) ...[
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxTitle),
                  child: _titleSection(titleStyle, titleHintStyle),
                ),
                SizedBox(height: gap),
              ],
              Expanded(child: _bodySection(textStyle, hintStyle)),
            ],
          );
        },
      ),
    );
  }

  Widget _titleSection(TextStyle titleStyle, TextStyle titleHintStyle) {
    final title = widget.note.title;
    final editing = _slot == _NoteEditSlot.title;
    return KeyedSubtree(
      key: ValueKey('note-title-${widget.note.id}'),
      child: editing
          ? TextField(
              controller: _titleController,
              focusNode: _titleFocus,
              groupId: tapRegionGroupId,
              maxLines: 1,
              style: titleStyle,
              textAlignVertical: TextAlignVertical.center,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: 'Title',
                hintStyle: titleHintStyle,
              ),
              onTapOutside: (_) => _stopEditing(),
              onChanged: widget.onTitleChanged,
            )
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _startEditing(_NoteEditSlot.title),
              child: SizedBox(
                key: _titleKey,
                width: double.infinity,
                child: Text(
                  title.isEmpty ? 'Title' : title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: title.isEmpty ? titleHintStyle : titleStyle,
                ),
              ),
            ),
    );
  }

  Widget _bodySection(TextStyle textStyle, TextStyle hintStyle) {
    final text = widget.note.text;
    if (_slot == _NoteEditSlot.body) {
      return TextField(
        controller: _bodyController,
        focusNode: _bodyFocus,
        groupId: tapRegionGroupId,
        expands: true,
        maxLines: null,
        keyboardType: TextInputType.multiline,
        textAlignVertical: TextAlignVertical.top,
        style: textStyle,
        decoration: InputDecoration(
          isCollapsed: true,
          border: InputBorder.none,
          hintText: 'Write a note',
          hintStyle: hintStyle,
        ),
        onTapOutside: (_) => _stopEditing(),
        onChanged: widget.onTextChanged,
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _startEditing(_NoteEditSlot.body),
      child: Align(
        alignment: Alignment.topLeft,
        child: Text(
          key: ValueKey('note-text-${widget.note.id}'),
          text.isEmpty ? 'Write a note' : text,
          style: text.isEmpty ? hintStyle : textStyle,
        ),
      ),
    );
  }
}
