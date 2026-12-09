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

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:video_thumbnail/video_thumbnail.dart' as video_thumbnail;

import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_color_edit_dialog.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_image_crop_dialog.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_dialog_theme.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';

class BoardVideoEditResult {
  const BoardVideoEditResult({
    required this.crop,
    required this.trimStartRatio,
    required this.trimEndRatio,
  });

  final BoardImageCropResult crop;
  final double trimStartRatio;
  final double trimEndRatio;
}

/// Crop and timeline trim editor for a board video card.
class BoardVideoEditDialog extends StatefulWidget {
  const BoardVideoEditDialog({
    super.key,
    required this.videoPath,
    required this.durationMs,
    required this.initialCropLeft,
    required this.initialCropTop,
    required this.initialCropWidth,
    required this.initialCropHeight,
    required this.initialTrimStartRatio,
    required this.initialTrimEndRatio,
  });

  final String videoPath;
  final int durationMs;
  final double initialCropLeft;
  final double initialCropTop;
  final double initialCropWidth;
  final double initialCropHeight;
  final double initialTrimStartRatio;
  final double initialTrimEndRatio;

  @override
  State<BoardVideoEditDialog> createState() => _BoardVideoEditDialogState();
}

class _BoardVideoEditDialogState extends State<BoardVideoEditDialog> {
  static const _dialogWidth = 360.0;
  static const _previewHeight = 180.0;
  static const _cropHeight = 240.0;
  static const _accentBlue = Color(0xFF5B6CFF);

  final CropController _cropController = CropController();
  VideoPlayerController? _player;
  Uint8List? _cropBytes;
  double _imageWidth = 1;
  double _imageHeight = 1;
  Rect _cropInImage = const Rect.fromLTWH(0, 0, 1, 1);
  String? _loadError;
  late RangeValues _trimRange;
  bool _loadingCropFrame = false;

  @override
  void initState() {
    super.initState();
    _trimRange = RangeValues(
      widget.initialTrimStartRatio.clamp(0.0, 1.0),
      widget.initialTrimEndRatio.clamp(0.0, 1.0),
    );
    if (_trimRange.end <= _trimRange.start) {
      _trimRange = const RangeValues(0, 1);
    }
    _cropInImage = Rect.fromLTWH(
      widget.initialCropLeft,
      widget.initialCropTop,
      widget.initialCropWidth,
      widget.initialCropHeight,
    );
    unawaited(_initPlayer());
  }

  Future<void> _initPlayer() async {
    try {
      final file = File(widget.videoPath);
      if (!await file.exists()) {
        setState(() => _loadError = 'Video file not found');
        return;
      }
      final player = VideoPlayerController.file(file);
      await player.initialize();
      if (!mounted) {
        await player.dispose();
        return;
      }
      player.addListener(_onPlayerTick);
      setState(() => _player = player);
      await _seekToTrimStart();
      await _loadCropFrame();
    } catch (_) {
      if (mounted) setState(() => _loadError = 'Could not load video');
    }
  }

  void _onPlayerTick() {
    final player = _player;
    if (player == null || !player.value.isInitialized) return;
    final endMs = _trimEndMs;
    if (player.value.position.inMilliseconds >= endMs) {
      unawaited(_seekToTrimStart(autoPlay: player.value.isPlaying));
    }
  }

  int get _trimStartMs {
    final duration = _effectiveDurationMs;
    if (duration <= 0) return 0;
    return (_trimRange.start * duration).round().clamp(0, duration - 1);
  }

  int get _trimEndMs {
    final duration = _effectiveDurationMs;
    if (duration <= 0) return 0;
    final end = (_trimRange.end * duration).round();
    return end.clamp(_trimStartMs + 1, duration);
  }

  int get _effectiveDurationMs {
    if (widget.durationMs > 0) return widget.durationMs;
    return _player?.value.duration.inMilliseconds ?? 0;
  }

  Future<void> _seekToTrimStart({bool autoPlay = false}) async {
    final player = _player;
    if (player == null || !player.value.isInitialized) return;
    await player.seekTo(Duration(milliseconds: _trimStartMs));
    if (autoPlay) {
      await player.play();
    }
  }

