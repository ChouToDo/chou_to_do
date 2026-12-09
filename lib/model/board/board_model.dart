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

import 'package:chou_to_do_core/model/board/board_connection_model.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_item_model.dart';
import 'package:chou_to_do_core/model/board/board_page_geometry.dart';

class BoardModel {
  BoardModel({
    required this.id,
    required this.title,
    List<BoardItemModel>? items,
    List<BoardConnectionModel>? connections,
    BoardGeometryModel? camera,
    Rect? pageBounds,
  })  : items = items ?? [],
        connections = connections ?? [],
        camera = camera ?? const BoardGeometryModel(pan: Offset.zero, scale: 1),
        pageBounds = pageBounds ?? BoardPageGeometry.defaultPageBounds();

  final String id;
  String title;
  final List<BoardItemModel> items;
  final List<BoardConnectionModel> connections;
  BoardGeometryModel camera;
  Rect pageBounds;
}

class BoardPathSegment {
  const BoardPathSegment({required this.id, required this.title});

  final String id;
  final String title;
}
