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

import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_dialog_theme.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';

class BoardColorEditResult {
  const BoardColorEditResult({required this.color, required this.label});

  final Color color;
  final String label;
}

/// Spectrum + hex/RGB editor, laid out like the Paint color picker.
class BoardColorEditDialog extends StatefulWidget {
  const BoardColorEditDialog({
    super.key,
    required this.initialColor,
    required this.initialLabel,
  });

  final Color initialColor;
  final String initialLabel;

  static Color get ink => CustomColors.text;
  static Color get muted => CustomColors.textDimmed;
  static Color get fieldFill => CustomColors.cardSurface;

  static String formatHex(Color color) {
    final value = color.toARGB32() & 0xFFFFFF;
    return '#${value.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  static Color? parseHex(String raw) {
    var text = raw.trim();
    if (text.startsWith('#')) text = text.substring(1);
    if (text.length == 6) {
      final parsed = int.tryParse(text, radix: 16);
      if (parsed != null) return Color(0xFF000000 | parsed);
    }
    return null;
  }

  static int? parseChannel(String raw) {
    final value = int.tryParse(raw.trim());
    if (value == null || value < 0 || value > 255) return null;
    return value;
  }

  static int channel(Color color, double Function(Color color) component) {
    return (component(color) * 255).round().clamp(0, 255);
  }

  @override
  State<BoardColorEditDialog> createState() => _BoardColorEditDialogState();
}

class _BoardColorEditDialogState extends State<BoardColorEditDialog> {
  static const double _square = 220;
  static const double _strip = 36;
  static const double _slider = 22;

  late final TextEditingController _name;
  late final TextEditingController _hex;
  late final TextEditingController _red;
  late final TextEditingController _green;
  late final TextEditingController _blue;
  late final FocusNode _hexFocus;
  late final FocusNode _redFocus;
  late final FocusNode _greenFocus;
  late final FocusNode _blueFocus;

  late HSVColor _hsv;
  late Color _preview;
  String _mode = 'RGB';

  static final _hexInput = FilteringTextInputFormatter.allow(
    RegExp(r'[#0-9A-Fa-f]'),
  );

  @override
  void initState() {
    super.initState();
    _preview = widget.initialColor;
    _hsv = HSVColor.fromColor(widget.initialColor);
    _name = TextEditingController(text: widget.initialLabel);
    _hex = TextEditingController(
      text: BoardColorEditDialog.formatHex(widget.initialColor),
    );
    _red = TextEditingController(
      text: '${BoardColorEditDialog.channel(widget.initialColor, (c) => c.r)}',
    );
    _green = TextEditingController(
      text: '${BoardColorEditDialog.channel(widget.initialColor, (c) => c.g)}',
    );
    _blue = TextEditingController(
      text: '${BoardColorEditDialog.channel(widget.initialColor, (c) => c.b)}',
    );
    _hexFocus = FocusNode();
    _redFocus = FocusNode();
    _greenFocus = FocusNode();
    _blueFocus = FocusNode();
    _hexFocus.addListener(_onHexFocusChange);
    _redFocus.addListener(_onRgbFocusChange);
    _greenFocus.addListener(_onRgbFocusChange);
    _blueFocus.addListener(_onRgbFocusChange);
  }

  @override
  void dispose() {
    _hexFocus.removeListener(_onHexFocusChange);
    _redFocus.removeListener(_onRgbFocusChange);
    _greenFocus.removeListener(_onRgbFocusChange);
    _blueFocus.removeListener(_onRgbFocusChange);
    _name.dispose();
    _hex.dispose();
    _red.dispose();
    _green.dispose();
    _blue.dispose();
    _hexFocus.dispose();
    _redFocus.dispose();
    _greenFocus.dispose();
    _blueFocus.dispose();
    super.dispose();
  }

  void _onHexFocusChange() {
    if (_hexFocus.hasFocus) return;
    _commitHexField();
  }

  void _onRgbFocusChange() {
    if (_redFocus.hasFocus || _greenFocus.hasFocus || _blueFocus.hasFocus) {
      return;
    }
    _commitRgbFields();
  }

