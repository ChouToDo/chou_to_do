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

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'package:chou_to_do_core/controller/file_controller/board_file_kind.dart';
import 'package:chou_to_do_core/controller/file_controller/board_file_opener.dart';
import 'package:chou_to_do_core/controller/file_controller/file_asset_service.dart';
import 'package:chou_to_do_core/model/board/board_file_model.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_title_header.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';

class BoardFileWidget extends BoardItemWidget<BoardFileModel> {
  const BoardFileWidget({
    super.key,
    required BoardFileModel fileItem,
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
    required this.fileAssets,
    required this.onFileSaved,
    required this.onClearFile,
    super.onEditingChanged,
    super.isBoardSelected,
    super.onSelectionTap,
  }) : super(item: fileItem);

  BoardFileModel get fileItem => item;

  final FileAssetService fileAssets;
  final ValueChanged<FileImportResult> onFileSaved;
  final Future<void> Function() onClearFile;

  @override
  BoardItemWidgetState<BoardFileModel, BoardFileWidget> createState() =>
      _BoardFileWidgetState();
}

class _BoardFileWidgetState
    extends BoardItemWidgetState<BoardFileModel, BoardFileWidget> {
  static Color get _muted => CustomColors.textDimmed;

  bool _fileReady = false;
  String _trackedPath = '';
  bool _editingTitle = false;
  String _customTitle = '';
  final TextEditingController _titleController = TextEditingController();
  late final FocusNode _titleFocus;

  @override
  bool get isSelected => _editingTitle;

  @override
  bool get blockPointerWhenSelected => _editingTitle;

  @override
  bool prepareForDrag() => allowsEditing && !_editingTitle;

  @override
  Color get chromeColor => CustomColors.foreground;

  @override
  void initState() {
    super.initState();
    _titleFocus = FocusNode()..addListener(_onTitleFocusChange);
    _trackedPath = widget.fileItem.filePath;
    _fileReady =
        _trackedPath.isNotEmpty && File(_trackedPath).existsSync();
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

  String _resolvedTitle(String fileName) {
    if (_customTitle.isNotEmpty) return _customTitle;
    return fileName;
  }

  void _startTitleEdit(String currentTitle) {
    if (!allowsEditing) return;
    if (_editingTitle) return;
    _titleController.text = currentTitle;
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
      _customTitle = next;
      _editingTitle = false;
    });
    widget.onEditingChanged?.call(false);
  }

  void _syncPathFromModel() {
    final path = widget.fileItem.filePath;
    if (_trackedPath == path) return;
    _trackedPath = path;
    final ready = path.isNotEmpty && File(path).existsSync();
    if (_fileReady != ready) {
      setState(() => _fileReady = ready);
    }
  }

  @override
  void onContentTapAt(Offset local) {
    if (!widget.fileItem.hasFile || !_fileReady) return;
    _openFile();
  }

  Future<void> _openFile() async {
    await BoardFileOpener.openBoardFile(
      context,
      path: widget.fileItem.filePath,
      fileName: widget.fileItem.fileName.isNotEmpty
          ? widget.fileItem.fileName
          : widget.fileItem.filePath.split(Platform.pathSeparator).last,
    );
  }

  Future<void> _pickFile() async {
    if (!allowsEditing) return;
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      allowMultiple: false,
    );
    final picked = result?.files.single;
    final path = picked?.path;
    if (path == null || path.isEmpty) return;
    final size = picked?.size ?? await File(path).length();
    if (size > boardFileImportMaxBytes) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File is too large (max 100 MB)')),
        );
      }
      return;
    }
    try {
      final displayName = picked?.name ?? '';
      final imported = await widget.fileAssets.importFileFromPath(
        widget.fileItem.id,
        path,
        displayName: displayName,
      );
      widget.onFileSaved(imported);
      if (mounted) {
        setState(() {
          _trackedPath = imported.path;
          _fileReady = File(imported.path).existsSync();
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not import file')),
        );
      }
    }
  }

  Future<void> _clear() async {
    if (!allowsEditing) return;
    await widget.onClearFile();
    if (mounted) {
      setState(() {
        _fileReady = false;
        _trackedPath = '';
      });
    }
  }

  @override
  Widget buildContent(
    BuildContext context,
    double cardWidth,
    double cardHeight,
  ) {
    _syncPathFromModel();
    final font = BoardGeometryModel.itemTextFontSize;
    final pad = (cardWidth * 0.042).clamp(6.0, 14.0);
    final headerFont = (cardWidth * 0.052).clamp(11.0, 18.0);
    final innerRadius = BoardItemWidget.innerRadiusFor(
      Size(cardWidth, cardHeight),
      pad,
    );
    final hasFile = widget.fileItem.hasFile && _fileReady;
    final fileName = widget.fileItem.fileName.isNotEmpty
        ? widget.fileItem.fileName
        : (hasFile
            ? widget.fileItem.filePath.split(Platform.pathSeparator).last
            : '');
    final sizeLabel = formatBoardFileSize(widget.fileItem.fileSizeBytes);
    final titleText = _resolvedTitle(fileName);
    final showTitle = showsOptionalTitle(titleText);

    return KeyedSubtree(
      key: Key('file-body-${widget.fileItem.id}'),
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
                title: titleText,
                editing: _editingTitle,
                controller: _titleController,
                focusNode: _titleFocus,
                fontSize: headerFont,
                tapRegionGroupId: tapRegionGroupId,
                onTap: () => _startTitleEdit(titleText),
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
                      final iconSize = (minSide * 0.24).clamp(24.0, 54.0);
                      final captionFont = (minSide * 0.065).clamp(9.0, 14.0);

                      if (!hasFile) {
                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            key: Key('file-import-${widget.fileItem.id}'),
                            onTap: allowsEditing ? _pickFile : null,
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _FilePlusIcon(size: iconSize),
                                  SizedBox(height: iconSize * 0.36),
                                  Text(
                                    'Choose files',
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
                        );
                      }

                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          Center(
                            child: Padding(
                              padding: EdgeInsets.all(pad),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    boardFileIconForPath(
                                      widget.fileItem.filePath,
                                    ),
                                    size: iconSize,
                                    color: CustomColors.text,
                                  ),
                                  SizedBox(height: iconSize * 0.28),
                                  Text(
                                    fileName,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: captionFont * 1.12,
                                      fontWeight: FontWeight.w600,
                                      color: CustomColors.text,
                                    ),
                                  ),
                                  if (sizeLabel.isNotEmpty) ...[
                                    SizedBox(height: 3),
                                    Text(
                                      sizeLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: captionFont * 0.95,
                                        color: _muted,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          if (allowsEditing)
                          Positioned(
                            top: 6,
                            right: 6,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _FileInlineIconButton(
                                  key: Key(
                                    'file-replace-${widget.fileItem.id}',
                                  ),
                                  icon: Icons.upload_file_outlined,
                                  tooltip: 'Replace file',
                                  font: font,
                                  pad: pad,
                                  onPressed: _pickFile,
                                ),
                                const SizedBox(width: 4),
                                _FileInlineIconButton(
                                  key: Key('file-clear-${widget.fileItem.id}'),
                                  icon: Icons.close,
                                  tooltip: 'Remove file',
                                  font: font,
                                  pad: pad,
                                  onPressed: _clear,
                                ),
                              ],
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

class _FilePlusIcon extends StatelessWidget {
  const _FilePlusIcon({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final badgeSize = size * 0.44;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.insert_drive_file_rounded,
            size: size * 0.94,
            color: CustomColors.text.withValues(alpha: 0.94),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: badgeSize,
              height: badgeSize,
              decoration: BoxDecoration(
                color: CustomColors.text,
                shape: BoxShape.circle,
                border: Border.all(
                  color: CustomColors.background,
                  width: (size * 0.06).clamp(1.5, 3.0),
                ),
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.add_rounded,
                size: badgeSize * 0.72,
                color: CustomColors.background,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FileInlineIconButton extends StatelessWidget {
  const _FileInlineIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.font,
    required this.pad,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final double font;
  final double pad;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CustomColors.foreground,
      elevation: 1,
      shadowColor: Colors.black26,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(pad * 0.65),
        side: BorderSide(color: BoardItemWidget.borderColor),
      ),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(pad * 0.65),
        child: Tooltip(
          message: tooltip,
          child: Padding(
            padding: EdgeInsets.all(pad * 0.45),
            child: Icon(
              icon,
              size: font * 1.05,
              color: CustomColors.text,
            ),
          ),
        ),
      ),
    );
  }
}
