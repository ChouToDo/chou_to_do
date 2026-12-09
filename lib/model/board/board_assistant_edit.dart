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

enum BoardAssistantWidgetType {
  header,
  note,
  task,
  kanban,
  calendar,
  color,
  map,
  embed,
  board,
  image,
  voice,
  file,
  video,
}

enum BoardAssistantLayoutHint { row, column, grid }

class BoardAssistantKanbanColumnCreate {
  const BoardAssistantKanbanColumnCreate({
    required this.title,
    this.cards = const [],
  });

  final String title;
  final List<String> cards;
}

class BoardAssistantCalendarEventCreate {
  const BoardAssistantCalendarEventCreate({
    required this.year,
    required this.month,
    required this.day,
    required this.title,
  });

  final int year;
  final int month;
  final int day;
  final String title;
}

class BoardAssistantCreate {
  const BoardAssistantCreate({
    required this.type,
    this.id,
    this.text = '',
    this.title = '',
    this.description = '',
    this.items = const [],
    this.columns = const [],
    this.year,
    this.month,
    this.events = const [],
    this.prompt = '',
    this.imagePath = '',
    this.sourceAspectRatio,
    this.pixelWidth,
    this.pixelHeight,
    this.url = '',
    this.latitude,
    this.longitude,
    this.zoom,
    this.label = '',
    this.colorValue,
    this.groupName = '',
    this.groupColorValue,
  });

  final BoardAssistantWidgetType type;
  final String? id;
  final String text;
  final String title;
  final String description;
  final List<String> items;
  final List<BoardAssistantKanbanColumnCreate> columns;
  final int? year;
  final int? month;
  final List<BoardAssistantCalendarEventCreate> events;
  final String prompt;
  final String imagePath;
  final double? sourceAspectRatio;
  final int? pixelWidth;
  final int? pixelHeight;
  final String url;
  final double? latitude;
  final double? longitude;
  final double? zoom;
  final String label;
  final int? colorValue;
  final String groupName;
  final int? groupColorValue;

  BoardAssistantCreate copyWith({
    String? id,
    String? imagePath,
    double? sourceAspectRatio,
    int? pixelWidth,
    int? pixelHeight,
  }) {
    return BoardAssistantCreate(
      type: type,
      id: id ?? this.id,
      text: text,
      title: title,
      description: description,
      items: items,
      columns: columns,
      year: year,
      month: month,
      events: events,
      prompt: prompt,
      imagePath: imagePath ?? this.imagePath,
      sourceAspectRatio: sourceAspectRatio ?? this.sourceAspectRatio,
      pixelWidth: pixelWidth ?? this.pixelWidth,
      pixelHeight: pixelHeight ?? this.pixelHeight,
      url: url,
      latitude: latitude,
      longitude: longitude,
      zoom: zoom,
      label: label,
      colorValue: colorValue,
      groupName: groupName,
      groupColorValue: groupColorValue,
    );
  }
}

class BoardAssistantKanbanColumnSort {
  const BoardAssistantKanbanColumnSort({
    required this.columnId,
    required this.cardIds,
  });

  final String columnId;
  final List<String> cardIds;
}

class BoardAssistantContentSort {
  const BoardAssistantContentSort({
    required this.id,
    this.taskItemIds,
    this.kanbanColumns,
  });

  final String id;
  final List<String>? taskItemIds;
  final List<BoardAssistantKanbanColumnSort>? kanbanColumns;
}

class BoardAssistantTaskItemUpdate {
  const BoardAssistantTaskItemUpdate({
    this.id,
    this.text,
    this.done,
    this.remove = false,
  });

  final String? id;
  final String? text;
  final bool? done;
  final bool remove;
}

class BoardAssistantKanbanCardUpdate {
  const BoardAssistantKanbanCardUpdate({
    this.id,
    this.title,
    this.remove = false,
  });

  final String? id;
  final String? title;
  final bool remove;
}

