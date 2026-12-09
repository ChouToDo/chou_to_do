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

import 'package:chou_to_do_core/model/board/board_calendar_model.dart';
import 'package:chou_to_do_core/model/board/board_color_model.dart';
import 'package:chou_to_do_core/model/board/board_item_model.dart';
import 'package:chou_to_do_core/model/board/board_link_model.dart';
import 'package:chou_to_do_core/model/board/board_header_model.dart';
import 'package:chou_to_do_core/model/board/board_note_model.dart';
import 'package:chou_to_do_core/model/board/board_task_model.dart';
import 'package:chou_to_do_core/model/board/board_image_model.dart';
import 'package:chou_to_do_core/model/board/board_video_model.dart';
import 'package:chou_to_do_core/model/board/board_embed_model.dart';
import 'package:chou_to_do_core/model/board/board_voice_model.dart';
import 'package:chou_to_do_core/model/board/board_file_model.dart';
import 'package:chou_to_do_core/model/board/board_map_model.dart';
import 'package:chou_to_do_core/model/board/board_kanban_model.dart';
import 'package:chou_to_do_core/utils/date_map_helper.dart';

class BoardItemMapCodec {
  BoardItemMapCodec._();

  static Map<String, dynamic> itemToMap(BoardItemModel item) {
    final map = <String, dynamic>{
      'type': _typeOf(item),
      'x': item.position.dx,
      'y': item.position.dy,
      'w': item.size.width,
      'h': item.size.height,
      'z': item.zIndex,
    };
    if (item.groupName.isNotEmpty) {
      map['groupName'] = item.groupName;
    }
    if (item.groupColorValue != null) {
      map['groupColorValue'] = item.groupColorValue;
    }
    switch (item) {
      case BoardHeaderModel header:
        map['text'] = header.text;
        if (header.textColorValue != null) {
          map['textColorValue'] = header.textColorValue;
        }
      case BoardNoteModel note:
        map['title'] = note.title;
        map['text'] = note.text;
      case BoardTaskModel task:
        map['title'] = task.title;
        map['description'] = task.description;
        map['items'] = [
          for (final line in task.items)
            {
              'id': line.id,
              'text': line.text,
              'done': line.done,
            },
        ];
      case BoardColorModel color:
        map['colorValue'] = color.colorValue;
        map['label'] = color.label;
      case BoardCalendarModel calendar:
        map['year'] = calendar.year;
        map['month'] = calendar.month;
        map['events'] = [
          for (final event in calendar.events)
            {
              'id': event.id,
              'year': event.year,
              'month': event.month,
              'day': event.day,
              'title': event.title,
              'colorValue': event.colorValue,
            },
        ];
      case BoardLinkModel link:
        map['targetBoardId'] = link.targetBoardId;
      case BoardVoiceModel voice:
        map['title'] = voice.title;
        if (voice.recordedAt != null) {
          map['recordedAt'] = DateMapHelper.toStorageValue(voice.recordedAt!);
        }
        map['durationMs'] = voice.durationMs;
        map['audioPath'] = voice.audioPath;
        map['waveform'] = voice.waveform;
        map['playbackSpeed'] = voice.playbackSpeed;
      case BoardImageModel image:
        map['imagePath'] = image.imagePath;
        map['sourceAspect'] = image.sourceAspectRatio;
        map['cropLeft'] = image.cropLeft;
        map['cropTop'] = image.cropTop;
        map['cropWidth'] = image.cropWidth;
        map['cropHeight'] = image.cropHeight;
      case BoardVideoModel video:
        map['videoPath'] = video.videoPath;
        map['sourceAspect'] = video.sourceAspectRatio;
        map['durationMs'] = video.durationMs;
        map['cropLeft'] = video.cropLeft;
        map['cropTop'] = video.cropTop;
        map['cropWidth'] = video.cropWidth;
        map['cropHeight'] = video.cropHeight;
        map['trimStartRatio'] = video.trimStartRatio;
        map['trimEndRatio'] = video.trimEndRatio;
      case BoardEmbedModel embed:
        map['url'] = embed.url;
      case BoardFileModel file:
        map['filePath'] = file.filePath;
        map['fileName'] = file.fileName;
        map['fileSizeBytes'] = file.fileSizeBytes;
      case BoardMapModel mapItem:
        map['latitude'] = mapItem.latitude;
        map['longitude'] = mapItem.longitude;
        map['zoom'] = mapItem.zoom;
      case BoardKanbanModel kanban:
        map['columns'] = [
          for (final col in kanban.columns)
            {
              'id': col.id,
              'title': col.title,
              'colorValue': col.colorValue,
              'sortIndex': col.sortIndex,
              if (col.wipLimit != null) 'wipLimit': col.wipLimit,
            },
        ];
        map['cards'] = [
          for (final card in kanban.cards)
            {
              'id': card.id,
              'columnId': card.columnId,
              'title': card.title,
              'subtitle': card.subtitle,
              'assignee': card.assignee,
              if (card.dueDate != null)
                'dueDate': DateMapHelper.toStorageValue(card.dueDate!),
              'accentColorValue': card.accentColorValue,
              'sortIndex': card.sortIndex,
            },
        ];
    }
    return map;
  }

