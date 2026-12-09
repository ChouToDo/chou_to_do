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

import 'package:chou_to_do_core/model/workspace/workspace_member_model.dart';
import 'package:chou_to_do_core/utils/date_map_helper.dart';

class WorkspaceInviteModel {
  WorkspaceInviteModel({
    required this.id,
    required this.workspaceId,
    required this.token,
    required this.role,
    required this.createdBy,
    this.email,
    this.title = '',
    this.rootBoardId = '',
    this.createdAt,
  });

  final String id;
  final String workspaceId;
  final String token;
  final WorkspaceMemberRole role;
  final String createdBy;
  final String? email;
  final String title;
  final String rootBoardId;
  final DateTime? createdAt;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'workspaceId': workspaceId,
      'token': token,
      'role': role.toStorageString(),
      'createdBy': createdBy,
      if (email != null) 'email': email,
      'title': title,
      'rootBoardId': rootBoardId,
      'createdAt': DateMapHelper.toStorageValue(createdAt ?? DateTime.now()),
    };
  }

  factory WorkspaceInviteModel.fromMap(Map<String, dynamic> map, {String? id}) {
    return WorkspaceInviteModel(
      id: id ?? map['id']?.toString() ?? '',
      workspaceId: map['workspaceId']?.toString() ?? '',
      token: map['token']?.toString() ?? '',
      role: WorkspaceMemberRole.fromString(map['role']?.toString()),
      createdBy: map['createdBy']?.toString() ?? '',
      email: map['email']?.toString(),
      title: map['title']?.toString() ?? '',
      rootBoardId: map['rootBoardId']?.toString() ?? '',
      createdAt: DateMapHelper.fromMapValue(map['createdAt']),
    );
  }
}