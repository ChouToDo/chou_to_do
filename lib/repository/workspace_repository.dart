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

import 'package:chou_to_do_core/model/board/board_document_model.dart';
import 'package:chou_to_do_core/model/user_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_invite_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_member_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_member_summary.dart';
import 'package:chou_to_do_core/model/workspace/workspace_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_preferences_model.dart';

abstract class WorkspaceRepository {
  Future<String> getOrCreateLocalUserId();

  Future<UserModel> getCurrentUser();

  Future<void> saveUser(UserModel user);

  Future<List<WorkspaceModel>> listWorkspacesForUser(String uid);

  Future<WorkspaceModel?> getWorkspace(String workspaceId);

  Future<void> saveWorkspace(WorkspaceModel workspace);

  /// Removes workspace document, all boards, members, and caller preferences/index entries.
  Future<void> deleteWorkspace({
    required String uid,
    required String workspaceId,
  });

  Future<void> saveMember({
    required String workspaceId,
    required WorkspaceMemberModel member,
  });

  Future<WorkspaceMemberModel?> getMember({
    required String workspaceId,
    required String uid,
  });

  Future<WorkspacePreferencesModel?> getWorkspacePreferences({
    required String uid,
    required String workspaceId,
  });

  Future<void> saveWorkspacePreferences({
    required String uid,
    required WorkspacePreferencesModel preferences,
  });

  Future<List<BoardDocumentModel>> listBoardsForWorkspace(String workspaceId);

  Future<BoardDocumentModel?> getBoard({
    required String workspaceId,
    required String boardId,
  });

  Future<void> saveBoard(BoardDocumentModel board);

  Future<void> deleteBoard({
    required String workspaceId,
    required String boardId,
  });

  /// Creates workspace, root board, owner member, default preferences, and index entry.
  Future<WorkspaceModel> createWorkspace({
    required String uid,
    required String title,
  });

  /// Adds [workspaceId] to the user's local home list when missing.
  Future<void> registerWorkspaceForUser({
    required String uid,
    required String workspaceId,
  }) async {}

  Future<List<WorkspaceMemberModel>> listMembers(String workspaceId) async =>
      [];

  Future<List<WorkspaceMemberSummary>> listMemberSummaries(
    String workspaceId,
  ) async =>
      [];

  Future<WorkspaceInviteModel> createWorkspaceInvite({
    required String workspaceId,
    required String createdBy,
    required WorkspaceMemberRole role,
    String? email,
  }) async {
    throw UnsupportedError('Workspace invites require the product app.');
  }

  Future<List<WorkspaceInviteModel>> listWorkspaceInvites(
    String workspaceId,
  ) async =>
      [];

  Future<void> revokeWorkspaceInvite({
    required String workspaceId,
    required String inviteId,
  }) async {}

  Future<void> updateWorkspaceMemberRole({
    required String workspaceId,
    required String memberUid,
    required WorkspaceMemberRole role,
  }) async {
    final existing = await getMember(workspaceId: workspaceId, uid: memberUid);
    if (existing == null) return;
    await saveMember(
      workspaceId: workspaceId,
      member: WorkspaceMemberModel(
        uid: existing.uid,
        role: role,
        addedAt: existing.addedAt,
      ),
    );
  }

  Future<void> acceptWorkspaceInvite({
    required String workspaceId,
    required String inviteId,
    required String token,
    required String uid,
  }) async {
    throw UnsupportedError('Workspace invites require the product app.');
  }

  Future<void> removeWorkspaceMember({
    required String workspaceId,
    required String actorUid,
    required String memberUid,
  }) async {
    throw UnsupportedError('Workspace sharing requires the product app.');
  }

  Future<void> leaveWorkspace({
    required String workspaceId,
    required String uid,
  }) async {
    throw UnsupportedError('Workspace sharing requires the product app.');
  }

  Future<WorkspaceMemberRole?> currentMemberRole({
    required String workspaceId,
    required String uid,
  }) async {
    final member = await getMember(workspaceId: workspaceId, uid: uid);
    return member?.role;
  }
}
