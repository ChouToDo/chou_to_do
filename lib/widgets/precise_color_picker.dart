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

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:chou_to_do_core/utils/hexColor/hexColor.dart';

class PreciseColorPicker extends StatefulWidget {
  final Color color;
  final ValueChanged<Color> onColorChanged;
  final List<Color> swatches;
  final Color textColor;
  final Color surfaceColor;
  final Color signatureColor;

  const PreciseColorPicker({
    super.key,
    required this.color,
    required this.onColorChanged,
    required this.swatches,
    required this.textColor,
    required this.surfaceColor,
    required this.signatureColor,
  });

  @override
  State<PreciseColorPicker> createState() => _PreciseColorPickerState();
}

class _PreciseColorPickerState extends State<PreciseColorPicker> {
  late TextEditingController _hexController;
  late HSVColor _currentHsv;
  bool _isEditingText = false;

  @override
  void initState() {
    super.initState();
    _currentHsv = HSVColor.fromColor(widget.color);
    _hexController = TextEditingController(text: _formatHex(widget.color));
  }

  @override
  void didUpdateWidget(covariant PreciseColorPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.color != widget.color) {
      _currentHsv = HSVColor.fromColor(widget.color);
      if (!_isEditingText) {
        final newHex = _formatHex(widget.color);
        if (_hexController.text.toUpperCase() != newHex.toUpperCase()) {
          _hexController.text = newHex;
        }
      }
    }
  }

  @override
  void dispose() {
    _hexController.dispose();
    super.dispose();
  }

  String _formatHex(Color color) {
    return color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase();
  }

  void _onColorUpdate(Color newColor, {bool syncText = true}) {
    _currentHsv = HSVColor.fromColor(newColor);
    if (syncText) {
      _hexController.text = _formatHex(newColor);
    }
    widget.onColorChanged(newColor);
  }

  void _onSatValChange(Offset localPosition, double boxWidth, double boxHeight) {
    final sat = (localPosition.dx / boxWidth).clamp(0.0, 1.0);
    final val = (1.0 - (localPosition.dy / boxHeight)).clamp(0.0, 1.0);

    final newHsv = HSVColor.fromAHSV(1.0, _currentHsv.hue, sat, val);
    _onColorUpdate(newHsv.toColor());
  }

  void _onHueChange(double newHue) {
    final newHsv = HSVColor.fromAHSV(
      1.0,
      newHue,
      _currentHsv.saturation,
      _currentHsv.value,
    );
    _onColorUpdate(newHsv.toColor());
  }

  void _handleHexInput(String input) {
    _isEditingText = true;
    final clean = input.trim().replaceAll('#', '');
    if (clean.length == 6 || clean.length == 8) {
      try {
        final parsed = HexColor(clean);
        _onColorUpdate(parsed, syncText: false);
      } catch (_) {}
    }
    _isEditingText = false;
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) {
      final clean = data!.text!.trim().replaceAll('#', '');
      if (clean.length == 6 || clean.length == 8) {
        try {
          final parsed = HexColor(clean);
          _hexController.text = clean.toUpperCase();
          _onColorUpdate(parsed);
        } catch (_) {}
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pureHueColor = HSVColor.fromAHSV(1.0, _currentHsv.hue, 1.0, 1.0).toColor();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        //* 1. Interactive 2D Saturation-Value Canvas Box
        Text(
          "Precise Shade & Brightness:",
          style: TextStyle(
            color: widget.textColor,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),

        LayoutBuilder(
          builder: (context, constraints) {
            final boxWidth = constraints.maxWidth;
            const boxHeight = 130.0;

            final thumbX = (_currentHsv.saturation * boxWidth).clamp(0.0, boxWidth);
            final thumbY = ((1.0 - _currentHsv.value) * boxHeight).clamp(0.0, boxHeight);

            return GestureDetector(
              onPanDown: (details) => _onSatValChange(details.localPosition, boxWidth, boxHeight),
              onPanUpdate: (details) => _onSatValChange(details.localPosition, boxWidth, boxHeight),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: boxWidth,
                  height: boxHeight,
                  child: Stack(
                    children: [
                      //* Pure hue base
                      Positioned.fill(
                        child: ColoredBox(color: pureHueColor),
                      ),
                      //* Horizontal white gradient (saturation)
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [Colors.white, Colors.transparent],
                            ),
                          ),
                        ),
                      ),
                      //* Vertical black gradient (value/brightness)
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, Colors.black],
                            ),
                          ),
                        ),
                      ),
                      //* Drag thumb handle
                      Positioned(
                        left: math.max(0, thumbX - 10),
                        top: math.max(0, thumbY - 10),
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: widget.color,
                            border: Border.all(color: Colors.white, width: 2.5),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.5),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),

        const SizedBox(height: 14),

        //* 2. Hue Slider (0° - 360°)
        Text(
          "Hue Color Spectrum:",
          style: TextStyle(
            color: widget.textColor,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 32,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const LinearGradient(
              colors: [
                Color(0xFFFF0000),
                Color(0xFFFFFF00),
                Color(0xFF00FF00),
                Color(0xFF00FFFF),
                Color(0xFF0000FF),
                Color(0xFFFF00FF),
                Color(0xFFFF0000),
              ],
            ),
          ),
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 32,
              activeTrackColor: Colors.transparent,
              inactiveTrackColor: Colors.transparent,
              thumbColor: Colors.white,
              thumbShape: const RoundSliderThumbShape(
                enabledThumbRadius: 13,
                elevation: 4,
              ),
              overlayShape: SliderComponentShape.noOverlay,
            ),
            child: Slider(
              value: _currentHsv.hue,
              min: 0,
              max: 360,
              onChanged: _onHueChange,
            ),
          ),
        ),

        const SizedBox(height: 16),

        //* 3. Hex Input TextField with Paste Button
        Row(
          children: [
            Expanded(
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  color: widget.surfaceColor.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: widget.textColor.withValues(alpha: 0.18),
                  ),
                ),
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 12, right: 6),
                      child: Text(
                        "#",
                        style: TextStyle(
                          color: widget.signatureColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _hexController,
                        onChanged: _handleHexInput,
                        style: TextStyle(
                          color: widget.textColor,
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                        decoration: InputDecoration(
                          hintText: "HEX CODE (e.g. 4CD7F6)",
                          hintStyle: TextStyle(
                            color: widget.textColor.withValues(alpha: 0.4),
                            fontSize: 12,
                            fontFamily: 'monospace',
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    //* Paste Button
                    IconButton(
                      icon: Icon(
                        Icons.content_paste_rounded,
                        color: widget.signatureColor,
                        size: 18,
                      ),
                      tooltip: "Paste Hex Code",
                      onPressed: _pasteFromClipboard,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            //* Live Swatch circle
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: widget.textColor.withValues(alpha: 0.25),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: widget.color.withValues(alpha: 0.35),
                    blurRadius: 10,
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 18),

        //* 4. Curated Designer Swatches
        Text(
          "Quick Swatches:",
          style: TextStyle(
            color: widget.textColor,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),

        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final swatch in widget.swatches)
              _buildSwatchButton(swatch),
          ],
        ),
      ],
    );
  }

  Widget _buildSwatchButton(Color swatch) {
    final isSelected = widget.color == swatch;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => _onColorUpdate(swatch),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: swatch,
            shape: BoxShape.circle,
            border: Border.all(
              color: isSelected
                  ? widget.signatureColor
                  : widget.textColor.withValues(alpha: 0.2),
              width: isSelected ? 3 : 1.5,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: widget.signatureColor.withValues(alpha: 0.4),
                      blurRadius: 10,
                    ),
                  ]
                : [],
          ),
          child: isSelected
              ? Icon(
                  Icons.check,
                  size: 16,
                  color: swatch.computeLuminance() > 0.5 ? Colors.black : Colors.white,
                )
              : null,
        ),
      ),
    );
  }
}
