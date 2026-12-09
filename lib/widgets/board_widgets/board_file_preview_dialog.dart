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
import 'package:pdfrx/pdfrx.dart';

import 'package:chou_to_do_core/controller/file_controller/board_file_kind.dart';
import 'package:chou_to_do_core/controller/file_controller/board_file_opener.dart';
import 'package:chou_to_do_core/view/board_file_image_content.dart';
import 'package:chou_to_do_core/view/board_file_office_content.dart';
import 'package:chou_to_do_core/view/board_file_text_view.dart';
import 'package:chou_to_do_core/utils/navigation_service.dart';

int _boardFilePreviewOpenCount = 0;

/// Closes the in-app file preview dialog if it is open (e.g. before deleting the card).
void closeBoardFilePreviewDialog() {
  if (_boardFilePreviewOpenCount <= 0) return;
  final nav = NavigationService.navigatorKey.currentState;
  if (nav == null || !nav.canPop()) return;
  nav.pop();
}

Future<void> showBoardFilePreviewDialog(
  BuildContext context, {
  required String path,
  required String fileName,
}) {
  _boardFilePreviewOpenCount++;
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (context) => BoardFilePreviewDialog(
      path: path,
      fileName: fileName,
    ),
  ).whenComplete(() {
    if (_boardFilePreviewOpenCount > 0) {
      _boardFilePreviewOpenCount--;
    }
  });
}

class BoardFilePreviewDialog extends StatelessWidget {
  const BoardFilePreviewDialog({
    super.key,
    required this.path,
    required this.fileName,
  });

  final String path;
  final String fileName;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final width = (size.width * 0.92).clamp(320.0, 960.0);
    final height = (size.height * 0.85).clamp(400.0, 900.0);
    final route = boardFileOpenRouteForPath(path);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: SizedBox(
        width: width,
        height: height,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _DialogHeader(
              fileName: fileName,
              path: path,
            ),
            const Divider(height: 1),
            Expanded(
              child: switch (route) {
                BoardFileOpenRoute.pdf => PdfViewer.file(path),
                BoardFileOpenRoute.text => BoardFileTextContent(path: path),
                BoardFileOpenRoute.image =>
                  BoardFileImageContent(path: path),
                BoardFileOpenRoute.office =>
                  BoardFileOfficeContent(path: path),
                BoardFileOpenRoute.fallback => _FallbackFileBody(
                    fileName: fileName,
                    path: path,
                  ),
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _DialogHeader extends StatelessWidget {
  const _DialogHeader({
    required this.fileName,
    required this.path,
  });

  final String fileName;
  final String path;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF7F6F2),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            Icon(
              boardFileIconForPath(path),
              color: const Color(0xFF5B6CFF),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                fileName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2C2C2C),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Open externally',
              onPressed: () => BoardFileOpener.openExternally(
                context,
                path: path,
              ),
              icon: const Icon(Icons.open_in_new),
            ),
            IconButton(
              tooltip: 'Close',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      ),
    );
  }
}

class _FallbackFileBody extends StatelessWidget {
  const _FallbackFileBody({
    required this.fileName,
    required this.path,
  });

  final String fileName;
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
            Text(
              fileName,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'No in-app preview for this file type.',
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
