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
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

/// Extensions accepted when importing audio onto a voice card.
const List<String> voiceImportExtensions = [
  'mp3',
  'mpeg',
  'mpg',
  'mpa',
  'm4a',
  'aac',
  'wav',
  'ogg',
  'flac',
  'wma',
  'mp4',
  'webm',
  'opus',
];

bool voiceImportPathAllowed(String path) {
  final ext = p.extension(path).toLowerCase();
  if (ext.isEmpty) return false;
  return voiceImportExtensions.contains(ext.substring(1));
}

/// Result of stopping a voice recording.
class VoiceRecordingResult {
  const VoiceRecordingResult({
    required this.path,
    required this.durationMs,
    required this.waveform,
  });

  final String path;
  final int durationMs;
  final List<double> waveform;
}

/// Mic + playback for board voice items. Use [FakeVoiceAudioService] in tests.
abstract class VoiceAudioService {
  Stream<double>? get amplitudeStream;
  Stream<Duration>? get positionStream;
  Stream<bool>? get isPlayingStream;

  Future<bool> requestMicPermission();
  Future<String> voiceFilePath(String itemId);
  Future<void> deleteVoiceFile(String itemId);

  Future<void> startRecording(String itemId);
  Future<VoiceRecordingResult> stopRecording();
  Future<VoiceRecordingResult> importAudioFromPath(String itemId, String sourcePath);

  Future<void> load(String itemId, String path);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> setSpeed(double speed);
  Future<void> stopPlayback();
  Future<void> disposePlayer();

  /// Only one clip at a time across the board.
  String? get activeItemId;
  void setActiveItemId(String? id);

  bool isLoaded(String itemId, String path);
}

class VoiceAudioServiceImpl implements VoiceAudioService {
  VoiceAudioServiceImpl()
      : _recorder = AudioRecorder(),
        _player = AudioPlayer();

  final AudioRecorder _recorder;
  final AudioPlayer _player;

  String? _recordingItemId;
  String? _activeItemId;
  String? _loadedPath;
  String? _loadedItemId;
  final List<double> _waveformSamples = [];
  StreamSubscription<Amplitude>? _ampSub;
  static const int _waveformBarCount = 48;
  final StreamController<double> _amplitudeBroadcast =
      StreamController<double>.broadcast();

  @override
  String? get activeItemId => _activeItemId;

  @override
  void setActiveItemId(String? id) => _activeItemId = id;

  @override
  bool isLoaded(String itemId, String path) =>
      _loadedItemId == itemId && _loadedPath == path;

  @override
  Stream<double>? get amplitudeStream =>
      _recordingItemId != null ? _amplitudeBroadcast.stream : null;

  @override
  Stream<Duration>? get positionStream => _player.onPositionChanged;

  @override
  Stream<bool>? get isPlayingStream =>
      _player.onPlayerStateChanged.map((s) => s == PlayerState.playing);

  Directory? _voicesDir;

  Future<Directory> _ensureVoicesDir() async {
    if (_voicesDir != null) return _voicesDir!;
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'voices'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _voicesDir = dir;
    return dir;
  }

  @override
  Future<String> voiceFilePath(String itemId) async {
    final dir = await _ensureVoicesDir();
    return p.join(dir.path, '$itemId.m4a');
  }

