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

import 'dart:convert';

import 'package:chou_to_do_core/model/board/board_assistant_edit.dart';

class BoardAssistantProposal {
  const BoardAssistantProposal({
    required this.reply,
    required this.edit,
  });

  final String reply;
  final BoardAssistantEdit edit;

  bool get hasEdits => !edit.isEmpty;
}

BoardAssistantProposal parseBoardAssistantResponse(String raw) {
  final decoded = jsonDecode(_extractJsonObject(raw));
  if (decoded is! Map) {
    throw const FormatException('Assistant response was not a JSON object.');
  }
  final map = Map<String, dynamic>.from(decoded);
  final reply = _string(map['reply']) ?? '';
  final creates = <BoardAssistantCreate>[];
  final rawCreates = map['creates'];
  if (rawCreates is List) {
    for (final entry in rawCreates) {
      if (entry is! Map) continue;
      final create = _parseCreate(Map<String, dynamic>.from(entry));
      if (create != null) creates.add(create);
    }
  }
  final updates = <BoardAssistantUpdate>[];
  final rawUpdates = map['updates'];
  if (rawUpdates is List) {
    for (final entry in rawUpdates) {
      if (entry is! Map) continue;
      final update = _parseUpdate(Map<String, dynamic>.from(entry));
      if (update != null) updates.add(update);
    }
  }
  final moveIds = <String>[];
  final rawMoves = map['moves'];
  if (rawMoves is List) {
    for (final entry in rawMoves) {
      final id = entry?.toString().trim() ?? '';
      if (id.isNotEmpty) moveIds.add(id);
    }
  }
  final deleteIds = <String>[];
  final rawDeletes = map['deletes'] ?? map['deleteIds'];
  if (rawDeletes is List) {
    for (final entry in rawDeletes) {
      final id = entry?.toString().trim() ?? '';
      if (id.isNotEmpty) deleteIds.add(id);
    }
  }
  final contentSorts = <BoardAssistantContentSort>[];
  final rawSorts = map['contentSorts'];
  if (rawSorts is List) {
    for (final entry in rawSorts) {
      if (entry is! Map) continue;
      final sort = _parseContentSort(Map<String, dynamic>.from(entry));
      if (sort != null) contentSorts.add(sort);
    }
  }
  return BoardAssistantProposal(
    reply: reply.trim().isEmpty ? 'Done.' : reply.trim(),
    edit: BoardAssistantEdit(
      layout: _parseLayout(map['layout']),
      creates: creates,
      updates: updates,
      moveIds: moveIds,
      deleteIds: deleteIds,
      contentSorts: contentSorts,
    ),
  );
}

String _extractJsonObject(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    throw const FormatException('Assistant returned an empty response.');
  }
  final fence = RegExp(r'```(?:json)?\s*([\s\S]*?)```', caseSensitive: false);
  final match = fence.firstMatch(trimmed);
  final body = (match != null ? match.group(1)! : trimmed).trim();
  final start = body.indexOf('{');
  final end = body.lastIndexOf('}');
  if (start < 0 || end <= start) {
    throw const FormatException('Assistant response had no JSON object.');
  }
  return body.substring(start, end + 1);
}

BoardAssistantLayoutHint _parseLayout(Object? value) {
  switch (value?.toString().trim().toLowerCase()) {
    case 'column':
      return BoardAssistantLayoutHint.column;
    case 'grid':
      return BoardAssistantLayoutHint.grid;
    default:
      return BoardAssistantLayoutHint.row;
  }
}

BoardAssistantCreate? _parseCreate(Map<String, dynamic> map) {
  final type = _parseWidgetType(map['type']);
  if (type == null) return null;
  return BoardAssistantCreate(
    type: type,
    id: _string(map['id'])?.trim(),
    text: _string(map['text']) ?? '',
    title: _string(map['title']) ?? '',
    description: _string(map['description']) ?? '',
    items: _stringList(map['items']),
    columns: _parseKanbanCreates(map['columns']),
    year: _int(map['year']),
    month: _int(map['month']),
    events: _parseEvents(map['events']),
    prompt: _string(map['prompt']) ?? '',
    imagePath: _string(map['imagePath']) ?? '',
    sourceAspectRatio: _double(map['sourceAspectRatio']),
    pixelWidth: _int(map['pixelWidth']),
    pixelHeight: _int(map['pixelHeight']),
    url: _string(map['url']) ?? '',
    latitude: _double(map['latitude']),
    longitude: _double(map['longitude']),
    zoom: _double(map['zoom']),
    label: _string(map['label']) ?? '',
    colorValue: _colorValue(map['color'] ?? map['colorValue']),
    groupName: _string(map['group'] ?? map['groupName']) ?? '',
    groupColorValue: _colorValue(map['groupColor'] ?? map['groupColorValue']),
  );
}

