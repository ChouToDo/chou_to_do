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

import 'package:chou_to_do_core/locale/get_storage_helper.dart';
import 'package:chou_to_do_core/model/board/board_document_model.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/user_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_invite_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_member_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_member_summary.dart';
import 'package:chou_to_do_core/model/workspace/workspace_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_preferences_model.dart';
import 'package:chou_to_do_core/repository/workspace_repository.dart';

class LocalWorkspaceRepository implements WorkspaceRepository {
  LocalWorkspaceRepository({GetStorageHelper? storage})
      : _storage = storage ?? GetStorageHelper();

  static const String localUserIdKey = 'localUserId';
  static final _uuid = Uuid();

  final GetStorageHelper _storage;

  String _userKey(String uid) => 'users/$uid';

  String _userWorkspaceIdsKey(String uid) => 'users/$uid/workspaceIds';

  String _preferencesKey(String uid, String workspaceId) =>
      'users/$uid/workspacePreferences/$workspaceId';

  String _workspaceKey(String workspaceId) => 'workspaces/$workspaceId';

  String _memberKey(String workspaceId, String uid) =>
      'workspaces/$workspaceId/members/$uid';

  String _boardKey(String workspaceId, String boardId) =>
      'workspaces/$workspaceId/boards/$boardId';

  @override
  Future<String> getOrCreateLocalUserId() async {
    final existing = _storage.read<String>(localUserIdKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final id = _uuid.v4();
    await _storage.write(localUserIdKey, id);
    final user = UserModel(
      uid: id,
      email: '',
      displayName: '',
      photoUrl: '',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    await saveUser(user);
    return id;
  }

  @override
  Future<UserModel> getCurrentUser() async {
    final uid = await getOrCreateLocalUserId();
    final map = _storage.read<Map<String, dynamic>>(_userKey(uid));
    if (map != null) {
      return UserModel.fromMap(map);
    }
    final user = UserModel(
      uid: uid,
      email: '',
      displayName: '',
      photoUrl: '',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    await saveUser(user);
    return user;
  }

  @override
  Future<void> saveUser(UserModel user) async {
    await _storage.write(_userKey(user.uid), {
      'uid': user.uid,
      'email': user.email,
      'displayName': user.displayName,
      'photoUrl': user.photoUrl,
      'createdAt': user.createdAt?.toUtc().toIso8601String(),
      'updatedAt': user.updatedAt?.toUtc().toIso8601String(),
    });
  }

  @override
  Future<List<WorkspaceModel>> listWorkspacesForUser(String uid) async {
    final ids = _storage.read<List<dynamic>>(_userWorkspaceIdsKey(uid));
    if (ids == null) return [];
    final workspaces = <WorkspaceModel>[];
    for (final id in ids) {
      final workspace = await getWorkspace(id.toString());
      if (workspace != null && workspace.memberIds.contains(uid)) {
        workspaces.add(workspace);
      }
    }
    workspaces.sort(
      (a, b) => (b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
          .compareTo(a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0)),
    );
    return workspaces;
  }

  @override
  Future<void> registerWorkspaceForUser({
    required String uid,
    required String workspaceId,
  }) async {
    await _addWorkspaceToUserIndex(uid, workspaceId);
  }

  Future<void> _addWorkspaceToUserIndex(String uid, String workspaceId) async {
    final ids = _storage.read<List<dynamic>>(_userWorkspaceIdsKey(uid)) ?? [];
    final list = ids.map((e) => e.toString()).toList();
    if (!list.contains(workspaceId)) {
      list.add(workspaceId);
      await _storage.write(_userWorkspaceIdsKey(uid), list);
    }
  }

  Future<void> _removeWorkspaceFromUserIndex(
    String uid,
    String workspaceId,
  ) async {
    final ids = _storage.read<List<dynamic>>(_userWorkspaceIdsKey(uid)) ?? [];
    final list = ids.map((e) => e.toString()).toList();
    if (list.remove(workspaceId)) {
      await _storage.write(_userWorkspaceIdsKey(uid), list);
    }
  }

  @override
  Future<WorkspaceModel?> getWorkspace(String workspaceId) async {
    final map = _storage.read<Map<String, dynamic>>(_workspaceKey(workspaceId));
    if (map == null) return null;
    return WorkspaceModel.fromMap(Map<String, dynamic>.from(map));
  }

  @override
  Future<void> saveWorkspace(WorkspaceModel workspace) async {
    await _storage.write(
      _workspaceKey(workspace.id),
      workspace.toMap(updatedAtOverride: DateTime.now()),
    );
  }

  @override
  Future<void> deleteWorkspace({
    required String uid,
    required String workspaceId,
  }) async {
    final workspace = await getWorkspace(workspaceId);
    final boards = await listBoardsForWorkspace(workspaceId);
    for (final board in boards) {
      await _storage.remove(_boardKey(workspaceId, board.id));
    }
    if (workspace != null) {
      for (final memberId in workspace.memberIds) {
        await _storage.remove(_memberKey(workspaceId, memberId));
      }
    }
    await _storage.remove(_workspaceKey(workspaceId));
    await _storage.remove(_preferencesKey(uid, workspaceId));
    await _removeWorkspaceFromUserIndex(uid, workspaceId);
  }

  @override
  Future<void> saveMember({
    required String workspaceId,
    required WorkspaceMemberModel member,
  }) async {
    await _storage.write(
      _memberKey(workspaceId, member.uid),
      member.toMap(),
    );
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
    final map = _storage.read<Map<String, dynamic>>(_memberKey(workspaceId, uid));
    if (map == null) return null;
    return WorkspaceMemberModel.fromMap(Map<String, dynamic>.from(map));
  }

  @override
  Future<WorkspacePreferencesModel?> getWorkspacePreferences({
    required String uid,
    required String workspaceId,
  }) async {
    final map = _storage.read<Map<String, dynamic>>(
      _preferencesKey(uid, workspaceId),
    );
    if (map == null) return null;
    return WorkspacePreferencesModel.fromMap(Map<String, dynamic>.from(map));
  }

  @override
  Future<void> saveWorkspacePreferences({
    required String uid,
    required WorkspacePreferencesModel preferences,
  }) async {
    await _storage.write(
      _preferencesKey(uid, preferences.workspaceId),
      preferences.toMap(),
    );
  }

  @override
  Future<List<BoardDocumentModel>> listBoardsForWorkspace(
    String workspaceId,
  ) async {
    final prefix = 'workspaces/$workspaceId/boards/';
    final keys = _storage.getStorage.getKeys().where(
          (k) => k.toString().startsWith(prefix),
        );
    final boards = <BoardDocumentModel>[];
    for (final key in keys) {
      final map = _storage.read<Map<String, dynamic>>(key.toString());
      if (map != null) {
        boards.add(BoardDocumentModel.fromMap(Map<String, dynamic>.from(map)));
      }
    }
    return boards;
  }

  @override
  Future<BoardDocumentModel?> getBoard({
    required String workspaceId,
    required String boardId,
  }) async {
    final map = _storage.read<Map<String, dynamic>>(
      _boardKey(workspaceId, boardId),
    );
    if (map == null) return null;
    return BoardDocumentModel.fromMap(Map<String, dynamic>.from(map));
  }

  @override
  Future<void> saveBoard(BoardDocumentModel board) async {
    await _storage.write(
      _boardKey(board.workspaceId, board.id),
      board.toMap(updatedAtOverride: DateTime.now()),
    );
  }

  @override
  Future<void> deleteBoard({
    required String workspaceId,
    required String boardId,
  }) async {
    await _storage.remove(_boardKey(workspaceId, boardId));
  }

  @override
  Future<List<WorkspaceInviteModel>> listWorkspaceInvites(
    String workspaceId,
  ) async =>
      [];

  @override
  Future<void> revokeWorkspaceInvite({
    required String workspaceId,
    required String inviteId,
  }) async {}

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
  Future<WorkspaceInviteModel> createWorkspaceInvite({
    required String workspaceId,
    required String createdBy,
    required WorkspaceMemberRole role,
    String? email,
  }) {
    throw UnsupportedError('Workspace invites require the product app.');
  }

  @override
  Future<void> acceptWorkspaceInvite({
    required String workspaceId,
    required String inviteId,
    required String token,
    required String uid,
  }) {
    throw UnsupportedError('Workspace invites require the product app.');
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

    final member = WorkspaceMemberModel(
      uid: uid,
      role: WorkspaceMemberRole.owner,
      addedAt: now,
    );

    final preferences = WorkspacePreferencesModel(
      workspaceId: workspaceId,
      lastOpenedBoardId: rootBoardId,
      boardStack: const [],
    );

    await saveWorkspace(workspace);
    await saveBoard(rootBoard);
    await saveMember(workspaceId: workspaceId, member: member);
    await saveWorkspacePreferences(uid: uid, preferences: preferences);
    await _addWorkspaceToUserIndex(uid, workspaceId);

    return workspace;
  }
}
