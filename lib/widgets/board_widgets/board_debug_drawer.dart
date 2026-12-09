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
import 'dart:io' show ProcessInfo;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'package:chou_to_do_core/controller/app_controllers.dart';
import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';

/// Samples real Flutter frames without scheduling extra work.
class BoardFpsMonitor extends ChangeNotifier {
  static const _sampleInterval = Duration(seconds: 1);
  static const bool _inTest = bool.fromEnvironment('FLUTTER_TEST');

  double fps = 0;
  double buildMs = 0;
  double rasterMs = 0;
  int memoryBytes = 0;
  int peakMemoryBytes = 0;
  int imageCacheBytes = 0;
  int imageCacheCount = 0;

  bool _listening = false;
  Timer? _timer;
  int _frames = 0;
  int _spanUs = 0;
  int _buildUs = 0;
  int _rasterUs = 0;
  DateTime _windowStart = DateTime.now();

  void start() {
    if (_listening) return;
    _listening = true;
    _windowStart = DateTime.now();
    _sampleResources();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    if (!_inTest) {
      _timer = Timer.periodic(_sampleInterval, (_) => _publish());
    }
  }

  void _onTimings(List<FrameTiming> timings) {
    if (!_listening || timings.isEmpty) return;
    for (final timing in timings) {
      _frames++;
      _spanUs += timing.totalSpan.inMicroseconds;
      _buildUs += timing.buildDuration.inMicroseconds;
      _rasterUs += timing.rasterDuration.inMicroseconds;
    }
    if (_inTest && DateTime.now().difference(_windowStart) >= _sampleInterval) {
      _publish();
    }
  }

  void _publish() {
    if (_frames > 0) {
      fps = _spanUs <= 0 ? 0 : 1000000 * _frames / _spanUs;
      buildMs = _buildUs / _frames / 1000;
      rasterMs = _rasterUs / _frames / 1000;
      _frames = 0;
      _spanUs = 0;
      _buildUs = 0;
      _rasterUs = 0;
    }
    _sampleResources();
    _windowStart = DateTime.now();
    notifyListeners();
  }

  void _sampleResources() {
    if (!kIsWeb) {
      memoryBytes = ProcessInfo.currentRss;
      peakMemoryBytes = ProcessInfo.maxRss;
    }
    final cache = imageCache;
    imageCacheBytes = cache.currentSizeBytes;
    imageCacheCount = cache.currentSize;
  }

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '—';
    final mb = bytes / (1024 * 1024);
    return mb >= 10
        ? '${mb.toStringAsFixed(0)} MB'
        : '${mb.toStringAsFixed(1)} MB';
  }

  /// Share of a 60fps frame spent in build + raster.
  double get frameLoadPercent {
    final used = buildMs + rasterMs;
    if (used <= 0) return 0;
    return (used / (1000 / 60) * 100).clamp(0, 999);
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_listening) {
      SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    }
    _listening = false;
    super.dispose();
  }
}

class BoardDebugDrawer extends ConsumerWidget {
  const BoardDebugDrawer({
    super.key,
    required this.viewport,
    required this.fps,
  });

