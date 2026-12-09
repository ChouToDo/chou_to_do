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
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/utils/responsive.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';

enum BoardPaletteItem {
  note,
  header,
  task,
  kanban,
  board,
  color,
  calendar,
  voice,
  image,
  video,
  embed,
  map,
  file,
}

/// Left-side palette of widgets that can be placed on the board.
class BoardWidgetBar extends StatelessWidget {
  const BoardWidgetBar({
    super.key,
    required this.viewport,
    required this.cameraScale,
    required this.onAddNote,
    required this.onAddHeader,
    required this.onAddTask,
    required this.onAddKanban,
    required this.onAddBoard,
    required this.onAddColor,
    required this.onAddCalendar,
    required this.onAddVoice,
    required this.onAddImage,
    required this.onAddVideo,
    required this.onAddEmbed,
    required this.onAddMap,
    required this.onAddFile,
    required this.onDropNote,
    required this.onDropHeader,
    required this.onDropTask,
    required this.onDropKanban,
    required this.onDropBoard,
    required this.onDropColor,
    required this.onDropCalendar,
    required this.onDropVoice,
    required this.onDropImage,
    required this.onDropVideo,
    required this.onDropEmbed,
    required this.onDropMap,
    required this.onDropFile,
    this.deleteBinKey,
    this.deleteBinHighlighted = false,
    this.deleteBinSwallowPulse = 0,
    this.onDeleteSelected,
  });

  static const double width = 80;
  /// Body height of the bottom palette on phones (excludes system inset).
  static const double mobileBarHeight = 84;
  static const Duration dragHoldDelay = Duration(milliseconds: 200);

  static bool usesBottomLayout(BuildContext context) =>
      Responsive.isMobile(context);

  static double canvasInsetStart(BuildContext context) =>
      usesBottomLayout(context) ? 0 : width;

  static double canvasInsetBottom(BuildContext context) {
    if (!usesBottomLayout(context)) return 0;
    return mobileBarHeight + MediaQuery.paddingOf(context).bottom;
  }

  static double overlayInsetStart(BuildContext context) =>
      usesBottomLayout(context) ? 8 : width + 8;

  static Size itemScreenSize({
    required BoardPaletteItem item,
    required Size viewport,
    required double cameraScale,
  }) {
    final world = switch (item) {
      BoardPaletteItem.note => Size(
          BoardGeometryModel.noteWidthFor(viewport),
          BoardGeometryModel.noteHeightFor(viewport),
        ),
      BoardPaletteItem.header => BoardGeometryModel.headerItemSizeFor(viewport),
      BoardPaletteItem.task => BoardGeometryModel.taskItemSizeFor(viewport),
      BoardPaletteItem.kanban => BoardGeometryModel.kanbanItemSizeFor(viewport),
      BoardPaletteItem.board => BoardGeometryModel.boardItemSizeFor(viewport),
      BoardPaletteItem.color => BoardGeometryModel.colorItemSizeFor(viewport),
      BoardPaletteItem.calendar =>
        BoardGeometryModel.calendarItemSizeFor(viewport),
      BoardPaletteItem.voice => BoardGeometryModel.voiceItemSizeFor(viewport),
      BoardPaletteItem.image => BoardGeometryModel.imageItemSizeFor(viewport),
      BoardPaletteItem.video => BoardGeometryModel.imageItemSizeFor(viewport),
      BoardPaletteItem.embed => BoardGeometryModel.embedItemSizeFor(viewport),
      BoardPaletteItem.map => BoardGeometryModel.embedItemSizeFor(viewport),
      BoardPaletteItem.file => BoardGeometryModel.fileItemSizeFor(viewport),
    };
    return Size(world.width * cameraScale, world.height * cameraScale);
  }

