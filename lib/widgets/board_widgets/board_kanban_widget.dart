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

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_kanban_model.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';

enum _KanbanEditField { boardTitle, title, subtitle, assignee, columnTitle }

class BoardKanbanWidget extends BoardItemWidget<BoardKanbanModel> {
  const BoardKanbanWidget({
    super.key,
    required BoardKanbanModel kanban,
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
    super.onEditingChanged,
    super.isBoardSelected,
    super.onSelectionTap,
    required this.onAddColumn,
    required this.onRenameColumn,
    required this.onSetWipLimit,
    required this.onRemoveColumn,
    required this.onReorderColumn,
    required this.onAddCard,
    required this.onUpdateCard,
    required this.onMoveCard,
    required this.onRemoveCard,
  }) : super(item: kanban);

  BoardKanbanModel get kanban => item;

  final String? Function() onAddColumn;
  final void Function(String columnId, String title) onRenameColumn;
  final void Function(String columnId, int? limit) onSetWipLimit;
  final void Function(String columnId, {bool deleteCards}) onRemoveColumn;
  final void Function(String columnId, int insertIndex) onReorderColumn;
  final String? Function(String columnId) onAddCard;
  final void Function(
    String cardId, {
    String? title,
    String? subtitle,
    String? assignee,
    DateTime? dueDate,
    bool clearDueDate,
    int? accentColorValue,
  }) onUpdateCard;
  final void Function(String cardId, String columnId, int insertIndex) onMoveCard;
  final ValueChanged<String> onRemoveCard;

  @override
  BoardItemWidgetState<BoardKanbanModel, BoardKanbanWidget> createState() =>
      _BoardKanbanWidgetState();
}

