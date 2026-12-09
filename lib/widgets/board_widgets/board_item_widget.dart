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

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_item_map_codec.dart';
import 'package:chou_to_do_core/model/board/board_item_model.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';

class BoardEditScope extends InheritedWidget {
  const BoardEditScope({
    super.key,
    required this.canEdit,
    required super.child,
  });

  final bool canEdit;

  static bool of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<BoardEditScope>()?.canEdit ??
        true;
  }

  @override
  bool updateShouldNotify(BoardEditScope oldWidget) =>
      canEdit != oldWidget.canEdit;
}

abstract class BoardItemWidget<T extends BoardItemModel> extends StatefulWidget {
  const BoardItemWidget({
    super.key,
    required this.item,
    required this.cameraScale,
    required this.onMove,
    required this.onMoveStart,
    required this.onMoveEnd,
    required this.onDelete,
    this.onDragGlobalMove,
    this.onLiveMove,
    this.onResize,
    this.onResizeStart,
    this.onResizeEnd,
    this.onResizeLiveSize,
    this.onEditingChanged,
    this.isBoardSelected = false,
    this.onSelectionTap,
    this.onContextSelect,
    this.onCopy,
    this.onCut,
    this.onPaste,
    this.canPaste,
  });

  static Color get borderColor => CustomColors.text.withValues(alpha: 0.14);
  static Color get selectedBorderColor => CustomColors.signature;

  /// Clean, consistent outer corner radius for all board cards.
  static double cornerRadiusFor(Size size) {
    final shortest = size.width < size.height ? size.width : size.height;
    return (shortest * 0.068).clamp(14.0, 20.0);
  }

  /// Concentric inner corner radius for recessed surfaces inside a board card.
  static double innerRadiusFor(Size size, double padding) {
    return (cornerRadiusFor(size) - padding * 0.45).clamp(8.0, 14.0);
  }

  final T item;
  final double cameraScale;
  final ValueChanged<Offset> onMove;
  final VoidCallback onMoveStart;
  final ValueChanged<Offset> onMoveEnd;
  final VoidCallback onDelete;
  final ValueChanged<Offset>? onDragGlobalMove;
  final ValueChanged<Offset?>? onLiveMove;
  final ValueChanged<Size>? onResize;
  final VoidCallback? onResizeStart;
  final VoidCallback? onResizeEnd;
  final ValueChanged<Size?>? onResizeLiveSize;
  final ValueChanged<bool>? onEditingChanged;
  final bool isBoardSelected;
  final void Function({required bool shift})? onSelectionTap;
  final VoidCallback? onContextSelect;
  final VoidCallback? onCopy;
  final VoidCallback? onCut;
  final VoidCallback? onPaste;
  final ValueGetter<bool>? canPaste;

  @Deprecated('Use cameraScale')
  double get scale => cameraScale;
}

