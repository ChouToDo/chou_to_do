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
import 'package:intl/intl.dart';

import 'package:chou_to_do_core/controller/voice_controller/voice_audio_service.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_voice_model.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';

class BoardVoiceWidget extends BoardItemWidget<BoardVoiceModel> {
  const BoardVoiceWidget({
    super.key,
    required BoardVoiceModel voice,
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
    required this.voiceAudio,
    required this.onTitleChanged,
    required this.onRecordingSaved,
    required this.onClearRecording,
    required this.onSpeedChanged,
    super.onEditingChanged,
    super.isBoardSelected,
    super.onSelectionTap,
  }) : super(item: voice);

  BoardVoiceModel get voice => item;

  final VoiceAudioService voiceAudio;
  final ValueChanged<String> onTitleChanged;
  final void Function({
    required String audioPath,
    required int durationMs,
    required List<double> waveform,
    required DateTime recordedAt,
  })
  onRecordingSaved;
  final Future<void> Function() onClearRecording;
  final ValueChanged<double> onSpeedChanged;

  @override
  BoardItemWidgetState<BoardVoiceModel, BoardVoiceWidget> createState() =>
      _BoardVoiceWidgetState();
}

enum _VoiceUiPhase { empty, recording, playback }

class _BoardVoiceWidgetState
    extends BoardItemWidgetState<BoardVoiceModel, BoardVoiceWidget> {
  static Color get _muted => CustomColors.textDimmed;

  _VoiceUiPhase _phase = _VoiceUiPhase.empty;
  bool _selected = false;
  bool _editingTitle = false;
  bool _fileReady = false;
  bool _playing = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  List<double> _liveBars = List<double>.filled(48, 0.12);
  List<double> _displayWaveform = List<double>.filled(48, 0.12);

  final TextEditingController _titleController = TextEditingController();
  late final FocusNode _titleFocus;
  StreamSubscription<double>? _ampSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<bool>? _stateSub;
  Timer? _recordTimer;
  Duration _recordElapsed = Duration.zero;

  @override
  bool get isSelected => _selected || _editingTitle;

  @override
  bool prepareForDrag() =>
      allowsEditing && !_editingTitle && _phase != _VoiceUiPhase.recording;

  @override
  bool get blockPointerWhenSelected =>
      _editingTitle || _phase == _VoiceUiPhase.recording;

  @override
  void initState() {
    super.initState();
    _titleController.text = widget.voice.title;
    _titleFocus = FocusNode()..addListener(_onTitleFocus);
    _refreshFileReady();
    if (widget.voice.hasRecording) {
      _phase = _VoiceUiPhase.playback;
      _displayWaveform = _normalizedWaveform(widget.voice.waveform);
      _duration = Duration(milliseconds: widget.voice.durationMs);
      if (_fileReady) {
        unawaited(_preparePlayback());
      }
    }
  }

  @override
  void didUpdateWidget(covariant BoardVoiceWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_editingTitle && oldWidget.voice.title != widget.voice.title) {
      _titleController.text = widget.voice.title;
    }
    if (oldWidget.voice.audioPath != widget.voice.audioPath ||
        oldWidget.voice.durationMs != widget.voice.durationMs) {
      if (!widget.voice.hasRecording) {
        _resetToEmptyLocal();
        return;
      }
      unawaited(
        _refreshFileReady().then((_) {
          if (!mounted) return;
          if (widget.voice.hasRecording) {
            setState(() {
              _phase = _VoiceUiPhase.playback;
              _displayWaveform = _normalizedWaveform(widget.voice.waveform);
              _duration = Duration(milliseconds: widget.voice.durationMs);
            });
            if (_fileReady) {
              unawaited(_preparePlayback());
            }
          }
        }),
      );
    }
    if (oldWidget.voice.playbackSpeed != widget.voice.playbackSpeed &&
        _phase == _VoiceUiPhase.playback) {
      unawaited(widget.voiceAudio.setSpeed(widget.voice.playbackSpeed));
    }
  }

  void _resetToEmptyLocal() {
    _posSub?.cancel();
    _stateSub?.cancel();
    _playing = false;
    _position = Duration.zero;
    _duration = Duration.zero;
    _fileReady = false;
    _displayWaveform = List<double>.filled(48, 0.12);
    if (mounted) setState(() => _phase = _VoiceUiPhase.empty);
  }

  void _applyRecordingResult(VoiceRecordingResult result) {
    _displayWaveform = _normalizedWaveform(result.waveform);
    _duration = Duration(milliseconds: result.durationMs);
    _position = Duration.zero;
    _fileReady = result.path.isNotEmpty;
    setState(() => _phase = _VoiceUiPhase.playback);
  }

  Future<void> _afterRecordingSaved({
    required String audioPath,
    required int durationMs,
    required List<double> waveform,
    required DateTime recordedAt,
  }) async {
    widget.onRecordingSaved(
      audioPath: audioPath,
      durationMs: durationMs,
      waveform: waveform,
      recordedAt: recordedAt,
    );
    _applyRecordingResult(
      VoiceRecordingResult(
        path: audioPath,
        durationMs: durationMs,
        waveform: waveform,
      ),
    );
    widget.onEditingChanged?.call(false);
    await _preparePlayback(forceReload: true);
  }

  Future<void> _refreshFileReady() async {
    if (widget.voice.audioPath.isEmpty) {
      if (mounted) setState(() => _fileReady = false);
      return;
    }
    final exists = await File(widget.voice.audioPath).exists();
    if (mounted) setState(() => _fileReady = exists);
  }

  List<double> _normalizedWaveform(List<double> raw) {
    if (raw.isEmpty) return List<double>.filled(48, 0.12);
    if (raw.length == 48) return List<double>.from(raw);
    final out = <double>[];
    final step = raw.length / 48;
    for (var i = 0; i < 48; i++) {
      final idx = (i * step).floor().clamp(0, raw.length - 1);
      out.add(raw[idx]);
    }
    return out;
  }

  Future<void> _preparePlayback({bool forceReload = false}) async {
    if (!_fileReady) return;
    if (!forceReload &&
        widget.voiceAudio.isLoaded(widget.voice.id, widget.voice.audioPath)) {
      _attachPlaybackStreams();
      return;
    }
    await widget.voiceAudio.load(widget.voice.id, widget.voice.audioPath);
    await widget.voiceAudio.setSpeed(widget.voice.playbackSpeed);
    _attachPlaybackStreams();
  }

  void _attachPlaybackStreams() {
    _posSub?.cancel();
    _stateSub?.cancel();
    _posSub = widget.voiceAudio.positionStream?.listen((pos) {
      if (!mounted) return;
      setState(() => _position = pos);
    });
    _stateSub = widget.voiceAudio.isPlayingStream?.listen((playing) {
      if (!mounted) return;
      setState(() => _playing = playing);
    });
  }

  void _onTitleFocus() {
    if (!_editingTitle || _titleFocus.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _titleFocus.hasFocus) return;
      _stopTitleEdit();
    });
  }

  void _startTitleEdit() {
    if (!allowsEditing) return;
    if (_editingTitle) return;
    _titleController.text = widget.voice.title;
    setState(() {
      _selected = true;
      _editingTitle = true;
    });
    widget.onEditingChanged?.call(true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editingTitle) _titleFocus.requestFocus();
    });
  }

  void _stopTitleEdit() {
    if (!_editingTitle) return;
    final text = _titleController.text.trim();
    if (text != widget.voice.title) {
      widget.onTitleChanged(text);
    }
    setState(() => _editingTitle = false);
    if (!_selected) {
      widget.onEditingChanged?.call(false);
    }
  }

  @override
  void onContentTapAt(Offset local) {
    if (_phase == _VoiceUiPhase.recording) return;
    if (!_selected) {
      setState(() => _selected = true);
      widget.onEditingChanged?.call(true);
    }
  }

  @override
  void onTapOutside(PointerDownEvent event) {
    if (_editingTitle) _stopTitleEdit();
    if (_selected) {
      setState(() => _selected = false);
      widget.onEditingChanged?.call(false);
    }
  }

  Future<void> _onPrimaryTap() async {
    switch (_phase) {
      case _VoiceUiPhase.empty:
        if (!allowsEditing) return;
        await _startRecording();
      case _VoiceUiPhase.recording:
        await _stopRecording();
      case _VoiceUiPhase.playback:
        await _togglePlay();
    }
  }

  Future<void> _startRecording() async {
    final ok = await widget.voiceAudio.requestMicPermission();
    if (!ok || !mounted) return;
    if (widget.voiceAudio.activeItemId != null &&
        widget.voiceAudio.activeItemId != widget.voice.id) {
      await widget.voiceAudio.stopPlayback();
    }
    widget.voiceAudio.setActiveItemId(widget.voice.id);
    await widget.voiceAudio.startRecording(widget.voice.id);
    _liveBars = List<double>.filled(48, 0.12);
    _recordElapsed = Duration.zero;
    _ampSub?.cancel();
    _ampSub = widget.voiceAudio.amplitudeStream?.listen((amp) {
      if (!mounted) return;
      setState(() {
        _liveBars = [..._liveBars.sublist(1), amp];
      });
    });
    _recordTimer?.cancel();
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _recordElapsed += const Duration(seconds: 1);
      });
    });
    setState(() => _phase = _VoiceUiPhase.recording);
    widget.onEditingChanged?.call(true);
  }

  Future<void> _stopRecording() async {
    _ampSub?.cancel();
    _recordTimer?.cancel();
    final result = await widget.voiceAudio.stopRecording();
    if (!mounted) return;
    await _afterRecordingSaved(
      audioPath: result.path,
      durationMs: result.durationMs,
      waveform: result.waveform,
      recordedAt: DateTime.now(),
    );
  }

  Future<void> _pickAudioFile() async {
    if (!allowsEditing) return;
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: voiceImportExtensions,
      allowMultiple: false,
    );
    if (picked == null || picked.files.isEmpty) return;
    final path = picked.files.single.path;
    if (path == null || path.isEmpty || !mounted) return;
    try {
      final result = await widget.voiceAudio.importAudioFromPath(
        widget.voice.id,
        path,
      );
      if (!mounted) return;
      await _afterRecordingSaved(
        audioPath: result.path,
        durationMs: result.durationMs,
        waveform: result.waveform,
        recordedAt: DateTime.now(),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not import audio: $e')));
    }
  }

  Future<void> _clearRecording() async {
    if (_phase == _VoiceUiPhase.recording) return;
    await widget.voiceAudio.stopPlayback();
    await widget.onClearRecording();
    if (!mounted) return;
    _resetToEmptyLocal();
    widget.onEditingChanged?.call(false);
  }

  Future<void> _togglePlay() async {
    if (!_fileReady) return;
    if (widget.voiceAudio.activeItemId != null &&
        widget.voiceAudio.activeItemId != widget.voice.id) {
      await widget.voiceAudio.stopPlayback();
    }
    widget.voiceAudio.setActiveItemId(widget.voice.id);
    if (_playing) {
      await widget.voiceAudio.pause();
      if (mounted) setState(() => _playing = false);
      return;
    }
    if (!widget.voiceAudio.isLoaded(widget.voice.id, widget.voice.audioPath)) {
      await widget.voiceAudio.load(widget.voice.id, widget.voice.audioPath);
      await widget.voiceAudio.setSpeed(widget.voice.playbackSpeed);
    }
    await widget.voiceAudio.play();
  }

  Future<void> _seekFromWaveform(double fraction) async {
    if (_duration.inMilliseconds <= 0) return;
    final target = Duration(
      milliseconds: (_duration.inMilliseconds * fraction).round(),
    );
    await widget.voiceAudio.seek(target);
    if (mounted) setState(() => _position = target);
  }

  void _selectSpeed(double speed) {
    widget.onSpeedChanged(speed);
    unawaited(widget.voiceAudio.setSpeed(speed));
  }

  String _timestampLabel() {
    final at = widget.voice.recordedAt;
    if (at == null) return '';
    final now = DateTime.now();
    final time = DateFormat.jm().format(at);
    if (at.year == now.year && at.month == now.month && at.day == now.day) {
      return 'Today, $time';
    }
    return DateFormat('MMM d, jm').format(at);
  }

  String _remainingLabel() {
    if (_phase == _VoiceUiPhase.recording) {
      final s = _recordElapsed.inSeconds;
      final m = s ~/ 60;
      final r = s % 60;
      return '${m.toString().padLeft(2, '0')}:${r.toString().padLeft(2, '0')}';
    }
    if (_duration.inMilliseconds <= 0) return '--:--';
    final left = _duration - _position;
    final totalSec = left.inSeconds.clamp(0, 86400);
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '-${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  double get _progress {
    if (_duration.inMilliseconds <= 0) return 0;
    return (_position.inMilliseconds / _duration.inMilliseconds).clamp(
      0.0,
      1.0,
    );
  }

  @override
  void dispose() {
    _ampSub?.cancel();
    _posSub?.cancel();
    _stateSub?.cancel();
    _recordTimer?.cancel();
    _titleFocus.removeListener(_onTitleFocus);
    _titleController.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  static const List<double> _idleWavePattern = [
    0.20,
    0.34,
    0.56,
    0.42,
    0.72,
    0.88,
    0.50,
    0.78,
    0.60,
    0.94,
    0.46,
    0.68,
    0.84,
    0.38,
    0.58,
    0.44,
    0.74,
    0.90,
    0.54,
    0.66,
    0.40,
    0.76,
    0.52,
    0.62,
    0.36,
    0.48,
    0.28,
    0.18,
  ];

  @override
  Widget buildContent(
    BuildContext context,
    double cardWidth,
    double cardHeight,
  ) {
    final padX = (cardWidth * 0.052).clamp(10.0, 24.0);
    final padY = (cardHeight * 0.082).clamp(6.0, 18.0);
    final titleFont = (cardHeight * 0.11).clamp(11.0, 18.0);
    final monoFont = (cardHeight * 0.076).clamp(9.0, 13.5);
    final pillFont = (cardHeight * 0.074).clamp(8.5, 13.0);
    final playSize = (cardHeight * 0.30).clamp(28.0, 54.0);
    final gap1 = (cardHeight * 0.040).clamp(3.0, 10.0);
    final gap2 = (cardHeight * 0.035).clamp(3.0, 9.0);
    final innerGap = (cardWidth * 0.030).clamp(8.0, 18.0);

    final mono = TextStyle(
      fontFamily: 'monospace',
      fontSize: monoFont,
      color: _muted,
      letterSpacing: 0.4,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final bars = switch (_phase) {
      _VoiceUiPhase.empty => _idleWavePattern,
      _VoiceUiPhase.recording => _liveBars,
      _VoiceUiPhase.playback => _displayWaveform,
    };
    final progress = _phase == _VoiceUiPhase.playback ? _progress : 0.0;

    return KeyedSubtree(
      key: Key('voice-body-${widget.voice.id}'),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: padX, vertical: padY),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _HeaderRow(
              titleFont: titleFont,
              monoFont: monoFont,
              title: widget.voice.title,
              titleController: _titleController,
              titleFocus: _titleFocus,
              editingTitle: _editingTitle,
              revealTitle: revealOptionalTitle,
              timestamp: _timestampLabel(),
              onTitleTap: _startTitleEdit,
              titleKey: Key('voice-title-${widget.voice.id}'),
              showClear: _phase == _VoiceUiPhase.playback,
              onClear: _clearRecording,
              clearKey: Key('voice-clear-${widget.voice.id}'),
            ),
            SizedBox(height: gap1),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _PlayButton(
                    key: Key('voice-play-${widget.voice.id}'),
                    size: playSize,
                    phase: _phase,
                    playing: _playing,
                    onTap: _onPrimaryTap,
                  ),
                  if (allowsEditing && _phase == _VoiceUiPhase.empty) ...[
                    SizedBox(width: innerGap * 0.45),
                    _ImportButton(
                      key: Key('voice-import-${widget.voice.id}'),
                      size: playSize * 0.68,
                      onTap: _pickAudioFile,
                    ),
                  ],
                  SizedBox(width: innerGap),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: gap1 * 0.45),
                      child: _WaveformBars(
                        bars: bars,
                        progress: progress,
                        isEmpty: _phase == _VoiceUiPhase.empty,
                        onSeek:
                            _phase == _VoiceUiPhase.playback
                                ? _seekFromWaveform
                                : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: gap2),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (_phase == _VoiceUiPhase.playback)
                  _SpeedPill(
                    key: Key('voice-speed-${widget.voice.id}'),
                    fontSize: pillFont,
                    speed: widget.voice.playbackSpeed,
                    onSelect: _selectSpeed,
                  )
                else
                  Flexible(
                    child: _StatusPill(
                      fontSize: pillFont,
                      label:
                          _phase == _VoiceUiPhase.recording
                              ? 'Recording audio...'
                              : 'Record or upload MP3, WAV',
                      highlight: _phase == _VoiceUiPhase.recording,
                    ),
                  ),
                SizedBox(width: innerGap * 0.5),
                const Spacer(),
                Text(_remainingLabel(), style: mono),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({
    required this.titleFont,
    required this.monoFont,
    required this.title,
    required this.titleController,
    required this.titleFocus,
    required this.editingTitle,
    required this.revealTitle,
    required this.timestamp,
    required this.onTitleTap,
    required this.titleKey,
    this.showClear = false,
    this.onClear,
    this.clearKey,
  });

  final double titleFont;
  final double monoFont;
  final String title;
  final TextEditingController titleController;
  final FocusNode titleFocus;
  final bool editingTitle;
  final bool revealTitle;
  final String timestamp;
  final VoidCallback onTitleTap;
  final Key titleKey;
  final bool showClear;
  final VoidCallback? onClear;
  final Key? clearKey;

  static Color get _muted => CustomColors.textDimmed;
  static Color get _titleTint => CustomColors.text;

  @override
  Widget build(BuildContext context) {
    final mono = TextStyle(
      fontFamily: 'monospace',
      fontSize: monoFont,
      color: _muted,
      letterSpacing: 0.3,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Row(
      children: [
        Icon(
          Icons.drag_indicator,
          size: titleFont * 1.05,
          color: _muted.withValues(alpha: 0.72),
        ),
        SizedBox(width: titleFont * 0.35),
        Expanded(
          child: _titleField(
            titleFont: titleFont,
          ),
        ),
        if (timestamp.isNotEmpty) ...[
          SizedBox(width: monoFont * 0.6),
          Text(timestamp, style: mono),
        ],
        if (showClear && onClear != null) ...[
          SizedBox(width: monoFont * 0.4),
          IconButton(
            key: clearKey,
            onPressed: onClear,
            padding: EdgeInsets.zero,
            constraints: BoxConstraints(
              minWidth: titleFont * 1.4,
              minHeight: titleFont * 1.4,
            ),
            icon: Icon(
              Icons.delete_outline,
              size: titleFont * 0.95,
              color: _muted.withValues(alpha: 0.75),
            ),
            tooltip: 'Clear recording',
          ),
        ],
      ],
    );
  }

  Widget _titleField({required double titleFont}) {
    final titleStyle = TextStyle(
      fontSize: titleFont,
      fontWeight: FontWeight.w700,
      color: _titleTint,
    );
    final hintStyle = titleStyle.copyWith(color: _muted);
    final empty = title.trim().isEmpty;
    if (editingTitle) {
      return TextField(
        key: titleKey,
        controller: titleController,
        focusNode: titleFocus,
        style: titleStyle,
        decoration: InputDecoration(
          isDense: true,
          border: InputBorder.none,
          contentPadding: EdgeInsets.zero,
          hintText: 'Title',
          hintStyle: hintStyle,
        ),
        maxLines: 1,
      );
    }
    if (empty && !revealTitle) {
      return const SizedBox.shrink();
    }
    return GestureDetector(
      onTap: onTitleTap,
      child: Text(
        empty ? 'Title' : title,
        key: titleKey,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: empty ? hintStyle : titleStyle,
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({
    super.key,
    required this.size,
    required this.phase,
    required this.playing,
    required this.onTap,
  });

  final double size;
  final _VoiceUiPhase phase;
  final bool playing;
  final VoidCallback onTap;

  static Color get _navy => CustomColors.background;

  @override
  Widget build(BuildContext context) {
    final icon = switch (phase) {
      _VoiceUiPhase.empty => Icons.mic,
      _VoiceUiPhase.recording => Icons.stop_rounded,
      _VoiceUiPhase.playback =>
        playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CustomColors.signature,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: CustomColors.signature.withValues(alpha: 0.35),
            blurRadius: size * 0.38,
            spreadRadius: size * 0.02,
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, color: _navy, size: size * 0.48),
          ),
        ),
      ),
    );
  }
}

class _ImportButton extends StatelessWidget {
  const _ImportButton({super.key, required this.size, required this.onTap});

  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Import audio (MP3, WAV, M4A)',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: CustomColors.text.withValues(alpha: 0.07),
          shape: BoxShape.circle,
          border: Border.all(
            color: CustomColors.text.withValues(alpha: 0.14),
            width: 1,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(
                Icons.folder_open_outlined,
                color: CustomColors.textDimmed,
                size: size * 0.46,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WaveformBars extends StatelessWidget {
  const _WaveformBars({
    required this.bars,
    required this.progress,
    this.isEmpty = false,
    this.onSeek,
  });

  final List<double> bars;
  final double progress;
  final bool isEmpty;
  final ValueChanged<double>? onSeek;

  static Color get _played => CustomColors.signature;

  @override
  Widget build(BuildContext context) {
    final unplayed = CustomColors.text.withValues(alpha: isEmpty ? 0.16 : 0.22);
    return LayoutBuilder(
      builder: (context, constraints) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown:
              onSeek == null
                  ? null
                  : (details) {
                    final f = details.localPosition.dx / constraints.maxWidth;
                    onSeek!(f.clamp(0.0, 1.0));
                  },
          onHorizontalDragUpdate:
              onSeek == null
                  ? null
                  : (details) {
                    final f = details.localPosition.dx / constraints.maxWidth;
                    onSeek!(f.clamp(0.0, 1.0));
                  },
          child: CustomPaint(
            size: Size(constraints.maxWidth, constraints.maxHeight),
            painter: _WaveformPainter(
              bars: bars,
              progress: progress,
              playedColor: _played,
              unplayedColor: unplayed,
            ),
          ),
        );
      },
    );
  }
}

class _WaveformPainter extends CustomPainter {
  _WaveformPainter({
    required this.bars,
    required this.progress,
    required this.playedColor,
    required this.unplayedColor,
  });

  final List<double> bars;
  final double progress;
  final Color playedColor;
  final Color unplayedColor;

  static const int _targetDisplayBars = 28;

  List<double> _sampleBars() {
    if (bars.length <= _targetDisplayBars) return bars;
    final out = <double>[];
    final step = bars.length / _targetDisplayBars;
    for (var i = 0; i < _targetDisplayBars; i++) {
      final start = (i * step).floor();
      final end = ((i + 1) * step).ceil().clamp(start + 1, bars.length);
      double peak = 0;
      for (var j = start; j < end; j++) {
        if (bars[j] > peak) peak = bars[j];
      }
      out.add(peak);
    }
    return out;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final sampled = _sampleBars();
    final count = sampled.length;
    if (count == 0 || size.width <= 0 || size.height <= 0) return;

    final slotW = size.width / count;
    final barW = (slotW * 0.52).clamp(2.0, 14.0);
    final totalBarsW = barW * count;
    final gap =
        count > 1
            ? ((size.width - totalBarsW) / (count - 1)).clamp(1.5, 18.0)
            : 0.0;
    final usedW = totalBarsW + gap * (count - 1);
    final startX = (size.width - usedW) / 2;
    final split = (progress * count).floor();

    for (var i = 0; i < count; i++) {
      final h = size.height * sampled[i].clamp(0.14, 1.0);
      final x = startX + i * (barW + gap);
      final y = (size.height - h) / 2;
      final paint = Paint()..color = i < split ? playedColor : unplayedColor;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, barW, h),
          Radius.circular(barW / 2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.bars != bars ||
        oldDelegate.playedColor != playedColor ||
        oldDelegate.unplayedColor != unplayedColor;
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.fontSize,
    required this.label,
    this.highlight = false,
  });

  final double fontSize;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CustomColors.text.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(fontSize * 0.55),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: fontSize * 0.85,
          vertical: fontSize * 0.32,
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: fontSize,
            color:
                highlight
                    ? CustomColors.signature
                    : CustomColors.textDimmed.withValues(alpha: 0.85),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

class _SpeedPill extends StatelessWidget {
  const _SpeedPill({
    super.key,
    required this.fontSize,
    required this.speed,
    required this.onSelect,
  });

  final double fontSize;
  final double speed;
  final ValueChanged<double> onSelect;

  static Color get _pillBg => CustomColors.text.withValues(alpha: 0.06);
  static Color get _highlight => CustomColors.signature;
  static Color get _inactive => CustomColors.text.withValues(alpha: 0.72);
  static Color get _muted => CustomColors.textDimmed.withValues(alpha: 0.65);

  @override
  Widget build(BuildContext context) {
    final dividerStyle = TextStyle(
      fontFamily: 'monospace',
      fontSize: fontSize,
      color: _muted,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    Widget chip(String label, double value) {
      final active = (speed - value).abs() < 0.01;
      return GestureDetector(
        onTap: () => onSelect(value),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: fontSize,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? _highlight : _inactive,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: _pillBg,
        borderRadius: BorderRadius.circular(fontSize * 0.55),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: fontSize * 0.85,
          vertical: fontSize * 0.32,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            chip('1x', 1.0),
            Text(' / ', style: dividerStyle),
            chip('1.5x', 1.5),
            Text(' / ', style: dividerStyle),
            chip('2x', 2.0),
          ],
        ),
      ),
    );
  }
}