BoardAssistantUpdate? _parseUpdate(Map<String, dynamic> map) {
  final id = _string(map['id'])?.trim() ?? '';
  if (id.isEmpty) return null;
  final items = map.containsKey('items')
      ? _parseTaskItemUpdates(map['items'])
      : null;
  final columns = map.containsKey('columns')
      ? _parseKanbanColumnUpdates(map['columns'])
      : null;
  final events = map.containsKey('events')
      ? _parseCalendarEventUpdates(map['events'])
      : null;
  final update = BoardAssistantUpdate(
    id: id,
    text: _string(map['text']),
    title: _string(map['title']),
    description: _string(map['description']),
    label: _string(map['label']),
    colorValue: _colorValue(map['color'] ?? map['colorValue']),
    url: _string(map['url']),
    latitude: _double(map['latitude']),
    longitude: _double(map['longitude']),
    zoom: _double(map['zoom']),
    year: _int(map['year']),
    month: _int(map['month']),
    prompt: _string(map['prompt']),
    imagePath: _string(map['imagePath']),
    sourceAspectRatio: _double(map['sourceAspectRatio']),
    pixelWidth: _int(map['pixelWidth']),
    pixelHeight: _int(map['pixelHeight']),
    items: items,
    columns: columns,
    events: events,
    groupName: _string(map['group'] ?? map['groupName']),
    groupColorValue: _colorValue(map['groupColor'] ?? map['groupColorValue']),
  );
  if (!_updateHasPayload(update)) return null;
  return update;
}

bool _updateHasPayload(BoardAssistantUpdate update) {
  return update.text != null ||
      update.title != null ||
      update.description != null ||
      update.label != null ||
      update.colorValue != null ||
      update.url != null ||
      update.latitude != null ||
      update.longitude != null ||
      update.zoom != null ||
      update.year != null ||
      update.month != null ||
      (update.prompt != null && update.prompt!.trim().isNotEmpty) ||
      (update.imagePath != null && update.imagePath!.isNotEmpty) ||
      update.items != null ||
      update.columns != null ||
      update.events != null ||
      update.groupName != null ||
      update.groupColorValue != null;
}

BoardAssistantWidgetType? _parseWidgetType(Object? value) {
  switch (value?.toString().trim().toLowerCase()) {
    case 'header':
    case 'heading':
      return BoardAssistantWidgetType.header;
    case 'note':
      return BoardAssistantWidgetType.note;
    case 'task':
      return BoardAssistantWidgetType.task;
    case 'kanban':
      return BoardAssistantWidgetType.kanban;
    case 'calendar':
      return BoardAssistantWidgetType.calendar;
    case 'color':
      return BoardAssistantWidgetType.color;
    case 'map':
      return BoardAssistantWidgetType.map;
    case 'embed':
      return BoardAssistantWidgetType.embed;
    case 'board':
    case 'link':
      return BoardAssistantWidgetType.board;
    case 'image':
      return BoardAssistantWidgetType.image;
    case 'voice':
      return BoardAssistantWidgetType.voice;
    case 'file':
      return BoardAssistantWidgetType.file;
    case 'video':
      return BoardAssistantWidgetType.video;
    default:
      return null;
  }
}

List<BoardAssistantKanbanColumnCreate> _parseKanbanCreates(Object? value) {
  if (value is! List) return const [];
  final out = <BoardAssistantKanbanColumnCreate>[];
  for (final entry in value) {
    if (entry is! Map) continue;
    final map = Map<String, dynamic>.from(entry);
    final title = _string(map['title']) ?? '';
    if (title.trim().isEmpty) continue;
    out.add(
      BoardAssistantKanbanColumnCreate(
        title: title.trim(),
        cards: _stringList(map['cards']),
      ),
    );
  }
  return out;
}

List<BoardAssistantCalendarEventCreate> _parseEvents(Object? value) {
  if (value is! List) return const [];
  final out = <BoardAssistantCalendarEventCreate>[];
  for (final entry in value) {
    if (entry is! Map) continue;
    final map = Map<String, dynamic>.from(entry);
    final title = _string(map['title'])?.trim() ?? '';
    final year = _int(map['year']);
    final month = _int(map['month']);
    final day = _int(map['day']);
    if (title.isEmpty || year == null || month == null || day == null) {
      continue;
    }
    out.add(
      BoardAssistantCalendarEventCreate(
        year: year,
        month: month,
        day: day,
        title: title,
      ),
    );
  }
  return out;
}

