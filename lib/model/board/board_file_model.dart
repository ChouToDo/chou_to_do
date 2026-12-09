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

import 'package:chou_to_do_core/model/board/board_item_model.dart';

class BoardFileModel extends BoardItemModel {
  BoardFileModel({
    required super.id,
    required super.position,
    required super.size,
    this.filePath = '',
    this.fileName = '',
    this.fileSizeBytes = 0,
    super.zIndex,
  });

  String filePath;
  String fileName;
  int fileSizeBytes;

  bool get hasFile => filePath.isNotEmpty;
}
