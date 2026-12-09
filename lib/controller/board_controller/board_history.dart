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
import 'dart:ui' show Rect;

import 'package:chou_to_do_core/model/board/board_connection_map_codec.dart';
import 'package:chou_to_do_core/model/board/board_item_map_codec.dart';
import 'package:chou_to_do_core/model/board/board_model.dart';

class BoardHistoryBoard {
  BoardHistoryBoard({
    required this.id,
    required this.title,
    required this.items,
    required this.connections,
    required this.pageBounds,
  });

  final String id;
  final String title;
  final Map<String, Map<String, dynamic>> items;
  final Map<String, Map<String, dynamic>> connections;
  final Rect pageBounds;

  static BoardHistoryBoard fromBoard(BoardModel board) {
    return BoardHistoryBoard(
      id: board.id,
      title: board.title,
      items: {
        for (final item in board.items)
          item.id: _deepCopy(BoardItemMapCodec.itemToMap(item)),
      },
      connections: {
        for (final connection in board.connections)
          connection.id: _deepCopy(
            BoardConnectionMapCodec.connectionToMap(connection),
          ),
      },
      pageBounds: board.pageBounds,
    );
  }
}

class BoardHistorySnapshot {
  BoardHistorySnapshot({
    required this.boards,
    required this.currentBoardId,
    required this.rootBoardId,
    required this.boardStack,
    required this.selectedItemIds,
    required this.selectedConnectionId,
    required this.pinnedItemId,
    required this.nextZIndex,
    required this.legacyId,
    required this.deletedBoardIds,
  });

  final Map<String, BoardHistoryBoard> boards;
  final String currentBoardId;
  final String rootBoardId;
  final List<String> boardStack;
  final Set<String> selectedItemIds;
  final String? selectedConnectionId;
  final String? pinnedItemId;
  final int nextZIndex;
  final int legacyId;
  final Set<String> deletedBoardIds;

  Set<String> get itemIds {
    final ids = <String>{};
    for (final board in boards.values) {
      ids.addAll(board.items.keys);
    }
    return ids;
  }
}

Map<String, dynamic> _deepCopy(Map<String, dynamic> map) {
  return jsonDecode(jsonEncode(map)) as Map<String, dynamic>;
}
