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
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:chou_to_do_core/controller/app_controllers.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/utils/web_overscroll_guard.dart';
import 'package:chou_to_do_core/utils/workspace_thumbnail_capture.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_items_layer.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_page_painter.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_remote_cursors_layer.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_widget_bar.dart';

class BoardCanvas extends ConsumerStatefulWidget {
  const BoardCanvas({
    super.key,
    this.previewCaptureKey,
    this.hitDeleteBin,
    this.onDeleteBinHover,
    this.onItemDeleted,
  });

  final Key? previewCaptureKey;
  final bool Function(Offset globalPosition)? hitDeleteBin;
  final ValueChanged<bool>? onDeleteBinHover;
  final VoidCallback? onItemDeleted;

  @override
  ConsumerState<BoardCanvas> createState() => _BoardCanvasState();
}

class _BoardCanvasState extends ConsumerState<BoardCanvas>
    with TickerProviderStateMixin {
  static const Key surfaceKey = Key('board-surface');
  static const Set<PointerDeviceKind> _pointerDevices = {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.unknown,
  };

  final Map<int, Offset> _pointers = {};
  double? _pinchStartSpan;
  Offset? _pinchLastFocal;
  double _pinchOriginScale = 1;
  double? _trackpadOriginScale;
  Offset? _trackpadFocal;

  Offset _lastPasteScreen = Offset.zero;
  bool _emptyCanvasPointerDown = false;
  PointerDeviceKind? _emptyCanvasPointerKind;
  Offset? _emptyCanvasDownLocal;
  bool _marqueeActive = false;
  Offset? _marqueeStartLocal;
  bool _emptyCanvasMiddlePan = false;
  bool _skipNextCanvasTap = false;
  bool _spaceHeld = false;
  bool _handPanning = false;
  int? _handPointer;
  Offset? _handLastLocal;

  Ticker? _cameraTicker;
  Offset _pendingWheelPan = Offset.zero;
  Offset _pendingDirectPan = Offset.zero;
  double _pendingWheelZoomLog = 0;
  Offset _wheelZoomFocal = Offset.zero;
  ValueNotifier<bool>? _cameraGestureFlag;
  Timer? _cameraGestureIdle;

  static const double _mouseNotchPixels = 120;
  static const double _mouseNotchZoom = 1.12;
  static const double _wheelPanScale = 0.4;

  bool get _isTextInputFocused {
    final focus = FocusManager.instance.primaryFocus;
    if (focus == null || !focus.hasFocus) return false;
    final ctx = focus.context;
    if (ctx == null) return false;
    if (ctx.widget is EditableText) return true;
    if (ctx.findAncestorWidgetOfExactType<EditableText>() != null) return true;
    if (ctx.findAncestorStateOfType<EditableTextState>() != null) return true;
    return false;
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (event.logicalKey == LogicalKeyboardKey.space) {
      if (_isTextInputFocused) {
        if (_spaceHeld && mounted) {
          setState(() => _spaceHeld = false);
        }
        return false;
      }
      final held = HardwareKeyboard.instance.isLogicalKeyPressed(
        LogicalKeyboardKey.space,
      );
      if (held != _spaceHeld && mounted) {
        setState(() => _spaceHeld = held);
      }
      return true;
    }

    if (event is! KeyDownEvent) {
      return false;
    }

    if (_isTextInputFocused) {
      return false;
    }

    switch (event.logicalKey) {
      case LogicalKeyboardKey.delete:
      case LogicalKeyboardKey.backspace:
        if (_deleteSelectionWouldApply()) {
          _deleteSelection();
          return true;
        }
        return false;
      default:
        break;
    }

    final control = HardwareKeyboard.instance.isControlPressed;
    final meta = HardwareKeyboard.instance.isMetaPressed;
    if (!control && !meta) return false;

    final shift = HardwareKeyboard.instance.isShiftPressed;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.keyX:
        _cutSelection();
        return true;
      case LogicalKeyboardKey.keyC:
        _copySelection();
        return true;
      case LogicalKeyboardKey.keyV:
        _pasteSelection();
        return true;
      case LogicalKeyboardKey.keyZ:
        if (shift) {
          _redo();
        } else {
          _undo();
        }
        return true;
      case LogicalKeyboardKey.keyY:
        _redo();
        return true;
      default:
        return false;
    }
  }

  @override
  void initState() {
    super.initState();
    installWebOverscrollGuard();
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cameraGestureFlag = ref.read(boardController).cameraGestureActive;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    _cameraGestureIdle?.cancel();
    _cameraGestureIdle = null;
    final flag = _cameraGestureFlag;
    if (flag != null && flag.value) {
      flag.value = false;
    }
    final ticker = _cameraTicker;
    _cameraTicker = null;
    ticker?.dispose();
    super.dispose();
  }

  void _copySelection() {
    final board = ref.read(boardController);
    if (!board.canEditWorkspaceContent) return;
    board.copySelectedItems();
  }

  void _cutSelection() {
    if (_isTextInputFocused) return;
    final board = ref.read(boardController);
    if (!board.canEditWorkspaceContent) return;
    if (board.selectedItemIds.isEmpty) return;
    board.cutSelectedItems();
    widget.onItemDeleted?.call();
  }

  void _pasteSelection() {
    final board = ref.read(boardController);
    if (!board.canEditWorkspaceContent) return;
    if (!board.canPasteItems) return;
    unawaited(board.pasteItemsAt(_lastPasteScreen));
  }

  void _undo() {
    if (_isTextInputFocused) return;
    final board = ref.read(boardController);
    if (!board.canEditWorkspaceContent) return;
    board.undo();
  }

  void _redo() {
    if (_isTextInputFocused) return;
    final board = ref.read(boardController);
    if (!board.canEditWorkspaceContent) return;
    board.redo();
  }

  Future<void> _showEmptyCanvasMenu(PointerDownEvent event) async {
    final board = ref.read(boardController);
    if (!board.canEditWorkspaceContent) return;
    _lastPasteScreen = event.localPosition;
    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        event.position.dx,
        event.position.dy,
        event.position.dx,
        event.position.dy,
      ),
      items: [
        PopupMenuItem<String>(
          value: 'paste',
          enabled: board.canPasteItems,
          child: Row(
            children: [
              const Expanded(child: Text('Paste')),
              const SizedBox(width: 24),
              Text(
                defaultTargetPlatform == TargetPlatform.macOS ||
                        defaultTargetPlatform == TargetPlatform.iOS
                    ? '⌘V'
                    : 'Ctrl V',
                style: TextStyle(
                  color: CustomColors.textDimmed,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    if (!mounted || selected != 'paste') return;
    if (!board.canPasteItems) return;
    unawaited(board.pasteItemsAt(event.localPosition));
  }

  bool _shouldStartHandPan(PointerDownEvent event) {
    if (_handPanning) return false;
    if ((event.buttons & kMiddleMouseButton) != 0) return true;
    if (!_spaceHeld || _isTextInputFocused) return false;
    if ((event.buttons & kPrimaryMouseButton) != 0) return true;
    return event.kind == PointerDeviceKind.touch && event.buttons == 0;
  }

  void _beginHandPan(PointerDownEvent event) {
    _commitPendingCamera();
    _handPanning = true;
    _handPointer = event.pointer;
    _handLastLocal = event.localPosition;
    if (mounted) setState(() {});
  }

  void _updateHandPan(PointerMoveEvent event) {
    if (!_handPanning || event.pointer != _handPointer) return;
    final last = _handLastLocal;
    if (last == null) return;
    _beginCameraGesture();
    ref.read(boardController).panBy(event.localPosition - last);
    _handLastLocal = event.localPosition;
  }

  void _endHandPan(int pointer) {
    if (_handPointer != pointer) return;
    _handPanning = false;
    _handPointer = null;
    _handLastLocal = null;
    _endCameraGesture();
    if (mounted) setState(() {});
  }

  Rect? _marqueeRectFrom(Offset current) {
    final start = _marqueeStartLocal;
    if (start == null) return null;
    return Rect.fromPoints(start, current);
  }

  void _onEmptyCanvasPointerDown(PointerDownEvent event) {
    _lastPasteScreen = event.localPosition;
    if (_embedConsumesCameraGestures(event.localPosition)) {
      _emptyCanvasPointerDown = false;
      return;
    }
    final board = ref.read(boardController);
    final world = board.screenToWorld(event.localPosition);
    if (board.itemAtWorldPoint(world) != null) {
      _emptyCanvasPointerDown = false;
      return;
    }
    if (board.connectionIdAtWorldPoint(world) != null) {
      _emptyCanvasPointerDown = false;
      return;
    }
    if ((event.buttons & kSecondaryMouseButton) != 0) {
      _emptyCanvasPointerDown = false;
      if (board.canEditWorkspaceContent) {
        unawaited(_showEmptyCanvasMenu(event));
      }
      return;
    }
    _emptyCanvasPointerDown = true;
    _emptyCanvasPointerKind = event.kind;
    _emptyCanvasDownLocal = event.localPosition;
    _emptyCanvasMiddlePan = (event.buttons & kMiddleMouseButton) != 0;
  }

  void _onEmptyCanvasPointerUp(PointerUpEvent event) {
    if (!_marqueeActive) {
      _emptyCanvasPointerDown = false;
      return;
    }
    final board = ref.read(boardController);
    final rect = _marqueeRectFrom(event.localPosition);
    board.setMarqueePreview(null);
    if (rect != null && rect.width.abs() > kTouchSlop && rect.height.abs() > kTouchSlop) {
      board.commitMarquee(
        rect,
        additive: HardwareKeyboard.instance.isShiftPressed,
      );
      _skipNextCanvasTap = true;
    }
    setState(() {
      _marqueeActive = false;
      _marqueeStartLocal = null;
      _emptyCanvasPointerDown = false;
    });
  }

  void _onEmptyCanvasPointerCancel(PointerCancelEvent event) {
    if (_marqueeActive) {
      ref.read(boardController).setMarqueePreview(null);
    }
    setState(() {
      _marqueeActive = false;
      _marqueeStartLocal = null;
      _emptyCanvasPointerDown = false;
    });
  }

  bool _shouldPanEmptyCanvas() {
    if (_handPanning) return false;
    if (!_emptyCanvasPointerDown) return true;
    if (_emptyCanvasMiddlePan) return false;
    final kind = _emptyCanvasPointerKind;
    if (kind == PointerDeviceKind.touch && !_spaceHeld) return true;
    return false;
  }

  bool _shouldStartMarqueeOnScale() {
    if (!_emptyCanvasPointerDown) return false;
    if (_emptyCanvasMiddlePan) return false;
    if (_spaceHeld) return false;
    final kind = _emptyCanvasPointerKind;
    return kind == PointerDeviceKind.mouse ||
        kind == PointerDeviceKind.stylus ||
        kind == PointerDeviceKind.trackpad;
  }

  void _zoomBy(double factor) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    ref
        .read(boardController)
        .zoomAt(Offset(box.size.width / 2, box.size.height / 2), factor);
  }

  bool _deleteSelectionWouldApply() {
    if (_isTextInputFocused) return false;
    final board = ref.read(boardController);
    if (!board.canEditWorkspaceContent) return false;
    return board.selectedItemIds.isNotEmpty ||
        board.selectedConnectionId != null;
  }

  void _deleteSelection() {
    if (_isTextInputFocused) return;
    ref.read(boardController).deleteSelection();
  }

  Offset _pinchFocal() {
    final pts = _pointers.values.take(2).toList();
    return Offset((pts[0].dx + pts[1].dx) / 2, (pts[0].dy + pts[1].dy) / 2);
  }

  double _pinchSpan() {
    final pts = _pointers.values.take(2).toList();
    return (pts[0] - pts[1]).distance;
  }

  void _onPinchPointerDown(PointerDownEvent event) {
    _pointers[event.pointer] = event.localPosition;
    if (_shouldStartHandPan(event)) {
      _beginHandPan(event);
    }
    if (_pointers.length == 2) {
      _pinchStartSpan = _pinchSpan();
      _pinchLastFocal = _pinchFocal();
      _pinchOriginScale = ref.read(boardController).camera.scale;
    }
  }

  void _onPinchPointerMove(PointerMoveEvent event) {
    if (_handPanning && event.pointer == _handPointer) {
      _updateHandPan(event);
      if (_pointers.containsKey(event.pointer)) {
        _pointers[event.pointer] = event.localPosition;
      }
      return;
    }
    if (!_pointers.containsKey(event.pointer)) return;
    _pointers[event.pointer] = event.localPosition;
    final startSpan = _pinchStartSpan;
    final lastFocal = _pinchLastFocal;
    if (_pointers.length < 2 || startSpan == null || startSpan == 0 || lastFocal == null) {
      return;
    }
    final focal = _pinchFocal();
    if (_embedConsumesCameraGestures(focal)) return;
    _beginCameraGesture();
    ref.read(boardController).zoomAround(
      previousFocal: lastFocal,
      nextFocal: focal,
      nextScale: _pinchOriginScale * (_pinchSpan() / startSpan),
    );
    _pinchLastFocal = focal;
  }

  void _onPinchPointerEnd(int pointer) {
    _endHandPan(pointer);
    _pointers.remove(pointer);
    if (_pointers.length < 2) {
      _pinchStartSpan = null;
      _pinchLastFocal = null;
      _endCameraGesture();
    }
  }

  /// Pinch scale is cumulative from the gesture start. Ctrl/Cmd + two-finger
  /// scroll arrives as [pan] and uses Flutter's trackpad-to-scale curve.
  double _trackpadScale(double pinchScale, Offset pan) {
    if (pinchScale <= 0) return 1;
    return pinchScale *
        math.exp(
          pan.dx * kDefaultTrackpadScrollToScaleFactor.dx +
              pan.dy * kDefaultTrackpadScrollToScaleFactor.dy,
        );
  }

  bool get _zoomModifierPressed {
    return HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
  }

  bool get _shiftPressed => HardwareKeyboard.instance.isShiftPressed;

  void _onTrackpadStart(PointerPanZoomStartEvent event) {
    if (_embedConsumesCameraGestures(event.localPosition)) return;
    _commitPendingCamera();
    _trackpadOriginScale = ref.read(boardController).camera.scale;
    _trackpadFocal = event.localPosition;
  }

  void _onTrackpadUpdate(PointerPanZoomUpdateEvent event) {
    if (_embedConsumesCameraGestures(event.localPosition)) return;
    final origin = _trackpadOriginScale;
    final lastFocal = _trackpadFocal;
    if (origin == null || lastFocal == null) return;

    final isPinch = event.scale > 0 && (event.scale - 1).abs() > 0.001;
    if (_zoomModifierPressed || isPinch) {
      _beginCameraGesture();
      final focal = event.localPosition;
      final nextScale = isPinch
          ? origin * event.scale
          : origin * _trackpadScale(1, event.pan);
      ref.read(boardController).zoomAround(
        previousFocal: lastFocal,
        nextFocal: focal,
        nextScale: nextScale,
      );
      _trackpadFocal = focal;
      return;
    }

    _enqueueDirectPan(event.localPanDelta);
    _trackpadFocal = event.localPosition;
  }

  void _onTrackpadEnd(PointerPanZoomEndEvent _) {
    _commitPendingCamera();
    _trackpadOriginScale = null;
    _trackpadFocal = null;
    _endCameraGesture();
  }

  double _wheelZoomFactor(PointerScrollEvent event) {
    if (event.kind == PointerDeviceKind.trackpad) {
      return _trackpadScale(1, event.scrollDelta);
    }
    final delta = event.scrollDelta.dy != 0
        ? event.scrollDelta.dy
        : event.scrollDelta.dx;
    if (delta == 0) return 1;
    return math.exp(
      -delta * (math.log(_mouseNotchZoom) / _mouseNotchPixels),
    );
  }

  /// Figma / Milanote: wheel pans; Shift + wheel pans sideways; Ctrl/Cmd + wheel zooms.
  Offset _wheelPanDelta(PointerScrollEvent event) {
    final delta = event.scrollDelta * _wheelPanScale;
    if (_shiftPressed) {
      return Offset(-(delta.dx + delta.dy), 0);
    }
    return Offset(-delta.dx, -delta.dy);
  }

  void _enqueueWheelPan(Offset delta) {
    if (delta == Offset.zero) return;
    _pendingWheelPan += delta;
    _requestCameraApply();
  }

  void _enqueueDirectPan(Offset delta) {
    if (delta == Offset.zero) return;
    _pendingDirectPan += delta;
    _requestCameraApply();
  }

  void _enqueueWheelZoom(Offset focal, double factor) {
    if (factor <= 0 || (factor - 1).abs() < 1e-8) return;
    _wheelZoomFocal = focal;
    _pendingWheelZoomLog += math.log(factor);
    _requestCameraApply();
  }

  /// Apply now when the engine is idle so the camera tracks the wheel 1:1.
  /// Extra events in the same frame are merged on the next vsync.
  void _requestCameraApply() {
    if (!mounted) return;
    _beginCameraGesture();
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      _applyPendingCamera(1);
      return;
    }
    _startCameraTicker();
  }

  void _startCameraTicker() {
    _cameraTicker ??= createTicker(_onCameraTick);
    if (!_cameraTicker!.isActive) {
      _cameraTicker!.start();
    }
  }

  void _onCameraTick(Duration _) {
    if (!mounted || _cameraTicker == null) {
      _cameraTicker?.stop();
      return;
    }
    _applyPendingCamera(1);
    _cameraTicker?.stop();
  }

  void _applyPendingCamera(double k) {
    if (k <= 0 || !mounted) return;
    final board = ref.read(boardController);
    var camera = board.camera;
    var changed = false;
    if (_pendingDirectPan != Offset.zero) {
      camera = camera.panBy(_pendingDirectPan);
      _pendingDirectPan = Offset.zero;
      changed = true;
    }
    if (_pendingWheelZoomLog.abs() > 0) {
      final step = _pendingWheelZoomLog * k;
      _pendingWheelZoomLog -= step;
      camera = camera.zoomAt(_wheelZoomFocal, math.exp(step));
      changed = true;
    }
    if (_pendingWheelPan != Offset.zero) {
      final step = _pendingWheelPan * k;
      _pendingWheelPan -= step;
      camera = camera.panBy(step);
      changed = true;
    }
    if (changed) board.setCamera(camera);
  }

  void _commitPendingCamera() {
    _applyPendingCamera(1);
    _cameraTicker?.stop();
  }

  void _beginCameraGesture() {
    if (!mounted) return;
    final flag =
        _cameraGestureFlag ?? ref.read(boardController).cameraGestureActive;
    _cameraGestureFlag = flag;
    if (!flag.value) {
      flag.value = true;
    }
    _cameraGestureIdle?.cancel();
    _cameraGestureIdle = Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      _endCameraGesture();
    });
  }

  void _endCameraGesture() {
    _cameraGestureIdle?.cancel();
    _cameraGestureIdle = null;
    final flag = _cameraGestureFlag;
    if (flag != null && flag.value) {
      flag.value = false;
    }
  }

  bool _embedConsumesCameraGestures(Offset localPosition) {
    return ref
        .read(boardController)
        .embedConsumesPointerSignalsAt(localPosition);
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (_embedConsumesCameraGestures(event.localPosition)) {
      return;
    }
    if (event is PointerScrollEvent) {
      // Always claim platform default even when a trackpad pan/zoom session
      // (`_trackpadOriginScale != null`) is active; otherwise Chrome treats
      // two-finger horizontal trackpad swipes as browser Back/Forward gestures.
      event.respond(allowPlatformDefault: false);
      if (_trackpadOriginScale != null) return;
      if (_zoomModifierPressed) {
        _enqueueWheelZoom(event.localPosition, _wheelZoomFactor(event));
        return;
      }
      _enqueueWheelPan(_wheelPanDelta(event));
      return;
    }
    if (event is PointerScaleEvent && event.scale > 0 && event.scale != 1) {
      event.respond(allowPlatformDefault: false);
      if (_trackpadOriginScale != null) return;
      _enqueueWheelZoom(event.localPosition, event.scale);
    }
  }

  Matrix4 _cameraMatrix(BoardGeometryModel camera) {
    // Scale X/Y only. Scaling Z breaks pointer hit tests (Flutter requires
    // the third row/column to stay (0, 0, 1, 0)).
    return Matrix4.identity()
      ..translate(camera.pan.dx, camera.pan.dy)
      ..scale(camera.scale, camera.scale, 1);
  }

  void _publishLiveCursor(Offset localPosition) {
    final board = ref.read(boardController);
    board.publishCursor(board.screenToWorld(localPosition));
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(themeController);
    final viewport = MediaQuery.sizeOf(context);
    final board = ref.read(boardController);
    board.syncViewport(
      viewport,
      canvasLeft: BoardWidgetBar.canvasInsetStart(context),
      canvasBottom: BoardWidgetBar.canvasInsetBottom(context),
    );
    final itemsLayer = BoardItemsLayer(
      viewport: viewport,
      controller: board,
      voiceAudio: ref.read(voiceAudioServiceProvider),
      imageAssets: ref.read(imageAssetServiceProvider),
      videoAssets: ref.read(videoAssetServiceProvider),
      fileAssets: ref.read(fileAssetServiceProvider),
      hitDeleteBin: widget.hitDeleteBin,
      onDeleteBinHover: widget.onDeleteBinHover,
      onItemDeleted: widget.onItemDeleted,
    );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.equal, control: true):
            () => _zoomBy(1.08),
        const SingleActivator(LogicalKeyboardKey.equal, meta: true):
            () => _zoomBy(1.08),
        const SingleActivator(
              LogicalKeyboardKey.equal,
              control: true,
              shift: true,
            ):
            () => _zoomBy(1.08),
        const SingleActivator(
              LogicalKeyboardKey.equal,
              meta: true,
              shift: true,
            ):
            () => _zoomBy(1.08),
        const SingleActivator(LogicalKeyboardKey.minus, control: true):
            () => _zoomBy(1 / 1.08),
        const SingleActivator(LogicalKeyboardKey.minus, meta: true):
            () => _zoomBy(1 / 1.08),
        const SingleActivator(LogicalKeyboardKey.numpadAdd, control: true):
            () => _zoomBy(1.08),
        const SingleActivator(LogicalKeyboardKey.numpadAdd, meta: true):
            () => _zoomBy(1.08),
        const SingleActivator(LogicalKeyboardKey.numpadSubtract, control: true):
            () => _zoomBy(1 / 1.08),
        const SingleActivator(LogicalKeyboardKey.numpadSubtract, meta: true):
            () => _zoomBy(1 / 1.08),
      },
      child: Focus(
        autofocus: true,
        includeSemantics: false,
        skipTraversal: true,
        child: Listener(
          onPointerHover: (event) => _publishLiveCursor(event.localPosition),
          onPointerDown: (event) {
            _publishLiveCursor(event.localPosition);
            _onPinchPointerDown(event);
          },
          onPointerMove: (event) {
            _publishLiveCursor(event.localPosition);
            _onPinchPointerMove(event);
          },
          onPointerUp: (event) => _onPinchPointerEnd(event.pointer),
          onPointerCancel: (event) => _onPinchPointerEnd(event.pointer),
          onPointerPanZoomStart: _onTrackpadStart,
          onPointerPanZoomUpdate: _onTrackpadUpdate,
          onPointerPanZoomEnd: _onTrackpadEnd,
          onPointerSignal: _onPointerSignal,
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                key: widget.previewCaptureKey,
                child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: GestureDetector(
                  key: surfaceKey,
                  supportedDevices: _pointerDevices,
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (TapUpDetails details) {
                    FocusManager.instance.primaryFocus?.unfocus();
                    final board = ref.read(boardController);
                    final world = board.screenToWorld(details.localPosition);
                    final connId = board.connectionIdAtWorldPoint(world);
                    if (connId != null) {
                      board.selectConnection(connId);
                      return;
                    }
                    board.cancelConnectionDraft();
                    board.clearConnectionSelection();
                    if (!_skipNextCanvasTap) {
                      board.clearItemSelection();
                    } else {
                      _skipNextCanvasTap = false;
                    }
                  },
                  onScaleStart: (_) {
                    FocusManager.instance.primaryFocus?.unfocus();
                    _commitPendingCamera();
                    if (_shouldStartMarqueeOnScale()) {
                      _marqueeActive = true;
                      _marqueeStartLocal = _emptyCanvasDownLocal;
                    }
                  },
                  onScaleUpdate: (details) {
                    if (details.pointerCount > 1) return;
                    if (_marqueeActive && _marqueeStartLocal != null) {
                      final rect = _marqueeRectFrom(details.localFocalPoint);
                      ref.read(boardController).setMarqueePreview(rect);
                      return;
                    }
                    if (!_shouldPanEmptyCanvas()) return;
                    _beginCameraGesture();
                    ref.read(boardController).panBy(details.focalPointDelta);
                  },
                  child: Listener(
                    onPointerDown: _onEmptyCanvasPointerDown,
                    onPointerUp: _onEmptyCanvasPointerUp,
                    onPointerCancel: _onEmptyCanvasPointerCancel,
                    child: ColoredBox(
                      color: CustomColors.boardBackground,
                      child: RepaintBoundary(
                        child: ListenableBuilder(
                          listenable: board.cameraNotifier,
                          builder: (context, _) {
                            return ListenableBuilder(
                              listenable: board,
                              builder: (context, _) {
                                final camera = board.cameraNotifier.value;
                                return CustomPaint(
                                  painter: BoardPagePainter(
                                    camera: camera,
                                    page: board.pageBounds,
                                    voidColor: CustomColors.boardBackground,
                                    pageColor: CustomColors.boardBackground,
                                    borderColor: Colors.transparent,
                                  ),
                                  child: const SizedBox.expand(),
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: ListenableBuilder(
                  listenable: board.cameraNotifier,
                  builder: (context, child) {
                    final camera = board.cameraNotifier.value;
                    return _BoardCameraTransform(
                      transform: _cameraMatrix(camera),
                      child: child!,
                    );
                  },
                  child: itemsLayer,
                ),
              ),
              ListenableBuilder(
                listenable: board,
                builder: (context, _) {
                  final rect = board.marqueeScreenRect;
                  if (rect == null) return const SizedBox.shrink();
                  return Positioned.fromRect(
                    rect: rect,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0xFF0078D4).withValues(alpha: 0.28),
                          border: Border.all(
                            color: const Color(0xFF0078D4),
                            width: 1,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              if (_spaceHeld || _handPanning)
                Positioned.fill(
                  child: MouseRegion(
                    cursor: _handPanning
                        ? SystemMouseCursors.grabbing
                        : SystemMouseCursors.grab,
                    child: const ColoredBox(color: Color(0x00000000)),
                  ),
                ),
            ],
          ),
              ),
              ValueListenableBuilder(
                valueListenable: board.remoteCursors,
                builder: (context, cursors, _) {
                  return ListenableBuilder(
                    listenable: board.cameraNotifier,
                    builder: (context, _) {
                      return BoardRemoteCursorsLayer(
                        cursors: cursors,
                        worldToScreen: board.worldToScreen,
                      );
                    },
                  );
                },
              ),
              ValueListenableBuilder<ui.Image?>(
                valueListenable: workspaceThumbnailFreezeOverlay,
                builder: (context, image, _) {
                  if (image == null) return const SizedBox.shrink();
                  return Positioned.fill(
                    child: AbsorbPointer(
                      child: RawImage(
                        image: image,
                        fit: BoxFit.fill,
                        filterQuality: FilterQuality.low,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Camera matrix is `translate(pan) * scale`, origin at the top-left.
///
/// The transform is a [TransformLayer] repaint boundary. Pan/zoom only updates
/// that layer's matrix ([markNeedsCompositedLayerUpdate]) so cards are not
/// re-recorded. Flutter's [RenderTransform] would otherwise paint a pure
/// translation as an offset and re-record every card.
///
/// Notes created after a pan live outside the screen-sized box, so hit tests
/// ignore the box bounds.
class _BoardCameraTransform extends SingleChildRenderObjectWidget {
  const _BoardCameraTransform({required this.transform, super.child});

  final Matrix4 transform;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderBoardCameraTransform(matrix: transform);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderBoardCameraTransform renderObject,
  ) {
    renderObject.matrix = transform;
  }
}

class _RenderBoardCameraTransform extends RenderProxyBox {
  _RenderBoardCameraTransform({required Matrix4 matrix}) : _matrix = matrix;

  Matrix4 _matrix;

  set matrix(Matrix4 value) {
    if (_matrix == value) return;
    _matrix = value;
    markNeedsCompositedLayerUpdate();
  }

  @override
  bool get isRepaintBoundary => child != null;

  @override
  OffsetLayer updateCompositedLayer({required covariant OffsetLayer? oldLayer}) {
    final TransformLayer transformLayer =
        oldLayer is TransformLayer ? oldLayer : TransformLayer();
    transformLayer.transform = _matrix;
    return transformLayer;
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    return hitTestChildren(result, position: position);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return result.addWithPaintTransform(
      transform: _matrix,
      position: position,
      hitTest: (BoxHitTestResult result, Offset transformed) {
        return super.hitTestChildren(result, position: transformed);
      },
    );
  }

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    transform.multiply(_matrix);
  }
}
