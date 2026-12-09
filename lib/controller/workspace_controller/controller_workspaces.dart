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

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:chou_to_do_core/model/board/board_document_model.dart';
import 'package:chou_to_do_core/model/board/board_item_model.dart';
import 'package:chou_to_do_core/model/project_model/project_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_member_summary.dart';
import 'package:chou_to_do_core/model/workspace/workspace_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_preferences_model.dart';
import 'package:chou_to_do_core/controller/app_controllers.dart'
    show isSignedIn, workspaceCloudRefreshEnabled, workspaceListRefreshHook;
import 'package:chou_to_do_core/controller/workspace_controller/workspace_thumbnail_service.dart';
import 'package:chou_to_do_core/repository/local_workspace_repository.dart';
import 'package:chou_to_do_core/repository/workspace_repository.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';

enum WorkspaceSyncStatus { idle, syncing, succeeded, failed }

class WorkspaceListEntry {
  WorkspaceListEntry({
    required this.workspace,
    required this.preferences,
    required this.previewItems,
    this.previewImageBytes,
    this.memberSummaries = const [],
  });

  final WorkspaceModel workspace;
  final WorkspacePreferencesModel preferences;
  final List<BoardItemModel> previewItems;
  final Uint8List? previewImageBytes;
  final List<WorkspaceMemberSummary> memberSummaries;

  WorkspaceListEntry copyWith({
    WorkspaceModel? workspace,
    WorkspacePreferencesModel? preferences,
    List<BoardItemModel>? previewItems,
    Uint8List? previewImageBytes,
    List<WorkspaceMemberSummary>? memberSummaries,
  }) {
    return WorkspaceListEntry(
      workspace: workspace ?? this.workspace,
      preferences: preferences ?? this.preferences,
      previewItems: previewItems ?? this.previewItems,
      previewImageBytes: previewImageBytes ?? this.previewImageBytes,
      memberSummaries: memberSummaries ?? this.memberSummaries,
    );
  }

  ProjectModel toProjectModel() {
    final updated = workspace.updatedAt;
    return ProjectModel(
      uid: workspace.id,
      title: workspace.title,
      description: workspace.description,
      category: '',
      taskCount: workspace.taskCount,
      editedAgo: _formatEditedAgo(updated),
      tagColor: CustomColors.signature,
      tagLabel: workspace.memberIds.length > 1 ? 'Shared' : '',
      isFavorite: preferences.isFavorite,
      previewItems: previewItems,
      previewImageBytes: previewImageBytes,
      avatarColors: _avatarColorsForMembers(memberSummaries),
      avatarPhotoUrls: memberSummaries.take(4).map((m) => m.photoUrl).toList(),
    );
  }

  static List<Color> _avatarColorsForMembers(
    List<WorkspaceMemberSummary> members,
  ) {
    if (members.isEmpty) return const [];
    return members.take(4).map((m) {
      final code = m.uid.hashCode.abs();
      return CustomColors.signature.withValues(
        alpha: 0.35 + (code % 50) / 100,
      );
    }).toList();
  }

  static String _formatEditedAgo(DateTime? updatedAt) {
    if (updatedAt == null) return '';
    final diff = DateTime.now().difference(updatedAt);
    if (diff.inMinutes < 1) return 'Edited just now';
    if (diff.inHours < 1) return 'Edited ${diff.inMinutes}m ago';
    if (diff.inDays < 1) return 'Edited ${diff.inHours}h ago';
    if (diff.inDays < 7) return 'Edited ${diff.inDays}d ago';
    return 'Edited ${updatedAt.toLocal().toString().split(' ').first}';
  }
}

class ControllerWorkspaces extends ChangeNotifier {
  ControllerWorkspaces({
    WorkspaceRepository? repository,
  }) : _repository = repository ?? LocalWorkspaceRepository();

  final WorkspaceRepository _repository;

