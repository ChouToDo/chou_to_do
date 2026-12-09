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

class BoardKanbanColumn {
  BoardKanbanColumn({
    required this.id,
    required this.title,
    required this.colorValue,
    required this.sortIndex,
    this.wipLimit,
  });

  final String id;
  String title;
  int colorValue;
  int? wipLimit;
  int sortIndex;

  Color get color => Color(colorValue);
}

class BoardKanbanCard {
  BoardKanbanCard({
    required this.id,
    required this.columnId,
    required this.title,
    required this.sortIndex,
    this.subtitle = '',
    this.assignee = '',
    this.dueDate,
    this.accentColorValue = BoardKanbanModel.defaultCardAccent,
  });

  final String id;
  String columnId;
  String title;
  String subtitle;
  String assignee;
  DateTime? dueDate;
  int accentColorValue;
  int sortIndex;

  Color get accent => Color(accentColorValue);
}

class BoardKanbanModel extends BoardItemModel {
  BoardKanbanModel({
    required super.id,
    required super.position,
    required super.size,
    List<BoardKanbanColumn>? columns,
    List<BoardKanbanCard>? cards,
    super.zIndex,
  })  : columns = columns ?? [],
        cards = cards ?? [];

  final List<BoardKanbanColumn> columns;
  final List<BoardKanbanCard> cards;

  static const int defaultCardAccent = 0xFF4CD7F6;

  static const List<int> cardAccentPalette = [
    0xFF4CD7F6,
    0xFF6E55E0,
    0xFFF59E0B,
    0xFF22C55E,
  ];

  List<BoardKanbanColumn> get columnsSorted {
    final list = List<BoardKanbanColumn>.from(columns)
      ..sort((a, b) => a.sortIndex.compareTo(b.sortIndex));
    return list;
  }

  List<BoardKanbanCard> cardsInColumn(String columnId) {
    final list =
        cards.where((c) => c.columnId == columnId).toList(growable: false)
          ..sort((a, b) => a.sortIndex.compareTo(b.sortIndex));
    return list;
  }

  int cardCountInColumn(String columnId) =>
      cards.where((c) => c.columnId == columnId).length;
}
