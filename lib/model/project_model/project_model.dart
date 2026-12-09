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

import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:chou_to_do_core/model/board/board_item_model.dart';

class ProjectModel {
  final String uid;
  final String title;
  final String description;
  final String category;
  final String? sprint;
  final int taskCount;
  final String editedAgo;
  final Color tagColor;
  final String tagLabel;
  final IconData? previewIcon;
  final String? previewLabel;
  final List<Color> avatarColors;
  final List<String> avatarPhotoUrls;
  final bool isFavorite;
  final List<BoardItemModel> previewItems;
  final Uint8List? previewImageBytes;

  ProjectModel({
    required this.uid,
    required this.title,
    required this.description,
    required this.category,
    this.sprint,
    required this.taskCount,
    required this.editedAgo,
    required this.tagColor,
    required this.tagLabel,
    this.previewIcon,
    this.previewLabel,
    this.avatarColors = const [],
    this.avatarPhotoUrls = const [],
    this.isFavorite = false,
    this.previewItems = const [],
    this.previewImageBytes,
  });
}
