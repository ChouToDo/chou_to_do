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

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:chou_to_do_core/model/board/board_calendar_model.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';

class BoardCalendarWidget extends BoardItemWidget<BoardCalendarModel> {
  const BoardCalendarWidget({
    super.key,
    required BoardCalendarModel calendar,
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
    super.onEditingChanged,
    required this.onShiftMonth,
    required this.onAddEvent,
    required this.onUpdateEvent,
    required this.onRemoveEvent,
    required this.onFitSize,
    this.today,
    super.isBoardSelected,
    super.onSelectionTap,
  }) : super(item: calendar);

  BoardCalendarModel get calendar => item;

  final ValueChanged<int> onShiftMonth;
  final BoardCalendarEvent? Function(
    int year,
    int month,
    int day,
    String title,
  ) onAddEvent;
  final void Function(String eventId, String title) onUpdateEvent;
  final ValueChanged<String> onRemoveEvent;
  final VoidCallback onFitSize;
  final DateTime? today;

  @override
  BoardItemWidgetState<BoardCalendarModel, BoardCalendarWidget> createState() =>
      _BoardCalendarWidgetState();
}

class _BoardCalendarWidgetState
    extends BoardItemWidgetState<BoardCalendarModel, BoardCalendarWidget> {
  static Color get _ink => CustomColors.text;
  static Color get _muted => CustomColors.textDimmed;
  static Color get _accent => CustomColors.signature;
  static const String _addLabel = 'Add event';

  static const List<String> _weekdayLabels = [
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
    'S',
  ];

  static const List<String> _filterTabs = ['All', 'Sprints', 'Deadlines'];

  bool _selected = false;
  int _activeFilterIndex = 0;
  DateTime? _selectedDay;
  String? _editingEventId;
  bool _addingEvent = false;
  final TextEditingController _addController = TextEditingController();
  final TextEditingController _editController = TextEditingController();
  final GlobalKey _bodyColumnKey = GlobalKey();
  final GlobalKey _stripGridKey = GlobalKey();
  late final FocusNode _addFocus;
  late final FocusNode _editFocus;
  bool _measureScheduled = false;

  @override
  bool get isSelected => _selected || _addingEvent || _editingEventId != null;

  @override
  bool get blockPointerWhenSelected => _addingEvent || _editingEventId != null;

  @override
  void initState() {
    super.initState();
    _addFocus = FocusNode();
    _editFocus = FocusNode();
    _addFocus.addListener(_onAddFocusChange);
    _editFocus.addListener(_onEditFocusChange);
    _initSelectedDay();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scheduleMeasure());
  }

  void _initSelectedDay() {
    final today = widget.today ?? DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    if (widget.calendar.containsDate(todayDate)) {
      _selectedDay = todayDate;
    } else {
      _selectedDay = DateTime(
        widget.calendar.year,
        widget.calendar.month,
        1,
      );
    }
  }

  @override
  void reassemble() {
    super.reassemble();
    _scheduleMeasure();
  }

  @override
  void didUpdateWidget(covariant BoardCalendarWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.calendar.id != widget.calendar.id) {
      _initSelectedDay();
    }
    final selected = _selectedDay;
    if (selected != null && !widget.calendar.containsDate(selected)) {
      _selectedDay = DateTime(
        widget.calendar.year,
        widget.calendar.month,
        1,
      );
    }
    if (oldWidget.calendar.year != widget.calendar.year ||
        oldWidget.calendar.month != widget.calendar.month) {
      widget.onFitSize();
    }
  }

  @override
  void dispose() {
    _addFocus.removeListener(_onAddFocusChange);
    _editFocus.removeListener(_onEditFocusChange);
    _addController.dispose();
    _editController.dispose();
    _addFocus.dispose();
    _editFocus.dispose();
    super.dispose();
  }

  void _onAddFocusChange() {
    if (!_addFocus.hasFocus && _addingEvent) {
      _stopAdding();
    }
  }

  void _onEditFocusChange() {
    if (!_editFocus.hasFocus && _editingEventId != null) {
      _stopEditingEvent();
    }
  }

  void _setSelected(bool value) {
    if (_selected == value) return;
    setState(() => _selected = value);
    if (value) {
      widget.onEditingChanged?.call(true);
    } else if (!_addingEvent && _editingEventId == null) {
      widget.onEditingChanged?.call(false);
    }
  }

  void _scheduleMeasure() {
    if (_measureScheduled) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      _measureAndGrow();
    });
  }

  void _measureAndGrow() {
    if (!mounted) return;
    widget.onFitSize();
  }

  DateTime _targetDayForAdd() {
    final selected = _selectedDay;
    if (selected != null) return selected;
    final today = widget.today ?? DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    if (widget.calendar.containsDate(todayDate)) return todayDate;
    return DateTime(
      widget.calendar.year,
      widget.calendar.month,
      1,
    );
  }

  void _selectDay(DateTime date) {
    final next = DateTime(date.year, date.month, date.day);
    final dayChanged = _selectedDay != next;
    _selectedDay = next;
    if (!_selected) {
      _setSelected(true);
    } else if (dayChanged) {
      setState(() {});
    }
  }

  void _startAdding() {
    if (!allowsEditing) return;
    if (_addingEvent) return;
    setState(() {
      _addingEvent = true;
      _setSelected(true);
    });
    widget.onEditingChanged?.call(true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _addingEvent) _addFocus.requestFocus();
    });
  }

  void _stopAdding() {
    if (!_addingEvent) return;
    _addController.clear();
    setState(() => _addingEvent = false);
    if (!_selected && _editingEventId == null) {
      widget.onEditingChanged?.call(false);
    }
    _scheduleMeasure();
  }

  void _submitAdd() {
    final day = _targetDayForAdd();
    final added = widget.onAddEvent(
      day.year,
      day.month,
      day.day,
      _addController.text,
    );
    if (added == null) return;
    _addController.clear();
    widget.onFitSize();
    _scheduleMeasure();
    setState(() {});
  }

  void _startEditingEvent(String eventId, String title) {
    if (!allowsEditing) return;
    if (_editingEventId == eventId) return;
    _editController.text = title;
    setState(() {
      _editingEventId = eventId;
      _setSelected(true);
    });
    widget.onEditingChanged?.call(true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editingEventId == eventId) _editFocus.requestFocus();
    });
  }

  void _stopEditingEvent() {
    final id = _editingEventId;
    if (id == null) return;
    widget.onUpdateEvent(id, _editController.text);
    setState(() => _editingEventId = null);
    if (!_selected && !_addingEvent) {
      widget.onEditingChanged?.call(false);
    }
    _scheduleMeasure();
  }

  String _monthTitle(BoardCalendarModel cal) =>
      DateFormat('MMMM yyyy').format(DateTime(cal.year, cal.month));

  String _addRowLabel() {
    final day = _targetDayForAdd();
    return '$_addLabel · ${DateFormat('MMM d').format(day)}';
  }

  static const int _gridWeeks = BoardCalendarModel.gridWeeks;

  int? _dayIndexAtLocal(Offset local, Size cardSize) {
    final cardBox = context.findRenderObject() as RenderBox?;
    final gridBox =
        _stripGridKey.currentContext?.findRenderObject() as RenderBox?;
    if (cardBox != null &&
        gridBox != null &&
        cardBox.hasSize &&
        gridBox.hasSize &&
        gridBox.size.width > 0 &&
        gridBox.size.height > 0) {
      final global = cardBox.localToGlobal(local);
      final inGrid = gridBox.globalToLocal(global);
      if (inGrid.dx < 0 ||
          inGrid.dy < 0 ||
          inGrid.dx > gridBox.size.width ||
          inGrid.dy > gridBox.size.height) {
        return null;
      }
      final col = (inGrid.dx / (gridBox.size.width / 7)).floor().clamp(0, 6);
      final row = (inGrid.dy / (gridBox.size.height / _gridWeeks))
          .floor()
          .clamp(0, _gridWeeks - 1);
      return row * 7 + col;
    }

    final u = BoardGeometryModel.fit(cardSize.width / 18.6667, 13.5, 46.0);
    final padding = u * 0.85;
    final boxPadX = u * 0.35;
    final stripTop = padding + u * (1.75 + 0.55 + 1.85 + 0.55 + 0.35 + 1.20);
    final stripRowH = u * 1.68;
    final stripHeight = stripRowH * _gridWeeks;
    if (local.dy < stripTop || local.dy > stripTop + stripHeight) return null;
    final left = padding + boxPadX;
    final right = cardSize.width - padding - boxPadX;
    if (local.dx < left || local.dx > right) return null;
    final cellW = (right - left) / 7;
    final col = ((local.dx - left) / cellW).floor();
    final row = ((local.dy - stripTop) / stripRowH).floor();
    if (col < 0 || col > 6 || row < 0 || row >= _gridWeeks) return null;
    return row * 7 + col;
  }

  @override
  void onContentTapAt(Offset local) {
    final index = _dayIndexAtLocal(local, widget.item.size);
    if (index != null) {
      if (_selected && !_addingEvent && _editingEventId == null) {
        _selectDay(widget.calendar.stripDate(index));
      } else if (!_selected) {
        _selectDay(widget.calendar.stripDate(index));
      }
      return;
    }
    _setSelected(true);
  }

  @override
  void onTapOutside(PointerDownEvent event) {
    if (_addingEvent) {
      _stopAdding();
    }
    if (_editingEventId != null) {
      _stopEditingEvent();
    }
    if (_selected) {
      _setSelected(false);
    }
  }

  @override
  Widget buildContent(
    BuildContext context,
    double cardWidth,
    double cardHeight,
  ) {
    final u = BoardGeometryModel.fit(cardWidth / 18.6667, 13.5, 46.0);
    final padding = u * 0.85;
    final boxPadX = u * 0.35;
    final boxPadY = u * 0.35;
    final cal = widget.calendar;
    final title = _monthTitle(cal);
    final today = widget.today ?? DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final selectedDay = _selectedDay;

    final headerStyle = TextStyle(
      fontSize: u * 1.04,
      fontWeight: FontWeight.w700,
      color: _ink,
      letterSpacing: -0.2,
    );
    final filterStyle = TextStyle(
      fontFamily: 'monospace',
      fontSize: u * 0.72,
      fontWeight: FontWeight.w500,
      color: _muted,
      letterSpacing: 0.2,
    );
    final weekdayStyle = TextStyle(
      fontFamily: 'monospace',
      fontSize: u * 0.68,
      fontWeight: FontWeight.w600,
      color: _muted.withValues(alpha: 0.78),
    );
    final dayStyle = TextStyle(
      fontFamily: 'monospace',
      fontSize: u * 0.74,
      fontWeight: FontWeight.w600,
      color: _ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final eventTitleStyle = TextStyle(
      fontSize: u * 0.88,
      fontWeight: FontWeight.w600,
      color: _ink,
    );
    final eventMetaStyle = TextStyle(
      fontFamily: 'monospace',
      fontSize: u * 0.70,
      color: _muted,
      letterSpacing: 0.2,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final hintStyle = TextStyle(
      fontFamily: 'monospace',
      fontSize: u * 0.74,
      fontWeight: FontWeight.w500,
      color: _ink.withValues(alpha: 0.78),
      letterSpacing: 0.2,
    );

    final innerW = (cardWidth - padding * 2).clamp(60.0, double.infinity);
    final gridInnerW =
        (innerW - boxPadX * 2 - 2.0).clamp(42.0, double.infinity);
    final headerH = u * 1.75;
    final filterH = u * 1.85;
    final weekdayH = u * 1.20;
    final stripRowH = u * 1.68;
    final cellW = gridInnerW / 7;
    final stripEvents = cal.eventsInStrip();

    final recessedBg = CustomColors.background.withValues(alpha: 0.65);
    final recessedBorder = CustomColors.text.withValues(alpha: 0.05);
    final cardSurfaceBg = CustomColors.text.withValues(alpha: 0.045);
    final cardSurfaceBorder = CustomColors.text.withValues(alpha: 0.06);

    Widget buildDayCell(int index) {
      final date = cal.stripDate(index);
      final inMonth = cal.isInDisplayedMonth(date);
      final isSelected = selectedDay != null &&
          date.year == selectedDay.year &&
          date.month == selectedDay.month &&
          date.day == selectedDay.day;
      final isToday =
          date.year == todayDate.year &&
          date.month == todayDate.month &&
          date.day == todayDate.day;
      final first = cal.firstEventOn(date.year, date.month, date.day);
      final eventColor = first?.color;
      final pillW = cellW * 0.84;
      final pillH = stripRowH * 0.78;

      Color? fill;
      Color textColor = inMonth ? _ink : _muted.withValues(alpha: 0.42);
      Border? border;
      if (eventColor != null) {
        fill = eventColor.withValues(alpha: 0.28);
        textColor = Colors.white;
        if (isSelected) {
          border = Border.all(color: _accent, width: 1.5);
        }
      } else if (isSelected || isToday) {
        fill = _accent.withValues(alpha: isSelected ? 0.16 : 0.08);
        border = Border.all(
          color: _accent.withValues(alpha: isSelected ? 0.85 : 0.45),
          width: isSelected ? 1.5 : 1.0,
        );
      }

      final dotSize = u * 0.26;
      Widget cell = SizedBox(
        key: ValueKey(
          'calendar-day-${cal.id}-$index-'
          '${date.year}-${date.month}-${date.day}',
        ),
        height: stripRowH,
        child: Center(
          child: SizedBox(
            width: pillW,
            height: pillH,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: fill,
                      borderRadius: BorderRadius.circular(pillH * 0.26),
                      border: border,
                    ),
                    child: Center(
                      child: Text(
                        date.day.toString().padLeft(2, '0'),
                        style: dayStyle.copyWith(
                          color: textColor,
                          fontWeight:
                              inMonth ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ),
                  ),
                ),
                if (eventColor != null)
                  Positioned(
                    bottom: pillH * 0.05,
                    child: Container(
                      width: dotSize,
                      height: dotSize,
                      decoration: BoxDecoration(
                        color: eventColor,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: eventColor.withValues(alpha: 0.55),
                            blurRadius: dotSize * 1.2,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      if ((widget.isBoardSelected || _selected) &&
          !_addingEvent &&
          _editingEventId == null) {
        cell = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _selectDay(date),
          child: cell,
        );
      }
      return Expanded(child: cell);
    }

    return Padding(
      key: ValueKey('calendar-body-${cal.id}'),
      padding: EdgeInsets.all(padding),
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          key: _bodyColumnKey,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header row: 6-dot grip + bold title on left, month chevrons on right
            SizedBox(
              height: headerH,
              child: Row(
                children: [
                  Icon(
                    Icons.drag_indicator,
                    size: u * 1.10,
                    color: _muted.withValues(alpha: 0.72),
                  ),
                  SizedBox(width: u * 0.30),
                  Expanded(
                    child: Text(
                      title,
                      key: ValueKey('calendar-title-${cal.id}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: headerStyle,
                    ),
                  ),
                  IconButton(
                    key: ValueKey('calendar-prev-${cal.id}'),
                    onPressed:
                        allowsEditing ? () => widget.onShiftMonth(-1) : null,
                    icon: Icon(Icons.chevron_left_rounded, color: _muted),
                    padding: EdgeInsets.zero,
                    constraints: BoxConstraints(
                      minWidth: u * 1.5,
                      minHeight: u * 1.5,
                    ),
                    iconSize: u * 1.25,
                  ),
                  IconButton(
                    key: ValueKey('calendar-next-${cal.id}'),
                    onPressed:
                        allowsEditing ? () => widget.onShiftMonth(1) : null,
                    icon: Icon(Icons.chevron_right_rounded, color: _muted),
                    padding: EdgeInsets.zero,
                    constraints: BoxConstraints(
                      minWidth: u * 1.5,
                      minHeight: u * 1.5,
                    ),
                    iconSize: u * 1.25,
                  ),
                ],
              ),
            ),
            SizedBox(height: u * 0.55),
            // Segmented filter bar: All | Sprints | Deadlines
            Container(
              height: filterH,
              padding: EdgeInsets.all(u * 0.16),
              decoration: BoxDecoration(
                color: recessedBg,
                borderRadius: BorderRadius.circular(u * 0.50),
                border: Border.all(color: recessedBorder, width: 1),
              ),
              child: Row(
                children: [
                  for (var i = 0; i < _filterTabs.length; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => _activeFilterIndex = i),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _activeFilterIndex == i
                                ? CustomColors.text.withValues(alpha: 0.11)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(u * 0.38),
                          ),
                          child: Text(
                            _filterTabs[i],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: filterStyle.copyWith(
                              color: _activeFilterIndex == i ? _ink : _muted,
                              fontWeight: _activeFilterIndex == i
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(height: u * 0.55),
            // Recessed calendar strip box
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: boxPadX,
                vertical: boxPadY,
              ),
              decoration: BoxDecoration(
                color: recessedBg,
                borderRadius: BorderRadius.circular(u * 0.65),
                border: Border.all(color: recessedBorder, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: weekdayH,
                    child: Row(
                      children: [
                        for (final label in _weekdayLabels)
                          Expanded(
                            child: Center(
                              child: Text(label, style: weekdayStyle),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Column(
                    key: _stripGridKey,
                    children: [
                      for (var row = 0; row < _gridWeeks; row++)
                        SizedBox(
                          height: stripRowH,
                          child: Row(
                            children: [
                              for (var col = 0; col < 7; col++)
                                buildDayCell(row * 7 + col),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(height: u * 0.65),
            // Event cards list
            for (final event in stripEvents)
              Padding(
                key: ValueKey('calendar-event-${event.id}'),
                padding: EdgeInsets.only(bottom: u * 0.45),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: u * 0.72,
                    vertical: u * 0.52,
                  ),
                  decoration: BoxDecoration(
                    color: cardSurfaceBg,
                    borderRadius: BorderRadius.circular(u * 0.62),
                    border: Border.all(color: cardSurfaceBorder, width: 1),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: u * 0.50,
                        height: u * 0.50,
                        decoration: BoxDecoration(
                          color: event.color,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: event.color.withValues(alpha: 0.45),
                              blurRadius: u * 0.35,
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: u * 0.60),
                      Expanded(
                        child: _editingEventId == event.id
                            ? TextField(
                                controller: _editController,
                                focusNode: _editFocus,
                                groupId: tapRegionGroupId,
                                style: eventTitleStyle,
                                decoration: InputDecoration(
                                  isCollapsed: true,
                                  border: InputBorder.none,
                                  hintText: 'Event title',
                                  hintStyle: hintStyle,
                                ),
                                onSubmitted: (_) => _stopEditingEvent(),
                              )
                            : GestureDetector(
                                onTap: isDragging
                                    ? null
                                    : () => _startEditingEvent(
                                          event.id,
                                          event.title,
                                        ),
                                behavior: HitTestBehavior.opaque,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      event.title,
                                      style: eventTitleStyle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    SizedBox(height: u * 0.14),
                                    Row(
                                      children: [
                                        Text(
                                          DateFormat('MMM d')
                                              .format(event.date),
                                          style: eventMetaStyle,
                                        ),
                                        Flexible(
                                          child: Text(
                                            '  •  Milestone',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: eventMetaStyle.copyWith(
                                              color: _muted.withValues(
                                                alpha: 0.7,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                      ),
                      SizedBox(width: u * 0.40),
                      if (allowsEditing) Container(
                        height: u * 1.35,
                        padding: EdgeInsets.symmetric(horizontal: u * 0.35),
                        decoration: BoxDecoration(
                          color: event.color.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(u * 0.30),
                        ),
                        child: IconButton(
                          tooltip: 'Delete',
                          padding: EdgeInsets.zero,
                          constraints: BoxConstraints(
                            minWidth: u * 1.3,
                            minHeight: u * 1.3,
                          ),
                          iconSize: u * 0.85,
                          onPressed: () {
                            widget.onRemoveEvent(event.id);
                            widget.onFitSize();
                            _scheduleMeasure();
                          },
                          icon: Icon(
                            Icons.close_rounded,
                            color: _ink.withValues(alpha: 0.72),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            // Full-width "+ Add Event" button bar
            if (allowsEditing) Container(
              height: u * 2.15,
              padding: EdgeInsets.symmetric(horizontal: u * 0.65),
              decoration: BoxDecoration(
                color: CustomColors.text.withValues(alpha: 0.055),
                borderRadius: BorderRadius.circular(u * 0.52),
                border: Border.all(
                  color: CustomColors.text.withValues(alpha: 0.07),
                  width: 1,
                ),
              ),
              alignment:
                  _addingEvent ? Alignment.centerLeft : Alignment.center,
              child: _addingEvent
                  ? SizedBox(
                      width: double.infinity,
                      child: TextField(
                        key: const Key('calendar-event-field'),
                        controller: _addController,
                        focusNode: _addFocus,
                        groupId: tapRegionGroupId,
                        style: eventTitleStyle,
                        textAlign: TextAlign.start,
                        decoration: InputDecoration(
                          isCollapsed: true,
                          border: InputBorder.none,
                          hintText: 'Event title',
                          hintStyle: hintStyle,
                        ),
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _submitAdd(),
                      ),
                    )
                  : GestureDetector(
                      key: ValueKey('calendar-add-${cal.id}'),
                      onTap: isDragging ? null : _startAdding,
                      behavior: HitTestBehavior.opaque,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_rounded,
                            size: u * 1.05,
                            color: _ink.withValues(alpha: 0.78),
                          ),
                          SizedBox(width: u * 0.32),
                          Flexible(
                            child: Text(
                              _addRowLabel(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: hintStyle,
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
