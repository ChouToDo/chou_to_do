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

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:chou_to_do_core/model/board/board_connection_geometry.dart';
import 'package:chou_to_do_core/model/board/board_connection_model.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_item_model.dart';
import 'package:chou_to_do_core/model/board/board_calendar_model.dart';
import 'package:chou_to_do_core/model/board/board_color_model.dart';
import 'package:chou_to_do_core/model/board/board_link_model.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_calendar_widget.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_color_widget.dart';
import 'package:chou_to_do_core/model/board/board_header_model.dart';
import 'package:chou_to_do_core/model/board/board_note_model.dart';
import 'package:chou_to_do_core/model/board/board_task_model.dart';
import 'package:chou_to_do_core/model/board/board_kanban_model.dart';
import 'package:chou_to_do_core/model/board/board_voice_model.dart';
import 'package:chou_to_do_core/model/board/board_image_model.dart';
import 'package:chou_to_do_core/model/board/board_video_model.dart';
import 'package:chou_to_do_core/model/board/board_embed_model.dart';
import 'package:chou_to_do_core/model/board/board_file_model.dart';
import 'package:chou_to_do_core/model/board/board_map_model.dart';
import 'package:chou_to_do_core/controller/voice_controller/voice_audio_service.dart';
import 'package:chou_to_do_core/controller/image_controller/image_asset_service.dart';
import 'package:chou_to_do_core/controller/video_controller/video_asset_service.dart';
import 'package:chou_to_do_core/controller/file_controller/file_asset_service.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_link_widget.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_header_widget.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_note_widget.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_task_widget.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_kanban_widget.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_voice_widget.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_image_widget.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_video_widget.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_embed_widget.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_file_widget.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_map_widget.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_connections_layer.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_group_bar.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';

/// World-space item stack with viewport culling.
class BoardItemsLayer extends StatefulWidget {
  const BoardItemsLayer({
    super.key,
    required this.viewport,
    required this.controller,
    required this.voiceAudio,
    required this.imageAssets,
    required this.videoAssets,
    required this.fileAssets,
    this.hitDeleteBin,
    this.onDeleteBinHover,
    this.onItemDeleted,
  });

  final Size viewport;
  final ControllerBoard controller;
  final VoiceAudioService voiceAudio;
  final ImageAssetService imageAssets;
  final VideoAssetService videoAssets;
  final FileAssetService fileAssets;
  final bool Function(Offset globalPosition)? hitDeleteBin;
  final ValueChanged<bool>? onDeleteBinHover;
  final VoidCallback? onItemDeleted;

  @override
  State<BoardItemsLayer> createState() => _BoardItemsLayerState();
}

class _BoardItemsLayerState extends State<BoardItemsLayer> {
  Set<String> _visibleIds = const {};
  BoardGeometryModel? _lastCamera;
  double _layoutCameraScale = 1;
  final Map<String, Size> _liveSizes = {};
  final GlobalKey _worldStackKey = GlobalKey();
  int? _connectionDragPointer;
  PointerRoute? _connectionDragRoute;

  static const double _connectionHandleHitPad =
      BoardConnectionGeometry.connectionHandleHitExtent / 2;

  Offset _worldFromGlobal(Offset global) {
    final box = _worldStackKey.currentContext?.findRenderObject();
    if (box is RenderBox) {
      return box.globalToLocal(global);
    }
    return Offset.zero;
  }

  void _removeConnectionDragRoute() {
    final pointer = _connectionDragPointer;
    final route = _connectionDragRoute;
    if (pointer != null && route != null) {
      GestureBinding.instance.pointerRouter.removeRoute(pointer, route);
    }
    _connectionDragPointer = null;
    _connectionDragRoute = null;
  }

  void _onConnectionHandleDown(
    PointerDownEvent event,
    BoardConnectionSide side,
    String fromItemId,
  ) {
    if (!widget.controller.canEditWorkspaceContent) return;
    _removeConnectionDragRoute();
    final world = _worldFromGlobal(event.position);
    final board = widget.controller;
    board.beginConnectionDraft(
      fromItemId: fromItemId,
      fromSide: side,
      worldStart: world,
    );
    board.updateConnectionDraft(world);

    _connectionDragPointer = event.pointer;
    _connectionDragRoute = (PointerEvent e) {
      if (e.pointer != _connectionDragPointer) return;
      if (e is PointerMoveEvent) {
        board.updateConnectionDraft(_worldFromGlobal(e.position));
      } else if (e is PointerUpEvent) {
        board.commitConnectionDraftAt(
          _worldFromGlobal(e.position),
          liveSizes: _liveSizes,
        );
        _removeConnectionDragRoute();
      } else if (e is PointerCancelEvent) {
        board.cancelConnectionDraft();
        _removeConnectionDragRoute();
      }
    };
    GestureBinding.instance.pointerRouter.addRoute(
      event.pointer,
      _connectionDragRoute!,
    );
  }

  void _reportLiveSize(String id, Size? size) {
    if (size == null) {
      if (_liveSizes.remove(id) != null && mounted) {
        setState(() {});
      }
      return;
    }
    if (_liveSizes[id] == size) return;
    _liveSizes[id] = size;
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    widget.controller.cameraNotifier.addListener(_onCameraChanged);
    widget.controller.cameraGestureActive.addListener(_onCameraGestureChanged);
    _lastCamera = widget.controller.cameraNotifier.value;
    _layoutCameraScale = _lastCamera!.scale;
    _visibleIds = _computeVisibleIds(_lastCamera!);
  }

