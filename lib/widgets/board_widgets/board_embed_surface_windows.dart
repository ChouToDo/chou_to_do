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
import 'package:webview_windows/webview_windows.dart';

import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_embed_surface.dart';

Widget buildWindowsEmbedSurface(BoardEmbedSurfaceParams params) {
  return _WindowsBoardEmbedSurface(params: params);
}

class _WindowsBoardEmbedSurface extends StatefulWidget {
  const _WindowsBoardEmbedSurface({required this.params});

  final BoardEmbedSurfaceParams params;

  @override
  State<_WindowsBoardEmbedSurface> createState() =>
      _WindowsBoardEmbedSurfaceState();
}

class _WindowsBoardEmbedSurfaceState extends State<_WindowsBoardEmbedSurface> {
  final WebviewController _controller = WebviewController();
  final List<StreamSubscription<dynamic>> _subscriptions = [];

  String _loadedUrl = '';
  int _lastReloadGeneration = -1;
  bool _initFailed = false;
  String _initError = '';
  /// `WebviewController.value` must not be read until [initialize] completes.
  bool _webViewReady = false;

  @override
  void initState() {
    super.initState();
    unawaited(_initWebView());
  }

  @override
  void didUpdateWidget(covariant _WindowsBoardEmbedSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_webViewReady || _initFailed) return;

    final url = widget.params.url.trim();
    if (url != _loadedUrl) {
      unawaited(_loadUrl(url));
      return;
    }
    if (widget.params.reloadGeneration != _lastReloadGeneration) {
      _lastReloadGeneration = widget.params.reloadGeneration;
      unawaited(_controller.reload());
    }
  }

  Future<void> _initWebView() async {
    final version = await WebviewController.getWebViewVersion();
    if (version == null) {
      if (!mounted) return;
      setState(() {
        _initFailed = true;
        _initError = 'WebView2 Runtime is not installed.';
      });
      widget.params.onLoadError(_initError);
      return;
    }

    try {
      await _controller.initialize();
      if (!mounted) return;
      _webViewReady = true;
      await _controller.setBackgroundColor(CustomColors.background);
      await _controller.setPopupWindowPolicy(WebviewPopupWindowPolicy.deny);

      _subscriptions
        ..add(
          _controller.loadingState.listen((state) {
            if (state == LoadingState.navigationCompleted) {
              widget.params.onLoadFinished();
            }
          }),
        )
        ..add(
          _controller.onLoadError.listen((status) {
            widget.params.onLoadError(status.name);
          }),
        );

      if (!mounted) return;
      setState(() {});
      await _loadUrl(widget.params.url.trim());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initFailed = true;
        _initError = e.toString();
      });
      widget.params.onLoadError(_initError);
    }
  }

  Future<void> _loadUrl(String url) async {
    if (!_webViewReady || url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) {
      widget.params.onLoadError('Invalid URL');
      return;
    }
    _loadedUrl = url;
    _lastReloadGeneration = widget.params.reloadGeneration;
    await _controller.loadUrl(url);
  }

  @override
  void dispose() {
    for (final sub in _subscriptions) {
      unawaited(sub.cancel());
    }
    if (_webViewReady) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_initFailed) {
      return ColoredBox(
        color: CustomColors.background,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              _initError,
              textAlign: TextAlign.center,
              style: TextStyle(color: CustomColors.textDimmed, fontSize: 12),
            ),
          ),
        ),
      );
    }

    if (!_webViewReady) {
      return ColoredBox(
        color: CustomColors.background,
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: CustomColors.signature,
            ),
          ),
        ),
      );
    }

    return Webview(_controller);
  }
}
