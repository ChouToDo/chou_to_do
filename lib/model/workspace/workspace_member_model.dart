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

enum WorkspaceMemberRole {
  owner,
  editor,
  viewer;

  static WorkspaceMemberRole fromString(String? value) {
    switch (value) {
      case 'editor':
        return WorkspaceMemberRole.editor;
      case 'viewer':
        return WorkspaceMemberRole.viewer;
      case 'owner':
      default:
        return WorkspaceMemberRole.owner;
    }
  }

  String toStorageString() => name;
}

/// Whether [actorUid] may invite people to a workspace.
///
/// Only the owner can invite. Editors and viewers never can, even when the
/// local member list is incomplete (e.g. a single cached member id).
bool canSendWorkspaceInvites({
  required String actorUid,
  required String ownerId,
  WorkspaceMemberRole? actorRole,
}) {
  if (actorUid.isEmpty) return false;
  if (ownerId == actorUid) return true;
  if (actorRole == WorkspaceMemberRole.editor ||
      actorRole == WorkspaceMemberRole.viewer) {
    return false;
  }
  return ownerId.isEmpty && actorRole == WorkspaceMemberRole.owner;
}

class WorkspaceMemberModel {
  WorkspaceMemberModel({
    required this.uid,
    required this.role,
    this.addedAt,
  });

  final String uid;
  final WorkspaceMemberRole role;
  final DateTime? addedAt;

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'role': role.toStorageString(),
      'addedAt': DateMapHelper.toStorageValue(addedAt ?? DateTime.now()),
    };
  }

  factory WorkspaceMemberModel.fromMap(Map<String, dynamic> map) {
    return WorkspaceMemberModel(
      uid: map['uid']?.toString() ?? '',
      role: WorkspaceMemberRole.fromString(map['role']?.toString()),
      addedAt: DateMapHelper.fromMapValue(map['addedAt']),
    );
  }
}