  @override
  void didUpdateWidget(BoardItemsLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.cameraNotifier.removeListener(_onCameraChanged);
      oldWidget.controller.cameraGestureActive.removeListener(
        _onCameraGestureChanged,
      );
      widget.controller.cameraNotifier.addListener(_onCameraChanged);
      widget.controller.cameraGestureActive.addListener(_onCameraGestureChanged);
    }
    if (oldWidget.viewport != widget.viewport) {
      _recomputeVisible(force: true);
    }
  }

  @override
  void dispose() {
    _removeConnectionDragRoute();
    widget.controller.cameraNotifier.removeListener(_onCameraChanged);
    widget.controller.cameraGestureActive.removeListener(_onCameraGestureChanged);
    super.dispose();
  }

  bool _cullScheduled = false;

  void _onCameraChanged() {
    if (widget.controller.cameraGestureActive.value) return;
    if (_cullScheduled) return;
    _cullScheduled = true;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      _cullScheduled = false;
      if (mounted) _recomputeVisible(force: false);
    });
  }

  void _onCameraGestureChanged() {
    if (widget.controller.cameraGestureActive.value) return;
    _recomputeVisible(force: true);
  }

  Set<String> _computeVisibleIds(BoardGeometryModel camera) {
    final margin = BoardGeometryModel.cullMarginWorld(
      widget.viewport,
      camera.scale,
    );
    final pinned = widget.controller.pinnedItemId;
    final items = widget.controller.itemsSorted;
    final next = <String>{};
    for (final item in items) {
      if (item.id == pinned ||
          camera.itemVisibleOnScreen(
            position: item.position,
            size: item.size,
            viewport: widget.viewport,
            marginWorld: margin,
          )) {
        next.add(item.id);
      }
    }
    return next;
  }

  void _recomputeVisible({required bool force}) {
    final camera = widget.controller.cameraNotifier.value;
    final last = _lastCamera;
    if (!force && last != null) {
      if (last.pan == camera.pan && last.scale == camera.scale) return;
      final panDelta = (camera.pan - last.pan).distance;
      final scaleDelta = (camera.scale - last.scale).abs();
      if (panDelta < 32 && scaleDelta < last.scale * 0.02) return;
    }
    _lastCamera = camera;
    _layoutCameraScale = camera.scale;
    final next = _computeVisibleIds(camera);
    if (next.length == _visibleIds.length && next.containsAll(_visibleIds)) {
      return;
    }
    if (!mounted) {
      _visibleIds = next;
      return;
    }
    setState(() => _visibleIds = next);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final camera = widget.controller.cameraNotifier.value;
        final gesturing = widget.controller.cameraGestureActive.value;
        if (!gesturing) {
          _lastCamera = camera;
          _layoutCameraScale = camera.scale;
          _visibleIds = _computeVisibleIds(camera);
        } else {
          final items = widget.controller.itemsSorted;
          var addedDuringGesture = false;
          for (final item in items) {
            if (!_visibleIds.contains(item.id)) {
              addedDuringGesture = true;
              break;
            }
          }
          if (addedDuringGesture) {
            _visibleIds = {
              ..._visibleIds,
              for (final item in items) item.id,
            };
          }
        }
        final board = widget.controller;
        final items = board.itemsSorted;
        board.updateHitTestLiveSizes(_liveSizes);
        return BoardEditScope(
          canEdit: board.canEditWorkspaceContent,
          child: _BoardWorldStack(
            key: _worldStackKey,
            children: [
            Positioned.fill(
              child: IgnorePointer(
                child: BoardConnectionsLayer(
                  controller: board,
                  liveSizes: _liveSizes,
                ),
              ),
            ),
            for (final item in items)
              if (_visibleIds.contains(item.id))
                _BoardItemSlot(
                  key: ValueKey('item-slot-${item.id}'),
                  item: item,
                  cameraScale: _layoutCameraScale,
                  board: board,
                  voiceAudio: widget.voiceAudio,
                  imageAssets: widget.imageAssets,
                  videoAssets: widget.videoAssets,
                  fileAssets: widget.fileAssets,
                  hitDeleteBin: widget.hitDeleteBin,
                  onDeleteBinHover: widget.onDeleteBinHover,
                  onItemDeleted: widget.onItemDeleted,
                  onEditingChanged: () => _recomputeVisible(force: true),
                  onLiveSizeReport: _reportLiveSize,
                  liveSizes: _liveSizes,
                  handleHitPad: _connectionHandleHitPad,
                  onConnectionHandleDown: _onConnectionHandleDown,
                ),
            BoardConnectionDraftLayer(
              controller: board,
              liveSizes: _liveSizes,
            ),
            Positioned.fill(
              child: BoardConnectionSelectLayer(
                controller: board,
                liveSizes: _liveSizes,
              ),
            ),
            ],
          ),
        );
      },
    );
  }
}

/// Only the dragged item rebuilds; other slots ignore live-position ticks.
class _LiveItemSlot extends StatefulWidget {
  const _LiveItemSlot({
    required this.id,
    required this.position,
    required this.livePositions,
    required this.pad,
    required this.topExtra,
    required this.size,
    required this.child,
  });

  final String id;
  final Offset position;
  final ValueNotifier<Map<String, Offset>> livePositions;
  final double pad;
  final double topExtra;
  final Size size;
  final Widget child;

  @override
  State<_LiveItemSlot> createState() => _LiveItemSlotState();
}

class _LiveItemSlotState extends State<_LiveItemSlot> {
  late Offset _position;

  @override
  void initState() {
    super.initState();
    _position = widget.livePositions.value[widget.id] ?? widget.position;
    widget.livePositions.addListener(_onLive);
  }

  void _onLive() {
    final next = widget.livePositions.value[widget.id] ?? widget.position;
    if (next == _position) return;
    setState(() => _position = next);
  }

  @override
  void didUpdateWidget(_LiveItemSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.livePositions != widget.livePositions) {
      oldWidget.livePositions.removeListener(_onLive);
      widget.livePositions.addListener(_onLive);
    }
    final next = widget.livePositions.value[widget.id] ?? widget.position;
    if (next != _position) {
      _position = next;
    }
  }

  @override
  void dispose() {
    widget.livePositions.removeListener(_onLive);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pad = widget.pad;
    final topExtra = widget.topExtra;
    return Positioned(
      left: _position.dx - pad,
      top: _position.dy - pad - topExtra,
      width: widget.size.width + pad * 2,
      height: widget.size.height + pad * 2 + topExtra,
      child: widget.child,
    );
  }
}

