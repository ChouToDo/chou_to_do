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

import 'package:flutter/material.dart';
import 'package:microsoft_viewer/microsoft_viewer.dart';

import 'package:chou_to_do_core/controller/file_controller/board_file_kind.dart';
import 'package:chou_to_do_core/controller/file_controller/board_file_opener.dart';

class BoardFileOfficeContent extends StatefulWidget {
  const BoardFileOfficeContent({super.key, required this.path});

  final String path;

  @override
  State<BoardFileOfficeContent> createState() => _BoardFileOfficeContentState();
}

class _BoardFileOfficeContentState extends State<BoardFileOfficeContent> {
  List<int>? _bytes;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!boardFileOfficeSupportsInAppPreview(widget.path)) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'legacy';
        });
      }
      return;
    }
    try {
      final file = File(widget.path);
      if (!await file.exists()) {
        setState(() {
          _error = 'File not found';
          _loading = false;
        });
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _bytes = bytes;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not read file';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error == 'legacy') {
      return _LegacyOfficeBody(path: widget.path);
    }
    if (_error != null || _bytes == null) {
      return _PreviewErrorBody(
        path: widget.path,
        message: _error ?? 'Could not preview file',
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        // microsoft_viewer renders a fixed 500×700 canvas; scale it to the dialog.
        const viewerWidth = 500.0;
        const viewerHeight = 700.0;
        return ColoredBox(
          color: const Color(0xFFE8E6E1),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.contain,
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      width: viewerWidth,
                      height: viewerHeight,
                      child: Column(
                        children: [
                          Expanded(
                            child: MicrosoftViewer(_bytes!, true),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LegacyOfficeBody extends StatelessWidget {
  const _LegacyOfficeBody({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              boardFileIconForPath(path),
              size: 48,
              color: const Color(0xFF5B6CFF),
            ),
            const SizedBox(height: 16),
            const Text(
              'This Office format opens best in Word, Excel, or PowerPoint.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF9E9C97)),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () =>
                  BoardFileOpener.openExternally(context, path: path),
              icon: const Icon(Icons.launch),
              label: const Text('Open with default app'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewErrorBody extends StatelessWidget {
  const _PreviewErrorBody({
    required this.path,
    required this.message,
  });

  final String path;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () =>
                  BoardFileOpener.openExternally(context, path: path),
              icon: const Icon(Icons.launch),
              label: const Text('Open with default app'),
            ),
          ],
        ),
      ),
    );
  }
}
