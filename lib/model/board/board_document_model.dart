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

import 'package:chou_to_do_core/model/board/board_connection_map_codec.dart';
import 'package:chou_to_do_core/model/board/board_connection_model.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_item_model.dart';
import 'package:chou_to_do_core/model/board/board_item_map_codec.dart';
import 'package:chou_to_do_core/model/board/board_model.dart';
import 'package:chou_to_do_core/model/board/board_page_geometry.dart';
import 'package:chou_to_do_core/utils/date_map_helper.dart';

/// Persisted board document under `workspaces/{id}/boards/{boardId}`.
class BoardDocumentModel {
  static const int currentSchemaVersion = 1;

  BoardDocumentModel({
    required this.id,
    required this.workspaceId,
    required this.title,
    required this.camera,
    List<BoardItemModel>? items,
    List<BoardConnectionModel>? connections,
    this.pageBounds,
    this.schemaVersion = currentSchemaVersion,
    this.updatedAt,
  })  : items = items ?? [],
        connections = connections ?? [];

  final int schemaVersion;
  final String id;
  final String workspaceId;
  String title;
  BoardGeometryModel camera;
  Rect? pageBounds;
  final List<BoardItemModel> items;
  final List<BoardConnectionModel> connections;
  DateTime? updatedAt;

  BoardModel toBoardModel() {
    return BoardModel(
      id: id,
      title: title,
      items: List<BoardItemModel>.from(items),
      connections: List<BoardConnectionModel>.from(connections),
      camera: camera,
      pageBounds: BoardPageGeometry.resolvePage(
        saved: pageBounds,
        items: items,
        viewport: BoardGeometryModel.referenceViewport,
      ),
    );
  }

  static BoardDocumentModel fromBoardModel({
    required String workspaceId,
    required BoardModel board,
    DateTime? updatedAt,
  }) {
    return BoardDocumentModel(
      id: board.id,
      workspaceId: workspaceId,
      title: board.title,
      camera: board.camera,
      pageBounds: board.pageBounds,
      items: List<BoardItemModel>.from(board.items),
      connections: List<BoardConnectionModel>.from(board.connections),
      updatedAt: updatedAt,
    );
  }

  Map<String, dynamic> toMap({DateTime? updatedAtOverride}) {
    final updated = updatedAtOverride ?? updatedAt ?? DateTime.now();
    final itemsMap = <String, dynamic>{};
    for (final item in items) {
      itemsMap[item.id] = BoardItemMapCodec.itemToMap(item);
    }
    final connectionsMap = <String, dynamic>{};
    for (final connection in connections) {
      connectionsMap[connection.id] =
          BoardConnectionMapCodec.connectionToMap(connection);
    }
    return {
      'schemaVersion': schemaVersion,
      'id': id,
      'workspaceId': workspaceId,
      'title': title,
      'camera': {
        'panX': camera.pan.dx,
        'panY': camera.pan.dy,
        'scale': camera.scale,
      },
      if (pageBounds != null)
        'page': {
          'left': pageBounds!.left,
          'top': pageBounds!.top,
          'width': pageBounds!.width,
          'height': pageBounds!.height,
        },
      'items': itemsMap,
      'connections': connectionsMap,
      'updatedAt': DateMapHelper.toStorageValue(updated),
    };
  }

  factory BoardDocumentModel.fromMap(Map<String, dynamic> map) {
    final cameraMap = map['camera'];
    final camera = cameraMap is Map
        ? BoardGeometryModel(
            pan: Offset(
              (cameraMap['panX'] as num?)?.toDouble() ?? 0,
              (cameraMap['panY'] as num?)?.toDouble() ?? 0,
            ),
            scale: (cameraMap['scale'] as num?)?.toDouble() ?? 1,
          )
        : const BoardGeometryModel(pan: Offset.zero, scale: 1);

    final pageMap = map['page'];
    Rect? pageBounds;
    if (pageMap is Map) {
      final left = (pageMap['left'] as num?)?.toDouble();
      final top = (pageMap['top'] as num?)?.toDouble();
      final width = (pageMap['width'] as num?)?.toDouble();
      final height = (pageMap['height'] as num?)?.toDouble();
      if (left != null &&
          top != null &&
          width != null &&
          height != null &&
          width > 0 &&
          height > 0) {
        pageBounds = Rect.fromLTWH(left, top, width, height);
      }
    }

    final itemsRaw = map['items'];
    final items = <BoardItemModel>[];
    if (itemsRaw is Map) {
      for (final entry in itemsRaw.entries) {
        final itemMap = entry.value;
        if (itemMap is Map<String, dynamic>) {
          items.add(BoardItemMapCodec.itemFromMap(itemMap, id: entry.key.toString()));
        } else if (itemMap is Map) {
          items.add(
            BoardItemMapCodec.itemFromMap(
              Map<String, dynamic>.from(itemMap),
              id: entry.key.toString(),
            ),
          );
        }
      }
    }

    final connectionsRaw = map['connections'];
    final connections = <BoardConnectionModel>[];
    if (connectionsRaw is Map) {
      for (final entry in connectionsRaw.entries) {
        final connectionMap = entry.value;
        if (connectionMap is Map<String, dynamic>) {
          connections.add(
            BoardConnectionMapCodec.connectionFromMap(
              connectionMap,
              id: entry.key.toString(),
            ),
          );
        } else if (connectionMap is Map) {
          connections.add(
            BoardConnectionMapCodec.connectionFromMap(
              Map<String, dynamic>.from(connectionMap),
              id: entry.key.toString(),
            ),
          );
        }
      }
    }

    return BoardDocumentModel(
      schemaVersion: map['schemaVersion'] as int? ?? 1,
      id: map['id']?.toString() ?? '',
      workspaceId: map['workspaceId']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      camera: camera,
      pageBounds: pageBounds,
      items: items,
      connections: connections,
      updatedAt: DateMapHelper.fromMapValue(map['updatedAt']),
    );
  }
}
