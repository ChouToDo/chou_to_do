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

import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:chou_to_do_core/model/board/board_calendar_model.dart';
import 'package:chou_to_do_core/model/board/board_color_model.dart';
import 'package:chou_to_do_core/model/board/board_embed_model.dart';
import 'package:chou_to_do_core/model/board/board_file_model.dart';
import 'package:chou_to_do_core/model/board/board_image_model.dart';
import 'package:chou_to_do_core/model/board/board_item_model.dart';
import 'package:chou_to_do_core/model/board/board_kanban_model.dart';
import 'package:chou_to_do_core/model/board/board_link_model.dart';
import 'package:chou_to_do_core/model/board/board_map_model.dart';
import 'package:chou_to_do_core/model/board/board_header_model.dart';
import 'package:chou_to_do_core/model/board/board_note_model.dart';
import 'package:chou_to_do_core/model/board/board_task_model.dart';
import 'package:chou_to_do_core/model/board/board_video_model.dart';
import 'package:chou_to_do_core/model/board/board_voice_model.dart';

const int kBoardAssistantSnapshotItemCap = 40;
const int kBoardAssistantSnapshotTextCap = 80;

Map<String, Object?> boardAssistantSnapshot(ControllerBoard board) {
  final items = board.items;
  final capped = items.length > kBoardAssistantSnapshotItemCap
      ? items.take(kBoardAssistantSnapshotItemCap)
      : items;
  return {
    'itemCount': items.length,
    'truncated': items.length > kBoardAssistantSnapshotItemCap,
    'items': [
      for (final item in capped) _snapshotItem(board, item),
    ],
  };
}

Map<String, Object?> _snapshotItem(ControllerBoard board, BoardItemModel item) {
  final map = switch (item) {
    BoardHeaderModel header => <String, Object?>{
        'id': header.id,
        'type': 'header',
        'text': _clip(header.text),
      },
    BoardNoteModel note => <String, Object?>{
        'id': note.id,
        'type': 'note',
        'title': _clip(note.title),
        'text': _clip(note.text),
      },
    BoardTaskModel task => <String, Object?>{
        'id': task.id,
        'type': 'task',
        'title': _clip(task.title),
        'description': _clip(task.description),
        'items': [
          for (final entry in task.items)
            {
              'id': entry.id,
              'text': _clip(entry.text),
              'done': entry.done,
            },
        ],
      },
    BoardKanbanModel kanban => <String, Object?>{
        'id': kanban.id,
        'type': 'kanban',
        'columns': [
          for (final column in kanban.columnsSorted)
            {
              'id': column.id,
              'title': _clip(column.title),
              'cards': [
                for (final card in kanban.cardsInColumn(column.id))
                  {
                    'id': card.id,
                    'title': _clip(card.title),
                  },
              ],
            },
        ],
      },
    BoardCalendarModel calendar => <String, Object?>{
        'id': calendar.id,
        'type': 'calendar',
        'year': calendar.year,
        'month': calendar.month,
        'events': [
          for (final event in calendar.events.take(16))
            {
              'id': event.id,
              'year': event.year,
              'month': event.month,
              'day': event.day,
              'title': _clip(event.title),
            },
        ],
      },
    BoardColorModel color => <String, Object?>{
        'id': color.id,
        'type': 'color',
        'label': _clip(color.label),
        'color': _hex(color.colorValue),
      },
    BoardMapModel mapItem => <String, Object?>{
        'id': mapItem.id,
        'type': 'map',
        'latitude': mapItem.latitude,
        'longitude': mapItem.longitude,
        'zoom': mapItem.zoom,
      },
    BoardEmbedModel embed => <String, Object?>{
        'id': embed.id,
        'type': 'embed',
        'url': _clip(embed.url),
      },
    BoardLinkModel link => <String, Object?>{
        'id': link.id,
        'type': 'board',
        'targetBoardId': link.targetBoardId,
        'title': _clip(board.titleForBoard(link.targetBoardId) ?? ''),
      },
    BoardImageModel image => <String, Object?>{
        'id': image.id,
        'type': 'image',
        'hasImage': image.hasImage,
      },
    BoardVoiceModel voice => <String, Object?>{
        'id': voice.id,
        'type': 'voice',
        'title': _clip(voice.title),
        'hasRecording': voice.hasRecording,
      },
    BoardFileModel file => <String, Object?>{
        'id': file.id,
        'type': 'file',
        'fileName': _clip(file.fileName),
        'hasFile': file.hasFile,
      },
    BoardVideoModel video => <String, Object?>{
        'id': video.id,
        'type': 'video',
        'hasVideo': video.hasVideo,
      },
    _ => <String, Object?>{
        'id': item.id,
        'type': 'other',
      },
  };
  if (item.hasGroupName) {
    map['group'] = _clip(item.groupName);
  }
  if (item.groupColorValue != null) {
    map['groupColor'] = _hex(item.groupColorValue!);
  }
  return map;
}

String _hex(int colorValue) {
  final rgb = colorValue & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

String _clip(String value) {
  final trimmed = value.trim();
  if (trimmed.length <= kBoardAssistantSnapshotTextCap) return trimmed;
  return '${trimmed.substring(0, kBoardAssistantSnapshotTextCap)}…';
}
