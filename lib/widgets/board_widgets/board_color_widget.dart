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

import 'package:chou_to_do_core/model/board/board_color_model.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_color_edit_dialog.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';

class BoardColorWidget extends BoardItemWidget<BoardColorModel> {
  const BoardColorWidget({
    super.key,
    required BoardColorModel colorItem,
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
    required this.onColorChanged,
    required this.onLabelChanged,
    super.onEditingChanged,
    super.isBoardSelected,
    super.onSelectionTap,
  }) : super(item: colorItem);

  BoardColorModel get colorItem => item;

  final ValueChanged<Color> onColorChanged;
  final ValueChanged<String> onLabelChanged;

  @override
  BoardItemWidgetState<BoardColorModel, BoardColorWidget> createState() =>
      _BoardColorWidgetState();
}

class _BoardColorWidgetState
    extends BoardItemWidgetState<BoardColorModel, BoardColorWidget> {
  static Color get _ink => CustomColors.text;
  static Color get _muted => CustomColors.textDimmed;
  static const double _footerFraction = 0.25;

  bool _selected = false;
  bool _pickerOpen = false;
  bool _editingLabel = false;

  final TextEditingController _labelController = TextEditingController();
  late final FocusNode _labelFocus;

  @override
  bool get isSelected => _selected || _pickerOpen || _editingLabel;

  @override
  bool get blockPointerWhenSelected => _pickerOpen || _editingLabel;

  @override
  bool prepareForDrag() => allowsEditing && !_editingLabel && !_pickerOpen;

  @override
  Color get chromeColor => CustomColors.foreground;

  @override
  void initState() {
    super.initState();
    _labelController.text = widget.colorItem.label;
    _labelFocus = FocusNode();
    _labelFocus.addListener(_onLabelFocusChange);
  }

  @override
  void didUpdateWidget(covariant BoardColorWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_editingLabel &&
        oldWidget.colorItem.label != widget.colorItem.label) {
      _labelController.text = widget.colorItem.label;
    }
  }

  @override
  void dispose() {
    _labelFocus.removeListener(_onLabelFocusChange);
    _labelController.dispose();
    _labelFocus.dispose();
    super.dispose();
  }

  void _onLabelFocusChange() {
    if (!_editingLabel || _labelFocus.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _labelFocus.hasFocus) return;
      _stopLabelEdit();
    });
  }

  double _footerTopFor(Size size) => size.height * (1 - _footerFraction);

  void _setSelected(bool value) {
    if (_selected == value) return;
    setState(() => _selected = value);
    if (value) {
      widget.onEditingChanged?.call(true);
    } else if (!_editingLabel && !_pickerOpen) {
      widget.onEditingChanged?.call(false);
    }
  }

  void _startLabelEdit() {
    if (!allowsEditing) return;
    if (_editingLabel || _pickerOpen) return;
    _labelController.text = widget.colorItem.label;
    setState(() => _editingLabel = true);
    widget.onEditingChanged?.call(true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editingLabel) _labelFocus.requestFocus();
    });
  }

  void _stopLabelEdit() {
    if (!_editingLabel) return;
    final text = _labelController.text.trim();
    final label = text.isEmpty ? 'Color' : text;
    if (label != widget.colorItem.label) {
      widget.onLabelChanged(label);
    }
    setState(() => _editingLabel = false);
    if (!_selected && !_pickerOpen) {
      widget.onEditingChanged?.call(false);
    }
  }

  Future<void> _openPicker() async {
    if (!allowsEditing) return;
    if (_pickerOpen) return;
    setState(() => _pickerOpen = true);
    widget.onEditingChanged?.call(true);

    final result = await showDialog<BoardColorEditResult>(
      context: context,
      builder: (context) => BoardColorEditDialog(
        initialColor: widget.colorItem.color,
        initialLabel: widget.colorItem.label,
      ),
    );

    if (!mounted) return;
    setState(() => _pickerOpen = false);
    if (!_selected && !_editingLabel) {
      widget.onEditingChanged?.call(false);
    } else if (_selected || _editingLabel) {
      widget.onEditingChanged?.call(true);
    }
    if (result != null) {
      widget.onColorChanged(result.color);
      widget.onLabelChanged(result.label);
      if (!_editingLabel) {
        _labelController.text = result.label;
      }
    }
  }

  @override
  void onContentTapAt(Offset local) {
    if (local.dy >= _footerTopFor(widget.item.size)) {
      _startLabelEdit();
      return;
    }
    _openPicker();
  }

  @override
  void onTapOutside(PointerDownEvent event) {
    if (_editingLabel) {
      _stopLabelEdit();
    }
    if (_selected) {
      _setSelected(false);
    }
  }

  @override
  Widget buildContent(
    BuildContext context,
    double cardWidth,
    double cardHeight,
  ) {
    final color = widget.colorItem.color;
    final hex = BoardColorEditDialog.formatHex(color);
    final pad = (cardWidth * 0.042).clamp(6.0, 14.0);
    final innerRadius = BoardItemWidget.innerRadiusFor(
      Size(cardWidth, cardHeight),
      pad,
    );
    final footerFont = (cardWidth * 0.052).clamp(10.0, 16.0);
    final customLabel = widget.colorItem.label.trim();
    final hasCustomLabel =
        customLabel.isNotEmpty && customLabel.toLowerCase() != 'color';

    return Padding(
      key: ValueKey('color-body-${widget.colorItem.id}'),
      padding: EdgeInsets.fromLTRB(pad, pad, pad, pad * 0.65),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 3,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(innerRadius),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 1,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(innerRadius),
                child: ColoredBox(
                  key: ValueKey('color-swatch-${widget.colorItem.id}'),
                  color: color,
                ),
              ),
            ),
          ),
          Expanded(
            flex: 1,
            child: DecoratedBox(
              key: ValueKey('color-footer-${widget.colorItem.id}'),
              decoration: const BoxDecoration(
                color: Colors.transparent,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: _editingLabel
                    ? Center(
                        child: TextField(
                          key: ValueKey(
                            'color-label-field-${widget.colorItem.id}',
                          ),
                          controller: _labelController,
                          focusNode: _labelFocus,
                          groupId: tapRegionGroupId,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: footerFont,
                            fontWeight: FontWeight.w600,
                            color: _ink,
                          ),
                          decoration: const InputDecoration(
                            isCollapsed: true,
                            isDense: true,
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                          ),
                          onSubmitted: (_) => _stopLabelEdit(),
                          onTapOutside: (_) => _stopLabelEdit(),
                        ),
                      )
                    : Row(
                        children: [
                          Container(
                            width: footerFont * 0.65,
                            height: footerFont * 0.65,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.25),
                              ),
                            ),
                          ),
                          SizedBox(width: footerFont * 0.45),
                          Flexible(
                            child: Text(
                              hex,
                              key: ValueKey('color-hex-${widget.colorItem.id}'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: footerFont,
                                fontWeight: FontWeight.w700,
                                color: _ink,
                              ),
                            ),
                          ),
                          if (hasCustomLabel) ...[
                            SizedBox(width: footerFont * 0.45),
                            Flexible(
                              child: Text(
                                customLabel,
                                key: ValueKey(
                                  'color-label-${widget.colorItem.id}',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: footerFont * 0.9,
                                  fontWeight: FontWeight.w500,
                                  color: _muted,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