/// Owns live size so a resize only relayouts this [Positioned], not the stack.
/// World positions can sit far outside the screen box. Flutter's default
/// [RenderBox] hit test drops those pointers, so created notes stop receiving
/// taps after the camera pans. Children still paint because of [Clip.none].
class _BoardWorldStack extends Stack {
  const _BoardWorldStack({super.key, required super.children})
    : super(fit: StackFit.expand, clipBehavior: Clip.none);

  @override
  RenderStack createRenderObject(BuildContext context) {
    return _RenderBoardWorldStack(
      alignment: alignment,
      textDirection: textDirection ?? Directionality.maybeOf(context),
      fit: fit,
      clipBehavior: clipBehavior,
    );
  }
}

class _RenderBoardWorldStack extends RenderStack {
  _RenderBoardWorldStack({
    super.alignment,
    super.textDirection,
    super.fit,
    super.clipBehavior,
  });

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (hitTestChildren(result, position: position) || hitTestSelf(position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return false;
  }
}

class _BoardItemSlot extends StatefulWidget {
  const _BoardItemSlot({
    super.key,
    required this.item,
    required this.cameraScale,
    required this.board,
    required this.voiceAudio,
    required this.imageAssets,
    required this.videoAssets,
    required this.fileAssets,
    this.hitDeleteBin,
    this.onDeleteBinHover,
    this.onItemDeleted,
    required this.onEditingChanged,
    required this.onLiveSizeReport,
    required this.liveSizes,
    required this.handleHitPad,
    required this.onConnectionHandleDown,
  });

  final BoardItemModel item;
  final double cameraScale;
  final ControllerBoard board;
  final VoiceAudioService voiceAudio;
  final ImageAssetService imageAssets;
  final VideoAssetService videoAssets;
  final FileAssetService fileAssets;
  final bool Function(Offset globalPosition)? hitDeleteBin;
  final ValueChanged<bool>? onDeleteBinHover;
  final VoidCallback? onItemDeleted;
  final VoidCallback onEditingChanged;
  final void Function(String id, Size? size) onLiveSizeReport;
  final Map<String, Size> liveSizes;
  final double handleHitPad;
  final void Function(PointerDownEvent event, BoardConnectionSide side, String itemId)
      onConnectionHandleDown;

  @override
  State<_BoardItemSlot> createState() => _BoardItemSlotState();
}

class _BoardItemSlotState extends State<_BoardItemSlot> {
  Size? _liveSize;
  bool _contentEditing = false;

  Size get _slotSize => _liveSize ?? widget.item.size;

  void _handleMoveStart(String id) {
    widget.board.beginItemDrag(id);
    widget.board.bringItemToFront(id);
  }

  void _handleResizeStart(String id) {
    widget.board.beginItemDrag(id);
    widget.board.bringItemToFront(id, notify: false);
  }

  void _handleResizeEnd(String id) {
    widget.board.clearItemDrag(id);
    widget.board.finishResizeItem(id);
    widget.board.unpinItem(id);
  }

  void _onLiveMove(String id, Offset? world) {
    widget.board.setLiveDragPosition(id, world);
  }

  @override
  void didUpdateWidget(_BoardItemSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_liveSize == null && oldWidget.item.size != widget.item.size) {
      return;
    }
    if (_liveSize != null && widget.item.size != oldWidget.item.size) {
      _liveSize = null;
    }
  }

  void _setLiveSize(Size? size) {
    if (_liveSize == size) {
      // Task auto-fit mutates [item.size] in place; rebuild only when size grew.
      final itemSize = widget.item.size;
      if (_liveSize != null &&
          (itemSize.width > _liveSize!.width + 0.5 ||
              itemSize.height > _liveSize!.height + 0.5)) {
        setState(() {});
      }
      widget.onLiveSizeReport(widget.item.id, _liveSize);
      return;
    }
    setState(() => _liveSize = size);
    widget.onLiveSizeReport(widget.item.id, _liveSize);
  }

  @override
  void dispose() {
    widget.onLiveSizeReport(widget.item.id, null);
    super.dispose();
  }

  void _onDragGlobalMove(String id, Offset global) {
    if (widget.board.pinnedItemId != id) return;
    final over = widget.hitDeleteBin?.call(global) ?? false;
    widget.onDeleteBinHover?.call(over);
  }

  void _onMoveEnd(String id, Offset global, VoidCallback finishMove) {
    widget.onDeleteBinHover?.call(false);
    widget.board.clearItemDrag(id);
    widget.board.unpinItem(id);
    if (widget.hitDeleteBin?.call(global) == true) {
      final board = widget.board;
      if (board.selectedItemIds.contains(id) &&
          board.selectedItemIds.length > 1) {
        board.deleteSelection();
      } else {
        board.removeItem(id);
      }
      widget.onItemDeleted?.call();
      return;
    }
    finishMove();
  }

  bool _isBoardSelected(String id) =>
      widget.board.selectedItemIds.contains(id);

  void _handleSelectionTap(String id, {required bool shift}) {
    if (shift) {
      widget.board.toggleSelected(id);
    } else {
      widget.board.selectOnly(id);
    }
  }

  void _selectForContext(String id) {
    if (!widget.board.selectedItemIds.contains(id)) {
      widget.board.selectOnly(id);
    }
  }

  void _copyItem(String id) {
    if (!widget.board.canEditWorkspaceContent) return;
    _selectForContext(id);
    widget.board.copySelectedItems();
  }

  void _cutItem(String id) {
    if (!widget.board.canEditWorkspaceContent) return;
    _selectForContext(id);
    widget.board.cutSelectedItems();
    widget.onItemDeleted?.call();
  }