class BoardAssistantKanbanColumnUpdate {
  const BoardAssistantKanbanColumnUpdate({
    this.id,
    this.title,
    this.remove = false,
    this.cards = const [],
  });

  final String? id;
  final String? title;
  final bool remove;
  final List<BoardAssistantKanbanCardUpdate> cards;
}

class BoardAssistantCalendarEventUpdate {
  const BoardAssistantCalendarEventUpdate({
    this.id,
    this.year,
    this.month,
    this.day,
    this.title,
    this.remove = false,
  });

  final String? id;
  final int? year;
  final int? month;
  final int? day;
  final String? title;
  final bool remove;
}

class BoardAssistantUpdate {
  const BoardAssistantUpdate({
    required this.id,
    this.text,
    this.title,
    this.description,
    this.label,
    this.colorValue,
    this.url,
    this.latitude,
    this.longitude,
    this.zoom,
    this.year,
    this.month,
    this.prompt,
    this.imagePath,
    this.sourceAspectRatio,
    this.pixelWidth,
    this.pixelHeight,
    this.items,
    this.columns,
    this.events,
    this.groupName,
    this.groupColorValue,
  });

  final String id;
  final String? text;
  final String? title;
  final String? description;
  final String? label;
  final int? colorValue;
  final String? url;
  final double? latitude;
  final double? longitude;
  final double? zoom;
  final int? year;
  final int? month;
  final String? prompt;
  final String? imagePath;
  final double? sourceAspectRatio;
  final int? pixelWidth;
  final int? pixelHeight;
  final List<BoardAssistantTaskItemUpdate>? items;
  final List<BoardAssistantKanbanColumnUpdate>? columns;
  final List<BoardAssistantCalendarEventUpdate>? events;
  final String? groupName;
  final int? groupColorValue;

  BoardAssistantUpdate copyWith({
    String? imagePath,
    double? sourceAspectRatio,
    int? pixelWidth,
    int? pixelHeight,
  }) {
    return BoardAssistantUpdate(
      id: id,
      text: text,
      title: title,
      description: description,
      label: label,
      colorValue: colorValue,
      url: url,
      latitude: latitude,
      longitude: longitude,
      zoom: zoom,
      year: year,
      month: month,
      prompt: prompt,
      imagePath: imagePath ?? this.imagePath,
      sourceAspectRatio: sourceAspectRatio ?? this.sourceAspectRatio,
      pixelWidth: pixelWidth ?? this.pixelWidth,
      pixelHeight: pixelHeight ?? this.pixelHeight,
      items: items,
      columns: columns,
      events: events,
      groupName: groupName,
      groupColorValue: groupColorValue,
    );
  }
}

/// Parsed board mutation. Coordinates are filled in by [ControllerBoard].
class BoardAssistantEdit {
  const BoardAssistantEdit({
    this.layout = BoardAssistantLayoutHint.row,
    this.creates = const [],
    this.updates = const [],
    this.moveIds = const [],
    this.deleteIds = const [],
    this.contentSorts = const [],
  });

  final BoardAssistantLayoutHint layout;
  final List<BoardAssistantCreate> creates;
  final List<BoardAssistantUpdate> updates;
  final List<String> moveIds;
  final List<String> deleteIds;
  final List<BoardAssistantContentSort> contentSorts;

  bool get isEmpty =>
      creates.isEmpty &&
      updates.isEmpty &&
      moveIds.isEmpty &&
      deleteIds.isEmpty &&
      contentSorts.isEmpty;

  int get unresolvedImagePromptCount {
    var count = 0;
    for (final create in creates) {
      if (create.type == BoardAssistantWidgetType.image &&
          create.prompt.trim().isNotEmpty &&
          create.imagePath.isEmpty) {
        count++;
      }
    }
    for (final update in updates) {
      final prompt = update.prompt?.trim() ?? '';
      if (prompt.isNotEmpty &&
          (update.imagePath == null || update.imagePath!.isEmpty)) {
        count++;
      }
    }
    return count;
  }
}
