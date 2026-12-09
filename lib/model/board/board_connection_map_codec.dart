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

import 'package:chou_to_do_core/model/board/board_connection_geometry.dart';
import 'package:chou_to_do_core/model/board/board_connection_model.dart';

class BoardConnectionMapCodec {
  BoardConnectionMapCodec._();

  static Map<String, dynamic> connectionToMap(BoardConnectionModel connection) {
    final map = <String, dynamic>{
      'fromItemId': connection.fromItemId,
      'toItemId': connection.toItemId,
      'fromSide': connection.fromSide.storageKey,
      'toSide': connection.toSide.storageKey,
    };
    if (connection.colorArgb != null) {
      map['color'] = connection.colorArgb;
    }
    if (connection.strokeWidth != BoardConnectionGeometry.defaultStrokeWidth) {
      map['strokeWidth'] = connection.strokeWidth;
    }
    return map;
  }

  static BoardConnectionModel connectionFromMap(
    Map<String, dynamic> map, {
    required String id,
  }) {
    final colorRaw = map['color'];
    int? colorArgb;
    if (colorRaw is int) {
      colorArgb = colorRaw;
    } else if (colorRaw is num) {
      colorArgb = colorRaw.toInt();
    }
    final strokeRaw = map['strokeWidth'];
    final strokeWidth = strokeRaw is num
        ? strokeRaw.toDouble()
        : BoardConnectionGeometry.defaultStrokeWidth;
    return BoardConnectionModel(
      id: id,
      fromItemId: map['fromItemId']?.toString() ?? '',
      toItemId: map['toItemId']?.toString() ?? '',
      fromSide: BoardConnectionSideCodec.fromStorage(map['fromSide']?.toString()),
      toSide: BoardConnectionSideCodec.fromStorage(map['toSide']?.toString()),
      colorArgb: colorArgb,
      strokeWidth: strokeWidth,
    );
  }
}