  void _syncFieldsFromPreview() {
    if (!_hexFocus.hasFocus) {
      _hex.text = BoardColorEditDialog.formatHex(_preview);
    }
    if (!_redFocus.hasFocus) {
      _red.text = '${BoardColorEditDialog.channel(_preview, (c) => c.r)}';
    }
    if (!_greenFocus.hasFocus) {
      _green.text = '${BoardColorEditDialog.channel(_preview, (c) => c.g)}';
    }
    if (!_blueFocus.hasFocus) {
      _blue.text = '${BoardColorEditDialog.channel(_preview, (c) => c.b)}';
    }
  }

  void _setHsv(HSVColor hsv) {
    setState(() {
      _hsv = hsv;
      _preview = hsv.toColor();
      _syncFieldsFromPreview();
    });
  }

  void _commitRgbFields() {
    final r = BoardColorEditDialog.parseChannel(_red.text);
    final g = BoardColorEditDialog.parseChannel(_green.text);
    final b = BoardColorEditDialog.parseChannel(_blue.text);
    if (r == null || g == null || b == null) {
      _red.text = '${BoardColorEditDialog.channel(_preview, (c) => c.r)}';
      _green.text = '${BoardColorEditDialog.channel(_preview, (c) => c.g)}';
      _blue.text = '${BoardColorEditDialog.channel(_preview, (c) => c.b)}';
      return;
    }
    final next = HSVColor.fromColor(Color.fromARGB(255, r, g, b));
    if (next.toColor() == _preview) return;
    setState(() {
      _hsv = next;
      _preview = next.toColor();
      _syncFieldsFromPreview();
    });
  }

  void _commitHexField() {
    final parsed = BoardColorEditDialog.parseHex(_hex.text);
    if (parsed == null) {
      _hex.text = BoardColorEditDialog.formatHex(_preview);
      return;
    }
    final next = HSVColor.fromColor(parsed);
    if (next.toColor() == _preview) return;
    setState(() {
      _hsv = next;
      _preview = next.toColor();
      _syncFieldsFromPreview();
    });
  }

  void _pickSpectrum(Offset local, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final hue = (local.dx / size.width).clamp(0.0, 1.0) * 360;
    final sat = 1 - (local.dy / size.height).clamp(0.0, 1.0);
    _setHsv(_hsv.withHue(hue).withSaturation(sat));
  }

  void _pickValue(double dy, double height) {
    if (height <= 0) return;
    final value = 1 - (dy / height).clamp(0.0, 1.0);
    _setHsv(_hsv.withValue(value));
  }

  void _submit() {
    if (_hexFocus.hasFocus) {
      _commitHexField();
    } else if (_redFocus.hasFocus ||
        _greenFocus.hasFocus ||
        _blueFocus.hasFocus) {
      _commitRgbFields();
    } else {
      _commitHexField();
      _commitRgbFields();
    }
    final color = _preview;
    final label = _name.text.trim().isEmpty ? 'Color' : _name.text.trim();
    Navigator.of(context).pop(BoardColorEditResult(color: color, label: label));
  }