  static BoardItemModel itemFromMap(Map<String, dynamic> map, {required String id}) {
    final item = _decodeItem(map, id: id);
    final groupName = map['groupName']?.toString() ?? '';
    if (groupName.isNotEmpty) item.groupName = groupName;
    final color = map['groupColorValue'];
    if (color is int) {
      item.groupColorValue = color;
    } else if (color is num) {
      item.groupColorValue = color.toInt();
    }
    return item;
  }

  static BoardItemModel _decodeItem(Map<String, dynamic> map, {required String id}) {
    final position = Offset(
      (map['x'] as num?)?.toDouble() ?? 0,
      (map['y'] as num?)?.toDouble() ?? 0,
    );
    final size = Size(
      (map['w'] as num?)?.toDouble() ?? 0,
      (map['h'] as num?)?.toDouble() ?? 0,
    );
    final zIndex = map['z'] as int? ?? 0;
    final type = map['type']?.toString() ?? 'note';

    switch (type) {
      case 'task':
        final linesRaw = map['items'];
        final lines = <BoardTaskItem>[];
        if (linesRaw is List) {
          for (final line in linesRaw) {
            if (line is Map) {
              lines.add(
                BoardTaskItem(
                  id: line['id']?.toString() ?? '',
                  text: line['text']?.toString() ?? '',
                  done: line['done'] as bool? ?? false,
                ),
              );
            }
          }
        }
        return BoardTaskModel(
          id: id,
          position: position,
          size: size,
          title: map['title']?.toString() ?? '',
          description: map['description']?.toString() ?? '',
          items: lines,
          zIndex: zIndex,
        );
      case 'color':
        return BoardColorModel(
          id: id,
          position: position,
          size: size,
          colorValue: map['colorValue'] as int? ?? 0xFF75A4BE,
          label: map['label']?.toString() ?? 'Color',
          zIndex: zIndex,
        );
      case 'calendar':
        final eventsRaw = map['events'];
        final events = <BoardCalendarEvent>[];
        if (eventsRaw is List) {
          for (final event in eventsRaw) {
            if (event is Map) {
              events.add(
                BoardCalendarEvent(
                  id: event['id']?.toString() ?? '',
                  year: event['year'] as int? ?? 1,
                  month: event['month'] as int? ?? 1,
                  day: event['day'] as int? ?? 1,
                  title: event['title']?.toString() ?? '',
                  colorValue: event['colorValue'] as int? ?? 0xFF75A4BE,
                ),
              );
            }
          }
        }
        return BoardCalendarModel(
          id: id,
          position: position,
          size: size,
          year: map['year'] as int? ?? DateTime.now().year,
          month: map['month'] as int? ?? DateTime.now().month,
          events: events,
          zIndex: zIndex,
        );
      case 'link':
        return BoardLinkModel(
          id: id,
          position: position,
          size: size,
          targetBoardId: map['targetBoardId']?.toString() ?? '',
          zIndex: zIndex,
        );
      case 'voice':
        final waveformRaw = map['waveform'];
        final waveform = <double>[];
        if (waveformRaw is List) {
          for (final v in waveformRaw) {
            if (v is num) waveform.add(v.toDouble());
          }
        }
        return BoardVoiceModel(
          id: id,
          position: position,
          size: size,
          title: map['title']?.toString() ?? '',
          recordedAt: DateMapHelper.fromMapValue(map['recordedAt']),
          durationMs: (map['durationMs'] as num?)?.toInt() ?? 0,
          audioPath: map['audioPath']?.toString() ?? '',
          waveform: waveform,
          playbackSpeed: (map['playbackSpeed'] as num?)?.toDouble() ?? 1.0,
          zIndex: zIndex,
        );
      case 'image':
        return BoardImageModel(
          id: id,
          position: position,
          size: size,
          imagePath: map['imagePath']?.toString() ?? '',
          sourceAspectRatio:
              (map['sourceAspect'] as num?)?.toDouble() ??
              BoardImageModel.defaultSourceAspectRatio,
          cropLeft: (map['cropLeft'] as num?)?.toDouble() ?? 0,
          cropTop: (map['cropTop'] as num?)?.toDouble() ?? 0,
          cropWidth: (map['cropWidth'] as num?)?.toDouble() ?? 1,
          cropHeight: (map['cropHeight'] as num?)?.toDouble() ?? 1,
          zIndex: zIndex,
        );
      case 'video':
        return BoardVideoModel(
          id: id,
          position: position,
          size: size,
          videoPath: map['videoPath']?.toString() ?? '',
          sourceAspectRatio:
              (map['sourceAspect'] as num?)?.toDouble() ??
              BoardVideoModel.defaultSourceAspectRatio,
          durationMs: (map['durationMs'] as num?)?.toInt() ?? 0,
          cropLeft: (map['cropLeft'] as num?)?.toDouble() ?? 0,
          cropTop: (map['cropTop'] as num?)?.toDouble() ?? 0,
          cropWidth: (map['cropWidth'] as num?)?.toDouble() ?? 1,
          cropHeight: (map['cropHeight'] as num?)?.toDouble() ?? 1,
          trimStartRatio: (map['trimStartRatio'] as num?)?.toDouble() ?? 0,
          trimEndRatio: (map['trimEndRatio'] as num?)?.toDouble() ?? 1,
          zIndex: zIndex,
        );
      case 'embed':
        return BoardEmbedModel(
          id: id,
          position: position,
          size: size,
          url: map['url']?.toString() ?? '',
          zIndex: zIndex,
        );
      case 'file':
        return BoardFileModel(
          id: id,
          position: position,
          size: size,
          filePath: map['filePath']?.toString() ?? '',
          fileName: map['fileName']?.toString() ?? '',
          fileSizeBytes: (map['fileSizeBytes'] as num?)?.toInt() ?? 0,
          zIndex: zIndex,
        );
      case 'map':
        return BoardMapModel(
          id: id,
          position: position,
          size: size,
          latitude: (map['latitude'] as num?)?.toDouble() ??
              BoardMapModel.defaultLatitude,
          longitude: (map['longitude'] as num?)?.toDouble() ??
              BoardMapModel.defaultLongitude,
          zoom:
              (map['zoom'] as num?)?.toDouble() ?? BoardMapModel.defaultZoom,
          zIndex: zIndex,
        );
      case 'kanban':
        final columnsRaw = map['columns'];
        final columns = <BoardKanbanColumn>[];
        if (columnsRaw is List) {
          for (final col in columnsRaw) {
            if (col is Map) {
              columns.add(
                BoardKanbanColumn(
                  id: col['id']?.toString() ?? '',
                  title: col['title']?.toString() ?? 'Column',
                  colorValue: col['colorValue'] as int? ?? 0xFF5B6CFF,
                  sortIndex: col['sortIndex'] as int? ?? columns.length,
                  wipLimit: col['wipLimit'] as int?,
                ),
              );
            }
          }
        }
        final cardsRaw = map['cards'];
        final cards = <BoardKanbanCard>[];
        if (cardsRaw is List) {
          for (final card in cardsRaw) {
            if (card is Map) {
              cards.add(
                BoardKanbanCard(
                  id: card['id']?.toString() ?? '',
                  columnId: card['columnId']?.toString() ?? '',
                  title: card['title']?.toString() ?? '',
                  subtitle: card['subtitle']?.toString() ?? '',
                  assignee: card['assignee']?.toString() ?? '',
                  dueDate: DateMapHelper.fromMapValue(card['dueDate']),
                  accentColorValue: card['accentColorValue'] as int? ??
                      BoardKanbanModel.defaultCardAccent,
                  sortIndex: card['sortIndex'] as int? ?? cards.length,
                ),
              );
            }
          }
        }
        return BoardKanbanModel(
          id: id,
          position: position,
          size: size,
          columns: columns,
          cards: cards,
          zIndex: zIndex,
        );
      case 'header':
        return BoardHeaderModel(
          id: id,
          position: position,
          size: size,
          text: map['text']?.toString() ?? '',
          textColorValue: map['textColorValue'] as int?,
          zIndex: zIndex,
        );
      case 'note':
      default:
        return BoardNoteModel(
          id: id,
          position: position,
          size: size,
          title: map['title']?.toString() ?? '',
          text: map['text']?.toString() ?? '',
          zIndex: zIndex,
        );
    }
  }

