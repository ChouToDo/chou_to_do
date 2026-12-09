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
import 'package:uuid/uuid.dart';

import 'package:chou_to_do_core/model/board/board_document_model.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/user_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_invite_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_member_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_member_summary.dart';
import 'package:chou_to_do_core/model/workspace/workspace_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_preferences_model.dart';
import 'package:chou_to_do_core/repository/workspace_repository.dart';

/// In-memory repository for tests.
class InMemoryWorkspaceRepository implements WorkspaceRepository {
  InMemoryWorkspaceRepository({String? fixedUserId})
      : _fixedUserId = fixedUserId ?? 'test-user';

  static const _uuid = Uuid();

  final String _fixedUserId;
  String? _localUserId;

  final Map<String, UserModel> _users = {};
  final Map<String, List<String>> _userWorkspaceIds = {};
  final Map<String, WorkspaceModel> _workspaces = {};
  final Map<String, WorkspaceMemberModel> _members = {};
  final Map<String, WorkspacePreferencesModel> _preferences = {};
  final Map<String, BoardDocumentModel> _boards = {};
  final Map<String, WorkspaceInviteModel> _invites = {};

  String _memberStorageKey(String workspaceId, String uid) =>
      '$workspaceId|$uid';

  String _preferencesStorageKey(String uid, String workspaceId) =>
      '$uid|$workspaceId';

  String _boardStorageKey(String workspaceId, String boardId) =>
      '$workspaceId|$boardId';

