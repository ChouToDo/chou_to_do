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
import 'package:url_launcher/url_launcher.dart';

import 'package:chou_to_do_core/model/board/board_embed_model.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_embed_surface.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_embed_url_dialog.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_title_header.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';

class BoardEmbedWidget extends BoardItemWidget<BoardEmbedModel> {
  const BoardEmbedWidget({
    super.key,
    required BoardEmbedModel embedItem,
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
    required this.onUrlChanged,
    super.onEditingChanged,
    super.isBoardSelected,
    super.onSelectionTap,
  }) : super(item: embedItem);

  BoardEmbedModel get embedItem => item;

  final ValueChanged<String> onUrlChanged;

  @override
  BoardItemWidgetState<BoardEmbedModel, BoardEmbedWidget> createState() =>
      _BoardEmbedWidgetState();
}

class _BoardEmbedWidgetState
    extends BoardItemWidgetState<BoardEmbedModel, BoardEmbedWidget> {
  bool _focused = false;
  bool _showInteractHint = true;
  bool _loadFailed = false;
  String _loadErrorMessage = '';
  int _reloadGeneration = 0;
  bool _urlDialogOpen = false;
  bool _editingTitle = false;
  String _title = '';
  final TextEditingController _titleController = TextEditingController();
  late final FocusNode _titleFocus;

  @override
  bool get isSelected => _focused || _editingTitle;

  @override
  bool get blockPointerWhenSelected => _focused || _editingTitle;

  @override
  bool prepareForDrag() => allowsEditing && !_focused && !_editingTitle;

  @override
  void initState() {
    super.initState();
    _titleFocus = FocusNode()..addListener(_onTitleFocusChange);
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
    if (_editingTitle || _urlDialogOpen) return;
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
    if (!_focused && !_urlDialogOpen) {
      widget.onEditingChanged?.call(false);
    }
  }

  @override
  void onTapOutside(PointerDownEvent event) {
    if (_editingTitle) _stopTitleEdit();
    if (_focused) _setFocused(false);
  }

  void _setFocused(bool value) {
    if (_focused == value) return;
    setState(() {
      _focused = value;
      if (value) _showInteractHint = false;
    });
    if (value) {
      widget.onEditingChanged?.call(true);
    } else {
      widget.onEditingChanged?.call(false);
    }
  }

  @override
  Size constrainResizeSize({
    required Size startSize,
    required Offset totalDelta,
    required Size viewport,
  }) {
    return BoardGeometryModel.proportionalResizeSize(
      startSize: startSize,
      totalDelta: totalDelta,
      aspectRatio: widget.embedItem.resizeAspectRatio,
      viewport: viewport,
      imageItem: true,
    );
  }

  Future<void> _promptForUrl({String initialUrl = ''}) async {
    if (!allowsEditing) return;
    if (_urlDialogOpen) return;
    _urlDialogOpen = true;
    widget.onEditingChanged?.call(true);
    final url = await showBoardEmbedUrlDialog(
      context,
      initialUrl: initialUrl.isNotEmpty ? initialUrl : widget.embedItem.url,
    );
    _urlDialogOpen = false;
    if (!mounted) return;
    if (url != null && url.isNotEmpty) {
      setState(() {
        _loadFailed = false;
        _loadErrorMessage = '';
      });
      widget.onUrlChanged(url);
    }
    if (!_focused) {
      widget.onEditingChanged?.call(false);
    }
  }

  Future<void> _openInBrowser() async {
    final url = widget.embedItem.url.trim();
    if (url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _reload() {
    setState(() {
      _loadFailed = false;
      _loadErrorMessage = '';
      _reloadGeneration++;
    });
  }

  @override
  void onContentTapAt(Offset local) {
    if (!widget.embedItem.hasUrl) return;
    if (_loadFailed) return;
    _setFocused(!_focused);
  }

  @override
  Widget buildContent(
    BuildContext context,
    double cardWidth,
    double cardHeight,
  ) {
    final scale = widget.cameraScale;
    final hasUrl = widget.embedItem.hasUrl;
    final pad = (cardWidth * 0.042).clamp(6.0, 14.0);
    final headerFont = (cardWidth * 0.052).clamp(11.0, 18.0);
    final innerRadius = BoardItemWidget.innerRadiusFor(
      Size(cardWidth, cardHeight),
      pad,
    );

    final showTitle = showsOptionalTitle(_title);
    return KeyedSubtree(
      key: Key('embed-body-${widget.embedItem.id}'),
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
                      final minSide = constraints.maxWidth <
                              constraints.maxHeight
                          ? constraints.maxWidth
                          : constraints.maxHeight;
                      final iconSize = (minSide * 0.24).clamp(26.0, 56.0);
                      final captionFont = (minSide * 0.065).clamp(9.0, 14.0);

                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          if (!hasUrl)
                            ColoredBox(
                              color: CustomColors.background,
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  key: Key(
                                    'embed-add-${widget.embedItem.id}',
                                  ),
                                  onTap: () => unawaited(_promptForUrl()),
                                  child: Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        _WwwGlobeIcon(size: iconSize),
                                        SizedBox(height: iconSize * 0.36),
                                        Text(
                                          'Enter URL...',
                                          style: TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: captionFont,
                                            color: CustomColors.textDimmed,
                                            letterSpacing: 0.3,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else if (_loadFailed)
                            ColoredBox(
                              color: CustomColors.background,
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () => unawaited(_openInBrowser()),
                                  child: Center(
                                    child: Padding(
                                      padding: EdgeInsets.all(8 * scale),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          _WwwGlobeIcon(size: iconSize),
                                          SizedBox(height: iconSize * 0.36),
                                          Text(
                                            _loadErrorMessage.isEmpty
                                                ? 'Error: URL Not Found'
                                                : _loadErrorMessage,
                                            textAlign: TextAlign.center,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily: 'monospace',
                                              fontSize: captionFont,
                                              color: CustomColors.textDimmed,
                                              letterSpacing: 0.3,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else
                            IgnorePointer(
                              ignoring: !_focused,
                              child: BoardEmbedSurface(
                                key: ValueKey(
                                  'embed-surface-${widget.embedItem.id}-${widget.embedItem.url}',
                                ),
                                url: widget.embedItem.url,
                                reloadGeneration: _reloadGeneration,
                                onLoadFinished: () {
                                  if (mounted) {
                                    setState(() => _loadFailed = false);
                                  }
                                },
                                onLoadError: (message) {
                                  if (!mounted) return;
                                  setState(() {
                                    _loadFailed = true;
                                    _loadErrorMessage = message;
                                  });
                                },
                              ),
                            ),
                          if (hasUrl &&
                              !_loadFailed &&
                              !_focused &&
                              _showInteractHint)
                            Positioned(
                              left: 8 * scale,
                              right: 8 * scale,
                              bottom: 8 * scale,
                              child: IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.45),
                                    borderRadius: BorderRadius.circular(
                                      6 * scale,
                                    ),
                                  ),
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 8 * scale,
                                      vertical: 4 * scale,
                                    ),
                                    child: Text(
                                      'Tap to interact',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize:
                                            BoardGeometryModel
                                                .itemTextFontSizeAt(scale) *
                                            0.75,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (hasUrl && _focused && !_urlDialogOpen)
                            Positioned(
                              top: 6 * scale,
                              left: 6 * scale,
                              right: 6 * scale,
                              child: Material(
                                color: CustomColors.foreground,
                                elevation: 2,
                                shadowColor: Colors.black26,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    8 * scale,
                                  ),
                                  side: BorderSide(
                                    color: BoardItemWidget.borderColor,
                                  ),
                                ),
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 4 * scale,
                                    vertical: 2 * scale,
                                  ),
                                  child: Row(
                                    children: [
                                      _ToolbarTextButton(
                                        label: 'Done',
                                        scale: scale,
                                        onPressed: () => _setFocused(false),
                                      ),
                                      _ToolbarIconButton(
                                        icon: Icons.refresh,
                                        tooltip: 'Reload',
                                        scale: scale,
                                        onPressed: _reload,
                                      ),
                                      _ToolbarIconButton(
                                        icon: Icons.edit_outlined,
                                        tooltip: 'Change URL',
                                        scale: scale,
                                        onPressed: () =>
                                            unawaited(_promptForUrl()),
                                      ),
                                      _ToolbarIconButton(
                                        icon: Icons.open_in_new,
                                        tooltip: 'Open in browser',
                                        scale: scale,
                                        onPressed: () =>
                                            unawaited(_openInBrowser()),
                                      ),
                                    ],
                                  ),
                                ),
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

class _WwwGlobeIcon extends StatelessWidget {
  const _WwwGlobeIcon({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.language_rounded,
            size: size,
            color: CustomColors.text.withValues(alpha: 0.92),
          ),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: size * 0.08,
              vertical: size * 0.02,
            ),
            decoration: BoxDecoration(
              color: CustomColors.background,
              borderRadius: BorderRadius.circular(size * 0.08),
            ),
            child: Text(
              'WWW',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: (size * 0.24).clamp(6.0, 14.0),
                fontWeight: FontWeight.w800,
                color: CustomColors.text,
                letterSpacing: 0.4,
                height: 1.0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolbarTextButton extends StatelessWidget {
  const _ToolbarTextButton({
    required this.label,
    required this.scale,
    required this.onPressed,
  });

  final String label;
  final double scale;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: EdgeInsets.symmetric(horizontal: 8 * scale),
        minimumSize: Size(0, 32 * scale),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: BoardGeometryModel.itemTextFontSizeAt(scale) * 0.85,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ToolbarIconButton extends StatelessWidget {
  const _ToolbarIconButton({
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
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      iconSize: 18 * scale,
      padding: EdgeInsets.all(6 * scale),
      constraints: BoxConstraints(minWidth: 32 * scale, minHeight: 32 * scale),
      icon: Icon(icon, color: CustomColors.text),
    );
  }
}