  Future<void> _loadCropFrame() async {
    if (_loadingCropFrame) return;
    _loadingCropFrame = true;
    try {
      final bytes = await video_thumbnail.VideoThumbnail.thumbnailData(
        video: widget.videoPath,
        imageFormat: video_thumbnail.ImageFormat.JPEG,
        timeMs: _trimStartMs,
        quality: 90,
      );
      if (bytes == null) {
        if (mounted) setState(() => _loadError = 'Could not read video frame');
        return;
      }
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final w = frame.image.width.toDouble();
      final h = frame.image.height.toDouble();
      frame.image.dispose();
      if (!mounted) return;
      final normalized = _normalizedCrop();
      setState(() {
        _cropBytes = bytes;
        _imageWidth = w;
        _imageHeight = h;
        _cropInImage = Rect.fromLTWH(
          normalized.cropLeft * w,
          normalized.cropTop * h,
          normalized.cropWidth * w,
          normalized.cropHeight * h,
        );
        _loadError = null;
      });
    } catch (_) {
      if (mounted) setState(() => _loadError = 'Could not read video frame');
    } finally {
      _loadingCropFrame = false;
    }
  }

  @override
  void dispose() {
    _player?.removeListener(_onPlayerTick);
    _player?.dispose();
    super.dispose();
  }

  void _onMoved(ViewportBasedRect viewportRect, ImageBasedRect imageRect) {
    if (imageRect.width <= 0 || imageRect.height <= 0) return;
    _cropInImage = imageRect;
  }

  BoardImageCropResult _normalizedCrop() {
    if (_cropInImage.width <= 0 ||
        _cropInImage.height <= 0 ||
        _imageWidth <= 0 ||
        _imageHeight <= 0) {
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
    Navigator.of(context).pop(
      BoardVideoEditResult(
        crop: _normalizedCrop(),
        trimStartRatio: _trimRange.start,
        trimEndRatio: _trimRange.end,
      ),
    );
  }

  void _reset() {
    Navigator.of(context).pop(
      const BoardVideoEditResult(
        crop: BoardImageCropResult.full,
        trimStartRatio: 0,
        trimEndRatio: 1,
      ),
    );
  }

  Future<void> _onTrimChanged(RangeValues values) async {
    if (values.end <= values.start) return;
    setState(() => _trimRange = values);
    await _seekToTrimStart();
    await _loadCropFrame();
  }

  String _formatMs(int ms) {
    final totalSeconds = (ms / 1000).floor();
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  InitialRectBuilder? get _initialRect {
    if (_cropBytes == null) return null;
    return InitialRectBuilder.withArea(_cropInImage);
  }

  @override
  Widget build(BuildContext context) {
    final duration = _effectiveDurationMs;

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
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Edit video',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: BoardColorEditDialog.ink,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: _previewHeight,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: BoardItemWidget.borderColor),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: _buildPreview(),
                  ),
                ),
              ),
              if (duration > 0) ...[
                const SizedBox(height: 8),
                RangeSlider(
                  values: _trimRange,
                  onChanged: _loadError == null ? _onTrimChanged : null,
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatMs(_trimStartMs),
                      style: TextStyle(
                        color: BoardColorEditDialog.muted,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      _formatMs(_trimEndMs),
                      style: TextStyle(
                        color: BoardColorEditDialog.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Text(
                'Crop frame',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: BoardColorEditDialog.ink,
                ),
              ),
              const SizedBox(height: 8),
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
                    onPressed: _cropBytes == null ? null : _reset,
                    child: const Text('Reset'),
                  ),
                  FilledButton(
                    onPressed: _cropBytes == null ? null : _apply,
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

  Widget _buildPreview() {
    if (_loadError != null && _player == null) {
      return Center(
        child: Text(
          _loadError!,
          style: const TextStyle(color: Colors.white70),
        ),
      );
    }
    final player = _player;
    if (player == null || !player.value.isInitialized) {
      return const Center(
        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
      );
    }
    return Stack(
      fit: StackFit.expand,
      alignment: Alignment.center,
      children: [
        FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: player.value.size.width,
            height: player.value.size.height,
            child: VideoPlayer(player),
          ),
        ),
        Positioned(
          bottom: 8,
          child: Material(
            color: Colors.black45,
            borderRadius: BorderRadius.circular(20),
            child: IconButton(
              icon: Icon(
                player.value.isPlaying ? Icons.pause : Icons.play_arrow,
                color: Colors.white,
              ),
              onPressed: () async {
                if (player.value.isPlaying) {
                  await player.pause();
                } else {
                  if (player.value.position.inMilliseconds >= _trimEndMs) {
                    await _seekToTrimStart();
                  }
                  await player.play();
                }
                setState(() {});
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCropBody() {
    if (_loadError != null && _cropBytes == null) {
      return Center(
        child: Text(
          _loadError!,
          style: TextStyle(color: BoardColorEditDialog.muted),
        ),
      );
    }
    if (_cropBytes == null) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    return Crop(
      key: ValueKey(
        'video-crop-${widget.videoPath}-${_trimStartMs}-${_cropBytes!.length}',
      ),
      image: _cropBytes!,
      controller: _cropController,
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
