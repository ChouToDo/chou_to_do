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

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'package:chou_to_do_core/controller/image_controller/image_asset_service.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_image_model.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_image_crop_dialog.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_title_header.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';

class BoardImageWidget extends BoardItemWidget<BoardImageModel> {
  const BoardImageWidget({
    super.key,
    required BoardImageModel imageItem,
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
    required this.imageAssets,
    required this.onImageSaved,
    required this.onCropChanged,
    required this.onClearImage,
    super.onEditingChanged,
    super.isBoardSelected,
    super.onSelectionTap,
  }) : super(item: imageItem);

  BoardImageModel get imageItem => item;

  final ImageAssetService imageAssets;
  final ValueChanged<ImageImportResult> onImageSaved;
  final void Function({
    required double cropLeft,
    required double cropTop,
    required double cropWidth,
    required double cropHeight,
  }) onCropChanged;
  final Future<void> Function() onClearImage;

  @override
  BoardItemWidgetState<BoardImageModel, BoardImageWidget> createState() =>
      _BoardImageWidgetState();
}

class _BoardImageWidgetState
    extends BoardItemWidgetState<BoardImageModel, BoardImageWidget> {
  static Color get _muted => CustomColors.textDimmed;

  bool _selected = false;
  bool _cropOpen = false;
  bool _fileReady = false;
  String _trackedPath = '';
  bool _editingTitle = false;
  String _title = '';
  final TextEditingController _titleController = TextEditingController();
  late final FocusNode _titleFocus;

  @override
  bool get isSelected => _selected || _cropOpen || _editingTitle;

  @override
  bool get blockPointerWhenSelected => _cropOpen || _editingTitle;

  @override
  bool prepareForDrag() => allowsEditing && !_cropOpen && !_editingTitle;

  @override
  Color get chromeColor => CustomColors.foreground;

  @override
  Size constrainResizeSize({
    required Size startSize,
    required Offset totalDelta,
    required Size viewport,
  }) {
    return BoardGeometryModel.proportionalResizeSize(
      startSize: startSize,
      totalDelta: totalDelta,
      aspectRatio: widget.imageItem.resizeAspectRatio,
      viewport: viewport,
      imageItem: true,
    );
  }

  @override
  void initState() {
    super.initState();
    _titleFocus = FocusNode()..addListener(_onTitleFocusChange);
    _trackedPath = widget.imageItem.imagePath;
    _fileReady =
        _trackedPath.isNotEmpty && File(_trackedPath).existsSync();
  }

  @override
  void dispose() {
    _titleFocus.removeListener(_onTitleFocusChange);
    _titleController.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  void _onTitleFocusChange() {
    if (!_editingTitle || _titleFocus.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _titleFocus.hasFocus) return;
      _stopTitleEdit();
    });
  }

  void _startTitleEdit() {
    if (!allowsEditing) return;
    if (_editingTitle || _cropOpen) return;
    _titleController.text = _title;
    setState(() => _editingTitle = true);
    widget.onEditingChanged?.call(true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editingTitle) _titleFocus.requestFocus();
    });
  }

  void _stopTitleEdit() {
    if (!_editingTitle) return;
    final next = _titleController.text.trim();
    setState(() {
      _title = next;
      _editingTitle = false;
    });
    if (!_selected && !_cropOpen) {
      widget.onEditingChanged?.call(false);
    }
  }

  void _syncPathFromModel() {
    final path = widget.imageItem.imagePath;
    if (_trackedPath == path) return;
    _trackedPath = path;
    final ready = path.isNotEmpty && File(path).existsSync();
    if (_fileReady != ready) {
      setState(() => _fileReady = ready);
    }
  }

  void _setSelected(bool value) {
    if (_selected == value) return;
    setState(() => _selected = value);
    if (value) {
      widget.onEditingChanged?.call(true);
    } else if (!_cropOpen) {
      widget.onEditingChanged?.call(false);
    }
  }

  @override
  void onContentTapAt(Offset local) {
    if (!widget.imageItem.hasImage || !_fileReady) return;
    _setSelected(!_selected);
  }

  Future<void> _pickImage() async {
    if (!allowsEditing) return;
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: false,
    );
    final path = result?.files.single.path;
    if (path == null || path.isEmpty) return;
    if (!imageImportPathAllowed(path)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unsupported image type')),
        );
      }
      return;
    }
    try {
      final imported = await widget.imageAssets.importImageFromPath(
        widget.imageItem.id,
        path,
      );
      widget.onImageSaved(imported);
      _syncPathFromModel();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not import image')),
        );
      }
    }
  }

  Future<void> _openCrop() async {
    if (!allowsEditing) return;
    if (!widget.imageItem.hasImage || !_fileReady) return;
    setState(() => _cropOpen = true);
    widget.onEditingChanged?.call(true);
    final result = await showDialog<BoardImageCropResult>(
      context: context,
      barrierDismissible: false,
      builder: (context) => BoardImageCropDialog(
        imagePath: widget.imageItem.imagePath,
        initialCropLeft: widget.imageItem.cropLeft,
        initialCropTop: widget.imageItem.cropTop,
        initialCropWidth: widget.imageItem.cropWidth,
        initialCropHeight: widget.imageItem.cropHeight,
      ),
    );
    if (!mounted) return;
    setState(() => _cropOpen = false);
    if (!_selected) {
      widget.onEditingChanged?.call(false);
    }
    if (result == null) return;
    widget.onCropChanged(
      cropLeft: result.cropLeft,
      cropTop: result.cropTop,
      cropWidth: result.cropWidth,
      cropHeight: result.cropHeight,
    );
  }

  Future<void> _clear() async {
    if (!allowsEditing) return;
    await widget.onClearImage();
    if (mounted) {
      setState(() {
        _fileReady = false;
        _selected = false;
      });
      widget.onEditingChanged?.call(false);
    }
  }

  Widget _croppedPreview(String path, double boxWidth, double boxHeight) {
    final img = widget.imageItem;
    final cropW = img.cropWidth.clamp(0.01, 1.0);
    final cropH = img.cropHeight.clamp(0.01, 1.0);
    final cropL = img.cropLeft.clamp(0.0, 1.0);
    final cropT = img.cropTop.clamp(0.0, 1.0);
    final layout = BoardGeometryModel.imageCropPreviewLayout(
      boxWidth: boxWidth,
      boxHeight: boxHeight,
      sourceAspectRatio: img.sourceAspectRatio,
      cropWidth: cropW,
      cropHeight: cropH,
    );
    final fullW = layout.fullW;
    final fullH = layout.fullH;
    final padX = layout.padX;
    final padY = layout.padY;
    return ColoredBox(
      color: CustomColors.background,
      child: ClipRect(
        child: Stack(
          clipBehavior: Clip.hardEdge,
          fit: StackFit.expand,
          children: [
            Positioned(
              left: -cropL * fullW + padX,
              top: -cropT * fullH + padY,
              width: fullW,
              height: fullH,
              child: Image.file(
                File(path),
                fit: BoxFit.contain,
                gaplessPlayback: true,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, __, ___) => ColoredBox(
                  color: CustomColors.background,
                  child: Center(
                    child: Icon(Icons.broken_image_outlined, color: _muted),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget buildContent(
    BuildContext context,
    double cardWidth,
    double cardHeight,
  ) {
    _syncPathFromModel();
    final scale = widget.cameraScale;
    final hasImage = widget.imageItem.hasImage && _fileReady;
    final pad = (cardWidth * 0.042).clamp(6.0, 14.0);
    final headerFont = (cardWidth * 0.052).clamp(11.0, 18.0);
    final innerRadius = BoardItemWidget.innerRadiusFor(
      Size(cardWidth, cardHeight),
      pad,
    );

    final showTitle = showsOptionalTitle(_title);
    return KeyedSubtree(
      key: Key('image-body-${widget.imageItem.id}'),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          pad,
          showTitle ? pad * 0.85 : pad,
          pad,
          pad,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showTitle) ...[
              BoardItemTitleHeader(
                title: _title,
                editing: _editingTitle,
                controller: _titleController,
                focusNode: _titleFocus,
                fontSize: headerFont,
                tapRegionGroupId: tapRegionGroupId,
                onTap: _startTitleEdit,
                onStopEdit: _stopTitleEdit,
              ),
              SizedBox(height: pad * 0.65),
            ],
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: CustomColors.background,
                  borderRadius: BorderRadius.circular(innerRadius),
                  border: Border.all(
                    color: CustomColors.text.withValues(alpha: 0.08),
                    width: 1,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(innerRadius),
                  child: LayoutBuilder(
                  builder: (context, constraints) {
                    final boxW = constraints.maxWidth;
                    final boxH = constraints.maxHeight;
                    final minSide = boxW < boxH ? boxW : boxH;
                    final iconSide = (minSide * 0.44).clamp(32.0, 110.0);

                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        if (!hasImage)
                          ColoredBox(
                            color: const Color(0xFFECEFF4),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                key: Key('image-import-${widget.imageItem.id}'),
                                onTap: allowsEditing ? _pickImage : null,
                                child: Center(
                                  child: SizedBox(
                                    width: iconSide,
                                    height: iconSide,
                                    child: const CustomPaint(
                                      painter: _LandscapePlaceholderPainter(),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          )
                        else
                          _croppedPreview(
                            widget.imageItem.imagePath,
                            boxW,
                            boxH,
                          ),
                        if (allowsEditing &&
                            hasImage &&
                            (_selected || widget.isBoardSelected))
                          Positioned(
                            top: 6 * scale,
                            right: 6 * scale,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _OverlayIconButton(
                                  key: Key('image-edit-${widget.imageItem.id}'),
                                  icon: Icons.crop,
                                  tooltip: 'Edit crop',
                                  scale: scale,
                                  onPressed: _openCrop,
                                ),
                                SizedBox(width: 4 * scale),
                                _OverlayIconButton(
                                  key: Key(
                                    'image-clear-${widget.imageItem.id}',
                                  ),
                                  icon: Icons.close,
                                  tooltip: 'Remove image',
                                  scale: scale,
                                  onPressed: _clear,
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LandscapePlaceholderPainter extends CustomPainter {
  const _LandscapePlaceholderPainter();

  static const Color _slate = Color(0xFF606D7B);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = (w * 0.075).clamp(2.2, 7.0);
    final radius = Radius.circular(w * 0.08);
    final frameRect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      w - stroke,
      h - stroke,
    );

    final borderPaint = Paint()
      ..color = _slate
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRRect(RRect.fromRectAndRadius(frameRect, radius), borderPaint);

    final fillPaint = Paint()
      ..color = _slate
      ..style = PaintingStyle.fill;

    // Sun circle at top-left
    canvas.drawCircle(
      Offset(w * 0.30, h * 0.33),
      w * 0.085,
      fillPaint,
    );

    // Mountain silhouette at bottom-right
    final mountain = Path()
      ..moveTo(w * 0.22, h - stroke * 0.9)
      ..lineTo(w * 0.62, h * 0.42)
      ..lineTo(w - stroke * 0.9, h * 0.76)
      ..lineTo(w - stroke * 0.9, h - stroke * 0.9)
      ..close();
    canvas.drawPath(mountain, fillPaint);
  }

  @override
  bool shouldRepaint(covariant _LandscapePlaceholderPainter oldDelegate) =>
      false;
}

class _OverlayIconButton extends StatelessWidget {
  const _OverlayIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.scale,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final double scale;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CustomColors.foreground,
      elevation: 2,
      shadowColor: Colors.black26,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8 * scale),
        side: BorderSide(color: BoardItemWidget.borderColor),
      ),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8 * scale),
        child: Tooltip(
          message: tooltip,
          child: Padding(
            padding: EdgeInsets.all(6 * scale),
            child: Icon(icon, size: 18 * scale, color: CustomColors.text),
          ),
        ),
      ),
    );
  }
}