class _BoardKanbanWidgetState
    extends BoardItemWidgetState<BoardKanbanModel, BoardKanbanWidget> {
  static Color get _boardBg => CustomColors.foreground;
  static Color get _laneBg => CustomColors.background.withValues(alpha: 0.62);
  static Color get _laneBorder => CustomColors.text.withValues(alpha: 0.06);
  static Color get _cardBg => CustomColors.foreground;
  static Color get _cardBorder => CustomColors.text.withValues(alpha: 0.09);
  static Color get _ink => CustomColors.text;
  static Color get _muted => CustomColors.textDimmed;
  static Color get _accent => CustomColors.signature;
  static Color get _danger => CustomColors.red;

  final TextEditingController _editController = TextEditingController();
  late final FocusNode _editFocus;
  _KanbanEditField? _editField;
  String? _editColumnId;
  String? _editCardId;
  String _boardTitle = 'Sprint Board';
  bool _stoppingEdit = false;

  bool _active = false;
  bool _pinned = false;

  String? _selectedCardId;
  String? _draggingCardId;
  Offset? _dragGlobal;
  String? _draggingColumnId;
  final Map<String, GlobalKey> _columnKeys = {};
  final Map<String, GlobalKey> _columnHeaderKeys = {};

  @override
  bool get isSelected =>
      _active ||
      _editField != null ||
      _selectedCardId != null ||
      _draggingCardId != null ||
      _draggingColumnId != null;

  @override
  bool get blockPointerWhenSelected => _active;

  @override
  Size constrainResizeSize({
    required Size startSize,
    required Offset totalDelta,
    required Size viewport,
  }) {
    return BoardGeometryModel.clampKanbanSize(
      Size(
        startSize.width + totalDelta.dx,
        startSize.height + totalDelta.dy,
      ),
      viewport,
      columnCount: widget.kanban.columns.length,
    );
  }

  @override
  bool prepareForDrag() =>
      !_active &&
      super.prepareForDrag() &&
      _editField == null &&
      _draggingCardId == null &&
      _draggingColumnId == null;

  @override
  void initState() {
    super.initState();
    _editFocus = FocusNode(onKeyEvent: _onEditKey);
    _editFocus.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _editFocus.removeListener(_onFocusChange);
    _editController.dispose();
    _editFocus.dispose();
    super.dispose();
  }

  bool get _shouldPin =>
      _active ||
      _editField != null ||
      _draggingCardId != null ||
      _draggingColumnId != null;

  void _syncEditingPin() {
    final pin = _shouldPin;
    if (pin == _pinned) return;
    _pinned = pin;
    widget.onEditingChanged?.call(pin);
  }

  void _ensureActive() {
    if (_active) return;
    setState(() => _active = true);
    _syncEditingPin();
  }

  void _deactivate() {
  if (!_active &&
        _editField == null &&
        _selectedCardId == null &&
        _draggingCardId == null &&
        _draggingColumnId == null) {
      return;
    }
    if (_editField != null) {
      _stopEditing(commit: true);
    }
    setState(() {
      _active = false;
      _selectedCardId = null;
      _draggingCardId = null;
      _dragGlobal = null;
      _draggingColumnId = null;
    });
    _syncEditingPin();
  }

  @override
  void onContentTapAt(Offset local) {
    if (!_active) {
      setState(() => _active = true);
      _syncEditingPin();
    }
  }

  @override
  void onTapOutside(PointerDownEvent event) {
    _deactivate();
  }

  KeyEventResult _onEditKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      _stopEditing();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _onFocusChange() {
    if (_stoppingEdit || _editField == null) return;
    if (_editFocus.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _stoppingEdit) return;
      if (_editFocus.hasFocus) return;
      _stopEditing();
    });
  }

  void _startEditing({
    required _KanbanEditField field,
    required String text,
    String? columnId,
    String? cardId,
  }) {
    if (!allowsEditing) return;
    if (!_active || isDragging) return;
    _editController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() {
      _editField = field;
      _editColumnId = columnId;
      _editCardId = cardId;
    });
    _syncEditingPin();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _editFocus.requestFocus();
    });
  }

  void _stopEditing({bool commit = true}) {
    if (_stoppingEdit || _editField == null) return;
    _stoppingEdit = true;
    final field = _editField!;
    final columnId = _editColumnId;
    final cardId = _editCardId;
    final text = _editController.text;

    if (_editFocus.hasFocus) _editFocus.unfocus();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _stoppingEdit = false;
        return;
      }
      if (commit) {
        switch (field) {
          case _KanbanEditField.boardTitle:
            final trimmed = text.trim();
            if (trimmed.isNotEmpty) {
              _boardTitle = trimmed;
            }
          case _KanbanEditField.columnTitle:
            if (columnId != null) {
              widget.onRenameColumn(columnId, text);
            }
          case _KanbanEditField.title:
          case _KanbanEditField.subtitle:
          case _KanbanEditField.assignee:
            if (cardId != null) {
              switch (field) {
                case _KanbanEditField.title:
                  widget.onUpdateCard(cardId, title: text);
                case _KanbanEditField.subtitle:
                  widget.onUpdateCard(cardId, subtitle: text);
                case _KanbanEditField.assignee:
                  widget.onUpdateCard(cardId, assignee: text);
                case _KanbanEditField.boardTitle:
                case _KanbanEditField.columnTitle:
                  break;
              }
            }
        }
      }
      setState(() {
        _editField = null;
        _editColumnId = null;
        _editCardId = null;
      });
      _syncEditingPin();
      _stoppingEdit = false;
    });
  }

  GlobalKey _columnKey(String columnId) =>
      _columnKeys.putIfAbsent(columnId, GlobalKey.new);

  GlobalKey _columnHeaderKey(String columnId) =>
      _columnHeaderKeys.putIfAbsent(columnId, GlobalKey.new);

  void _selectCard(String? cardId) {
    setState(() => _selectedCardId = cardId);
  }

  Future<void> _pickDueDate(BoardKanbanCard card) async {
    if (!_active || isDragging) return;
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: card.dueDate ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 5),
      builder: (context, child) {
        if (child == null) return const SizedBox.shrink();
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.fromSeed(
              seedColor: CustomColors.signature,
              brightness: Theme.of(context).brightness,
              surface: CustomColors.foreground,
              onSurface: CustomColors.text,
            ),
            dialogTheme: DialogThemeData(backgroundColor: CustomColors.foreground),
          ),
          child: child,
        );
      },
    );
    if (picked != null) {
      widget.onUpdateCard(card.id, dueDate: picked);
      setState(() {});
    }
  }

  void _onCardDragStart(String cardId) {
    if (_editField != null || !_active) return;
    setState(() {
      _draggingCardId = cardId;
      _selectedCardId = cardId;
    });
    _syncEditingPin();
  }

  void _onCardDragEndAt(Offset global) {
    final cardId = _draggingCardId;
    setState(() {
      _draggingCardId = null;
      _dragGlobal = null;
    });
    _syncEditingPin();
    if (cardId == null) return;

    String? targetColumnId;
    var insertIndex = 0;
    final slot = BoardGeometryModel.kanbanCardMinHeight + 8;

    for (final column in widget.kanban.columnsSorted) {
      final box = _columnKeys[column.id]?.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) continue;
      final topLeft = box.localToGlobal(Offset.zero);
      final rect = topLeft & box.size;
      if (!rect.contains(global)) continue;
      targetColumnId = column.id;
      final local = box.globalToLocal(global);
      final count = widget.kanban.cardCountInColumn(column.id);
      insertIndex = (local.dy / slot).floor().clamp(0, count);
      break;
    }

    if (targetColumnId != null) {
      widget.onMoveCard(cardId, targetColumnId, insertIndex);
      setState(() {});
    }
  }

  void _onColumnDragEndAt(Offset global) {
    final columnId = _draggingColumnId;
    setState(() {
      _draggingColumnId = null;
      _dragGlobal = null;
    });
    _syncEditingPin();
    if (columnId == null) return;

    final sorted = widget.kanban.columnsSorted;
    final others = sorted.where((c) => c.id != columnId).toList();
    var insertIndex = others.length;
    for (var i = 0; i < others.length; i++) {
      final col = others[i];
      final box = _columnKeys[col.id]?.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) continue;
      final topLeft = box.localToGlobal(Offset.zero);
      final centerX = topLeft.dx + box.size.width / 2;
      if (global.dx < centerX) {
        insertIndex = i;
        break;
      }
    }
    widget.onReorderColumn(columnId, insertIndex);
    setState(() {});
  }

  Widget _wipBadge(BoardKanbanColumn column, int count) {
    if (column.wipLimit == null) {
      return const SizedBox.shrink();
    }
    final over = count > column.wipLimit!;
    return Container(
      margin: const EdgeInsets.only(left: 4),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: over
            ? _danger.withValues(alpha: 0.16)
            : _accent.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: over
              ? _danger.withValues(alpha: 0.35)
              : _accent.withValues(alpha: 0.32),
        ),
      ),
      child: Text(
        'WIP: $count',
        style: TextStyle(
          fontSize: BoardGeometryModel.itemTextFontSize * 0.68,
          fontWeight: FontWeight.w700,
          fontFamily: 'monospace',
          color: over ? _danger : _accent,
        ),
      ),
    );
  }

  Widget _columnHeader(BoardKanbanColumn column, int cardCount) {
    final editing = _editField == _KanbanEditField.columnTitle &&
        _editColumnId == column.id;
    final titleStyle = TextStyle(
      fontSize: BoardGeometryModel.itemTextFontSize * 0.86,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.2,
      color: _ink,
    );

    return Padding(
      key: _columnHeaderKey(column.id),
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        onPanStart: allowsEditing && _active && !editing
            ? (_) {
                setState(() => _draggingColumnId = column.id);
                _syncEditingPin();
              }
            : null,
        onPanUpdate: (details) {
          if (_draggingColumnId != column.id) return;
          setState(() => _dragGlobal = details.globalPosition);
        },
        onPanEnd: (details) =>
            _onColumnDragEndAt(_dragGlobal ?? details.globalPosition),
        onPanCancel: () {
          setState(() {
            _draggingColumnId = null;
            _dragGlobal = null;
          });
          _syncEditingPin();
        },
        onTap: allowsEditing && _active && !editing
            ? () => _startEditing(
                  field: _KanbanEditField.columnTitle,
                  text: column.title,
                  columnId: column.id,
                )
            : null,
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: column.color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: column.color.withValues(alpha: 0.45),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: editing
                  ? TextField(
                      controller: _editController,
                      focusNode: _editFocus,
                      groupId: tapRegionGroupId,
                      style: titleStyle,
                      decoration: const InputDecoration(
                        isCollapsed: true,
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                      onTapOutside: (_) => _stopEditing(),
                    )
                  : Text(
                      column.title,
                      style: titleStyle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 1.5,
              ),
              decoration: BoxDecoration(
                color: CustomColors.foreground,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: CustomColors.text.withValues(alpha: 0.08),
                ),
              ),
              child: Text(
                '$cardCount',
                style: TextStyle(
                  fontSize: BoardGeometryModel.itemTextFontSize * 0.68,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'monospace',
                  color: _muted,
                ),
              ),
            ),
            _wipBadge(column, cardCount),
            PopupMenuButton<String>(
              padding: EdgeInsets.zero,
              tooltip: 'Column options',
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Icon(Icons.more_horiz, size: 16, color: _muted),
              ),
              onSelected: (value) {
                _ensureActive();
                final sorted = widget.kanban.columnsSorted;
                final index = sorted.indexWhere((c) => c.id == column.id);
                switch (value) {
                  case 'moveLeft':
                    if (index > 0) {
                      widget.onReorderColumn(column.id, index - 1);
                    }
                  case 'moveRight':
                    if (index >= 0 && index < sorted.length - 1) {
                      widget.onReorderColumn(column.id, index + 1);
                    }
                  case 'wip3':
                    widget.onSetWipLimit(column.id, 3);
                  case 'wip5':
                    widget.onSetWipLimit(column.id, 5);
                  case 'wipClear':
                    widget.onSetWipLimit(column.id, null);
                  case 'delete':
                    widget.onRemoveColumn(column.id, deleteCards: true);
                }
                setState(() {});
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'moveLeft',
                  child: Text('Move left'),
                ),
                const PopupMenuItem(
                  value: 'moveRight',
                  child: Text('Move right'),
                ),
                const PopupMenuItem(
                  value: 'wip3',
                  child: Text('WIP limit: 3'),
                ),
                const PopupMenuItem(
                  value: 'wip5',
                  child: Text('WIP limit: 5'),
                ),
                const PopupMenuItem(
                  value: 'wipClear',
                  child: Text('Clear WIP limit'),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text('Delete column'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _editableCardField({
    required BoardKanbanCard card,
    required _KanbanEditField field,
    required String text,
    required TextStyle style,
    required String hint,
    int maxLines = 1,
  }) {
    final editing = _editField == field && _editCardId == card.id;
    if (editing) {
      return TextField(
        controller: _editController,
        focusNode: _editFocus,
        groupId: tapRegionGroupId,
        maxLines: maxLines,
        style: style,
        decoration: InputDecoration(
          isCollapsed: true,
          border: InputBorder.none,
          contentPadding: EdgeInsets.zero,
          hintText: hint,
          hintStyle: style.copyWith(color: _muted.withValues(alpha: 0.7)),
        ),
        onTapOutside: (_) => _stopEditing(),
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _active
          ? () {
              _selectCard(card.id);
              _startEditing(
                field: field,
                text: text,
                cardId: card.id,
              );
            }
          : _ensureActive,
      child: Text(
        text.isEmpty ? hint : text,
        style: text.isEmpty
            ? style.copyWith(color: _muted.withValues(alpha: 0.72))
            : style,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Widget _cardGhost(BoardKanbanCard card) {
    return Material(
      elevation: 8,
      shadowColor: CustomColors.background.withValues(alpha: 0.65),
      borderRadius: BorderRadius.circular(8),
      color: _cardBg,
      child: Container(
        width: BoardGeometryModel.kanbanColumnWidth - 12,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _accent.withValues(alpha: 0.65), width: 1.2),
        ),
        child: Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: card.accent,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                card.title.isEmpty ? 'Task' : card.title,
                style: TextStyle(
                  fontSize: BoardGeometryModel.itemTextFontSize * 0.86,
                  fontWeight: FontWeight.w600,
                  color: _ink,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Offset? _ghostLocalPosition() {
    final global = _dragGlobal;
    if (global == null) return null;
    final box = context.findRenderObject();
    if (box is! RenderBox) return null;
    return box.globalToLocal(global);
  }

  Widget _kanbanCard(BoardKanbanCard card) {
    final selected = _selectedCardId == card.id;
    final dragging = _draggingCardId == card.id;
    final titleStyle = TextStyle(
      fontSize: BoardGeometryModel.itemTextFontSize * 0.86,
      fontWeight: FontWeight.w600,
      color: _ink,
      height: 1.25,
    );
    final subtitleStyle = TextStyle(
      fontSize: BoardGeometryModel.itemTextFontSize * 0.74,
      color: _muted,
      height: 1.2,
    );
    final metaStyle = TextStyle(
      fontSize: BoardGeometryModel.itemTextFontSize * 0.72,
      fontFamily: 'monospace',
      color: _muted,
      height: 1.2,
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onTap: () {
        _ensureActive();
        _selectCard(card.id);
      },
      onPanStart: allowsEditing && _active ? (_) => _onCardDragStart(card.id) : null,
      onPanUpdate: (details) {
        if (_draggingCardId != card.id) return;
        setState(() => _dragGlobal = details.globalPosition);
      },
      onPanEnd: (details) => _onCardDragEndAt(details.globalPosition),
      onPanCancel: () {
        setState(() {
          _draggingCardId = null;
          _dragGlobal = null;
        });
        _syncEditingPin();
      },
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 120),
        opacity: dragging ? 0.35 : 1,
        child: Material(
          key: ValueKey('kanban-card-${widget.kanban.id}-${card.id}'),
          color: _cardBg,
          elevation: selected ? 3 : 0,
          shadowColor: CustomColors.background.withValues(alpha: 0.45),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(
              color: selected ? _accent : _cardBorder,
              width: selected ? 1.2 : 1.0,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(9, 8, 9, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 5, right: 7),
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: card.accent,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: card.accent.withValues(alpha: 0.42),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: _editableCardField(
                        card: card,
                        field: _KanbanEditField.title,
                        text: card.title,
                        style: titleStyle,
                        hint: 'Task title',
                        maxLines: 2,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: CustomColors.background.withValues(alpha: 0.48),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: _editableCardField(
                    card: card,
                    field: _KanbanEditField.subtitle,
                    text: card.subtitle,
                    style: subtitleStyle,
                    hint: 'Notes / tags',
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      width: 15,
                      height: 15,
                      decoration: BoxDecoration(
                        color: card.accent.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.person_outline_rounded,
                        size: 10,
                        color: card.accent,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: _editableCardField(
                        card: card,
                        field: _KanbanEditField.assignee,
                        text: card.assignee,
                        style: metaStyle,
                        hint: 'Assignee',
                      ),
                    ),
                    if (card.dueDate != null) ...[
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: _accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Due: ${DateFormat.MMMd().format(card.dueDate!)}',
                          style: metaStyle.copyWith(
                            fontSize:
                                BoardGeometryModel.itemTextFontSize * 0.66,
                            color: _accent,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (allowsEditing && selected && _active) ...[
                  const SizedBox(height: 7),
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: CustomColors.text.withValues(alpha: 0.07),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final color in BoardKanbanModel.cardAccentPalette)
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            widget.onUpdateCard(
                              card.id,
                              accentColorValue: color,
                            );
                            setState(() {});
                          },
                          child: Container(
                            width: 13,
                            height: 13,
                            decoration: BoxDecoration(
                              color: Color(color),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: card.accentColorValue == color
                                    ? _ink
                                    : CustomColors.transparent,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => _pickDueDate(card),
                        child: Text(
                          card.dueDate == null ? 'Due date' : 'Change due',
                          style: metaStyle.copyWith(color: _accent),
                        ),
                      ),
                      if (card.dueDate != null)
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () {
                            widget.onUpdateCard(
                              card.id,
                              clearDueDate: true,
                            );
                            setState(() {});
                          },
                          child: Text(
                            'Clear due',
                            style: metaStyle.copyWith(color: _muted),
                          ),
                        ),
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () {
                          widget.onRemoveCard(card.id);
                          _selectCard(null);
                        },
                        child: Text(
                          'Delete',
                          style: metaStyle.copyWith(color: _danger),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _column(BoardKanbanColumn column, double width) {
    final cards = widget.kanban.cardsInColumn(column.id);
    final scrollPhysics = _active
        ? const ClampingScrollPhysics()
        : const NeverScrollableScrollPhysics();

    return Container(
      key: _columnKey(column.id),
      width: width,
      padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
      decoration: BoxDecoration(
        color: _laneBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _laneBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _columnHeader(column, cards.length),
          const SizedBox(height: 6),
          Expanded(
            child: ListView.separated(
              padding: EdgeInsets.zero,
              physics: scrollPhysics,
              itemCount: cards.length,
              separatorBuilder: (_, __) => const SizedBox(height: 7),
              itemBuilder: (context, index) => _kanbanCard(cards[index]),
            ),
          ),
          const SizedBox(height: 6),
          if (allowsEditing) GestureDetector(
            key: ValueKey('kanban-add-card-${widget.kanban.id}-${column.id}'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              _ensureActive();
              final id = widget.onAddCard(column.id);
              if (id != null) {
                _selectCard(id);
                _startEditing(
                  field: _KanbanEditField.title,
                  text: '',
                  cardId: id,
                );
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: CustomColors.foreground.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: CustomColors.text.withValues(alpha: 0.06),
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, size: 14, color: _muted),
                    const SizedBox(width: 4),
                    Text(
                      'Add task',
                      style: TextStyle(
                        fontSize: BoardGeometryModel.itemTextFontSize * 0.76,
                        fontWeight: FontWeight.w500,
                        fontFamily: 'monospace',
                        color: _muted,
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
  }

  Widget _boardHeaderBar(int columnCount, int totalCards) {
    final editingBoardTitle = _editField == _KanbanEditField.boardTitle;
    final headerTitleStyle = TextStyle(
      fontSize: BoardGeometryModel.itemTextFontSize * 0.96,
      fontWeight: FontWeight.w700,
      color: _ink,
      height: 1.15,
    );

    return Row(
      children: [
        Icon(
          Icons.drag_indicator,
          size: 16,
          color: _muted.withValues(alpha: 0.65),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: editingBoardTitle
              ? TextField(
                  controller: _editController,
                  focusNode: _editFocus,
                  groupId: tapRegionGroupId,
                  maxLines: 1,
                  style: headerTitleStyle,
                  decoration: const InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                  onTapOutside: (_) => _stopEditing(),
                )
              : GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    _ensureActive();
                    _startEditing(
                      field: _KanbanEditField.boardTitle,
                      text: _boardTitle,
                    );
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          _boardTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: headerTitleStyle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _laneBg,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: _laneBorder),
                        ),
                        child: Text(
                          '$totalCards ${totalCards == 1 ? 'task' : 'tasks'} · $columnCount ${columnCount == 1 ? 'list' : 'lists'}',
                          style: TextStyle(
                            fontSize:
                                BoardGeometryModel.itemTextFontSize * 0.68,
                            fontFamily: 'monospace',
                            color: _muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
        const SizedBox(width: 8),
        if (allowsEditing) GestureDetector(
          key: ValueKey('kanban-add-column-${widget.kanban.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            _ensureActive();
            widget.onAddColumn();
            setState(() {});
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: _laneBg,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: CustomColors.text.withValues(alpha: 0.08),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_rounded, size: 14, color: _accent),
                const SizedBox(width: 4),
                Text(
                  'Column',
                  style: TextStyle(
                    fontSize: BoardGeometryModel.itemTextFontSize * 0.74,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'monospace',
                    color: _ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget buildContent(
    BuildContext context,
    double cardWidth,
    double cardHeight,
  ) {
    assert(cardHeight >= 0);
    final columns = widget.kanban.columnsSorted;
    final ghostPos = _ghostLocalPosition();
    BoardKanbanCard? ghostCard;
    if (_draggingCardId != null) {
      ghostCard = widget.kanban.cards
          .where((c) => c.id == _draggingCardId)
          .firstOrNull;
    }

    const pad = BoardGeometryModel.itemContentPadding;
    const headerHeight = BoardGeometryModel.kanbanBoardHeaderHeight;
    const headerGap = BoardGeometryModel.kanbanBoardHeaderGap;
    final columnWidth = BoardGeometryModel.kanbanColumnExtentFor(
      innerWidth: cardWidth - pad * 2,
      columnCount: columns.length,
    );

    final body = Container(
      key: ValueKey('kanban-body-${widget.kanban.id}'),
      color: _boardBg,
      padding: const EdgeInsets.all(pad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: headerHeight,
            child: _boardHeaderBar(columns.length, widget.kanban.cards.length),
          ),
          const SizedBox(height: headerGap),
          Expanded(
            child: columns.isEmpty
                ? const SizedBox.shrink()
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: BoardGeometryModel.kanbanColumnGap,
                    children: [
                      for (final column in columns)
                        KeyedSubtree(
                          key: ValueKey(
                            'kanban-column-${widget.kanban.id}-${column.id}',
                          ),
                          child: _column(column, columnWidth),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );

    if (ghostCard != null && ghostPos != null) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          body,
          Positioned(
            left: ghostPos.dx - BoardGeometryModel.kanbanColumnWidth * 0.45,
            top: ghostPos.dy - 24,
            child: IgnorePointer(child: _cardGhost(ghostCard)),
          ),
        ],
      );
    }
    return body;
  }
}