  final Size viewport;
  final double Function() cameraScale;
  final VoidCallback onAddNote;
  final VoidCallback onAddHeader;
  final VoidCallback onAddTask;
  final VoidCallback onAddKanban;
  final VoidCallback onAddBoard;
  final VoidCallback onAddColor;
  final VoidCallback onAddCalendar;
  final VoidCallback onAddVoice;
  final VoidCallback onAddImage;
  final VoidCallback onAddVideo;
  final VoidCallback onAddEmbed;
  final VoidCallback onAddMap;
  final VoidCallback onAddFile;
  final ValueChanged<Offset> onDropNote;
  final ValueChanged<Offset> onDropHeader;
  final ValueChanged<Offset> onDropTask;
  final ValueChanged<Offset> onDropKanban;
  final ValueChanged<Offset> onDropBoard;
  final ValueChanged<Offset> onDropColor;
  final ValueChanged<Offset> onDropCalendar;
  final ValueChanged<Offset> onDropVoice;
  final ValueChanged<Offset> onDropImage;
  final ValueChanged<Offset> onDropVideo;
  final ValueChanged<Offset> onDropEmbed;
  final ValueChanged<Offset> onDropMap;
  final ValueChanged<Offset> onDropFile;
  final Key? deleteBinKey;
  final bool deleteBinHighlighted;
  final int deleteBinSwallowPulse;
  final VoidCallback? onDeleteSelected;

  @override
  Widget build(BuildContext context) {
    final bottomLayout = usesBottomLayout(context);
    final paletteItems = _buildPaletteItems(horizontal: bottomLayout);
    final deleteBin = _DeleteBin(
      key: deleteBinKey,
      highlighted: deleteBinHighlighted,
      swallowPulse: deleteBinSwallowPulse,
      onTap: onDeleteSelected,
      horizontal: bottomLayout,
    );

    return Material(
      key: const Key('board-widget-bar'),
      color: CustomColors.foreground,
      elevation: 3,
      shadowColor: Colors.black26,
      child: bottomLayout
          ? SizedBox(
              width: double.infinity,
              child: SafeArea(
                top: false,
                left: false,
                right: false,
                child: SizedBox(
                  height: mobileBarHeight,
                  child: Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(
                            vertical: 8,
                            horizontal: 8,
                          ),
                          child: Row(children: paletteItems),
                        ),
                      ),
                      deleteBin,
                    ],
                  ),
                ),
              ),
            )
          : SizedBox(
              width: width,
              child: SafeArea(
                left: false,
                right: false,
                child: Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          vertical: 16,
                          horizontal: 8,
                        ),
                        child: Column(children: paletteItems),
                      ),
                    ),
                    deleteBin,
                  ],
                ),
              ),
            ),
    );
  }

  List<Widget> _buildPaletteItems({required bool horizontal}) {
    Widget gap() =>
        horizontal ? const SizedBox(width: 6) : const SizedBox(height: 8);

    Widget item({
      required String tooltip,
      required String label,
      required BoardPaletteItem paletteItem,
      required VoidCallback onPressed,
      required ValueChanged<Offset> onDrop,
      required Widget preview,
    }) {
      return _WidgetBarItem(
        tooltip: tooltip,
        label: label,
        item: paletteItem,
        viewport: viewport,
        cameraScale: cameraScale,
        onPressed: onPressed,
        onDrop: onDrop,
        preview: preview,
        horizontalLayout: horizontal,
      );
    }

    return [
      item(
        tooltip: 'Add note',
        label: 'Note',
        paletteItem: BoardPaletteItem.note,
        onPressed: onAddNote,
        onDrop: onDropNote,
        preview: const _NotePreview(),
      ),
      gap(),
      item(
        tooltip: 'Add header',
        label: 'Header',
        paletteItem: BoardPaletteItem.header,
        onPressed: onAddHeader,
        onDrop: onDropHeader,
        preview: const _HeaderPreview(),
      ),
      gap(),
      item(
        tooltip: 'Add task',
        label: 'Task',
        paletteItem: BoardPaletteItem.task,
        onPressed: onAddTask,
        onDrop: onDropTask,
        preview: const _TaskPreview(),
      ),
      gap(),
      item(
        tooltip: 'Add kanban',
        label: 'Kanban',
        paletteItem: BoardPaletteItem.kanban,
        onPressed: onAddKanban,
        onDrop: onDropKanban,
        preview: const _KanbanPreview(),
      ),
      gap(),
      item(
        tooltip: 'Add board',
        label: 'Board',
        paletteItem: BoardPaletteItem.board,
        onPressed: onAddBoard,
        onDrop: onDropBoard,
        preview: const _BoardPreview(),
      ),
      gap(),
      item(
        tooltip: 'Add color',
        label: 'Color',
        paletteItem: BoardPaletteItem.color,
        onPressed: onAddColor,
        onDrop: onDropColor,
        preview: const _ColorPreview(),
      ),
      gap(),
      item(
        tooltip: 'Add calendar',
        label: 'Calendar',
        paletteItem: BoardPaletteItem.calendar,
        onPressed: onAddCalendar,
        onDrop: onDropCalendar,
        preview: const _CalendarPreview(),
      ),
      gap(),
      item(
        tooltip: 'Add voice',
        label: 'Voice',
        paletteItem: BoardPaletteItem.voice,
        onPressed: onAddVoice,
        onDrop: onDropVoice,
        preview: const _VoicePreview(),
      ),
      gap(),
      item(
        tooltip: 'Add image',
        label: 'Image',
        paletteItem: BoardPaletteItem.image,
        onPressed: onAddImage,
        onDrop: onDropImage,
        preview: const _ImagePreview(),
      ),
      gap(),
      item(
        tooltip: 'Add video',
        label: 'Video',
        paletteItem: BoardPaletteItem.video,
        onPressed: onAddVideo,
        onDrop: onDropVideo,
        preview: const _VideoPreview(),
      ),
      gap(),
      item(
        tooltip: 'Add website',
        label: 'Web',
        paletteItem: BoardPaletteItem.embed,
        onPressed: onAddEmbed,
        onDrop: onDropEmbed,
        preview: const _EmbedPreview(),
      ),
      gap(),
      item(
        tooltip: 'Add map',
        label: 'Map',
        paletteItem: BoardPaletteItem.map,
        onPressed: onAddMap,
        onDrop: onDropMap,
        preview: const _MapPreview(),
      ),
      gap(),
      item(
        tooltip: 'Add file',
        label: 'File',
        paletteItem: BoardPaletteItem.file,
        onPressed: onAddFile,
        onDrop: onDropFile,
        preview: const _FilePreview(),
      ),
    ];
  }
}