  InputDecoration _fieldDecoration() {
    return InputDecoration(
      isDense: true,
      filled: true,
      fillColor: BoardColorEditDialog.fieldFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: BoardItemWidget.borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: BoardItemWidget.borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: BoardItemWidget.selectedBorderColor),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: boardDialogTheme(Theme.of(context)),
      child: Dialog(
        key: const Key('color-edit-dialog'),
        backgroundColor: CustomColors.foreground,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: BoardItemWidget.borderColor),
        ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Edit colors',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: BoardColorEditDialog.ink,
                ),
              ),
              const SizedBox(height: 16),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _spectrum(),
                    const SizedBox(width: 12),
                    _previewStrip(),
                    const SizedBox(width: 12),
                    _valueSlider(),
                    const SizedBox(width: 16),
                    SizedBox(width: 180, child: _fields()),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const Key('color-edit-ok'),
                    onPressed: _submit,
                    child: const Text('OK'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _spectrum() {
    return SizedBox(
      width: _square,
      height: _square,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: GestureDetector(
              key: const Key('color-edit-spectrum'),
              onPanDown: (details) =>
                  _pickSpectrum(details.localPosition, const Size(_square, _square)),
              onPanUpdate: (details) =>
                  _pickSpectrum(details.localPosition, const Size(_square, _square)),
              child: CustomPaint(painter: _HueSatPainter()),
            ),
          ),
          Positioned(
            left: (_hsv.hue / 360) * _square - 7,
            top: (1 - _hsv.saturation) * _square - 7,
            child: IgnorePointer(
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  border: Border.all(color: BoardColorEditDialog.ink, width: 1.5),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            bottom: -6,
            child: Material(
              color: CustomColors.cardSurface,
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                width: 92,
                child: TextField(
                  key: const Key('color-edit-name'),
                  controller: _name,
                  style: TextStyle(color: BoardColorEditDialog.ink, fontSize: 12),
                  cursorColor: CustomColors.signature,
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _previewStrip() {
    return Container(
      key: const Key('color-edit-preview'),
      width: _strip,
      height: _square,
      decoration: BoxDecoration(
        color: _preview,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: BoardItemWidget.borderColor),
      ),
    );
  }

  Widget _valueSlider() {
    return SizedBox(
      width: _slider,
      height: _square,
      child: GestureDetector(
        key: const Key('color-edit-value'),
        onPanDown: (details) => _pickValue(details.localPosition.dy, _square),
        onPanUpdate: (details) => _pickValue(details.localPosition.dy, _square),
        child: CustomPaint(
          painter: _ValueSliderPainter(
            hue: _hsv.hue,
            saturation: _hsv.saturation,
            value: _hsv.value,
          ),
        ),
      ),
    );
  }

  Widget _channelField({
    required Key key,
    required TextEditingController controller,
    required FocusNode focusNode,
    required String label,
  }) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            key: key,
            controller: controller,
            focusNode: focusNode,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            style: TextStyle(
              fontSize: 13,
              color: BoardColorEditDialog.ink,
            ),
            decoration: _fieldDecoration(),
            onSubmitted: (_) => _commitRgbFields(),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 44,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: BoardColorEditDialog.muted,
            ),
          ),
        ),
      ],
    );
  }

  Widget _fields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('color-edit-hex'),
          controller: _hex,
          focusNode: _hexFocus,
          inputFormatters: [_hexInput, LengthLimitingTextInputFormatter(7)],
          style: TextStyle(
            fontSize: 13,
            color: BoardColorEditDialog.ink,
          ),
          decoration: _fieldDecoration(),
          onSubmitted: (_) => _commitHexField(),
        ),
        const SizedBox(height: 8),
        Container(
          key: const Key('color-edit-mode'),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: BoardColorEditDialog.fieldFill,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: BoardItemWidget.borderColor),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: _mode,
              dropdownColor: CustomColors.cardSurface,
              style: TextStyle(color: BoardColorEditDialog.ink, fontSize: 13),
              items: [
                DropdownMenuItem(
                  value: 'RGB',
                  child: Text('RGB', style: TextStyle(color: BoardColorEditDialog.ink)),
                ),
                DropdownMenuItem(
                  value: 'HEX',
                  child: Text('HEX', style: TextStyle(color: BoardColorEditDialog.ink)),
                ),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _mode = value);
              },
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (_mode == 'RGB') ...[
          _channelField(
            key: const Key('color-edit-r'),
            controller: _red,
            focusNode: _redFocus,
            label: 'Red',
          ),
          const SizedBox(height: 8),
          _channelField(
            key: const Key('color-edit-g'),
            controller: _green,
            focusNode: _greenFocus,
            label: 'Green',
          ),
          const SizedBox(height: 8),
          _channelField(
            key: const Key('color-edit-b'),
            controller: _blue,
            focusNode: _blueFocus,
            label: 'Blue',
          ),
        ],
      ],
    );
  }
}

class _HueSatPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    const hues = [
      Color(0xFFFF0000),
      Color(0xFFFFFF00),
      Color(0xFF00FF00),
      Color(0xFF00FFFF),
      Color(0xFF0000FF),
      Color(0xFFFF00FF),
      Color(0xFFFF0000),
    ];
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(colors: hues).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.white],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ValueSliderPainter extends CustomPainter {
  const _ValueSliderPainter({
    required this.hue,
    required this.saturation,
    required this.value,
  });

  final double hue;
  final double saturation;
  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final top = HSVColor.fromAHSV(1, hue, saturation, 1).toColor();
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(8)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, Colors.black],
        ).createShader(rect),
    );

    final y = ((1 - value) * size.height).clamp(6.0, size.height - 6);
    canvas.drawCircle(
      Offset(size.width / 2, y),
      6,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      Offset(size.width / 2, y),
      6,
      Paint()
        ..color = BoardColorEditDialog.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _ValueSliderPainter oldDelegate) {
    return oldDelegate.hue != hue ||
        oldDelegate.saturation != saturation ||
        oldDelegate.value != value;
  }
}