  void _pasteAtItem(String id) {
    if (!widget.board.canEditWorkspaceContent) return;
    final item = widget.board.itemById(id);
    if (item == null) return;
    unawaited(
      widget.board.pasteItemsAt(widget.board.worldToScreen(item.position)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final size = _slotSize;
    final board = widget.board;
    final pad = widget.handleHitPad;
    final canEdit = board.canEditWorkspaceContent;
    final showHandles = canEdit &&
        !_contentEditing &&
        board.selectedItemIds.length == 1 &&
        board.selectedItemIds.contains(item.id) &&
        board.draggingItemId != item.id;
    final showGroupBar = canEdit && _isBoardSelected(item.id);
    final groupBarTopExtra =
        showGroupBar ? boardItemGroupBarSlotTopExtra : 0.0;
    return _LiveItemSlot(
      id: item.id,
      position: item.position,
      livePositions: board.liveDragPositions,
      pad: pad,
      topExtra: groupBarTopExtra,
      size: size,
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
            Positioned(
              left: pad,
              top: pad + groupBarTopExtra,
              width: size.width,
              height: size.height,
              child: RepaintBoundary(
                child: switch (item) {
          BoardTaskModel task => BoardTaskWidget(
            key: ValueKey(task.id),
            task: task,
            cameraScale: widget.cameraScale,
            isBoardSelected: _isBoardSelected(task.id),
            onSelectionTap: ({required bool shift}) =>
                _handleSelectionTap(task.id, shift: shift),
            onContextSelect: () => _selectForContext(task.id),
            onCopy: () => _copyItem(task.id),
            onCut: () => _cutItem(task.id),
            onPaste: () => _pasteAtItem(task.id),
            canPaste: () => board.canPasteItems,
            onMove: (world) => board.moveItem(task.id, world, notify: false),
            onMoveStart: () => _handleMoveStart(task.id),
            onMoveEnd: (global) => _onMoveEnd(
              task.id,
              global,
              () => board.finishMoveItem(task.id),
            ),
            onDelete: () {
              board.removeItem(task.id);
              widget.onItemDeleted?.call();
            },
            onDragGlobalMove: (global) => _onDragGlobalMove(task.id, global),
            onLiveMove: (world) => _onLiveMove(task.id, world),
            onToggleItem: (itemId) =>
                board.toggleTaskItem(task.id, itemId, notify: false),
            onItemTextChanged: (itemId, text) => board.updateTaskItemText(
              task.id,
              itemId,
              text,
              notify: false,
            ),
            onTitleChanged: (title) =>
                board.updateTaskTitle(task.id, title, notify: false),
            onDescriptionChanged: (description) =>
                board.updateTaskDescription(
                  task.id,
                  description,
                  notify: false,
                ),
            onAddItem: () => board.addTaskItem(task.id, notify: false),
            onFitSize: () {
              board.fitTask(task.id, notify: false);
              _setLiveSize(task.size);
            },
            onContentHeight: (contentHeight) {
              final vp = MediaQuery.sizeOf(context);
              final needed =
                  contentHeight + BoardGeometryModel.taskPaddingFor(vp) * 2;
              final maxW = BoardGeometryModel.taskMaxWidthFor(vp);
              final atMaxWidth = _slotSize.width >= maxW - 1;
              if (!atMaxWidth && needed > _slotSize.height + 0.5) {
                // Caret wrapped early: widen instead of starting a new line.
                final nextW = BoardGeometryModel.fit(
                  _slotSize.width + BoardGeometryModel.taskFontFor(vp),
                  _slotSize.width,
                  maxW,
                );
                final fittedW = task.size.width > nextW ? task.size.width : nextW;
                if (fittedW > _slotSize.width + 0.5) {
                  final next = Size(fittedW, _slotSize.height);
                  board.growTaskTo(task.id, next, notify: false);
                  _setLiveSize(Size(task.size.width, _slotSize.height));
                }
                return;
              }
              if (needed <= _slotSize.height + 0.5) return;
              final next = Size(_slotSize.width, needed);
              board.growTaskTo(task.id, next, notify: false);
              _setLiveSize(Size(_slotSize.width, task.size.height));
            },
            onEditingChanged: (editing) {
              setState(() => _contentEditing = editing);
              if (editing) {
                board.pinItem(task.id);
              } else {
                board.unpinItem(task.id);
              }
              widget.onEditingChanged();
            },
          ),
          BoardNoteModel note => BoardNoteWidget(
            key: ValueKey(note.id),
            note: note,
            cameraScale: widget.cameraScale,
            isBoardSelected: _isBoardSelected(note.id),
            onSelectionTap: ({required bool shift}) =>
                _handleSelectionTap(note.id, shift: shift),
            onContextSelect: () => _selectForContext(note.id),
            onCopy: () => _copyItem(note.id),
            onCut: () => _cutItem(note.id),
            onPaste: () => _pasteAtItem(note.id),
            canPaste: () => board.canPasteItems,
            onMove: (world) => board.moveNote(note.id, world, notify: false),
            onMoveStart: () => _handleMoveStart(note.id),
            onMoveEnd: (global) => _onMoveEnd(
              note.id,
              global,
              () => board.finishMoveNote(note.id),
            ),
            onDelete: () {
              board.removeItem(note.id);
              widget.onItemDeleted?.call();
            },
            onDragGlobalMove: (global) => _onDragGlobalMove(note.id, global),
            onLiveMove: (world) => _onLiveMove(note.id, world),
            onResize: (next) => board.resizeNote(note.id, next, notify: false),
            onResizeStart: () => _handleResizeStart(note.id),
            onResizeEnd: () => _handleResizeEnd(note.id),
            onResizeLiveSize: _setLiveSize,
            onTitleChanged: (title) =>
                board.updateNoteTitle(note.id, title, notify: false),
            onTextChanged: (text) =>
                board.updateText(note.id, text, notify: false),
            onEditingChanged: (editing) {
              setState(() => _contentEditing = editing);
              if (editing) {
                board.pinItem(note.id);
              } else {
                board.unpinItem(note.id);
              }
              widget.onEditingChanged();
            },
          ),
          BoardHeaderModel header => BoardHeaderWidget(
            key: ValueKey(header.id),
            header: header,
            cameraScale: widget.cameraScale,
            isBoardSelected: _isBoardSelected(header.id),
            onSelectionTap: ({required bool shift}) =>
                _handleSelectionTap(header.id, shift: shift),
            onContextSelect: () => _selectForContext(header.id),
            onCopy: () => _copyItem(header.id),
            onCut: () => _cutItem(header.id),
            onPaste: () => _pasteAtItem(header.id),
            canPaste: () => board.canPasteItems,
            onMove: (world) =>
                board.moveItem(header.id, world, notify: false),
            onMoveStart: () => _handleMoveStart(header.id),
            onMoveEnd: (global) => _onMoveEnd(
              header.id,
              global,
              () => board.finishMoveItem(header.id),
            ),
            onDelete: () {
              board.removeItem(header.id);
              widget.onItemDeleted?.call();
            },
            onDragGlobalMove: (global) => _onDragGlobalMove(header.id, global),
            onLiveMove: (world) => _onLiveMove(header.id, world),
            onTextChanged: (text) {
              board.updateHeaderText(header.id, text, notify: false);
              _setLiveSize(header.size);
            },
            onEditingChanged: (editing) {
              setState(() => _contentEditing = editing);
              if (editing) {
                board.fitHeader(header.id, notify: false, isEditing: true);
                _setLiveSize(header.size);
                board.pinItem(header.id);
              } else {
                board.fitHeader(header.id, notify: false);
                _setLiveSize(null);
                board.unpinItem(header.id);
              }
              widget.onEditingChanged();
            },
          ),
          BoardColorModel colorItem => BoardColorWidget(
            key: ValueKey(colorItem.id),
            colorItem: colorItem,
            cameraScale: widget.cameraScale,
            isBoardSelected: _isBoardSelected(colorItem.id),
            onSelectionTap: ({required bool shift}) =>
                _handleSelectionTap(colorItem.id, shift: shift),
            onContextSelect: () => _selectForContext(colorItem.id),
            onCopy: () => _copyItem(colorItem.id),
            onCut: () => _cutItem(colorItem.id),
            onPaste: () => _pasteAtItem(colorItem.id),
            canPaste: () => board.canPasteItems,
            onMove: (world) =>
                board.moveItem(colorItem.id, world, notify: false),
            onMoveStart: () => _handleMoveStart(colorItem.id),
            onMoveEnd: (global) => _onMoveEnd(
              colorItem.id,
              global,
              () => board.finishMoveItem(colorItem.id),
            ),
            onDelete: () {
              board.removeItem(colorItem.id);
              widget.onItemDeleted?.call();
            },
            onDragGlobalMove: (global) =>
                _onDragGlobalMove(colorItem.id, global),
            onLiveMove: (world) => _onLiveMove(colorItem.id, world),
            onResize: (next) =>
                board.resizeItem(colorItem.id, next, notify: false),
            onResizeStart: () => _handleResizeStart(colorItem.id),
            onResizeEnd: () => _handleResizeEnd(colorItem.id),
            onResizeLiveSize: _setLiveSize,
            onColorChanged: (color) => board.updateColor(colorItem.id, color),
            onLabelChanged: (label) =>
                board.updateColorLabel(colorItem.id, label),
            onEditingChanged: (editing) {
              setState(() => _contentEditing = editing);
              if (editing) {
                board.pinItem(colorItem.id);
              } else {
                board.unpinItem(colorItem.id);
              }
              widget.onEditingChanged();
            },
          ),
          BoardCalendarModel calendar => BoardCalendarWidget(
            key: ValueKey(calendar.id),
            calendar: calendar,
            cameraScale: widget.cameraScale,
            isBoardSelected: _isBoardSelected(calendar.id),
            onSelectionTap: ({required bool shift}) =>
                _handleSelectionTap(calendar.id, shift: shift),
            onContextSelect: () => _selectForContext(calendar.id),
            onCopy: () => _copyItem(calendar.id),
            onCut: () => _cutItem(calendar.id),
            onPaste: () => _pasteAtItem(calendar.id),
            canPaste: () => board.canPasteItems,
            onMove: (world) =>
                board.moveItem(calendar.id, world, notify: false),
            onMoveStart: () => _handleMoveStart(calendar.id),
            onMoveEnd: (global) => _onMoveEnd(
              calendar.id,
              global,
              () => board.finishMoveItem(calendar.id),
            ),
            onDelete: () {
              board.removeItem(calendar.id);
              widget.onItemDeleted?.call();
            },
            onDragGlobalMove: (global) =>
                _onDragGlobalMove(calendar.id, global),
            onLiveMove: (world) => _onLiveMove(calendar.id, world),
            onShiftMonth: (delta) =>
                board.shiftCalendarMonth(calendar.id, delta),
            onAddEvent: (year, month, day, title) =>
                board.addCalendarEvent(
                  calendar.id,
                  year: year,
                  month: month,
                  day: day,
                  title: title,
                ),
            onUpdateEvent: (eventId, title) => board.updateCalendarEvent(
              calendar.id,
              eventId,
              title,
              notify: false,
            ),
            onRemoveEvent: (eventId) =>
                board.removeCalendarEvent(calendar.id, eventId),
            onFitSize: () => board.fitCalendar(calendar.id),
            onEditingChanged: (editing) {
              setState(() => _contentEditing = editing);
              if (editing) {
                board.pinItem(calendar.id);
              } else {
                board.unpinItem(calendar.id);
              }
              widget.onEditingChanged();
            },
          ),
          BoardKanbanModel kanban => BoardKanbanWidget(
            key: ValueKey(kanban.id),
            kanban: kanban,
            cameraScale: widget.cameraScale,
            isBoardSelected: _isBoardSelected(kanban.id),
            onSelectionTap: ({required bool shift}) =>
                _handleSelectionTap(kanban.id, shift: shift),
            onContextSelect: () => _selectForContext(kanban.id),
            onCopy: () => _copyItem(kanban.id),
            onCut: () => _cutItem(kanban.id),
            onPaste: () => _pasteAtItem(kanban.id),
            canPaste: () => board.canPasteItems,
            onMove: (world) =>
                board.moveItem(kanban.id, world, notify: false),
            onMoveStart: () => _handleMoveStart(kanban.id),
            onMoveEnd: (global) => _onMoveEnd(
              kanban.id,
              global,
              () => board.finishMoveItem(kanban.id),
            ),
            onDelete: () {
              board.removeItem(kanban.id);
              widget.onItemDeleted?.call();
            },
            onDragGlobalMove: (global) =>
                _onDragGlobalMove(kanban.id, global),
            onLiveMove: (world) => _onLiveMove(kanban.id, world),
            onResize: (next) =>
                board.resizeKanban(kanban.id, next, notify: false),
            onResizeStart: () => _handleResizeStart(kanban.id),
            onResizeEnd: () => _handleResizeEnd(kanban.id),
            onResizeLiveSize: _setLiveSize,
            onAddColumn: () => board.addKanbanColumn(kanban.id),
            onRenameColumn: (columnId, title) => board.renameKanbanColumn(
              kanban.id,
              columnId,
              title,
            ),
            onSetWipLimit: (columnId, limit) => board.setKanbanWipLimit(
              kanban.id,
              columnId,
              limit,
            ),
            onRemoveColumn: (columnId, {deleteCards = true}) =>
                board.removeKanbanColumn(
              kanban.id,
              columnId,
              deleteCards: deleteCards,
            ),
            onReorderColumn: (columnId, insertIndex) =>
                board.reorderKanbanColumn(
              kanban.id,
              columnId,
              insertIndex,
            ),
            onAddCard: (columnId) =>
                board.addKanbanCard(kanban.id, columnId),
            onUpdateCard: (
              cardId, {
              title,
              subtitle,
              assignee,
              dueDate,
              clearDueDate = false,
              accentColorValue,
            }) =>
                board.updateKanbanCard(
              kanban.id,
              cardId,
              title: title,
              subtitle: subtitle,
              assignee: assignee,
              dueDate: dueDate,
              clearDueDate: clearDueDate,
              accentColorValue: accentColorValue,
            ),
            onMoveCard: (cardId, columnId, insertIndex) =>
                board.moveKanbanCard(
              kanban.id,
              cardId,
              columnId,
              insertIndex,
            ),
            onRemoveCard: (cardId) => board.removeKanbanCard(kanban.id, cardId),
            onEditingChanged: (editing) {
              setState(() => _contentEditing = editing);
              if (editing) {
                board.pinItem(kanban.id);
              } else {
                board.unpinItem(kanban.id);
              }
              widget.onEditingChanged();
            },
          ),
          BoardLinkModel link => BoardLinkWidget(
            key: ValueKey(link.id),
            link: link,
            cameraScale: widget.cameraScale,
            isBoardSelected: _isBoardSelected(link.id),
            onSelectionTap: ({required bool shift}) =>
                _handleSelectionTap(link.id, shift: shift),
            onContextSelect: () => _selectForContext(link.id),
            onCopy: () => _copyItem(link.id),
            onCut: () => _cutItem(link.id),
            onPaste: () => _pasteAtItem(link.id),
            canPaste: () => board.canPasteItems,
            title: board.titleForBoard(link.targetBoardId) ?? 'New Board',
            cardCount: board.itemCountForBoard(link.targetBoardId),
            onTitleChanged: (text) =>
                board.updateBoardTitleFor(link.targetBoardId, text),
            onOpen: () => board.openBoard(link.targetBoardId),
            onMove: (world) => board.moveItem(link.id, world, notify: false),
            onMoveStart: () => _handleMoveStart(link.id),
            onMoveEnd: (global) => _onMoveEnd(
              link.id,
              global,
              () => board.finishMoveItem(link.id),
            ),
            onDelete: () {
              board.removeItem(link.id);
              widget.onItemDeleted?.call();
            },
            onDragGlobalMove: (global) => _onDragGlobalMove(link.id, global),
            onLiveMove: (world) => _onLiveMove(link.id, world),
            onEditingChanged: (editing) {
              setState(() => _contentEditing = editing);
              if (editing) {
                board.pinItem(link.id);
              } else {
                board.unpinItem(link.id);
              }
              widget.onEditingChanged();
            },
          ),
          BoardVoiceModel voice => BoardVoiceWidget(
            key: ValueKey(voice.id),
            voice: voice,
            cameraScale: widget.cameraScale,
            isBoardSelected: _isBoardSelected(voice.id),
            onSelectionTap: ({required bool shift}) =>
                _handleSelectionTap(voice.id, shift: shift),
            onContextSelect: () => _selectForContext(voice.id),
            onCopy: () => _copyItem(voice.id),
            onCut: () => _cutItem(voice.id),
            onPaste: () => _pasteAtItem(voice.id),
            canPaste: () => board.canPasteItems,
            voiceAudio: widget.voiceAudio,
            onMove: (world) =>
                board.moveItem(voice.id, world, notify: false),
            onMoveStart: () => _handleMoveStart(voice.id),
            onMoveEnd: (global) => _onMoveEnd(
              voice.id,
              global,
              () => board.finishMoveItem(voice.id),
            ),
            onDelete: () {
              board.removeItem(voice.id);
              widget.onItemDeleted?.call();
            },
            onDragGlobalMove: (global) =>
                _onDragGlobalMove(voice.id, global),
            onLiveMove: (world) => _onLiveMove(voice.id, world),
            onTitleChanged: (title) => board.updateVoiceTitle(voice.id, title),
            onRecordingSaved: ({
              required audioPath,
              required durationMs,
              required waveform,
              required recordedAt,
            }) =>
                board.updateVoiceRecording(
                  voice.id,
                  audioPath: audioPath,
                  durationMs: durationMs,
                  waveform: waveform,
                  recordedAt: recordedAt,
                ),
            onSpeedChanged: (speed) =>
                board.updateVoiceSpeed(voice.id, speed),
            onClearRecording: () => board.clearVoiceRecording(voice.id),
            onEditingChanged: (editing) {
              setState(() => _contentEditing = editing);
              if (editing) {
                board.pinItem(voice.id);
              } else {
                board.unpinItem(voice.id);
              }
              widget.onEditingChanged();
            },
          ),
          BoardImageModel imageItem => BoardImageWidget(
            key: ValueKey(imageItem.id),
            imageItem: imageItem,
            cameraScale: widget.cameraScale,
            isBoardSelected: _isBoardSelected(imageItem.id),
            onSelectionTap: ({required bool shift}) =>
                _handleSelectionTap(imageItem.id, shift: shift),
            onContextSelect: () => _selectForContext(imageItem.id),
            onCopy: () => _copyItem(imageItem.id),
            onCut: () => _cutItem(imageItem.id),
            onPaste: () => _pasteAtItem(imageItem.id),
            canPaste: () => board.canPasteItems,
            onMove: (world) =>
                board.moveItem(imageItem.id, world, notify: false),
            onMoveStart: () => _handleMoveStart(imageItem.id),
            onMoveEnd: (global) => _onMoveEnd(
              imageItem.id,
              global,
              () => board.finishMoveItem(imageItem.id),
            ),
            onDelete: () {
              board.removeItem(imageItem.id);
              widget.onItemDeleted?.call();
            },
            onDragGlobalMove: (global) =>
                _onDragGlobalMove(imageItem.id, global),
            onLiveMove: (world) => _onLiveMove(imageItem.id, world),
            onResize: (next) =>
                board.resizeItem(imageItem.id, next, notify: false),
            onResizeStart: () => _handleResizeStart(imageItem.id),
            onResizeEnd: () => _handleResizeEnd(imageItem.id),
            onResizeLiveSize: _setLiveSize,
            imageAssets: widget.imageAssets,
            onImageSaved: (imported) => board.updateImage(
              imageItem.id,
              imagePath: imported.path,
              sourceAspectRatio: imported.sourceAspectRatio,
              pixelWidth: imported.pixelWidth,
              pixelHeight: imported.pixelHeight,
            ),
            onCropChanged: ({
              required cropLeft,
              required cropTop,
              required cropWidth,
              required cropHeight,
            }) =>
                board.updateImageCrop(
                  imageItem.id,
                  cropLeft: cropLeft,
                  cropTop: cropTop,
                  cropWidth: cropWidth,
                  cropHeight: cropHeight,
                ),
            onClearImage: () => board.clearImage(imageItem.id),
            onEditingChanged: (editing) {
              setState(() => _contentEditing = editing);
              if (editing) {
                board.pinItem(imageItem.id);
              } else {
                board.unpinItem(imageItem.id);
              }
              widget.onEditingChanged();
            },
          ),
          BoardVideoModel videoItem => BoardVideoWidget(
            key: ValueKey(videoItem.id),
            videoItem: videoItem,
            cameraScale: widget.cameraScale,
            isBoardSelected: _isBoardSelected(videoItem.id),
            onSelectionTap: ({required bool shift}) =>
                _handleSelectionTap(videoItem.id, shift: shift),
            onContextSelect: () => _selectForContext(videoItem.id),
            onCopy: () => _copyItem(videoItem.id),
            onCut: () => _cutItem(videoItem.id),
            onPaste: () => _pasteAtItem(videoItem.id),
            canPaste: () => board.canPasteItems,
            onMove: (world) =>
                board.moveItem(videoItem.id, world, notify: false),
            onMoveStart: () => _handleMoveStart(videoItem.id),
            onMoveEnd: (global) => _onMoveEnd(
              videoItem.id,
              global,
              () => board.finishMoveItem(videoItem.id),
            ),
            onDelete: () {
              board.removeItem(videoItem.id);
              widget.onItemDeleted?.call();
            },
            onDragGlobalMove: (global) =>
                _onDragGlobalMove(videoItem.id, global),
            onLiveMove: (world) => _onLiveMove(videoItem.id, world),
            onResize: (next) =>
                board.resizeItem(videoItem.id, next, notify: false),
            onResizeStart: () => _handleResizeStart(videoItem.id),
            onResizeEnd: () => _handleResizeEnd(videoItem.id),
            onResizeLiveSize: _setLiveSize,
            videoAssets: widget.videoAssets,
            onVideoSaved: (imported) => board.updateVideo(
              videoItem.id,
              videoPath: imported.path,
              sourceAspectRatio: imported.sourceAspectRatio,
              durationMs: imported.durationMs,
              pixelWidth: imported.pixelWidth,
              pixelHeight: imported.pixelHeight,
            ),
            onEditApplied: ({
              required cropLeft,
              required cropTop,
              required cropWidth,
              required cropHeight,
              required trimStartRatio,
              required trimEndRatio,
            }) =>
                board.updateVideoEdit(
                  videoItem.id,
                  cropLeft: cropLeft,
                  cropTop: cropTop,
                  cropWidth: cropWidth,
                  cropHeight: cropHeight,
                  trimStartRatio: trimStartRatio,
                  trimEndRatio: trimEndRatio,
                ),
            onClearVideo: () => board.clearVideo(videoItem.id),
            onEditingChanged: (editing) {
              setState(() => _contentEditing = editing);
              if (editing) {
                board.pinItem(videoItem.id);
              } else {
                board.unpinItem(videoItem.id);
              }
              widget.onEditingChanged();
            },
          ),
          BoardEmbedModel embedItem => BoardEmbedWidget(
            key: ValueKey(embedItem.id),
            embedItem: embedItem,
            cameraScale: widget.cameraScale,
            isBoardSelected: _isBoardSelected(embedItem.id),
            onSelectionTap: ({required bool shift}) =>
                _handleSelectionTap(embedItem.id, shift: shift),
            onContextSelect: () => _selectForContext(embedItem.id),
            onCopy: () => _copyItem(embedItem.id),
            onCut: () => _cutItem(embedItem.id),
            onPaste: () => _pasteAtItem(embedItem.id),
            canPaste: () => board.canPasteItems,
            onMove: (world) =>
                board.moveItem(embedItem.id, world, notify: false),
            onMoveStart: () => _handleMoveStart(embedItem.id),
            onMoveEnd: (global) => _onMoveEnd(
              embedItem.id,
              global,
              () => board.finishMoveItem(embedItem.id),
            ),
            onDelete: () {
              board.removeItem(embedItem.id);
              widget.onItemDeleted?.call();
            },
            onDragGlobalMove: (global) =>
                _onDragGlobalMove(embedItem.id, global),
            onLiveMove: (world) => _onLiveMove(embedItem.id, world),
            onResize: (next) =>
                board.resizeItem(embedItem.id, next, notify: false),
            onResizeStart: () => _handleResizeStart(embedItem.id),
            onResizeEnd: () => _handleResizeEnd(embedItem.id),
            onResizeLiveSize: _setLiveSize,
            onUrlChanged: (url) => board.updateEmbedUrl(embedItem.id, url: url),
            onEditingChanged: (editing) {
              setState(() => _contentEditing = editing);
              if (editing) {
                board.pinItem(embedItem.id);
              } else {
                board.unpinItem(embedItem.id);
              }
              widget.onEditingChanged();
            },
          ),
          BoardMapModel mapItem => BoardMapWidget(
            key: ValueKey(mapItem.id),
            mapItem: mapItem,
            cameraScale: widget.cameraScale,
            isBoardSelected: _isBoardSelected(mapItem.id),
            onSelectionTap: ({required bool shift}) =>
                _handleSelectionTap(mapItem.id, shift: shift),
            onContextSelect: () => _selectForContext(mapItem.id),
            onCopy: () => _copyItem(mapItem.id),
            onCut: () => _cutItem(mapItem.id),
            onPaste: () => _pasteAtItem(mapItem.id),
            canPaste: () => board.canPasteItems,
            onMove: (world) =>
                board.moveItem(mapItem.id, world, notify: false),
            onMoveStart: () => _handleMoveStart(mapItem.id),
            onMoveEnd: (global) => _onMoveEnd(
              mapItem.id,
              global,
              () => board.finishMoveItem(mapItem.id),
            ),
            onDelete: () {
              board.removeItem(mapItem.id);
              widget.onItemDeleted?.call();
            },
            onDragGlobalMove: (global) =>
                _onDragGlobalMove(mapItem.id, global),
            onLiveMove: (world) => _onLiveMove(mapItem.id, world),
            onResize: (next) =>
                board.resizeItem(mapItem.id, next, notify: false),
            onResizeStart: () => _handleResizeStart(mapItem.id),
            onResizeEnd: () => _handleResizeEnd(mapItem.id),
            onResizeLiveSize: _setLiveSize,
            onCoordinatesChanged: ({
              required latitude,
              required longitude,
              zoom,
            }) =>
                board.updateMapCoordinates(
                  mapItem.id,
                  latitude: latitude,
                  longitude: longitude,
                  zoom: zoom,
                ),
            onEditingChanged: (editing) {
              setState(() => _contentEditing = editing);
              if (editing) {
                board.pinItem(mapItem.id);
              } else {
                board.unpinItem(mapItem.id);
              }
              widget.onEditingChanged();
            },
          ),
          BoardFileModel fileItem => BoardFileWidget(
            key: ValueKey(fileItem.id),
            fileItem: fileItem,
            cameraScale: widget.cameraScale,
            isBoardSelected: _isBoardSelected(fileItem.id),
            onSelectionTap: ({required bool shift}) =>
                _handleSelectionTap(fileItem.id, shift: shift),
            onContextSelect: () => _selectForContext(fileItem.id),
            onCopy: () => _copyItem(fileItem.id),
            onCut: () => _cutItem(fileItem.id),
            onPaste: () => _pasteAtItem(fileItem.id),
            canPaste: () => board.canPasteItems,
            onMove: (world) =>
                board.moveItem(fileItem.id, world, notify: false),
            onMoveStart: () => _handleMoveStart(fileItem.id),
            onMoveEnd: (global) => _onMoveEnd(
              fileItem.id,
              global,
              () => board.finishMoveItem(fileItem.id),
            ),
            onDelete: () {
              board.removeItem(fileItem.id);
              widget.onItemDeleted?.call();
            },
            onDragGlobalMove: (global) =>
                _onDragGlobalMove(fileItem.id, global),
            onLiveMove: (world) => _onLiveMove(fileItem.id, world),
            fileAssets: widget.fileAssets,
            onFileSaved: (imported) => board.updateFile(
              fileItem.id,
              filePath: imported.path,
              fileName: imported.fileName,
              fileSizeBytes: imported.fileSizeBytes,
            ),
            onClearFile: () => board.clearFile(fileItem.id),
            onEditingChanged: (editing) {
              setState(() => _contentEditing = editing);
              if (editing) {
                board.pinItem(fileItem.id);
              } else {
                board.unpinItem(fileItem.id);
              }
              widget.onEditingChanged();
            },
          ),
          _ => const SizedBox.shrink(),
        },
              ),
            ),
            if (showGroupBar)
              Positioned(
                right: pad,
                bottom: size.height + pad,
                child: BoardItemGroupBar(
                  item: item,
                  visible: true,
                  fontSize: BoardGeometryModel.itemTextFontSize,
                  tapRegionGroupId: item.id,
                ),
              ),
            IgnorePointer(
              ignoring: !showHandles,
              child: AnimatedOpacity(
                opacity: showHandles ? 1 : 0,
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                child: BoardConnectionHandles(
                  item: item,
                  controller: board,
                  liveSize: size,
                  contentOffset: Offset(pad, pad + groupBarTopExtra),
                  onHandlePointerDown: (event, side) =>
                      widget.onConnectionHandleDown(event, side, item.id),
                ),
              ),
            ),
          ],
      ),
    );
  }
}
