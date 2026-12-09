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

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'package:chou_to_do_core/controller/video_controller/video_asset_service.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_video_model.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_title_header.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_video_edit_dialog.dart';

class BoardVideoWidget extends BoardItemWidget<BoardVideoModel> {
  const BoardVideoWidget({
    super.key,
    required BoardVideoModel videoItem,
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
    required this.videoAssets,
    required this.onVideoSaved,
    required this.onEditApplied,
    required this.onClearVideo,
    super.onEditingChanged,
    super.isBoardSelected,
    super.onSelectionTap,
  }) : super(item: videoItem);

  BoardVideoModel get videoItem => item;

  final VideoAssetService videoAssets;
  final ValueChanged<VideoImportResult> onVideoSaved;
  final void Function({
    required double cropLeft,
    required double cropTop,
    required double cropWidth,
    required double cropHeight,
    required double trimStartRatio,
    required double trimEndRatio,
  }) onEditApplied;
  final Future<void> Function() onClearVideo;

  @override
  BoardItemWidgetState<BoardVideoModel, BoardVideoWidget> createState() =>
      _BoardVideoWidgetState();
}

class _BoardVideoWidgetState
    extends BoardItemWidgetState<BoardVideoModel, BoardVideoWidget> {
  static Color get _muted => CustomColors.textDimmed;

  bool _selected = false;
  bool _editOpen = false;
  bool _fileReady = false;
  String _trackedPath = '';
  VideoPlayerController? _player;
  bool _playing = false;
  bool _initFailed = false;
  bool _editingTitle = false;
  String _title = '';
  final TextEditingController _titleController = TextEditingController();
  late final FocusNode _titleFocus;

  int _durationMs(VideoPlayerController? player) {
    if (widget.videoItem.durationMs > 0) {
      return widget.videoItem.durationMs;
    }
    if (player != null &&
        player.value.isInitialized &&
        player.value.duration.inMilliseconds > 0) {
      return player.value.duration.inMilliseconds;
    }
    return 0;
  }

  int _trimStartMsFor(VideoPlayerController player) {
    final duration = _durationMs(player);
    if (duration <= 0) return 0;
    return (widget.videoItem.trimStartRatio.clamp(0.0, 1.0) * duration)
        .round()
        .clamp(0, duration - 1);
  }

  int _trimEndMsFor(VideoPlayerController player) {
    final duration = _durationMs(player);
    if (duration <= 0) return duration;
    final start = _trimStartMsFor(player);
    final end =
        (widget.videoItem.trimEndRatio.clamp(0.0, 1.0) * duration).round();
    return end.clamp(start + 1, duration);
  }

  @override
  bool get isSelected => _selected || _editOpen || _editingTitle;

  @override
  bool get blockPointerWhenSelected => _editOpen || _editingTitle;

  @override
  bool prepareForDrag() => allowsEditing && !_editOpen && !_editingTitle;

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
      aspectRatio: widget.videoItem.resizeAspectRatio,
      viewport: viewport,
      imageItem: true,
    );
  }

  @override
  void initState() {
    super.initState();
    _titleFocus = FocusNode()..addListener(_onTitleFocusChange);
    _trackedPath = widget.videoItem.videoPath;
    _fileReady =
        _trackedPath.isNotEmpty && File(_trackedPath).existsSync();
    if (_fileReady) {
      unawaited(_initPlayer());
    }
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
    if (_editingTitle || _editOpen) return;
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
    if (!_selected && !_editOpen) {
      widget.onEditingChanged?.call(false);
    }
  }

  @override
  void didUpdateWidget(covariant BoardVideoWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoItem.videoPath != widget.videoItem.videoPath) {
      unawaited(_reloadPlayer());
    } else if (oldWidget.videoItem.trimStartRatio !=
            widget.videoItem.trimStartRatio ||
        oldWidget.videoItem.trimEndRatio != widget.videoItem.trimEndRatio) {
      unawaited(_seekToTrimStart());
    }
  }

  @override
  void dispose() {
    _titleFocus.removeListener(_onTitleFocusChange);
    _titleController.dispose();
    _titleFocus.dispose();
    _disposePlayer();
    super.dispose();
  }

  Future<void> _reloadPlayer() async {
    _disposePlayer();
    _syncPathFromModel();
    if (_fileReady) {
      await _initPlayer();
    } else if (mounted) {
      setState(() {});
    }
  }

  void _disposePlayer() {
    _player?.removeListener(_onPlayerTick);
    unawaited(_player?.dispose());
    _player = null;
    _playing = false;
  }

  Future<void> _initPlayer() async {
    final path = widget.videoItem.videoPath;
    if (path.isEmpty || !File(path).existsSync()) return;
    final controller = VideoPlayerController.file(File(path));
    try {
      await controller.initialize();
      controller.setLooping(false);
      controller.addListener(_onPlayerTick);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _player = controller;
        _initFailed = false;
      });
      await _seekToTrimStart();
    } catch (e) {
      await controller.dispose();
      if (mounted) {
        setState(() => _initFailed = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not play this video')),
        );
      }
      debugPrint('BoardVideoWidget init failed: $e');
    }
  }

  void _onPlayerTick() {
    final player = _player;
    if (player == null || !player.value.isInitialized) return;
    final endMs = _trimEndMsFor(player);
    if (endMs > 0 &&
        player.value.position.inMilliseconds >= endMs) {
      unawaited(_seekToTrimStart());
    }
    if (mounted) {
      setState(() {
        _playing = player.value.isPlaying;
      });
    }
  }

  Future<void> _seekToTrimStart() async {
    final player = _player;
    if (player == null || !player.value.isInitialized) return;
    await player.pause();
    await player.seekTo(Duration(milliseconds: _trimStartMsFor(player)));
    if (mounted) setState(() => _playing = false);
  }

  void _syncPathFromModel() {
    final path = widget.videoItem.videoPath;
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
    } else if (!_editOpen) {
      widget.onEditingChanged?.call(false);
      unawaited(_seekToTrimStart());
    }
  }

  @override
  void onContentTapAt(Offset local) {
    if (!widget.videoItem.hasVideo || !_fileReady) return;
    _setSelected(!_selected);
  }

  Future<void> _pickVideo() async {
    if (!allowsEditing) return;
    final result = await FilePicker.platform.pickFiles(
      type: FileType.video,
      allowMultiple: false,
    );
    final path = result?.files.single.path;
    if (path == null || path.isEmpty) return;
    if (!videoImportPathAllowed(path)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unsupported video type')),
        );
      }
      return;
    }
    try {
      final imported = await widget.videoAssets.importVideoFromPath(
        widget.videoItem.id,
        path,
      );
      widget.onVideoSaved(imported);
      _trackedPath = '';
      _syncPathFromModel();
      await _reloadPlayer();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not import video')),
        );
      }
    }
  }

  Future<void> _openEdit() async {
    if (!allowsEditing) return;
    if (!widget.videoItem.hasVideo || !_fileReady) return;
    setState(() => _editOpen = true);
    widget.onEditingChanged?.call(true);
    await _seekToTrimStart();
    if (!mounted) return;
    final result = await showDialog<BoardVideoEditResult>(
      context: context,
      barrierDismissible: false,
      builder: (context) => BoardVideoEditDialog(
        videoPath: widget.videoItem.videoPath,
        durationMs: widget.videoItem.durationMs,
        initialCropLeft: widget.videoItem.cropLeft,
        initialCropTop: widget.videoItem.cropTop,
        initialCropWidth: widget.videoItem.cropWidth,
        initialCropHeight: widget.videoItem.cropHeight,
        initialTrimStartRatio: widget.videoItem.trimStartRatio,
        initialTrimEndRatio: widget.videoItem.trimEndRatio,
      ),
    );
    if (!mounted) return;
    setState(() => _editOpen = false);
    if (!_selected) {
      widget.onEditingChanged?.call(false);
    }
    if (result == null) return;
    widget.onEditApplied(
      cropLeft: result.crop.cropLeft,
      cropTop: result.crop.cropTop,
      cropWidth: result.crop.cropWidth,
      cropHeight: result.crop.cropHeight,
      trimStartRatio: result.trimStartRatio,
      trimEndRatio: result.trimEndRatio,
    );
    await _seekToTrimStart();
  }

  Future<void> _togglePlayback() async {
    final player = _player;
    if (player == null || !player.value.isInitialized) return;
    if (player.value.isPlaying) {
      await player.pause();
    } else {
      if (player.value.position.inMilliseconds >= _trimEndMsFor(player)) {
        await _seekToTrimStart();
      }
      await player.play();
    }
    if (mounted) setState(() {});
  }

  Future<void> _clear() async {
    if (!allowsEditing) return;
    await widget.onClearVideo();
    _disposePlayer();
    if (mounted) {
      setState(() {
        _fileReady = false;
        _selected = false;
      });
      widget.onEditingChanged?.call(false);
    }
  }

  Widget _croppedPreview(double boxWidth, double boxHeight) {
    final video = widget.videoItem;
    final player = _player;
    final cropW = video.cropWidth.clamp(0.01, 1.0);
    final cropH = video.cropHeight.clamp(0.01, 1.0);
    final cropL = video.cropLeft.clamp(0.0, 1.0);
    final cropT = video.cropTop.clamp(0.0, 1.0);
    final layout = BoardGeometryModel.imageCropPreviewLayout(
      boxWidth: boxWidth,
      boxHeight: boxHeight,
      sourceAspectRatio: video.sourceAspectRatio,
      cropWidth: cropW,
      cropHeight: cropH,
    );
    final fullW = layout.fullW;
    final fullH = layout.fullH;
    final padX = layout.padX;
    final padY = layout.padY;

    Widget content;
    if (player != null && player.value.isInitialized) {
      final aspect = player.value.aspectRatio > 0
          ? player.value.aspectRatio
          : video.sourceAspectRatio.clamp(0.01, 100.0);
      var videoW = player.value.size.width;
      var videoH = player.value.size.height;
      if (videoW <= 0 || videoH <= 0) {
        videoW = aspect * 1000;
        videoH = 1000;
      }
      content = SizedBox(
        width: fullW,
        height: fullH,
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: videoW,
            height: videoH,
            child: VideoPlayer(player),
          ),
        ),
      );
    } else if (_initFailed) {
      content = ColoredBox(
        color: CustomColors.background,
        child: Center(
          child: Icon(Icons.error_outline, color: _muted, size: 28),
        ),
      );
    } else {
      content = ColoredBox(
        color: CustomColors.background,
        child: Center(
          child: Icon(Icons.videocam_outlined, color: _muted, size: 28),
        ),
      );
    }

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
              child: content,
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
    final hasVideo = widget.videoItem.hasVideo && _fileReady;
    final pad = (cardWidth * 0.042).clamp(6.0, 14.0);
    final headerFont = (cardWidth * 0.052).clamp(11.0, 18.0);
    final innerRadius = BoardItemWidget.innerRadiusFor(
      Size(cardWidth, cardHeight),
      pad,
    );

    final showTitle = showsOptionalTitle(_title);
    return KeyedSubtree(
      key: Key('video-body-${widget.videoItem.id}'),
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
                    color: CustomColors.text.withValues(alpha: 0.06),
                    width: 1,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(innerRadius),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final boxW = constraints.maxWidth;
                      final boxH = constraints.maxHeight;
                      final screenW = boxW * 0.80;
                      final screenH = (screenW * 9 / 16).clamp(
                        boxH * 0.42,
                        boxH * 0.66,
                      );
                      final playIconSize = (screenH * 0.36).clamp(20.0, 52.0);

                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          if (!hasVideo)
                            ColoredBox(
                              color: CustomColors.background,
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  key: Key(
                                    'video-import-${widget.videoItem.id}',
                                  ),
                                  onTap: allowsEditing ? _pickVideo : null,
                                  child: Center(
                                    child: Container(
                                      width: screenW,
                                      height: screenH,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF6F8FB),
                                        borderRadius: BorderRadius.circular(
                                          (innerRadius * 0.75).clamp(8.0, 12.0),
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Icon(
                                        Icons.play_arrow_rounded,
                                        color: CustomColors.background,
                                        size: playIconSize,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else
                            _croppedPreview(boxW, boxH),
                          if (hasVideo &&
                              (_selected || widget.isBoardSelected)) ...[
                            Positioned.fill(
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: _togglePlayback,
                                  child: Center(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.35,
                                        ),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Padding(
                                        padding: EdgeInsets.all(10 * scale),
                                        child: Icon(
                                          _playing
                                              ? Icons.pause_rounded
                                              : Icons.play_arrow_rounded,
                                          color: Colors.white,
                                          size: 28 * scale,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (allowsEditing)
                            Positioned(
                              top: 6 * scale,
                              right: 6 * scale,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _OverlayIconButton(
                                    key: Key(
                                      'video-edit-${widget.videoItem.id}',
                                    ),
                                    icon: Icons.tune,
                                    tooltip: 'Crop & trim',
                                    scale: scale,
                                    onPressed: _openEdit,
                                  ),
                                  SizedBox(width: 4 * scale),
                                  _OverlayIconButton(
                                    key: Key(
                                      'video-clear-${widget.videoItem.id}',
                                    ),
                                    icon: Icons.close,
                                    tooltip: 'Remove video',
                                    scale: scale,
                                    onPressed: _clear,
                                  ),
                                ],
                              ),
                            ),
                          ],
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