  final Size viewport;
  final BoardFpsMonitor fps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(boardController);
    return Drawer(
      key: const Key('debug-drawer'),
      child: SafeArea(
        child: ListenableBuilder(
          listenable: fps,
          builder: (context, _) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                const ListTile(
                  title: Text(
                    'Debug',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                  ),
                ),
                const Divider(),
                const ListTile(
                  dense: true,
                  title: Text(
                    'Performance',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.speed),
                  title: Text(
                    fps.fps <= 0 ? 'FPS —' : 'FPS ${fps.fps.toStringAsFixed(0)}',
                  ),
                  subtitle: Text(
                    'Build ${fps.buildMs.toStringAsFixed(1)} ms  ·  '
                    'Raster ${fps.rasterMs.toStringAsFixed(1)} ms',
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.widgets_outlined),
                  title: Text('${board.items.length} widgets'),
                  subtitle: Text(
                    '${board.notes.length} notes  ·  '
                    '${board.items.length - board.notes.length} boards',
                  ),
                ),
                const Divider(),
                const ListTile(
                  dense: true,
                  title: Text(
                    'Resources',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                ListTile(
                  key: const Key('debug-memory'),
                  leading: const Icon(Icons.memory),
                  title: Text(
                    'Memory ${BoardFpsMonitor.formatBytes(fps.memoryBytes)}',
                  ),
                  subtitle: Text(
                    'Peak ${BoardFpsMonitor.formatBytes(fps.peakMemoryBytes)}',
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.image_outlined),
                  title: Text(
                    'Images ${BoardFpsMonitor.formatBytes(fps.imageCacheBytes)}',
                  ),
                  subtitle: Text('${fps.imageCacheCount} in cache'),
                ),
                ListTile(
                  leading: const Icon(Icons.donut_large_outlined),
                  title: Text(
                    fps.frameLoadPercent <= 0
                        ? 'Frame load —'
                        : 'Frame load ${fps.frameLoadPercent.toStringAsFixed(0)}%',
                  ),
                  subtitle: const Text('Build + raster vs 16.7 ms'),
                ),
                const Divider(),
                const ListTile(
                  dense: true,
                  title: Text(
                    'Summon',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                _SummonTile(
                  tileKey: const Key('debug-summon-notes-50'),
                  icon: Icons.sticky_note_2_outlined,
                  label: 'Summon notes',
                  count: 50,
                  onTap: () => _seed(
                    context,
                    board,
                    noteCount: 50,
                    linkCount: 0,
                    message: 'Summoned 50 notes',
                  ),
                ),
                _SummonTile(
                  tileKey: const Key('debug-summon-notes-200'),
                  icon: Icons.sticky_note_2_outlined,
                  label: 'Summon notes',
                  count: BoardStressCounts.widgetTestNotes,
                  onTap: () => _seed(
                    context,
                    board,
                    noteCount: BoardStressCounts.widgetTestNotes,
                    linkCount: 0,
                    message:
                        'Summoned ${BoardStressCounts.widgetTestNotes} notes',
                  ),
                ),
                _SummonTile(
                  tileKey: const Key('debug-summon-notes-500'),
                  icon: Icons.sticky_note_2_outlined,
                  label: 'Summon notes',
                  count: BoardStressCounts.debugSeedNotes,
                  onTap: () => _seed(
                    context,
                    board,
                    noteCount: BoardStressCounts.debugSeedNotes,
                    linkCount: BoardStressCounts.debugSeedLinks,
                    message:
                        'Summoned ${BoardStressCounts.debugSeedNotes} notes',
                  ),
                ),
                _SummonTile(
                  tileKey: const Key('debug-summon-boards-20'),
                  icon: Icons.dashboard_outlined,
                  label: 'Summon boards',
                  count: BoardStressCounts.debugSeedLinks,
                  onTap: () => _seed(
                    context,
                    board,
                    noteCount: 0,
                    linkCount: BoardStressCounts.debugSeedLinks,
                    message:
                        'Summoned ${BoardStressCounts.debugSeedLinks} boards',
                  ),
                ),
                const Divider(),
                ListTile(
                  key: const Key('debug-clear-items'),
                  leading: const Icon(Icons.delete_sweep, color: Color(0xFFC62828)),
                  title: const Text('Delete all widgets'),
                  onTap: () {
                    final count = board.items.length;
                    board.clearCurrentBoard();
                    final messenger = ScaffoldMessenger.of(context);
                    messenger.hideCurrentSnackBar();
                    messenger.showSnackBar(
                      SnackBar(content: Text('Deleted $count widgets')),
                    );
                  },
                ),
              ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _seed(
    BuildContext context,
    ControllerBoard board, {
    required int noteCount,
    required int linkCount,
    required String message,
  }) {
    board.seedCurrentBoard(
      viewport: viewport,
      noteCount: noteCount,
      linkCount: linkCount,
    );
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }
}

class BoardFpsChip extends StatelessWidget {
  const BoardFpsChip({super.key, required this.fps});

  final BoardFpsMonitor fps;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: fps,
      builder: (context, _) {
        final value = fps.fps;
        final color = value >= 50
            ? const Color(0xFF2E7D32)
            : value >= 30
                ? const Color(0xFFEF6C00)
                : const Color(0xFFC62828);
        final label = value <= 0 ? 'FPS —' : 'FPS ${value.toStringAsFixed(0)}';
        return Material(
          key: const Key('debug-fps-chip'),
          color: Colors.white,
          elevation: 3,
          shadowColor: Colors.black26,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SummonTile extends StatelessWidget {
  const _SummonTile({
    required this.tileKey,
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
  });

  final Key tileKey;
  final IconData icon;
  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      key: tileKey,
      leading: Icon(icon),
      title: Text(label),
      trailing: Badge(
        backgroundColor: const Color(0xFF5B6CFF),
        label: Text('$count'),
      ),
      onTap: onTap,
    );
  }
}