  bool _initialized = false;
  bool _loading = false;
  int? _refreshEpoch;
  Future<void>? _pendingOpenPersist;
  WorkspaceSyncStatus? _syncStatus;
  int? _syncResultSeq;
  String? _currentUserId;
  List<WorkspaceListEntry> _entries = [];

  bool get isLoading => _loading;
  WorkspaceSyncStatus get syncStatus =>
      _syncStatus ?? WorkspaceSyncStatus.idle;
  int get syncResultSeq => _syncResultSeq ?? 0;
  List<WorkspaceListEntry> get entries => List.unmodifiable(_entries);
  String? get currentUserId => _currentUserId;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    await refresh();
  }

  Future<List<WorkspaceListEntry>> _buildEntries(
    String userId, {
    required bool includeMemberSummaries,
  }) async {
    final existingById = {
      for (final entry in _entries) entry.workspace.id: entry,
    };
    final workspaces = await _repository.listWorkspacesForUser(userId);
    final entries = <WorkspaceListEntry>[];
    for (final workspace in workspaces) {
      final preferences = await _repository.getWorkspacePreferences(
            uid: userId,
            workspaceId: workspace.id,
          ) ??
          WorkspacePreferencesModel(
            workspaceId: workspace.id,
            lastOpenedBoardId: workspace.rootBoardId,
          );
      final rootDoc = await _repository.getBoard(
        workspaceId: workspace.id,
        boardId: workspace.rootBoardId,
      );
      final previewItems = rootDoc != null
          ? List<BoardItemModel>.from(rootDoc.items)
          : <BoardItemModel>[];
      final previewImageBytes =
          await WorkspaceThumbnailService.instance.load(workspace.id);
      var memberSummaries = existingById[workspace.id]?.memberSummaries ??
          const <WorkspaceMemberSummary>[];
      if (includeMemberSummaries) {
        try {
          memberSummaries =
              await _repository.listMemberSummaries(workspace.id);
        } catch (e) {
          debugPrint('Workspace member summaries failed: $e');
        }
      }
      entries.add(
        WorkspaceListEntry(
          workspace: workspace,
          preferences: preferences,
          previewItems: previewItems,
          previewImageBytes: previewImageBytes,
          memberSummaries: memberSummaries,
        ),
      );
    }
    return entries;
  }

  /// Marks [workspaceId] as most recently opened locally right away and
  /// persists the updated timestamp without blocking navigation.
  Future<void> markWorkspaceOpened(String workspaceId) async {
    final now = DateTime.now();
    final idx = _entries.indexWhere((e) => e.workspace.id == workspaceId);
    WorkspaceModel? updated;
    if (idx >= 0) {
      updated = _entries[idx].workspace.copyWith(updatedAt: now);
      final moved = _entries[idx].copyWith(workspace: updated);
      _entries.removeAt(idx);
      _entries.insert(0, moved);
      notifyListeners();
    }

    final future = () async {
      try {
        final stored = await _repository.getWorkspace(workspaceId);
        final toSave = (stored ?? updated)?.copyWith(updatedAt: now);
        if (toSave != null) {
          await _repository.saveWorkspace(toSave);
        }
      } catch (e) {
        debugPrint('Mark workspace opened failed: $e');
      }
    }();
    _pendingOpenPersist = future;
    await future;
    if (identical(_pendingOpenPersist, future)) {
      _pendingOpenPersist = null;
    }
  }

  Future<void> refresh() async {
    final epoch = (_refreshEpoch ?? 0) + 1;
    _refreshEpoch = epoch;
    _loading = true;
    notifyListeners();
    try {
      final pendingOpen = _pendingOpenPersist;
      if (pendingOpen != null) {
        await pendingOpen;
        if (epoch != _refreshEpoch) return;
      }
      _currentUserId = await _repository.getOrCreateLocalUserId();
      final hook = workspaceListRefreshHook;
      final cloudOk =
          isSignedIn && (workspaceCloudRefreshEnabled?.call() ?? true);
      final willSyncCloud = hook != null && cloudOk;

      // Publish locally cached entries first so openings and edits appear
      // immediately without waiting on cloud sync or member lookups.
      final localEntries = await _buildEntries(
        _currentUserId!,
        includeMemberSummaries: !willSyncCloud,
      );
      if (epoch != _refreshEpoch) return;
      _entries = localEntries;

      if (willSyncCloud) {
        _syncStatus = WorkspaceSyncStatus.syncing;
        notifyListeners();
        var syncFailed = false;
        try {
          await hook(_currentUserId!).timeout(const Duration(seconds: 8));
        } catch (e, st) {
          syncFailed = true;
          debugPrint('Workspace cloud refresh failed: $e\n$st');
        }
        if (epoch != _refreshEpoch) return;
        final syncedEntries = await _buildEntries(
          _currentUserId!,
          includeMemberSummaries: true,
        );
        if (epoch != _refreshEpoch) return;
        _entries = syncedEntries;
        _syncStatus = syncFailed
            ? WorkspaceSyncStatus.failed
            : WorkspaceSyncStatus.succeeded;
        _syncResultSeq = (_syncResultSeq ?? 0) + 1;
      } else {
        _syncStatus = WorkspaceSyncStatus.idle;
      }
    } catch (e, st) {
      debugPrint('Workspace refresh failed: $e\n$st');
      if (epoch == _refreshEpoch) {
        _syncStatus = WorkspaceSyncStatus.failed;
        _syncResultSeq = (_syncResultSeq ?? 0) + 1;
      }
    } finally {
      if (epoch == _refreshEpoch) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<WorkspaceModel> createWorkspace({String title = 'New Workspace'}) async {
    final uid = _currentUserId ?? await _repository.getOrCreateLocalUserId();
    _currentUserId = uid;
    final workspace = await _repository.createWorkspace(uid: uid, title: title);
    await refresh();
    return workspace;
  }

  Future<void> editWorkspace(
    String workspaceId, {
    required String title,
    required String description,
  }) async {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) return;
    final workspace = await _repository.getWorkspace(workspaceId);
    if (workspace == null) return;

    final now = DateTime.now();
    await _repository.saveWorkspace(
      workspace.copyWith(
        title: trimmedTitle,
        description: description.trim(),
        updatedAt: now,
      ),
    );

    final rootDoc = await _repository.getBoard(
      workspaceId: workspaceId,
      boardId: workspace.rootBoardId,
    );
    if (rootDoc != null) {
      final board = rootDoc.toBoardModel();
      if (board.title != trimmedTitle) {
        board.title = trimmedTitle;
        await _repository.saveBoard(
          BoardDocumentModel.fromBoardModel(
            workspaceId: workspaceId,
            board: board,
            updatedAt: now,
          ),
        );
      }
    }

    await refresh();
  }

  Future<void> renameWorkspace(String workspaceId, String title) async {
    final workspace = await _repository.getWorkspace(workspaceId);
    if (workspace == null) return;
    await editWorkspace(
      workspaceId,
      title: title,
      description: workspace.description,
    );
  }

  Future<void> deleteWorkspace(String workspaceId) async {
    final uid = _currentUserId ?? await _repository.getOrCreateLocalUserId();
    await _repository.deleteWorkspace(uid: uid, workspaceId: workspaceId);
    await WorkspaceThumbnailService.instance.delete(workspaceId);
    await refresh();
  }

  Future<void> setFavorite(String workspaceId, bool isFavorite) async {
    final uid = _currentUserId ?? await _repository.getOrCreateLocalUserId();
    final workspace = await _repository.getWorkspace(workspaceId);
    if (workspace == null) return;
    final existing = await _repository.getWorkspacePreferences(
          uid: uid,
          workspaceId: workspaceId,
        ) ??
        WorkspacePreferencesModel(
          workspaceId: workspaceId,
          lastOpenedBoardId: workspace.rootBoardId,
        );
    await _repository.saveWorkspacePreferences(
      uid: uid,
      preferences: existing.copyWith(isFavorite: isFavorite),
    );
    await refresh();
  }

  WorkspaceRepository get repository => _repository;
}