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

import 'package:chou_to_do_core/utils/date_map_helper.dart';

class WorkspaceModel {
  static const int currentSchemaVersion = 1;

  WorkspaceModel({
    required this.id,
    required this.title,
    this.description = '',
    required this.ownerId,
    List<String>? memberIds,
    required this.rootBoardId,
    this.taskCount = 0,
    this.schemaVersion = currentSchemaVersion,
    this.createdAt,
    this.updatedAt,
  }) : memberIds = List<String>.unmodifiable(memberIds ?? const []);

  final int schemaVersion;
  final String id;
  String title;
  String description;
  final String ownerId;
  final List<String> memberIds;
  final String rootBoardId;
  int taskCount;
  final DateTime? createdAt;
  DateTime? updatedAt;

  Map<String, dynamic> toMap({DateTime? updatedAtOverride}) {
    final updated = updatedAtOverride ?? updatedAt ?? DateTime.now();
    return {
      'schemaVersion': schemaVersion,
      'id': id,
      'title': title,
      'description': description,
      'ownerId': ownerId,
      'memberIds': memberIds.toList(),
      'rootBoardId': rootBoardId,
      'taskCount': taskCount,
      'createdAt': DateMapHelper.toStorageValue(createdAt ?? updated),
      'updatedAt': DateMapHelper.toStorageValue(updated),
    };
  }

  factory WorkspaceModel.fromMap(Map<String, dynamic> map) {
    final memberIdsRaw = map['memberIds'];
    final memberIds = memberIdsRaw is List
        ? memberIdsRaw.map((e) => e.toString()).toList()
        : <String>[];
    return WorkspaceModel(
      schemaVersion: map['schemaVersion'] as int? ?? 1,
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      ownerId: map['ownerId']?.toString() ?? '',
      memberIds: memberIds,
      rootBoardId: map['rootBoardId']?.toString() ?? '',
      taskCount: map['taskCount'] as int? ?? 0,
      createdAt: DateMapHelper.fromMapValue(map['createdAt']),
      updatedAt: DateMapHelper.fromMapValue(map['updatedAt']),
    );
  }

  WorkspaceModel copyWith({
    String? title,
    String? description,
    int? taskCount,
    DateTime? updatedAt,
  }) {
    return WorkspaceModel(
      schemaVersion: schemaVersion,
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      ownerId: ownerId,
      memberIds: memberIds,
      rootBoardId: rootBoardId,
      taskCount: taskCount ?? this.taskCount,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}