abstract class BoardItemWidgetState<T extends BoardItemModel,
    W extends BoardItemWidget<T>> extends State<W>
    with SingleTickerProviderStateMixin {
  Offset? _dragWorld;
  Offset? _downGlobal;
  Offset? _lastGlobal;
  Timer? _holdTimer;
  int? _pointer;
  bool _holding = false;
  bool _dragOnMove = false;
  Duration? _lastTapStamp;
  Offset? _lastTapGlobal;
  Size? _resizeStartSize;
  Offset _resizeTotalDelta = Offset.zero;
  Size? _liveSize;
  bool _gripHovered = false;
  late final AnimationController _boardSelectPulse;
  late final Animation<double> _boardSelectScale;

  @override
  void initState() {
    super.initState();
    _boardSelectPulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _boardSelectScale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.024), weight: 42),
      TweenSequenceItem(tween: Tween(begin: 1.024, end: 1.0), weight: 58),
    ]).animate(
      CurvedAnimation(parent: _boardSelectPulse, curve: Curves.easeOutCubic),
    );
  }

  @override
  void didUpdateWidget(W oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isBoardSelected && !oldWidget.isBoardSelected) {
      unawaited(_boardSelectPulse.forward(from: 0));
    }
  }

  /// When false, the card does not move (for example while editing text).
  bool get dragEnabled => allowsEditing;

  /// False for workspace viewers; cards stay selectable but not mutable.
  bool get allowsEditing => BoardEditScope.of(context);

  /// True while this item is selected for editing.
  @protected
  bool get isSelected => false;

  /// Empty titles stay hidden until the card is selected, dragged, or resized.
  @protected
  bool get revealOptionalTitle =>
      widget.isBoardSelected || isSelected || isDragging || isResizing;

  @protected
  bool showsOptionalTitle(String title) =>
      title.trim().isNotEmpty || revealOptionalTitle;

  /// True after a hold has picked the card up.
  @protected
  bool get isDragging => _holding;

  /// True while the resize grip is being dragged.
  @protected
  bool get isResizing => _resizeStartSize != null;

  /// Corner resize grip tint when the handle is active (selected, hover, drag).
  @protected
  Color get resizeGripColor =>
      isSelected || _gripHovered || isResizing
          ? CustomColors.signature
          : CustomColors.text.withValues(alpha: 0.35);

  /// Adjust a proposed size during live resize (e.g. lock aspect ratio).
  @protected
  Size constrainResizeSize({
    required Size startSize,
    required Offset totalDelta,
    required Size viewport,
  }) =>
      BoardGeometryModel.clampItemSize(
        Size(
          startSize.width + totalDelta.dx,
          startSize.height + totalDelta.dy,
        ),
        viewport,
      );

  /// Called before a drag starts; return false to cancel the drag.
  @protected
  bool prepareForDrag() => dragEnabled;

  /// Tap handler for the whole card. Null keeps region-specific child taps.
  @protected
  VoidCallback? get onContentTap => null;

  /// When true, pointer handling is skipped while [isSelected] (e.g. text editing).
  @protected
  bool get blockPointerWhenSelected => isSelected;

  /// Tap on the card body; [local] is relative to this item's render box.
  @protected
  void onContentTapAt(Offset local) => onContentTap?.call();

  /// Called when the pointer goes down outside this item's [TapRegion].
  @protected
  void onTapOutside(PointerDownEvent event) {}

  /// Shared with this item's [TextField]s so taps on chrome, padding, or
  /// sibling controls do not count as tap-outside and unselect the widget.
  @protected
  Object get tapRegionGroupId => widget.item.id;

  bool get _resizeEnabled =>
      allowsEditing &&
      widget.onResize != null &&
      widget.onResizeStart != null &&
      widget.onResizeEnd != null;

  Size get _displaySize => _liveSize ?? widget.item.size;

  Widget buildContent(
    BuildContext context,
    double cardWidth,
    double cardHeight,
  );

  @protected
  Color get chromeColor => CustomColors.foreground;

  @protected
  bool get showChromeBorder => true;

  @protected
  double get chromeElevation => isSelected ? 6 : 2;

  @protected
  bool get showSelectionGlow => true;

  @protected
  Clip get chromeClip => Clip.antiAlias;

  void _clearHoldTimer() {
    _holdTimer?.cancel();
    _holdTimer = null;
  }

  void _resetPointer() {
    _clearHoldTimer();
    _pointer = null;
    _downGlobal = null;
    _lastGlobal = null;
    _dragWorld = null;
    _dragOnMove = false;
    if (_holding && mounted) {
      setState(() => _holding = false);
    } else {
      _holding = false;
    }
  }

  static bool _dragStartsOnMove(PointerDeviceKind kind) {
    switch (kind) {
      case PointerDeviceKind.mouse:
      case PointerDeviceKind.trackpad:
      case PointerDeviceKind.stylus:
      case PointerDeviceKind.invertedStylus:
        return true;
      case PointerDeviceKind.touch:
      case PointerDeviceKind.unknown:
        return false;
    }
  }

  void _beginHold() {
    _clearHoldTimer();
    if (_holding || !mounted || !prepareForDrag()) return;
    _holding = true;
    _dragWorld = widget.item.position;
    widget.onMoveStart();
    if (mounted) setState(() {});
  }

  String _infoLabel() {
    final item = widget.item;
    final name = BoardItemMapCodec.displayName(item);
    final size =
        '${item.size.width.round()}×${item.size.height.round()}';
    final pos =
        '${item.position.dx.round()}, ${item.position.dy.round()}';
    return '$name · $size at $pos';
  }

  Future<void> _showContextMenu(Offset globalPosition) async {
    widget.onContextSelect?.call();
    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        globalPosition.dx,
        globalPosition.dy,
        globalPosition.dx,
        globalPosition.dy,
      ),
      items: [
        PopupMenuItem<String>(
          enabled: false,
          child: Text(_infoLabel()),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: 'cut',
          enabled: allowsEditing,
          child: _shortcutLabel('Cut', 'X'),
        ),
        PopupMenuItem<String>(
          value: 'copy',
          enabled: allowsEditing,
          child: _shortcutLabel('Copy', 'C'),
        ),
        PopupMenuItem<String>(
          value: 'paste',
          enabled: allowsEditing && (widget.canPaste?.call() ?? false),
          child: _shortcutLabel('Paste', 'V'),
        ),
        PopupMenuItem<String>(
          value: 'delete',
          enabled: allowsEditing,
          child: _shortcutLabel('Delete', 'Del', letterKey: false),
        ),
      ],
    );
    if (!mounted || selected == null || !allowsEditing) return;
    switch (selected) {
      case 'cut':
        widget.onCut?.call();
      case 'copy':
        widget.onCopy?.call();
      case 'paste':
        widget.onPaste?.call();
      case 'delete':
        widget.onDelete();
    }
  }

  static bool get _useMetaShortcut {
    switch (defaultTargetPlatform) {
      case TargetPlatform.macOS:
      case TargetPlatform.iOS:
        return true;
      default:
        return false;
    }
  }

  static Widget _shortcutLabel(
    String label,
    String key, {
    bool letterKey = true,
  }) {
    final shortcut = letterKey
        ? (_useMetaShortcut ? '⌘$key' : 'Ctrl $key')
        : key;
    return Row(
      children: [
        Expanded(child: Text(label)),
        const SizedBox(width: 24),
        Text(
          shortcut,
          style: TextStyle(
            color: CustomColors.textDimmed,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  bool _isHandToolPointer(PointerEvent event) {
    if ((event.buttons & kMiddleMouseButton) != 0) return true;
    return HardwareKeyboard.instance.isLogicalKeyPressed(
      LogicalKeyboardKey.space,
    );
  }

  void _onPointerDown(PointerDownEvent event) {
    if (_isHandToolPointer(event)) return;
    if (event.buttons == kSecondaryMouseButton) {
      _showContextMenu(event.position);
      return;
    }
    if (blockPointerWhenSelected) return;
    if (_pointer != null) {
      _clearHoldTimer();
      return;
    }
    _pointer = event.pointer;
    _downGlobal = event.position;
    _lastGlobal = event.position;
    _dragOnMove = _dragStartsOnMove(event.kind);
    if (!_dragOnMove) {
      _holdTimer = Timer(kLongPressTimeout, _beginHold);
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    if (!_holding) {
      final down = _downGlobal;
      if (down != null && (event.position - down).distance > kTouchSlop) {
        if (_dragOnMove) {
          _beginHold();
        } else {
          _clearHoldTimer();
        }
      }
    }
    if (!_holding) return;
    if (_dragWorld == null || widget.cameraScale == 0) return;
    final last = _lastGlobal;
    if (last == null) return;
    final delta = event.position - last;
    _lastGlobal = event.position;
    _dragWorld = _dragWorld! + delta / widget.cameraScale;
    widget.onDragGlobalMove?.call(event.position);
    widget.onLiveMove?.call(_dragWorld);
    setState(() {});
  }

  void _onPointerUp(PointerUpEvent event) {
    if (event.pointer != _pointer) return;
    final wasHolding = _holding;
    final down = _downGlobal;
    final isTap =
        !wasHolding &&
        down != null &&
        (event.position - down).distance <= kTouchSlop;
    _clearHoldTimer();
    if (wasHolding && _dragWorld != null) {
      widget.onLiveMove?.call(null);
      widget.onMove(_dragWorld!);
      widget.onMoveEnd(event.position);
    } else if (isTap) {
      final shift = HardwareKeyboard.instance.isShiftPressed;
      widget.onSelectionTap?.call(shift: shift);
      if (shift) {
        _lastTapStamp = null;
        _lastTapGlobal = null;
        _resetPointer();
        return;
      }
      if (_isDoubleTap(event)) {
        _lastTapStamp = null;
        _lastTapGlobal = null;
        final box = context.findRenderObject();
        final local = box is RenderBox
            ? box.globalToLocal(event.position)
            : Offset.zero;
        onContentTapAt(local);
      } else {
        _lastTapStamp = event.timeStamp;
        _lastTapGlobal = event.position;
      }
    }
    _resetPointer();
  }

  bool _isDoubleTap(PointerUpEvent event) {
    final lastStamp = _lastTapStamp;
    final lastGlobal = _lastTapGlobal;
    if (lastStamp == null || lastGlobal == null) return false;
    final dt = event.timeStamp - lastStamp;
    return dt <= kDoubleTapTimeout &&
        (event.position - lastGlobal).distance <= kDoubleTapSlop;
  }

  void _onPointerCancel(PointerCancelEvent event) {
    if (event.pointer != _pointer) return;
    if (_holding && _dragWorld != null) {
      widget.onLiveMove?.call(null);
      widget.onMove(_dragWorld!);
      widget.onMoveEnd(event.position);
    }
    _resetPointer();
  }

  void _onResizeStart(DragStartDetails details) {
    widget.onResizeStart?.call();
    _resizeStartSize = widget.item.size;
    _resizeTotalDelta = Offset.zero;
    _liveSize = widget.item.size;
  }

  void _onResizeUpdate(DragUpdateDetails details) {
    if (widget.onResize == null) return;
    if (_resizeStartSize == null || widget.cameraScale == 0) return;
    final viewport = MediaQuery.sizeOf(context);
    _resizeTotalDelta += details.delta / widget.cameraScale;
    final next = constrainResizeSize(
      startSize: _resizeStartSize!,
      totalDelta: _resizeTotalDelta,
      viewport: viewport,
    );
    if (next == _liveSize) return;
    _liveSize = next;
    widget.onResizeLiveSize?.call(next);
  }

  void _onResizeEnd(DragEndDetails details) {
    if (_resizeStartSize != null && _liveSize != null) {
      widget.onResize?.call(_liveSize!);
      widget.onResizeEnd?.call();
    }
    _resizeStartSize = null;
    _resizeTotalDelta = Offset.zero;
    _liveSize = null;
    widget.onResizeLiveSize?.call(null);
  }

  @override
  void dispose() {
    _boardSelectPulse.dispose();
    _clearHoldTimer();
    super.dispose();
  }

  Widget _buildChrome({
    required Widget content,
    required double cornerRadius,
    required bool selected,
  }) {
    final boardSelected = widget.isBoardSelected;
    final borderSide = showChromeBorder
        ? BorderSide(
            color: selected
                ? BoardItemWidget.selectedBorderColor
                : BoardItemWidget.borderColor,
            width: selected ? 2 : 1,
          )
        : BorderSide.none;
    final radius = BorderRadius.circular(cornerRadius);

    Widget chrome = Material(
      key: ValueKey('item-chrome-${widget.item.id}'),
      color: chromeColor,
      elevation: selected || _holding
          ? chromeElevation
          : (showChromeBorder ? 2 : 0),
      shadowColor: Colors.black.withValues(alpha: 0.35),
      clipBehavior: chromeClip,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: borderSide,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          content,
          if (widget.item.groupColorValue != null)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 5,
              child: IgnorePointer(
                child: ColoredBox(
                  color: Color(widget.item.groupColorValue!),
                ),
              ),
            ),
        ],
      ),
    );
    if (boardSelected && showSelectionGlow) {
      chrome = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: CustomColors.signature.withValues(alpha: 0.26),
              blurRadius: 16,
              spreadRadius: 0,
            ),
          ],
        ),
        child: chrome,
      );
    }

    if (boardSelected || _boardSelectPulse.isAnimating) {
      chrome = AnimatedBuilder(
        animation: _boardSelectScale,
        builder: (context, child) {
          return Transform.scale(
            scale: _boardSelectScale.value,
            alignment: Alignment.center,
            child: child,
          );
        },
        child: chrome,
      );
    }
    return chrome;
  }

  @override
  Widget build(BuildContext context) {
    final cameraScale = widget.cameraScale;
    final cardWidth = _displaySize.width;
    final cardHeight = _displaySize.height;
    final cornerRadius = BoardItemWidget.cornerRadiusFor(_displaySize);
    final selected = widget.isBoardSelected || isSelected;
    final content = IgnorePointer(
      ignoring: !selected,
      child: buildContent(context, cardWidth, cardHeight),
    );
    final shortestSide = cardWidth < cardHeight ? cardWidth : cardHeight;
    final gripExtent = BoardGeometryModel.fit(
      _resizeGripHitExtent / cameraScale,
      _resizeGripMinExtent / cameraScale,
      shortestSide * 0.35 < _resizeGripHitExtent / cameraScale
          ? shortestSide * 0.35
          : _resizeGripHitExtent / cameraScale,
    );
    final showGrip = _resizeEnabled &&
        (kDebugMode || selected || _holding || _gripHovered || isResizing);

    final dragOffset =
        _holding && _dragWorld != null
            ? _dragWorld! - widget.item.position
            : Offset.zero;

    final chrome = _buildChrome(
      content: content,
      cornerRadius: cornerRadius,
      selected: selected,
    );

    final body = !_resizeEnabled
        ? Listener(
            key: ValueKey('item-drag-${widget.item.id}'),
            behavior: HitTestBehavior.opaque,
            onPointerDown: _onPointerDown,
            onPointerMove: _onPointerMove,
            onPointerUp: _onPointerUp,
            onPointerCancel: _onPointerCancel,
            child: chrome,
          )
        : Stack(
            fit: StackFit.expand,
            children: [
              Listener(
                key: ValueKey('item-drag-${widget.item.id}'),
                behavior: HitTestBehavior.opaque,
                onPointerDown: _onPointerDown,
                onPointerMove: _onPointerMove,
                onPointerUp: _onPointerUp,
                onPointerCancel: _onPointerCancel,
                child: chrome,
              ),
              if (showGrip)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: MouseRegion(
                    onEnter: (_) => setState(() => _gripHovered = true),
                    onExit: (_) => setState(() => _gripHovered = false),
                    cursor: SystemMouseCursors.resizeDownRight,
                    child: GestureDetector(
                      key: ValueKey('item-resize-${widget.item.id}'),
                      supportedDevices: const {
                        PointerDeviceKind.touch,
                        PointerDeviceKind.mouse,
                        PointerDeviceKind.stylus,
                        PointerDeviceKind.invertedStylus,
                        PointerDeviceKind.trackpad,
                        PointerDeviceKind.unknown,
                      },
                      behavior: HitTestBehavior.opaque,
                      onPanStart: _onResizeStart,
                      onPanUpdate: _onResizeUpdate,
                      onPanEnd: _onResizeEnd,
                      onPanCancel: () {
                        _resizeStartSize = null;
                        _resizeTotalDelta = Offset.zero;
                        _liveSize = null;
                        widget.onResizeLiveSize?.call(null);
                      },
                      child: SizedBox(
                        width: gripExtent,
                        height: gripExtent,
                        child: CustomPaint(
                          painter: _ResizeGripPainter(color: resizeGripColor),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );

    Widget result = body;
    if (dragOffset != Offset.zero && widget.onLiveMove == null) {
      result = Transform.translate(offset: dragOffset, child: result);
    }
    return TapRegion(
      groupId: tapRegionGroupId,
      behavior: HitTestBehavior.opaque,
      onTapOutside: onTapOutside,
      child: result,
    );
  }
}

/// Hit target for the corner resize handle, in logical pixels.
const double _resizeGripHitExtent = 28;
const double _resizeGripMinExtent = 18;

/// Compact corner hashes. Each bar has its own length and stroke so the
/// grip reads as three distinct marks instead of a uniform hatch.
class _ResizeGripPainter extends CustomPainter {
  const _ResizeGripPainter({required this.color});

  final Color color;

  static const double _inset = 6.5;
  static const double _gap = 3.75;
  static const double _cos45 = 0.70710678118;
  static const List<double> _lengths = [5.0, 7.5, 10.5];
  static const List<double> _strokes = [1.1, 1.45, 1.85];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (var i = 0; i < _lengths.length; i++) {
      final t = _inset + i * _gap;
      final along = _lengths[i] * _cos45;
      paint.strokeWidth = _strokes[i];
      canvas.drawLine(
        Offset(size.width - t - along, size.height - t),
        Offset(size.width - t, size.height - t - along),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ResizeGripPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