List<BoardAssistantTaskItemUpdate> _parseTaskItemUpdates(Object? value) {
  if (value is! List) return const [];
  final out = <BoardAssistantTaskItemUpdate>[];
  for (final entry in value) {
    if (entry is String) {
      final text = entry.trim();
      if (text.isEmpty) continue;
      out.add(BoardAssistantTaskItemUpdate(text: text));
      continue;
    }
    if (entry is! Map) continue;
    final map = Map<String, dynamic>.from(entry);
    out.add(
      BoardAssistantTaskItemUpdate(
        id: _string(map['id'])?.trim(),
        text: _string(map['text']),
        done: _bool(map['done']),
        remove: _bool(map['remove']) ?? false,
      ),
    );
  }
  return out;
}

List<BoardAssistantKanbanColumnUpdate> _parseKanbanColumnUpdates(Object? value) {
  if (value is! List) return const [];
  final out = <BoardAssistantKanbanColumnUpdate>[];
  for (final entry in value) {
    if (entry is! Map) continue;
    final map = Map<String, dynamic>.from(entry);
    out.add(
      BoardAssistantKanbanColumnUpdate(
        id: _string(map['id'] ?? map['columnId'])?.trim(),
        title: _string(map['title']),
        remove: _bool(map['remove']) ?? false,
        cards: _parseKanbanCardUpdates(map['cards']),
      ),
    );
  }
  return out;
}

List<BoardAssistantKanbanCardUpdate> _parseKanbanCardUpdates(Object? value) {
  if (value is! List) return const [];
  final out = <BoardAssistantKanbanCardUpdate>[];
  for (final entry in value) {
    if (entry is String) {
      final title = entry.trim();
      if (title.isEmpty) continue;
      out.add(BoardAssistantKanbanCardUpdate(title: title));
      continue;
    }
    if (entry is! Map) continue;
    final map = Map<String, dynamic>.from(entry);
    out.add(
      BoardAssistantKanbanCardUpdate(
        id: _string(map['id'] ?? map['cardId'])?.trim(),
        title: _string(map['title']),
        remove: _bool(map['remove']) ?? false,
      ),
    );
  }
  return out;
}

List<BoardAssistantCalendarEventUpdate> _parseCalendarEventUpdates(
  Object? value,
) {
  if (value is! List) return const [];
  final out = <BoardAssistantCalendarEventUpdate>[];
  for (final entry in value) {
    if (entry is! Map) continue;
    final map = Map<String, dynamic>.from(entry);
    out.add(
      BoardAssistantCalendarEventUpdate(
        id: _string(map['id'])?.trim(),
        year: _int(map['year']),
        month: _int(map['month']),
        day: _int(map['day']),
        title: _string(map['title']),
        remove: _bool(map['remove']) ?? false,
      ),
    );
  }
  return out;
}

BoardAssistantContentSort? _parseContentSort(Map<String, dynamic> map) {
  final id = _string(map['id'])?.trim() ?? '';
  if (id.isEmpty) return null;
  final itemIds = map.containsKey('itemIds') ? _stringList(map['itemIds']) : null;
  List<BoardAssistantKanbanColumnSort>? columns;
  final rawColumns = map['columns'];
  if (rawColumns is List) {
    columns = [];
    for (final entry in rawColumns) {
      if (entry is! Map) continue;
      final column = Map<String, dynamic>.from(entry);
      final columnId = _string(column['columnId'])?.trim() ?? '';
      if (columnId.isEmpty) continue;
      columns.add(
        BoardAssistantKanbanColumnSort(
          columnId: columnId,
          cardIds: _stringList(column['cardIds']),
        ),
      );
    }
  }
  if (itemIds == null && columns == null) return null;
  return BoardAssistantContentSort(
    id: id,
    taskItemIds: itemIds,
    kanbanColumns: columns,
  );
}

String? _string(Object? value) {
  if (value == null) return null;
  return value.toString();
}

int? _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '');
}

double? _double(Object? value) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '');
}

bool? _bool(Object? value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  final text = value?.toString().trim().toLowerCase();
  if (text == 'true' || text == 'yes') return true;
  if (text == 'false' || text == 'no') return false;
  return null;
}

int? _colorValue(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  final raw = value?.toString().trim();
  if (raw == null || raw.isEmpty) return null;
  var hex = raw;
  if (hex.startsWith('#')) hex = hex.substring(1);
  if (hex.startsWith('0x') || hex.startsWith('0X')) hex = hex.substring(2);
  if (hex.length == 6) {
    final parsed = int.tryParse(hex, radix: 16);
    if (parsed == null) return null;
    return 0xFF000000 | parsed;
  }
  if (hex.length == 8) {
    return int.tryParse(hex, radix: 16);
  }
  return null;
}

List<String> _stringList(Object? value) {
  if (value is! List) return const [];
  return [
    for (final entry in value)
      if (entry != null && entry.toString().trim().isNotEmpty)
        entry.toString(),
  ];
}