  static String displayName(BoardItemModel item) {
    switch (_typeOf(item)) {
      case 'task':
        return 'Task';
      case 'color':
        return 'Color';
      case 'calendar':
        return 'Calendar';
      case 'link':
        return 'Board';
      case 'voice':
        return 'Voice';
      case 'image':
        return 'Image';
      case 'video':
        return 'Video';
      case 'embed':
        return 'Embed';
      case 'file':
        return 'File';
      case 'map':
        return 'Map';
      case 'kanban':
        return 'Kanban';
      case 'header':
        return 'Header';
      case 'note':
      default:
        return 'Note';
    }
  }

  static String _typeOf(BoardItemModel item) {
    if (item is BoardHeaderModel) return 'header';
    if (item is BoardNoteModel) return 'note';
    if (item is BoardTaskModel) return 'task';
    if (item is BoardColorModel) return 'color';
    if (item is BoardCalendarModel) return 'calendar';
    if (item is BoardLinkModel) return 'link';
    if (item is BoardVoiceModel) return 'voice';
    if (item is BoardImageModel) return 'image';
    if (item is BoardVideoModel) return 'video';
    if (item is BoardEmbedModel) return 'embed';
    if (item is BoardFileModel) return 'file';
    if (item is BoardMapModel) return 'map';
    if (item is BoardKanbanModel) return 'kanban';
    return 'note';
  }
}
