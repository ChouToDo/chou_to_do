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

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/material.dart';

import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_color_edit_dialog.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_dialog_theme.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';

class BoardImageCropResult {
  const BoardImageCropResult({
    required this.cropLeft,
    required this.cropTop,
    required this.cropWidth,
    required this.cropHeight,
  });

  final double cropLeft;
  final double cropTop;
  final double cropWidth;
  final double cropHeight;

  static const full = BoardImageCropResult(
    cropLeft: 0,
    cropTop: 0,
    cropWidth: 1,
    cropHeight: 1,
  );
}

/// Converts a crop rectangle in image pixel space to normalized storage values.
BoardImageCropResult boardImageCropFromPixelRect({
  required Rect cropInImage,
  required double imageWidth,
  required double imageHeight,
}) {
  final w = imageWidth > 0 ? imageWidth : 1;
  final h = imageHeight > 0 ? imageHeight : 1;
  final left = (cropInImage.left / w).clamp(0.0, 1.0);
  final top = (cropInImage.top / h).clamp(0.0, 1.0);
  final width = (cropInImage.width / w).clamp(0.01, 1.0 - left);
  final height = (cropInImage.height / h).clamp(0.01, 1.0 - top);
  return BoardImageCropResult(
    cropLeft: left,
    cropTop: top,
    cropWidth: width,
    cropHeight: height,
  );
}

/// Freeform crop editor for a board image card.
class BoardImageCropDialog extends StatefulWidget {
  const BoardImageCropDialog({
    super.key,
    required this.imagePath,
    required this.initialCropLeft,
    required this.initialCropTop,
    required this.initialCropWidth,
    required this.initialCropHeight,
  });

  final String imagePath;
  final double initialCropLeft;
  final double initialCropTop;
  final double initialCropWidth;
  final double initialCropHeight;

  @override
  State<BoardImageCropDialog> createState() => _BoardImageCropDialogState();
}

class _BoardImageCropDialogState extends State<BoardImageCropDialog> {
  static const _dialogWidth = 360.0;
  static const _cropHeight = 320.0;
  static const _accentBlue = Color(0xFF5B6CFF);

  final CropController _controller = CropController();

  Uint8List? _bytes;
  double _imageWidth = 1;
  double _imageHeight = 1;
  Rect _cropInImage = const Rect.fromLTWH(0, 0, 1, 1);
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _cropInImage = Rect.fromLTWH(
      widget.initialCropLeft * _imageWidth,
      widget.initialCropTop * _imageHeight,
      widget.initialCropWidth * _imageWidth,
      widget.initialCropHeight * _imageHeight,
    );
    _loadImage();
  }

  Future<void> _loadImage() async {
    try {
      final file = File(widget.imagePath);
      if (!await file.exists()) {
        setState(() => _loadError = 'Image file not found');
        return;
      }
      final bytes = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final w = frame.image.width.toDouble();
      final h = frame.image.height.toDouble();
      frame.image.dispose();
      if (!mounted) return;
      setState(() {
        _bytes = bytes;
        _imageWidth = w;
        _imageHeight = h;
        _cropInImage = Rect.fromLTWH(
          widget.initialCropLeft * w,
          widget.initialCropTop * h,
          widget.initialCropWidth * w,
          widget.initialCropHeight * h,
        );
      });
    } catch (e) {
      if (mounted) setState(() => _loadError = 'Could not load image');
    }
  }

  void _onMoved(ViewportBasedRect viewportRect, ImageBasedRect imageRect) {
    if (imageRect.width <= 0 || imageRect.height <= 0) return;
    _cropInImage = imageRect;
  }

  BoardImageCropResult _normalizedCrop() {
    if (_cropInImage.width <= 0 || _cropInImage.height <= 0) {
      return BoardImageCropResult(
        cropLeft: widget.initialCropLeft,
        cropTop: widget.initialCropTop,
        cropWidth: widget.initialCropWidth,
        cropHeight: widget.initialCropHeight,
      );
    }
    return boardImageCropFromPixelRect(
      cropInImage: _cropInImage,
      imageWidth: _imageWidth,
      imageHeight: _imageHeight,
    );
  }

  void _apply() {
    Navigator.of(context).pop(_normalizedCrop());
  }

  void _reset() {
    Navigator.of(context).pop(BoardImageCropResult.full);
  }

  InitialRectBuilder? get _initialRect {
    if (_bytes == null) return null;
    return InitialRectBuilder.withArea(_cropInImage);
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: boardDialogTheme(Theme.of(context)),
      child: Dialog(
        backgroundColor: CustomColors.foreground,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: BoardItemWidget.borderColor),
        ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _dialogWidth),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Crop image',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: BoardColorEditDialog.ink,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: _cropHeight,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: BoardColorEditDialog.fieldFill,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: BoardItemWidget.borderColor),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: _buildCropBody(),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed: _bytes == null ? null : _reset,
                    child: const Text('Reset'),
                  ),
                  FilledButton(
                    onPressed: _bytes == null ? null : _apply,
                    style: FilledButton.styleFrom(
                      backgroundColor: _accentBlue,
                    ),
                    child: const Text('Apply'),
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

  Widget _buildCropBody() {
    if (_loadError != null) {
      return Center(
        child: Text(
          _loadError!,
          style: TextStyle(color: BoardColorEditDialog.muted),
        ),
      );
    }
    if (_bytes == null) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    return Crop(
      key: ValueKey('crop-${widget.imagePath}-${_bytes!.length}'),
      image: _bytes!,
      controller: _controller,
      initialRectBuilder: _initialRect,
      onMoved: _onMoved,
      maskColor: Colors.black.withValues(alpha: 0.45),
      baseColor: BoardColorEditDialog.fieldFill,
      cornerDotBuilder: (size, edgeAlignment) =>
          const DotControl(color: _accentBlue),
      onCropped: (_) {},
    );
  }
}