  @override
  Future<String> getOrCreateLocalUserId() async {
    _localUserId ??= _fixedUserId;
    if (!_users.containsKey(_localUserId)) {
      await saveUser(
        UserModel(
          uid: _localUserId!,
          email: '',
          displayName: '',
          photoUrl: '',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
    }
    return _localUserId!;
  }

  @override
  Future<UserModel> getCurrentUser() async {
    final uid = await getOrCreateLocalUserId();
    return _users[uid]!;
  }

  @override
  Future<void> saveUser(UserModel user) async {
    _users[user.uid] = user;
  }

  @override
  Future<List<WorkspaceModel>> listWorkspacesForUser(String uid) async {
    final ids = _userWorkspaceIds[uid] ?? [];
    final list = <WorkspaceModel>[];
    for (final id in ids) {
      final workspace = _workspaces[id];
      if (workspace != null) list.add(workspace);
    }
    return list;
  }

  @override
  Future<void> registerWorkspaceForUser({
    required String uid,
    required String workspaceId,
  }) async {
    _indexWorkspace(uid, workspaceId);
  }

  void _indexWorkspace(String uid, String workspaceId) {
    final list = _userWorkspaceIds.putIfAbsent(uid, () => []);
    if (!list.contains(workspaceId)) list.add(workspaceId);
  }

  @override
  Future<WorkspaceModel?> getWorkspace(String workspaceId) async {
    return _workspaces[workspaceId];
  }

  @override
  Future<void> saveWorkspace(WorkspaceModel workspace) async {
    _workspaces[workspace.id] = workspace.copyWith(updatedAt: DateTime.now());
  }

  @override
  Future<void> saveMember({
    required String workspaceId,
    required WorkspaceMemberModel member,
  }) async {
    _members[_memberStorageKey(workspaceId, member.uid)] = member;
  }

  @override
  Future<List<WorkspaceMemberModel>> listMembers(String workspaceId) async {
    final workspace = await getWorkspace(workspaceId);
    if (workspace == null) return [];
    final members = <WorkspaceMemberModel>[];
    for (final uid in workspace.memberIds) {
      final member = await getMember(workspaceId: workspaceId, uid: uid);
      if (member != null) members.add(member);
    }
    return members;
  }

  @override
  Future<List<WorkspaceMemberSummary>> listMemberSummaries(
    String workspaceId,
  ) async {
    final members = await listMembers(workspaceId);
    return members
        .map(
          (m) => WorkspaceMemberSummary(uid: m.uid, role: m.role),
        )
        .toList();
  }

  @override
  Future<WorkspaceMemberModel?> getMember({
    required String workspaceId,
    required String uid,
  }) async {
    return _members[_memberStorageKey(workspaceId, uid)];
  }

  @override
  Future<WorkspacePreferencesModel?> getWorkspacePreferences({
    required String uid,
    required String workspaceId,
  }) async {
    return _preferences[_preferencesStorageKey(uid, workspaceId)];
  }

  @override
  Future<void> saveWorkspacePreferences({
    required String uid,
    required WorkspacePreferencesModel preferences,
  }) async {
    _preferences[_preferencesStorageKey(uid, preferences.workspaceId)] =
        preferences;
  }

  @override
  Future<List<BoardDocumentModel>> listBoardsForWorkspace(
    String workspaceId,
  ) async {
    return _boards.values
        .where((b) => b.workspaceId == workspaceId)
        .toList(growable: false);
  }

  @override
  Future<BoardDocumentModel?> getBoard({
    required String workspaceId,
    required String boardId,
  }) async {
    return _boards[_boardStorageKey(workspaceId, boardId)];
  }

  @override
  Future<void> saveBoard(BoardDocumentModel board) async {
    _boards[_boardStorageKey(board.workspaceId, board.id)] = board;
  }

  @override
  Future<void> deleteBoard({
    required String workspaceId,
    required String boardId,
  }) async {
    _boards.remove(_boardStorageKey(workspaceId, boardId));
  }

  @override
  Future<void> deleteWorkspace({
    required String uid,
    required String workspaceId,
  }) async {
    final workspace = _workspaces.remove(workspaceId);
    final boardKeys = _boards.keys
        .where((k) => k.startsWith('$workspaceId|'))
        .toList();
    for (final key in boardKeys) {
      _boards.remove(key);
    }
    if (workspace != null) {
      for (final memberId in workspace.memberIds) {
        _members.remove(_memberStorageKey(workspaceId, memberId));
      }
    }
    _preferences.remove(_preferencesStorageKey(uid, workspaceId));
    final ids = _userWorkspaceIds[uid];
    ids?.remove(workspaceId);
  }

  String _inviteKey(String workspaceId, String inviteId) =>
      '$workspaceId|$inviteId';

  @override
  Future<WorkspaceInviteModel> createWorkspaceInvite({
    required String workspaceId,
    required String createdBy,
    required WorkspaceMemberRole role,
    String? email,
  }) async {
    final workspace = _workspaces[workspaceId];
    final invite = WorkspaceInviteModel(
      id: _uuid.v4(),
      workspaceId: workspaceId,
      token: _uuid.v4(),
      role: role,
      createdBy: createdBy,
      email: email,
      title: workspace?.title ?? '',
      rootBoardId: workspace?.rootBoardId ?? '',
      createdAt: DateTime.now(),
    );
    _invites[_inviteKey(workspaceId, invite.id)] = invite;
    return invite;
  }

  @override
  Future<List<WorkspaceInviteModel>> listWorkspaceInvites(
    String workspaceId,
  ) async {
    return _invites.values
        .where((invite) => invite.workspaceId == workspaceId)
        .toList();
  }

  @override
  Future<void> revokeWorkspaceInvite({
    required String workspaceId,
    required String inviteId,
  }) async {
    _invites.remove(_inviteKey(workspaceId, inviteId));
  }

  @override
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

  @override
  Future<void> acceptWorkspaceInvite({
    required String workspaceId,
    required String inviteId,
    required String token,
    required String uid,
  }) async {
    final invite = _invites[_inviteKey(workspaceId, inviteId)];
    if (invite == null) {
      throw StateError('Invite not found');
    }
    if (invite.token != token) {
      throw StateError('Invalid invite token');
    }
    final workspace = _workspaces[workspaceId];
    if (workspace == null) {
      throw StateError('Workspace not found');
    }
    if (!workspace.memberIds.contains(uid)) {
      _workspaces[workspaceId] = WorkspaceModel(
        id: workspace.id,
        title: workspace.title,
        description: workspace.description,
        ownerId: workspace.ownerId,
        memberIds: [...workspace.memberIds, uid],
        rootBoardId: workspace.rootBoardId,
        taskCount: workspace.taskCount,
        schemaVersion: workspace.schemaVersion,
        createdAt: workspace.createdAt,
        updatedAt: DateTime.now(),
      );
    }
    await saveMember(
      workspaceId: workspaceId,
      member: WorkspaceMemberModel(
        uid: uid,
        role: invite.role,
        addedAt: DateTime.now(),
      ),
    );
    _indexWorkspace(uid, workspaceId);
    _invites.remove(_inviteKey(workspaceId, inviteId));
  }

  @override
  Future<void> removeWorkspaceMember({
    required String workspaceId,
    required String actorUid,
    required String memberUid,
  }) {
    throw UnsupportedError('Workspace sharing requires the product app.');
  }

  @override
  Future<void> leaveWorkspace({
    required String workspaceId,
    required String uid,
  }) {
    throw UnsupportedError('Workspace sharing requires the product app.');
  }

  @override
  Future<WorkspaceMemberRole?> currentMemberRole({
    required String workspaceId,
    required String uid,
  }) async {
    final member = await getMember(workspaceId: workspaceId, uid: uid);
    return member?.role;
  }

  @override
  Future<WorkspaceModel> createWorkspace({
    required String uid,
    required String title,
  }) async {
    final now = DateTime.now();
    final workspaceId = _uuid.v4();
    final rootBoardId = _uuid.v4();

    final workspace = WorkspaceModel(
      id: workspaceId,
      title: title,
      ownerId: uid,
      memberIds: [uid],
      rootBoardId: rootBoardId,
      createdAt: now,
      updatedAt: now,
    );

    final rootBoard = BoardDocumentModel(
      id: rootBoardId,
      workspaceId: workspaceId,
      title: title,
      camera: const BoardGeometryModel(pan: Offset.zero, scale: 1),
      updatedAt: now,
    );

    await saveWorkspace(workspace);
    await saveBoard(rootBoard);
    await saveMember(
      workspaceId: workspaceId,
      member: WorkspaceMemberModel(
        uid: uid,
        role: WorkspaceMemberRole.owner,
        addedAt: now,
      ),
    );
    await saveWorkspacePreferences(
      uid: uid,
      preferences: WorkspacePreferencesModel(
        workspaceId: workspaceId,
        lastOpenedBoardId: rootBoardId,
      ),
    );
    _indexWorkspace(uid, workspaceId);
    return workspace;
  }
}