class _DeleteBin extends StatefulWidget {
  const _DeleteBin({
    super.key,
    required this.highlighted,
    required this.swallowPulse,
    this.onTap,
    this.horizontal = false,
  });

  final bool highlighted;
  final int swallowPulse;
  final VoidCallback? onTap;
  final bool horizontal;

  @override
  State<_DeleteBin> createState() => _DeleteBinState();
}

class _DeleteBinState extends State<_DeleteBin>
    with SingleTickerProviderStateMixin {
  static const _ink = Color(0xFFC62828);
  static const _hoverOpen = 0.42;
  late final AnimationController _lid;
  bool _swallowing = false;

  @override
  void initState() {
    super.initState();
    _lid = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
  }

  @override
  void didUpdateWidget(covariant _DeleteBin oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.swallowPulse != oldWidget.swallowPulse &&
        widget.swallowPulse > 0) {
      _playSwallow();
      return;
    }
    if (_swallowing) return;
    if (widget.highlighted != oldWidget.highlighted) {
      _lid.animateTo(
        widget.highlighted ? _hoverOpen : 0,
        duration: const Duration(milliseconds: 180),
        curve: widget.highlighted ? Curves.easeOutBack : Curves.easeIn,
      );
    }
  }

  Future<void> _playSwallow() async {
    setState(() => _swallowing = true);
    try {
      await _lid.animateTo(
        1,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOutBack,
      );
      if (!mounted) return;
      await _lid.animateTo(
        0,
        duration: const Duration(milliseconds: 480),
        curve: Curves.elasticOut,
      );
    } finally {
      if (mounted) {
        setState(() => _swallowing = false);
        if (widget.highlighted && _lid.value < _hoverOpen) {
          _lid.animateTo(
            _hoverOpen,
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
          );
        }
      } else {
        _swallowing = false;
      }
    }
  }

  @override
  void dispose() {
    _lid.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final highlighted = widget.highlighted || _swallowing;
    final horizontal = widget.horizontal;
    return Padding(
      padding: horizontal
          ? const EdgeInsets.fromLTRB(4, 6, 10, 6)
          : const EdgeInsets.fromLTRB(8, 4, 8, 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            key: const Key('board-delete-bin'),
            duration: const Duration(milliseconds: 120),
            height: horizontal ? 48 : 56,
            width: horizontal ? 52 : null,
            decoration: BoxDecoration(
              color: highlighted
                  ? const Color(0xFFFFEBEE)
                  : CustomColors.cardSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: highlighted ? _ink : BoardItemWidget.borderColor,
                width: highlighted ? 2 : 1,
              ),
            ),
            child: Center(
              child: AnimatedBuilder(
                animation: _lid,
                builder: (context, _) {
                  final open = _lid.value;
                  return Transform.scale(
                    scale: 1 + open * (_swallowing ? 0.1 : 0.05),
                    child: CustomPaint(
                      size: const Size(28, 30),
                      painter: _TrashCanPainter(
                        lidOpen: open,
                        color: _ink,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TrashCanPainter extends CustomPainter {
  const _TrashCanPainter({required this.lidOpen, required this.color});

  final double lidOpen;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color.withValues(alpha: 0.1)
      ..style = PaintingStyle.fill;

    final bodyTop = size.height * 0.34;
    final left = size.width * 0.2;
    final right = size.width * 0.8;
    final bottom = size.height * 0.94;
    final mid = size.width / 2;
    final body = Path()
      ..moveTo(left, bodyTop)
      ..lineTo(right, bodyTop)
      ..lineTo(right - 3.2, bottom)
      ..lineTo(left + 3.2, bottom)
      ..close();
    canvas.drawPath(body, fill);
    canvas.drawPath(body, stroke);
    canvas.drawLine(
      Offset(mid, bodyTop + 6),
      Offset(mid, bottom - 5),
      stroke,
    );

    final lidLeft = left - 1.5;
    final lidRight = right + 1.5;
    final lidY = bodyTop;
    final lidH = size.height * 0.11;
    canvas.save();
    canvas.translate(lidLeft, lidY);
    canvas.rotate(-lidOpen * 1.15);
    canvas.translate(-lidLeft, -lidY);

    final lid = RRect.fromLTRBR(
      lidLeft,
      lidY - lidH,
      lidRight,
      lidY + 1.4,
      const Radius.circular(1.8),
    );
    canvas.drawRRect(lid, fill);
    canvas.drawRRect(lid, stroke);
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(mid, lidY - lidH),
        width: 9,
        height: 10,
      ),
      3.4,
      2.5,
      false,
      stroke,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TrashCanPainter oldDelegate) {
    return oldDelegate.lidOpen != lidOpen || oldDelegate.color != color;
  }
}

class _WidgetBarItem extends StatefulWidget {
  const _WidgetBarItem({
    required this.tooltip,
    required this.label,
    required this.item,
    required this.viewport,
    required this.cameraScale,
    required this.onPressed,
    required this.onDrop,
    required this.preview,
    this.horizontalLayout = false,
  });

  final String tooltip;
  final String label;
  final BoardPaletteItem item;
  final Size viewport;
  final double Function() cameraScale;
  final VoidCallback onPressed;
  final ValueChanged<Offset> onDrop;
  final Widget preview;
  final bool horizontalLayout;

  @override
  State<_WidgetBarItem> createState() => _WidgetBarItemState();
}

class _WidgetBarItemState extends State<_WidgetBarItem> {
  static const _hoverDelay = Duration(milliseconds: 400);

  final OverlayPortalController _tooltip = OverlayPortalController();
  final LayerLink _link = LayerLink();
  Timer? _hoverTimer;
  bool _dragging = false;

  @override
  void dispose() {
    _hoverTimer?.cancel();
    super.dispose();
  }

  void _showTip() {
    if (_dragging || _tooltip.isShowing) return;
    _tooltip.show();
  }

  void _hideTip() {
    _hoverTimer?.cancel();
    if (_tooltip.isShowing) _tooltip.hide();
  }

  void _onEnter(PointerEnterEvent _) {
    _hoverTimer?.cancel();
    _hoverTimer = Timer(_hoverDelay, () {
      if (mounted) _showTip();
    });
  }

  void _onExit(PointerExitEvent _) {
    _hideTip();
  }

  Widget _tile() {
    final compact = widget.horizontalLayout;
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: compact ? 4 : 8,
        horizontal: compact ? 2 : 4,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          widget.preview,
          if (!compact) ...[
            const SizedBox(height: 6),
            Text(
              widget.label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: CustomColors.text,
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      child: Tooltip(
        message: widget.tooltip,
        waitDuration: const Duration(days: 1),
        triggerMode: TooltipTriggerMode.manual,
        excludeFromSemantics: true,
        child: OverlayPortal(
          controller: _tooltip,
          overlayChildBuilder: (context) {
            return Positioned(
              left: 0,
              top: 0,
              child: CompositedTransformFollower(
                link: _link,
                showWhenUnlinked: false,
                targetAnchor: widget.horizontalLayout
                    ? Alignment.topCenter
                    : Alignment.centerRight,
                followerAnchor: widget.horizontalLayout
                    ? Alignment.bottomCenter
                    : Alignment.centerLeft,
                offset: widget.horizontalLayout
                    ? const Offset(0, -8)
                    : const Offset(10, 0),
                child: IgnorePointer(
                  child: Material(
                    key: const Key('widget-bar-hover-tooltip'),
                    color: CustomColors.background,
                    elevation: 4,
                    shadowColor: Colors.black26,
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Text(
                        widget.tooltip,
                        style: TextStyle(
                          color: CustomColors.text,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
          child: CompositedTransformTarget(
            link: _link,
            child: MouseRegion(
              onEnter: _onEnter,
              onExit: _onExit,
              child: LongPressDraggable<BoardPaletteItem>(
                data: widget.item,
                delay: BoardWidgetBar.dragHoldDelay,
                hapticFeedbackOnStart: true,
                dragAnchorStrategy: pointerDragAnchorStrategy,
                rootOverlay: true,
                onDragStarted: () {
                  _dragging = true;
                  _hideTip();
                },
                onDragEnd: (details) {
                  _dragging = false;
                  widget.onDrop(details.offset);
                },
                feedback: _PaletteDragFeedback(
                  item: widget.item,
                  viewport: widget.viewport,
                  cameraScale: widget.cameraScale,
                ),
                childWhenDragging: Opacity(
                  opacity: 0.35,
                  child: _tile(),
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: widget.onPressed,
                    borderRadius: BorderRadius.circular(12),
                    child: _tile(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PaletteDragFeedback extends StatelessWidget {
  const _PaletteDragFeedback({
    required this.item,
    required this.viewport,
    required this.cameraScale,
  });

  final BoardPaletteItem item;
  final Size viewport;
  final double Function() cameraScale;

  @override
  Widget build(BuildContext context) {
    final size = BoardWidgetBar.itemScreenSize(
      item: item,
      viewport: viewport,
      cameraScale: cameraScale(),
    );
    final radius = BoardItemWidget.cornerRadiusFor(size);
    return Transform.translate(
      offset: Offset(-size.width / 2, -size.height / 2),
      child: UnconstrainedBox(
        child: IgnorePointer(
          child: Opacity(
            opacity: 0.9,
            child: SizedBox(
              key: const Key('palette-drag-feedback'),
              width: size.width,
              height: size.height,
              child: Material(
                color: CustomColors.foreground,
                elevation: 6,
                shadowColor: Colors.black26,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(radius),
                  side: BorderSide(color: BoardItemWidget.borderColor),
                ),
                child: switch (item) {
                  BoardPaletteItem.note => Padding(
                      padding: EdgeInsets.all(size.width * 0.08),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _PreviewLine(widthFactor: 1),
                          SizedBox(height: 8),
                          _PreviewLine(widthFactor: 0.72),
                          SizedBox(height: 8),
                          _PreviewLine(widthFactor: 0.88),
                        ],
                      ),
                    ),
                  BoardPaletteItem.header => Center(
                      child: Text(
                        'H',
                        style: TextStyle(
                          fontSize: size.height * 0.42,
                          height: 1,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.6,
                          color: CustomColors.text,
                        ),
                      ),
                    ),
                  BoardPaletteItem.task => Padding(
                      padding: EdgeInsets.all(size.width * 0.08),
                      child: const _CheckPreviewLine(widthFactor: 1),
                    ),
                  BoardPaletteItem.kanban => Padding(
                      padding: EdgeInsets.all(size.width * 0.06),
                      child: const FittedBox(
                        fit: BoxFit.contain,
                        child: _KanbanPreview(),
                      ),
                    ),
                  BoardPaletteItem.board => Center(
                      child: FractionallySizedBox(
                        widthFactor: 0.5,
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: CustomColors.background,
                              borderRadius: BorderRadius.circular(
                                size.width * 0.08,
                              ),
                            ),
                            child: Icon(
                              Icons.dashboard_outlined,
                              size: size.width * 0.18,
                              color: CustomColors.signature,
                            ),
                          ),
                        ),
                      ),
                    ),
                  BoardPaletteItem.color => ClipRRect(
                      borderRadius: BorderRadius.circular(radius),
                      child: Column(
                        children: [
                          const Expanded(
                            flex: 3,
                            child: ColoredBox(color: Color(0xFF75A4BE)),
                          ),
                          Expanded(
                            flex: 1,
                            child: ColoredBox(color: CustomColors.cardSurface),
                          ),
                        ],
                      ),
                    ),
                  BoardPaletteItem.calendar => Center(
                      child: Icon(
                        Icons.calendar_month_outlined,
                        size: size.width * 0.28,
                        color: CustomColors.signature,
                      ),
                    ),
                  BoardPaletteItem.voice => Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: size.width * 0.08,
                        vertical: size.height * 0.12,
                      ),
                      child: const _VoiceWavePreview(),
                    ),
                  BoardPaletteItem.image => Center(
                      child: Icon(
                        Icons.image_outlined,
                        size: size.width * 0.32,
                        color: CustomColors.signature,
                      ),
                    ),
                  BoardPaletteItem.video => Center(
                      child: Icon(
                        Icons.videocam_outlined,
                        size: size.width * 0.32,
                        color: CustomColors.signature,
                      ),
                    ),
                  BoardPaletteItem.embed => Center(
                      child: Icon(
                        Icons.language,
                        size: size.width * 0.32,
                        color: CustomColors.signature,
                      ),
                    ),
                  BoardPaletteItem.map => Center(
                      child: Icon(
                        Icons.map_outlined,
                        size: size.width * 0.32,
                        color: CustomColors.signature,
                      ),
                    ),
                  BoardPaletteItem.file => Center(
                      child: Icon(
                        Icons.insert_drive_file_outlined,
                        size: size.width * 0.32,
                        color: CustomColors.signature,
                      ),
                    ),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NotePreview extends StatelessWidget {
  const _NotePreview();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CustomColors.cardSurface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: BoardItemWidget.borderColor),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: const SizedBox(
        width: 36,
        height: 40,
        child: Padding(
          padding: EdgeInsets.fromLTRB(6, 8, 6, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _PreviewLine(widthFactor: 1),
              SizedBox(height: 4),
              _PreviewLine(widthFactor: 0.72),
              SizedBox(height: 4),
              _PreviewLine(widthFactor: 0.88),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderPreview extends StatelessWidget {
  const _HeaderPreview();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 36,
      height: 40,
      child: Center(
        child: Text(
          'H',
          style: TextStyle(
            fontSize: 28,
            height: 1,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
            color: CustomColors.text,
          ),
        ),
      ),
    );
  }
}

class _PreviewLine extends StatelessWidget {
  const _PreviewLine({required this.widthFactor, this.height = 3});

  final double widthFactor;
  final double height;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: widthFactor,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: CustomColors.text.withValues(alpha: 0.25),
          borderRadius: const BorderRadius.all(Radius.circular(1)),
        ),
        child: SizedBox(height: height),
      ),
    );
  }
}

class _TaskPreview extends StatelessWidget {
  const _TaskPreview();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CustomColors.cardSurface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: BoardItemWidget.borderColor),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: const SizedBox(
        width: 36,
        height: 40,
        child: Padding(
          padding: EdgeInsets.fromLTRB(6, 8, 6, 8),
          child: Column(
            children: [
              _CheckPreviewLine(widthFactor: 1),
              SizedBox(height: 4),
              _CheckPreviewLine(widthFactor: 0.72),
              SizedBox(height: 4),
              _CheckPreviewLine(widthFactor: 0.88),
            ],
          ),
        ),
      ),
    );
  }
}

class _KanbanPreview extends StatelessWidget {
  const _KanbanPreview();

  @override
  Widget build(BuildContext context) {
    final columnAccents = [
      CustomColors.signature,
      CustomColors.signature.withValues(alpha: 0.65),
      CustomColors.textDimmed,
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CustomColors.cardSurface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: BoardItemWidget.borderColor),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: SizedBox(
        width: 40,
        height: 32,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < columnAccents.length; i++) ...[
                if (i > 0) const SizedBox(width: 3),
                Expanded(
                  child: _KanbanPreviewColumn(accent: columnAccents[i]),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _KanbanPreviewColumn extends StatelessWidget {
  const _KanbanPreviewColumn({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(height: 2, color: accent),
        const SizedBox(height: 3),
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: CustomColors.foreground,
              borderRadius: BorderRadius.circular(2),
              border: Border(
                left: BorderSide(color: accent, width: 2),
              ),
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ],
    );
  }
}

class _CheckPreviewLine extends StatelessWidget {
  const _CheckPreviewLine({required this.widthFactor});

  final double widthFactor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border.fromBorderSide(
              BorderSide(color: CustomColors.text.withValues(alpha: 0.25)),
            ),
            borderRadius: const BorderRadius.all(Radius.circular(1)),
          ),
          child: const SizedBox(width: 5, height: 5),
        ),
        const SizedBox(width: 3),
        Expanded(
          child: SizedBox(
            height: 3,
            child: _PreviewLine(widthFactor: widthFactor),
          ),
        ),
      ],
    );
  }
}

class _ColorPreview extends StatelessWidget {
  const _ColorPreview();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: BoardItemWidget.borderColor),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(5)),
        child: SizedBox(
          width: 36,
          height: 44,
          child: Column(
            children: [
              const Expanded(
                flex: 3,
                child: ColoredBox(color: Color(0xFF75A4BE)),
              ),
              Expanded(
                flex: 1,
                child: ColoredBox(color: CustomColors.cardSurface),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CalendarPreview extends StatelessWidget {
  const _CalendarPreview();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CustomColors.cardSurface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: BoardItemWidget.borderColor),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: SizedBox(
        width: 36,
        height: 40,
        child: Icon(
          Icons.calendar_month_outlined,
          size: 22,
          color: CustomColors.signature,
        ),
      ),
    );
  }
}

class _VoicePreview extends StatelessWidget {
  const _VoicePreview();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CustomColors.cardSurface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: BoardItemWidget.borderColor),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: SizedBox(
        width: 36,
        height: 40,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
          child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: CustomColors.signature,
                  shape: BoxShape.circle,
                ),
                child: SizedBox(
                  width: 10,
                  height: 10,
                  child: Icon(
                    Icons.play_arrow,
                    size: 7,
                    color: CustomColors.background,
                  ),
                ),
              ),
              const SizedBox(width: 3),
              const Expanded(child: _VoiceWavePreview(compact: true)),
            ],
          ),
        ),
      ),
    );
  }
}

class _VoiceWavePreview extends StatelessWidget {
  const _VoiceWavePreview({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    const heights = [0.35, 0.55, 0.4, 0.7, 0.5, 0.85, 0.45, 0.6];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (var i = 0; i < heights.length; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 0.5 : 1),
              child: FractionallySizedBox(
                heightFactor: heights[i],
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: i < 4
                        ? CustomColors.signature
                        : CustomColors.textDimmed,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ImagePreview extends StatelessWidget {
  const _ImagePreview();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CustomColors.cardSurface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: BoardItemWidget.borderColor),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: SizedBox(
        width: 36,
        height: 40,
        child: Icon(
          Icons.image_outlined,
          size: 22,
          color: CustomColors.signature,
        ),
      ),
    );
  }
}

class _VideoPreview extends StatelessWidget {
  const _VideoPreview();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CustomColors.cardSurface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: BoardItemWidget.borderColor),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: SizedBox(
        width: 36,
        height: 40,
        child: Icon(
          Icons.videocam_outlined,
          size: 22,
          color: CustomColors.signature,
        ),
      ),
    );
  }
}

class _EmbedPreview extends StatelessWidget {
  const _EmbedPreview();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CustomColors.cardSurface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: BoardItemWidget.borderColor),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: SizedBox(
        width: 36,
        height: 40,
        child: Icon(
          Icons.language,
          size: 22,
          color: CustomColors.signature,
        ),
      ),
    );
  }
}

class _MapPreview extends StatelessWidget {
  const _MapPreview();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CustomColors.cardSurface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: BoardItemWidget.borderColor),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: SizedBox(
        width: 36,
        height: 40,
        child: Icon(
          Icons.map_outlined,
          size: 22,
          color: CustomColors.signature,
        ),
      ),
    );
  }
}

class _FilePreview extends StatelessWidget {
  const _FilePreview();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CustomColors.cardSurface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: BoardItemWidget.borderColor),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: SizedBox(
        width: 36,
        height: 40,
        child: Icon(
          Icons.insert_drive_file_outlined,
          size: 22,
          color: CustomColors.signature,
        ),
      ),
    );
  }
}

class _BoardPreview extends StatelessWidget {
  const _BoardPreview();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CustomColors.cardSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: BoardItemWidget.borderColor),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: SizedBox(
        width: 36,
        height: 36,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: CustomColors.background,
              borderRadius: const BorderRadius.all(Radius.circular(5)),
            ),
            child: Icon(
              Icons.dashboard_outlined,
              size: 16,
              color: CustomColors.signature,
            ),
          ),
        ),
      ),
    );
  }
}