  @override
  Future<void> deleteVoiceFile(String itemId) async {
    final dir = await _ensureVoicesDir();
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (name.startsWith('$itemId.')) {
        await entity.delete();
      }
    }
    if (_loadedItemId == itemId) {
      _loadedPath = null;
      _loadedItemId = null;
    }
  }

  static List<double> placeholderWaveform({int? durationMs}) {
    final seed = durationMs ?? 0;
    final rng = math.Random(seed);
    return List<double>.generate(
      _waveformBarCount,
      (i) => 0.12 + rng.nextDouble() * 0.75 * (0.5 + 0.5 * math.sin(i * 0.35)),
    );
  }

  @override
  Future<VoiceRecordingResult> importAudioFromPath(
    String itemId,
    String sourcePath,
  ) async {
    if (!voiceImportPathAllowed(sourcePath)) {
      throw ArgumentError(
        'Unsupported audio type. Use: ${voiceImportExtensions.join(', ')}',
      );
    }
    await deleteVoiceFile(itemId);
    final ext = p.extension(sourcePath);
    final safeExt = ext.isEmpty ? '.m4a' : ext.toLowerCase();
    final dir = await _ensureVoicesDir();
    final dest = p.join(dir.path, '$itemId$safeExt');
    await File(sourcePath).copy(dest);
    final durationMs = await _durationMsForPath(dest);
    return VoiceRecordingResult(
      path: dest,
      durationMs: durationMs,
      waveform: placeholderWaveform(durationMs: durationMs),
    );
  }

  @override
  Future<bool> requestMicPermission() async {
    if (kIsWeb) return false;
    final status = await Permission.microphone.request();
    return status.isGranted;
  }

  @override
  Future<void> startRecording(String itemId) async {
    if (!await requestMicPermission()) {
      throw StateError('Microphone permission denied');
    }
    await stopPlayback();
    _waveformSamples.clear();
    _recordingItemId = itemId;
    final path = await voiceFilePath(itemId);
    await deleteVoiceFile(itemId);
    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc),
      path: path,
    );
    _ampSub?.cancel();
    _ampSub = _recorder
        .onAmplitudeChanged(const Duration(milliseconds: 100))
        .listen((amp) {
      final normalized = _normalizeAmplitude(amp.current);
      _waveformSamples.add(normalized);
      if (!_amplitudeBroadcast.isClosed) {
        _amplitudeBroadcast.add(normalized);
      }
    });
  }

  double _normalizeAmplitude(double db) {
    const minDb = -45.0;
    const maxDb = 0.0;
    if (db <= minDb) return 0.08;
    if (db >= maxDb) return 1.0;
    return 0.08 + (db - minDb) / (maxDb - minDb) * 0.92;
  }

  List<double> _downsampleWaveform(List<double> samples) {
    if (samples.isEmpty) {
      return List<double>.filled(_waveformBarCount, 0.12);
    }
    final bars = <double>[];
    final chunk = samples.length / _waveformBarCount;
    for (var i = 0; i < _waveformBarCount; i++) {
      final start = (i * chunk).floor();
      final end = ((i + 1) * chunk).ceil().clamp(0, samples.length);
      if (start >= end) {
        bars.add(samples.last);
        continue;
      }
      var sum = 0.0;
      for (var j = start; j < end; j++) {
        sum += samples[j];
      }
      bars.add(sum / (end - start));
    }
    return bars;
  }

  Future<int> _durationMsForPath(String path) async {
    try {
      await _player.setSource(DeviceFileSource(path));
      final d = await _player.getDuration();
      await _player.stop();
      _loadedPath = null;
      _loadedItemId = null;
      return d?.inMilliseconds ?? 0;
    } catch (_) {
      return 0;
    }
  }

  @override
  Future<VoiceRecordingResult> stopRecording() async {
    final itemId = _recordingItemId;
    final path = await _recorder.stop();
    await _ampSub?.cancel();
    _ampSub = null;
    _recordingItemId = null;
    final resolved =
        path ?? (itemId != null ? await voiceFilePath(itemId) : '');
    final file = File(resolved);
    var durationMs = 0;
    if (await file.exists()) {
      durationMs = await _durationMsForPath(resolved);
      if (durationMs == 0) {
        durationMs = _waveformSamples.length * 100;
      }
    }
    if (durationMs == 0 && _waveformSamples.isNotEmpty) {
      durationMs = _waveformSamples.length * 100;
    }
    return VoiceRecordingResult(
      path: resolved,
      durationMs: durationMs,
      waveform: _downsampleWaveform(_waveformSamples),
    );
  }

  Future<void> _ensureSource(String itemId, String path) async {
    if (_loadedItemId == itemId && _loadedPath == path) return;
    await _player.setSource(DeviceFileSource(path));
    _loadedPath = path;
    _loadedItemId = itemId;
  }

  @override
  Future<void> load(String itemId, String path) async {
    if (_activeItemId != null &&
        _activeItemId != itemId &&
        _loadedItemId != itemId) {
      await stopPlayback();
    }
    _activeItemId = itemId;
    if (path.isEmpty) return;
    final file = File(path);
    if (!await file.exists()) return;
    await _ensureSource(itemId, path);
  }

  @override
  Future<void> play() async {
    if (_loadedPath == null || _loadedItemId == null) return;
    final state = await _player.state;
    if (state == PlayerState.paused) {
      await _player.resume();
    } else {
      await _player.play(DeviceFileSource(_loadedPath!));
    }
  }

  @override
  Future<void> pause() async {
    await _player.pause();
  }

  @override
  Future<void> seek(Duration position) async {
    await _player.seek(position);
  }

  @override
  Future<void> setSpeed(double speed) async {
    await _player.setPlaybackRate(speed);
  }

  @override
  Future<void> stopPlayback() async {
    await _player.stop();
    _loadedPath = null;
    _loadedItemId = null;
  }

  @override
  Future<void> disposePlayer() async {
    await _ampSub?.cancel();
    await _recorder.dispose();
    await _player.dispose();
  }
}

/// No-op implementation for widget tests.
class FakeVoiceAudioService implements VoiceAudioService {
  String? _activeItemId;
  String? _loadedPath;
  String? _loadedItemId;
  final StreamController<Duration> _position = StreamController.broadcast();
  final StreamController<bool> _playing = StreamController.broadcast();

  @override
  String? get activeItemId => _activeItemId;

  @override
  void setActiveItemId(String? id) => _activeItemId = id;

  @override
  bool isLoaded(String itemId, String path) =>
      _loadedItemId == itemId && _loadedPath == path;

  @override
  Stream<double>? get amplitudeStream => null;

  @override
  Stream<Duration>? get positionStream => _position.stream;

  @override
  Stream<bool>? get isPlayingStream => _playing.stream;

  @override
  Future<bool> requestMicPermission() async => true;

  @override
  Future<String> voiceFilePath(String itemId) async => '/fake/voices/$itemId.m4a';

  @override
  Future<void> deleteVoiceFile(String itemId) async {}

  @override
  Future<void> startRecording(String itemId) async {}

  @override
  Future<VoiceRecordingResult> stopRecording() async {
    return VoiceRecordingResult(
      path: '/fake/voices/rec.m4a',
      durationMs: 86000,
      waveform: List<double>.generate(48, (i) => 0.2 + (i % 5) * 0.12),
    );
  }

  @override
  Future<VoiceRecordingResult> importAudioFromPath(
    String itemId,
    String sourcePath,
  ) async {
    return VoiceRecordingResult(
      path: '/fake/voices/$itemId.mp3',
      durationMs: 120000,
      waveform: List<double>.generate(48, (_) => 0.5),
    );
  }

  @override
  Future<void> load(String itemId, String path) async {
    _activeItemId = itemId;
    _loadedItemId = itemId;
    _loadedPath = path;
  }

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> stopPlayback() async {
    _loadedPath = null;
    _loadedItemId = null;
  }

  @override
  Future<void> disposePlayer() async {
    await _position.close();
    await _playing.close();
  }
}
