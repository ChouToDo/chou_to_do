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

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'package:chou_to_do_core/widgets/board_widgets/board_embed_surface.dart';

Widget buildMobileEmbedSurface(BoardEmbedSurfaceParams params) {
  return _MobileBoardEmbedSurface(params: params);
}

class _MobileBoardEmbedSurface extends StatefulWidget {
  const _MobileBoardEmbedSurface({required this.params});

  final BoardEmbedSurfaceParams params;

  @override
  State<_MobileBoardEmbedSurface> createState() =>
      _MobileBoardEmbedSurfaceState();
}

class _MobileBoardEmbedSurfaceState extends State<_MobileBoardEmbedSurface> {
  WebViewController? _controller;
  String _loadedUrl = '';
  int _lastReloadGeneration = -1;

  @override
  void initState() {
    super.initState();
    _ensureController();
  }

  @override
  void didUpdateWidget(covariant _MobileBoardEmbedSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    final url = widget.params.url;
    if (url != _loadedUrl) {
      _ensureController(force: true);
      return;
    }
    if (widget.params.reloadGeneration != _lastReloadGeneration) {
      _lastReloadGeneration = widget.params.reloadGeneration;
      unawaited(_controller?.reload());
    }
  }

  void _ensureController({bool force = false}) {
    final url = widget.params.url.trim();
    if (url.isEmpty) return;
    if (!force && url == _loadedUrl && _controller != null) return;

    _loadedUrl = url;
    _lastReloadGeneration = widget.params.reloadGeneration;

    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) {
      widget.params.onLoadError('Invalid URL');
      return;
    }

    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) => widget.params.onLoadFinished(),
          onWebResourceError: (error) {
            if (error.isForMainFrame ?? false) {
              widget.params.onLoadError(error.description);
            }
          },
        ),
      )
      ..loadRequest(uri);

    setState(() => _controller = controller);
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return const ColoredBox(color: Color(0xFFF7F6F2));
    }
    return WebViewWidget(controller: controller);
  }
}
