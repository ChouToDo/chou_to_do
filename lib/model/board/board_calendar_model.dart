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

import 'package:chou_to_do_core/model/board/board_item_model.dart';

class BoardCalendarEvent {
  BoardCalendarEvent({
    required this.id,
    required this.year,
    required this.month,
    required this.day,
    required this.title,
    required this.colorValue,
  });

  final String id;
  final int year;
  final int month;
  final int day;
  String title;
  int colorValue;

  Color get color => Color(colorValue);

  DateTime get date => DateTime(year, month, day);
}

class BoardCalendarModel extends BoardItemModel {
  BoardCalendarModel({
    required super.id,
    required super.position,
    required super.size,
    required this.year,
    required this.month,
    List<BoardCalendarEvent>? events,
    super.zIndex,
  }) : events = events ?? [] {
    syncRangeStart();
  }

  int year;
  int month;
  late int rangeStartYear;
  late int rangeStartMonth;
  late int rangeStartDay;
  final List<BoardCalendarEvent> events;

  static const int stripLength = 35;
  static const int gridWeeks = 5;

  void syncRangeStart() {
    final firstOfMonth = DateTime(year, month, 1);
    final leading = (firstOfMonth.weekday - DateTime.monday) % 7;
    final monday = DateTime(
      firstOfMonth.year,
      firstOfMonth.month,
      firstOfMonth.day - leading,
    );
    rangeStartYear = monday.year;
    rangeStartMonth = monday.month;
    rangeStartDay = monday.day;
  }

  DateTime get rangeStart =>
      DateTime(rangeStartYear, rangeStartMonth, rangeStartDay);

  DateTime stripDate(int index) => DateTime(
        rangeStartYear,
        rangeStartMonth,
        rangeStartDay + index,
      );

  DateTime get rangeEnd => stripDate(stripLength - 1);

  bool isInDisplayedMonth(DateTime date) =>
      date.year == year && date.month == month;

  List<BoardCalendarEvent> eventsOn(int year, int month, int day) {
    return events
        .where((e) => e.year == year && e.month == month && e.day == day)
        .toList(growable: false);
  }

  BoardCalendarEvent? firstEventOn(int year, int month, int day) {
    final list = eventsOn(year, month, day);
    return list.isEmpty ? null : list.first;
  }

  int eventCountOn(int year, int month, int day) =>
      eventsOn(year, month, day).length;

  List<BoardCalendarEvent> eventsInStrip() {
    final start = rangeStart;
    final end = rangeEnd;
    final inStrip = events.where((e) {
      final d = e.date;
      return !d.isBefore(start) && !d.isAfter(end);
    }).toList()
      ..sort((a, b) {
        final cmp = a.date.compareTo(b.date);
        if (cmp != 0) return cmp;
        return a.id.compareTo(b.id);
      });
    return inStrip;
  }

  bool containsDate(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    return !d.isBefore(rangeStart) && !d.isAfter(rangeEnd);
  }
}
