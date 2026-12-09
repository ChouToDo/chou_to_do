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
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import 'package:chou_to_do_core/model/board/board_connection_geometry.dart';
import 'package:chou_to_do_core/model/board/board_connection_map_codec.dart';
import 'package:chou_to_do_core/model/board/board_connection_model.dart';
import 'package:chou_to_do_core/model/board/board_document_model.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_item_model.dart';
import 'package:chou_to_do_core/model/board/board_link_model.dart';
import 'package:chou_to_do_core/model/board/board_model.dart';
import 'package:chou_to_do_core/model/board/board_calendar_model.dart';
import 'package:chou_to_do_core/model/board/board_color_model.dart';
import 'package:chou_to_do_core/model/board/board_header_model.dart';
import 'package:chou_to_do_core/model/board/board_note_model.dart';
import 'package:chou_to_do_core/model/board/board_task_model.dart';
import 'package:chou_to_do_core/model/board/board_voice_model.dart';
import 'package:chou_to_do_core/model/board/board_image_model.dart';
import 'package:chou_to_do_core/model/board/board_video_model.dart';
import 'package:chou_to_do_core/model/board/board_embed_model.dart';
import 'package:chou_to_do_core/model/board/board_file_model.dart';
import 'package:chou_to_do_core/model/board/board_map_model.dart';
import 'package:chou_to_do_core/model/board/board_kanban_model.dart';
import 'package:chou_to_do_core/model/board/board_group_color_recents.dart';
import 'package:chou_to_do_core/model/board/board_assistant_edit.dart';
import 'package:chou_to_do_core/model/board/board_assistant_layout.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/utils/workspace_thumbnail_framing.dart';
import 'package:chou_to_do_core/controller/voice_controller/voice_audio_service.dart';
import 'package:chou_to_do_core/controller/image_controller/image_asset_service.dart';
import 'package:chou_to_do_core/controller/video_controller/video_asset_service.dart';
import 'package:chou_to_do_core/controller/file_controller/file_asset_service.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_file_preview_dialog.dart';
import 'package:chou_to_do_core/controller/video_controller/video_metadata.dart';
import 'package:chou_to_do_core/controller/image_controller/image_aspect.dart';
import 'package:chou_to_do_core/repository/in_memory_workspace_repository.dart';
import 'package:chou_to_do_core/repository/local_workspace_repository.dart';
import 'package:chou_to_do_core/repository/workspace_repository.dart';
import 'package:chou_to_do_core/model/board/board_item_map_codec.dart';
import 'package:chou_to_do_core/model/board/board_page_geometry.dart';
import 'package:chou_to_do_core/model/workspace/workspace_member_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_preferences_model.dart';
import 'package:chou_to_do_core/repository/board_live_sync.dart';
import 'package:chou_to_do_core/controller/board_controller/board_history.dart';

/// Item counts for automated and manual board load tests.
class BoardStressCounts {
  static const int widgetTestNotes = 200;
  static const int widgetTestLinks = 20;
  static const int debugSeedNotes = 500;
  static const int debugSeedLinks = 20;
}

class ControllerBoard extends ChangeNotifier {
  static const String rootBoardId = 'root';
  static const Duration _saveDebounce = Duration(milliseconds: 400);
  static const Duration _cameraPersistDebounce = Duration(seconds: 2);
  static const Duration _cursorThrottle = Duration(milliseconds: 80);
  static const double _cursorMinDelta = 4;

  ControllerBoard({
    WorkspaceRepository? repository,
    bool enablePersistence = false,
    VoiceAudioService? voiceAudioService,
    ImageAssetService? imageAssetService,
    VideoAssetService? videoAssetService,
    FileAssetService? fileAssetService,
  }) : _repository =
           repository ??
           (enablePersistence
               ? LocalWorkspaceRepository()
               : InMemoryWorkspaceRepository()),
       _enablePersistence = enablePersistence,
       _voiceAudioService = voiceAudioService,
       _imageAssetService = imageAssetService,
       _videoAssetService = videoAssetService,
       _fileAssetService = fileAssetService {
    _resetToDefaultInMemoryBoard(syncCamera: false);
    cameraNotifier = ValueNotifier<BoardGeometryModel>(_current.camera);
    cameraGestureActive = ValueNotifier<bool>(false);
  }

  final WorkspaceRepository _repository;
  final bool _enablePersistence;
  VoiceAudioService? _voiceAudioService;
  ImageAssetService? _imageAssetService;
  VideoAssetService? _videoAssetService;
  FileAssetService? _fileAssetService;
  final BoardGroupColorRecents _groupColorRecents = BoardGroupColorRecents();

  /// Most recently used group-bar colors (up to four), for quick pick.
  List<int> get recentGroupColorValues => _groupColorRecents.values;

  void attachVoiceAudioService(VoiceAudioService service) {
    _voiceAudioService = service;
  }

  void attachImageAssetService(ImageAssetService service) {
    _imageAssetService = service;
  }

  void attachVideoAssetService(VideoAssetService service) {
    _videoAssetService = service;
  }

  void attachFileAssetService(FileAssetService service) {
    _fileAssetService = service;
  }

  static const _uuid = Uuid();

  String? _workspaceId;
  String? _userId;
  Timer? _saveTimer;
  Timer? _cameraSaveTimer;
  bool _persistInFlight = false;
  bool _persistPending = false;
  final Set<String> _deletedBoardIds = {};
  final Set<String> _dirtyBoardIds = {};
  bool _workspaceDirty = false;
  bool _prefsDirty = false;
  WorkspaceModel? _cachedWorkspace;
  bool _cachedFavorite = false;
  WorkspaceMemberRole? _memberRole;
  BoardLiveSync? _liveSync;
  StreamSubscription<BoardLiveItemPatch>? _livePatchSubscription;
  StreamSubscription<BoardLiveConnectionPatch>? _liveConnectionSubscription;
  StreamSubscription<List<BoardLiveCursor>>? _liveCursorSubscription;
  final Map<String, String> _liveItemFingerprints = {};
  final Map<String, String> _liveConnectionFingerprints = {};
  Timer? _cursorThrottleTimer;
  Offset? _lastPublishedCursor;
  DateTime? _lastCursorPublishAt;
  Offset? _pendingCursor;

  int _nextZIndex = 1;
  int _legacyId = 1;
  List<BoardItemModel>? _sortedItems;
  bool _pendingWidgetRecoveryAfterLoad = false;
  bool _isDisposed = false;

  void _resetToDefaultInMemoryBoard({bool syncCamera = true}) {
    _boards
      ..clear()
      ..[rootBoardId] = BoardModel(id: rootBoardId, title: 'Board', items: []);
    _currentBoardId = rootBoardId;
    _rootBoardId = rootBoardId;
    _boardStack.clear();
    _nextZIndex = 1;
    _legacyId = 1;
    _deletedBoardIds.clear();
    _clearDirtyState();
    _cachedWorkspace = null;
    _memberRole = null;
    pinnedItemId = null;
    selectedConnectionId = null;
    _selectedItemIds = {};
    marqueeScreenRect = null;
    _groupDragStartPositions = null;
    draggingItemId = null;
    _connectionDraftFromId = null;
    _connectionDraftFromSide = null;
    _connectionDraftWorldEnd = null;
    if (liveDragPositions.value.isNotEmpty) {
      liveDragPositions.value = const {};
    }
    if (remoteCursors.value.isNotEmpty) {
      remoteCursors.value = const [];
    }
    _liveItemFingerprints.clear();
    _liveConnectionFingerprints.clear();
    _resetCursorPublishState();
    _invalidateSortedItems();
    if (syncCamera) {
      _syncCameraNotifier();
    }
    _clearHistory();
  }

  String _newId(String prefix) =>
      _enablePersistence ? _uuid.v4() : '$prefix${_legacyId++}';

  /// Public id allocator so the assistant can import generated images first.
  String newAssistantItemId(String prefix) => _newId(prefix);

  String? get workspaceId => _workspaceId;

  bool get enablePersistence => _enablePersistence;

  bool get canEditWorkspaceContent {
    if (_memberRole == WorkspaceMemberRole.viewer) return false;
    if (_memberRole == null &&
        _cachedWorkspace != null &&
        _userId != null &&
        _cachedWorkspace!.ownerId.isNotEmpty &&
        _cachedWorkspace!.ownerId != _userId) {
      return false;
    }
    return true;
  }

  bool get _readOnly => !canEditWorkspaceContent;

  WorkspaceMemberRole? get memberRole => _memberRole;

  @visibleForTesting
  void debugSetMemberRole(WorkspaceMemberRole? role) {
    if (_memberRole == role) return;
    _memberRole = role;
    notifyListeners();
  }

  bool get hasLiveSyncAttached => _liveSync != null;

  void attachLiveSync(BoardLiveSync liveSync) {
    _liveSync = liveSync;
    _livePatchSubscription?.cancel();
    _livePatchSubscription = liveSync.onRemoteItemPatches.listen(
      _applyRemoteItemPatch,
    );
    _liveConnectionSubscription?.cancel();
    _liveConnectionSubscription = liveSync.onRemoteConnectionPatches.listen(
      _applyRemoteConnectionPatch,
    );
    _liveCursorSubscription?.cancel();
    _liveCursorSubscription = liveSync.remoteCursors.listen((cursors) {
      if (_isDisposed) return;
      remoteCursors.value = List<BoardLiveCursor>.unmodifiable(cursors);
    });
  }

  /// Joins the live-sync session for the currently loaded workspace (used when
  /// signing in while a board is already open).
  Future<void> joinActiveLiveSessionIfLoaded() async {
    if (_isDisposed || _liveSync == null) return;
    final workspaceId = _workspaceId;
    if (workspaceId == null || workspaceId.isEmpty) return;
    try {
      _userId = await _repository.getOrCreateLocalUserId();
      final user = await _repository.getCurrentUser();
      await _liveSync!.joinSession(
        workspaceId: workspaceId,
        uid: _userId!,
        displayName: user.preferredDisplayName,
        boardId: _currentBoardId,
      );
    } catch (e, st) {
      debugPrint('Live sync join failed: $e\n$st');
    }
  }

  /// Detaches live-sync subscriptions and leaves any active session (e.g. on
  /// sign-out / guest mode).
  Future<void> detachLiveSync() async {
    final previous = _liveSync;
    _liveSync = null;
    await _livePatchSubscription?.cancel();
    _livePatchSubscription = null;
    await _liveConnectionSubscription?.cancel();
    _liveConnectionSubscription = null;
    await _liveCursorSubscription?.cancel();
    _liveCursorSubscription = null;
    _resetCursorPublishState();
    if (!_isDisposed && remoteCursors.value.isNotEmpty) {
      remoteCursors.value = const [];
    }
    if (previous != null) {
      try {
        await previous.leaveSession();
      } catch (e) {
        debugPrint('Live sync detach failed: $e');
      }
    }
  }

  String _liveItemKey(String boardId, String itemId) => '$boardId\u001f$itemId';

  String _liveConnectionKey(String boardId, String connectionId) =>
      '$boardId\u001f$connectionId';

  String _connectionFingerprint(BoardConnectionModel connection) =>
      jsonEncode(BoardConnectionMapCodec.connectionToMap(connection));

  void _seedLiveItemFingerprints() {
    _liveItemFingerprints.clear();
    _liveConnectionFingerprints.clear();
    for (final board in _boards.values) {
      for (final item in board.items) {
        _liveItemFingerprints[_liveItemKey(board.id, item.id)] =
            jsonEncode(BoardItemMapCodec.itemToMap(item));
      }
      for (final connection in board.connections) {
        _liveConnectionFingerprints[_liveConnectionKey(
              board.id,
              connection.id,
            )] =
            _connectionFingerprint(connection);
      }
    }
  }

  void _publishLiveItemChanges(String workspaceId, BoardModel board) {
    final sync = _liveSync;
    if (sync == null) return;
    final seen = <String>{};
    for (final item in board.items) {
      final key = _liveItemKey(board.id, item.id);
      seen.add(key);
      final encoded = jsonEncode(BoardItemMapCodec.itemToMap(item));
      if (_liveItemFingerprints[key] == encoded) continue;
      _liveItemFingerprints[key] = encoded;
      sync.publishItemPatch(
        BoardLiveItemPatch(
          workspaceId: workspaceId,
          boardId: board.id,
          itemId: item.id,
          payload: BoardItemMapCodec.itemToMap(item),
        ),
      );
    }
    final prefix = '${board.id}\u001f';
    final stale = _liveItemFingerprints.keys
        .where((key) => key.startsWith(prefix) && !seen.contains(key))
        .toList();
    for (final key in stale) {
      final itemId = key.substring(prefix.length);
      _liveItemFingerprints.remove(key);
      sync.publishItemPatch(
        BoardLiveItemPatch(
          workspaceId: workspaceId,
          boardId: board.id,
          itemId: itemId,
          payload: const {},
          deleted: true,
        ),
      );
    }
    _publishLiveConnectionChanges(workspaceId, board);
  }

  void _publishLiveConnectionChanges(String workspaceId, BoardModel board) {
    final sync = _liveSync;
    if (sync == null) return;
    final seen = <String>{};
    for (final connection in board.connections) {
      final key = _liveConnectionKey(board.id, connection.id);
      seen.add(key);
      final encoded = _connectionFingerprint(connection);
      if (_liveConnectionFingerprints[key] == encoded) continue;
      _liveConnectionFingerprints[key] = encoded;
      sync.publishConnectionPatch(
        BoardLiveConnectionPatch(
          workspaceId: workspaceId,
          boardId: board.id,
          connectionId: connection.id,
          payload: BoardConnectionMapCodec.connectionToMap(connection),
        ),
      );
    }
    final prefix = '${board.id}\u001f';
    final stale = _liveConnectionFingerprints.keys
        .where((key) => key.startsWith(prefix) && !seen.contains(key))
        .toList();
    for (final key in stale) {
      final connectionId = key.substring(prefix.length);
      _liveConnectionFingerprints.remove(key);
      sync.publishConnectionPatch(
        BoardLiveConnectionPatch(
          workspaceId: workspaceId,
          boardId: board.id,
          connectionId: connectionId,
          payload: const {},
          deleted: true,
        ),
      );
    }
  }

  void _dropConnectionsReferencingOn(
    BoardModel board, {
    required String itemId,
  }) {
    board.connections.removeWhere((connection) {
      if (!connection.referencesItem(itemId)) return false;
      _liveConnectionFingerprints.remove(
        _liveConnectionKey(board.id, connection.id),
      );
      return true;
    });
    if (selectedConnectionId != null &&
        board.id == _currentBoardId &&
        !board.connections.any((c) => c.id == selectedConnectionId)) {
      selectedConnectionId = null;
    }
  }

  Future<void> _applyRemoteItemPatch(BoardLiveItemPatch patch) async {
    if (patch.workspaceId != _workspaceId) return;
    if (draggingItemId != null && draggingItemId == patch.itemId) return;
    final board = _boards[patch.boardId];
    if (board == null) return;
    final key = _liveItemKey(patch.boardId, patch.itemId);
    if (patch.deleted) {
      board.items.removeWhere((item) => item.id == patch.itemId);
      _liveItemFingerprints.remove(key);
      _dropConnectionsReferencingOn(board, itemId: patch.itemId);
    } else {
      final item = BoardItemMapCodec.itemFromMap(
        patch.payload,
        id: patch.itemId,
      );
      final index = board.items.indexWhere((e) => e.id == patch.itemId);
      if (index >= 0) {
        board.items[index] = item;
      } else {
        board.items.add(item);
      }
      _liveItemFingerprints[key] = jsonEncode(patch.payload);
      _growPageToFitItemOn(board, item);
    }
    _invalidateSortedItems();
    notifyListeners();
  }

  Future<void> _applyRemoteConnectionPatch(
    BoardLiveConnectionPatch patch,
  ) async {
    if (patch.workspaceId != _workspaceId) return;
    final board = _boards[patch.boardId];
    if (board == null) return;
    final key = _liveConnectionKey(patch.boardId, patch.connectionId);
    if (patch.deleted) {
      board.connections.removeWhere(
        (connection) => connection.id == patch.connectionId,
      );
      _liveConnectionFingerprints.remove(key);
      if (selectedConnectionId == patch.connectionId &&
          board.id == _currentBoardId) {
        selectedConnectionId = null;
      }
    } else {
      final connection = BoardConnectionMapCodec.connectionFromMap(
        patch.payload,
        id: patch.connectionId,
      );
      if (connection.fromItemId.isEmpty || connection.toItemId.isEmpty) {
        return;
      }
      final index = board.connections.indexWhere(
        (existing) => existing.id == patch.connectionId,
      );
      if (index >= 0) {
        board.connections[index] = connection;
      } else if (!board.connections.any(
        (existing) => existing.matchesEndpoints(
          fromId: connection.fromItemId,
          fromSide: connection.fromSide,
          toId: connection.toItemId,
          toSide: connection.toSide,
        ),
      )) {
        board.connections.add(connection);
      }
      _liveConnectionFingerprints[key] = jsonEncode(patch.payload);
    }
    notifyListeners();
  }

  void publishCursor(Offset world) {
    if (_liveSync == null) return;
    final last = _lastPublishedCursor;
    if (last != null && (world - last).distance < _cursorMinDelta) {
      return;
    }
    final now = DateTime.now();
    final elapsed = _lastCursorPublishAt == null
        ? _cursorThrottle
        : now.difference(_lastCursorPublishAt!);
    if (elapsed >= _cursorThrottle) {
      _flushCursor(world);
      return;
    }
    _pendingCursor = world;
    _cursorThrottleTimer ??= Timer(_cursorThrottle - elapsed, () {
      _cursorThrottleTimer = null;
      final pending = _pendingCursor;
      if (pending != null) {
        _flushCursor(pending);
      }
    });
  }

  void _flushCursor(Offset world) {
    if (_isDisposed || _liveSync == null) return;
    _pendingCursor = null;
    _lastPublishedCursor = world;
    _lastCursorPublishAt = DateTime.now();
    _liveSync?.publishPresence(worldX: world.dx, worldY: world.dy);
  }

  void _resetCursorPublishState() {
    _cursorThrottleTimer?.cancel();
    _cursorThrottleTimer = null;
    _pendingCursor = null;
    _lastPublishedCursor = null;
    _lastCursorPublishAt = null;
  }

  void _syncLiveSessionBoard() {
    _resetCursorPublishState();
    if (remoteCursors.value.isNotEmpty) {
      remoteCursors.value = const [];
    }
    final sync = _liveSync;
    if (sync == null) return;
    unawaited(sync.setSessionBoard(_currentBoardId));
  }

  /// Applies a full remote board document streamed from Cloud Firestore for
  /// shared team workspaces without disrupting the local user's camera or drag.
  void applyRemoteBoardDocument(BoardDocumentModel doc) {
    if (doc.workspaceId != _workspaceId) return;
    if (draggingItemId != null) return;
    if (_persistInFlight || _dirtyBoardIds.contains(doc.id)) return;

    final incoming = doc.toBoardModel();
    final existing = _boards[doc.id];
    if (existing != null) {
      incoming.camera = existing.camera;
    }
    _boards[doc.id] = incoming;
    for (final item in incoming.items) {
      _growPageToFitItemOn(incoming, item);
      _liveItemFingerprints[_liveItemKey(incoming.id, item.id)] =
          jsonEncode(BoardItemMapCodec.itemToMap(item));
    }
    for (final connection in incoming.connections) {
      _liveConnectionFingerprints[_liveConnectionKey(
            incoming.id,
            connection.id,
          )] =
          _connectionFingerprint(connection);
    }
    _recomputeZIndexSeed();
    if (doc.id == _currentBoardId) {
      _invalidateSortedItems();
      notifyListeners();
    }
  }

  Future<void> loadWorkspace({
    required String workspaceId,
    String? userId,
  }) async {
    _memberRole = null;
    try {
      _workspaceId = workspaceId;
      _userId = userId ?? await _repository.getOrCreateLocalUserId();
      final workspace = await _repository.getWorkspace(workspaceId);
      if (workspace == null) {
        _resetToDefaultInMemoryBoard();
        notifyListeners();
        return;
      }

      final boardDocs = await _repository.listBoardsForWorkspace(workspaceId);
      _boards.clear();
      for (final doc in boardDocs) {
        _boards[doc.id] = doc.toBoardModel();
      }
      if (!_boards.containsKey(workspace.rootBoardId)) {
        _boards[workspace.rootBoardId] = BoardModel(
          id: workspace.rootBoardId,
          title: workspace.title,
          items: [],
        );
      }

      final preferences =
          await _repository.getWorkspacePreferences(
            uid: _userId!,
            workspaceId: workspaceId,
          ) ??
          WorkspacePreferencesModel(
            workspaceId: workspaceId,
            lastOpenedBoardId: workspace.rootBoardId,
          );

      var currentId = preferences.lastOpenedBoardId;
      if (!_boards.containsKey(currentId)) {
        currentId = workspace.rootBoardId;
      }
      _currentBoardId = currentId;
      _rootBoardId = workspace.rootBoardId;
      _boardStack
        ..clear()
        ..addAll(preferences.boardStack.where((id) => _boards.containsKey(id)));

      _recomputeZIndexSeed();
      _deletedBoardIds.clear();
      _cachedWorkspace = workspace;
      _cachedFavorite = preferences.isFavorite;
      _memberRole = await _repository.currentMemberRole(
        workspaceId: workspaceId,
        uid: _userId!,
      );
      _clearDirtyState();
      if (_liveSync != null) {
        try {
          final user = await _repository.getCurrentUser();
          await _liveSync!.joinSession(
            workspaceId: workspaceId,
            uid: _userId!,
            displayName: user.preferredDisplayName,
            boardId: _currentBoardId,
          );
        } catch (e, st) {
          debugPrint('Live sync join failed: $e\n$st');
        }
      }
      _invalidateSortedItems();
      _migrateLoadedPages(markDirty: true);
      _seedLiveItemFingerprints();
      _pendingWidgetRecoveryAfterLoad = true;
      _clearHistory();
      notifyListeners();
    } catch (e, st) {
      debugPrint('loadWorkspace failed: $e\n$st');
      _workspaceId = workspaceId;
      _resetToDefaultInMemoryBoard();
      notifyListeners();
    }
  }

  void _clearDirtyState() {
    _dirtyBoardIds.clear();
    _workspaceDirty = false;
    _prefsDirty = false;
  }

  void _markBoardDirty(String boardId) {
    if (boardId.isNotEmpty) {
      _dirtyBoardIds.add(boardId);
    }
  }

  void _recomputeZIndexSeed() {
    var maxZ = 0;
    for (final board in _boards.values) {
      for (final item in board.items) {
        if (item.zIndex > maxZ) maxZ = item.zIndex;
      }
    }
    _nextZIndex = maxZ + 1;
  }

  int _countTasksInWorkspace() {
    var count = 0;
    for (final board in _boards.values) {
      for (final item in board.items) {
        if (item is BoardTaskModel) {
          count += item.items.isEmpty ? 1 : item.items.length;
        } else if (item is BoardKanbanModel) {
          count += item.cards.length;
        }
      }
    }
    return count;
  }

  void _schedulePersist({bool touchPrefs = false}) {
    if (_readOnly) return;
    if (!_enablePersistence || _workspaceId == null || _userId == null) return;
    _markBoardDirty(_currentBoardId);
    _workspaceDirty = true;
    if (touchPrefs) _prefsDirty = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(_saveDebounce, () {
      unawaited(persistNow());
    });
  }

  /// Camera moves coalesce on a longer timer so pan/zoom does not flush the workspace on every frame.
  void _scheduleCameraPersist() {
    if (_readOnly) return;
    if (!_enablePersistence || _workspaceId == null || _userId == null) return;
    _markBoardDirty(_currentBoardId);
    _cameraSaveTimer?.cancel();
    _cameraSaveTimer = Timer(_cameraPersistDebounce, () {
      unawaited(persistNow());
    });
  }

  Future<void> persistNow() async {
    if (_readOnly) return;
    if (!_enablePersistence || _workspaceId == null || _userId == null) return;
    if (_persistInFlight) {
      _persistPending = true;
      return;
    }
    _persistInFlight = true;
    _saveTimer?.cancel();
    _cameraSaveTimer?.cancel();
    final workspaceId = _workspaceId!;
    final userId = _userId!;

    try {
      if (_dirtyBoardIds.isEmpty &&
          _deletedBoardIds.isEmpty &&
          !_workspaceDirty &&
          !_prefsDirty) {
        return;
      }

      var workspace = _cachedWorkspace;
      if (workspace == null || workspace.id != workspaceId) {
        workspace = await _repository.getWorkspace(workspaceId);
        if (workspace == null) return;
        _cachedWorkspace = workspace;
      }

      final dirtyBoardSnapshot = _dirtyBoardIds.toList();
      for (final boardId in dirtyBoardSnapshot) {
        final board = _boards[boardId];
        if (board == null) continue;
        final doc = BoardDocumentModel.fromBoardModel(
          workspaceId: workspaceId,
          board: board,
          updatedAt: DateTime.now(),
        );
        await _repository.saveBoard(doc);
        _publishLiveItemChanges(workspaceId, board);
      }
      _dirtyBoardIds.clear();

      for (final boardId in _deletedBoardIds) {
        await _repository.deleteBoard(
          workspaceId: workspaceId,
          boardId: boardId,
        );
      }
      _deletedBoardIds.clear();

      if (_workspaceDirty) {
        final root = _boards[workspace.rootBoardId];
        final updatedWorkspace = workspace.copyWith(
          title: root?.title ?? workspace.title,
          taskCount: _countTasksInWorkspace(),
          updatedAt: DateTime.now(),
        );
        await _repository.saveWorkspace(updatedWorkspace);
        _cachedWorkspace = updatedWorkspace;
        _workspaceDirty = false;
      }

      if (_prefsDirty) {
        final preferences = WorkspacePreferencesModel(
          workspaceId: workspaceId,
          isFavorite: _cachedFavorite,
          lastOpenedBoardId: _currentBoardId,
          boardStack: List<String>.from(_boardStack),
        );
        await _repository.saveWorkspacePreferences(
          uid: userId,
          preferences: preferences,
        );
        _prefsDirty = false;
      }
    } finally {
      _persistInFlight = false;
      if (_persistPending) {
        _persistPending = false;
        unawaited(persistNow());
      }
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _saveTimer?.cancel();
    _cameraSaveTimer?.cancel();
    _livePatchSubscription?.cancel();
    _liveConnectionSubscription?.cancel();
    _liveCursorSubscription?.cancel();
    _resetCursorPublishState();
    unawaited(_liveSync?.leaveSession());
    _undo.clear();
    _redo.clear();
    _flushOrphanMedia();
    cameraNotifier.dispose();
    cameraGestureActive.dispose();
    liveDragPositions.dispose();
    remoteCursors.dispose();
    super.dispose();
  }

  /// Camera updates (pan/zoom) notify this without rebuilding item widgets.
  late final ValueNotifier<BoardGeometryModel> cameraNotifier;

  /// True while the user is panning or zooming the camera (wheel, trackpad, drag).
  late final ValueNotifier<bool> cameraGestureActive;

  /// Kept mounted while dragging, resizing, or editing (viewport culling).
  String? pinnedItemId;

  String? selectedConnectionId;

  static const Offset _pasteWorldOffset = Offset(16, 16);

  Set<String> _selectedItemIds = {};
  Set<String> get selectedItemIds => Set<String>.unmodifiable(_selectedItemIds);

  Rect? marqueeScreenRect;

  List<Map<String, dynamic>>? _itemClipboard;
  List<Map<String, dynamic>>? _connectionClipboard;

  static const int _historyLimit = 50;
  final List<BoardHistorySnapshot> _undo = [];
  final List<BoardHistorySnapshot> _redo = [];
  late BoardHistorySnapshot _baseline;
  String? _coalesceKey;
  bool _restoringHistory = false;
  final List<_PendingMediaDelete> _pendingMediaDeletes = [];

  Map<String, Offset>? _groupDragStartPositions;

  Map<String, Size> _hitTestLiveSizes = const {};

  void updateHitTestLiveSizes(Map<String, Size> sizes) {
    _hitTestLiveSizes = sizes;
  }

  String? _connectionDraftFromId;
  BoardConnectionSide? _connectionDraftFromSide;
  Offset? _connectionDraftWorldEnd;

  bool get isConnectionDraftActive => _connectionDraftFromId != null;

  bool get isConnectionPickActive => isConnectionDraftActive;

  String? draggingItemId;

  String? get connectionDraftFromId => _connectionDraftFromId;

  BoardConnectionSide? get connectionDraftFromSide => _connectionDraftFromSide;

  Offset? get connectionDraftWorldEnd => _connectionDraftWorldEnd;

  /// Live top-left while a card is being dragged (arrows follow without a full board rebuild).
  final ValueNotifier<Map<String, Offset>> liveDragPositions =
      ValueNotifier<Map<String, Offset>>(const {});

  /// Teammate cursors on the current board session (excludes the local user).
  final ValueNotifier<List<BoardLiveCursor>> remoteCursors =
      ValueNotifier<List<BoardLiveCursor>>(const []);

  final Map<String, BoardModel> _boards = {};

  String _currentBoardId = rootBoardId;
  String _rootBoardId = rootBoardId;
  final List<String> _boardStack = [];
  Size _viewport = BoardGeometryModel.referenceViewport;
  double _canvasLeft = BoardPageGeometry.widgetBarWidth;
  double _canvasBottom = 0;

  void _notifyAndPersist({bool recordHistory = true, String? coalesceKey}) {
    if (_readOnly) {
      notifyListeners();
      return;
    }
    if (recordHistory) _recordHistory(coalesceKey: coalesceKey);
    notifyListeners();
    final workspaceId = _workspaceId;
    if (workspaceId != null) {
      _publishLiveConnectionChanges(workspaceId, _current);
    }
    _schedulePersist();
  }

  bool get canUndo => _undo.isNotEmpty;

  bool get canRedo => _redo.isNotEmpty;

  void undo() {
    if (_readOnly) return;
    if (_undo.isEmpty) return;
    _restoringHistory = true;
    _redo.add(_captureSnapshot());
    final snapshot = _undo.removeLast();
    _restoreSnapshot(snapshot);
    _baseline = snapshot;
    _coalesceKey = null;
    _restoringHistory = false;
    _notifyAndPersist(recordHistory: false);
  }

  void redo() {
    if (_readOnly) return;
    if (_redo.isEmpty) return;
    _restoringHistory = true;
    _undo.add(_captureSnapshot());
    final snapshot = _redo.removeLast();
    _restoreSnapshot(snapshot);
    _baseline = snapshot;
    _coalesceKey = null;
    _restoringHistory = false;
    _notifyAndPersist(recordHistory: false);
  }

  void _clearHistory() {
    _undo.clear();
    _redo.clear();
    _coalesceKey = null;
    _baseline = _captureSnapshot();
  }

  BoardHistorySnapshot _captureSnapshot() {
    return BoardHistorySnapshot(
      boards: {
        for (final entry in _boards.entries)
          entry.key: BoardHistoryBoard.fromBoard(entry.value),
      },
      currentBoardId: _currentBoardId,
      rootBoardId: _rootBoardId,
      boardStack: List<String>.from(_boardStack),
      selectedItemIds: Set<String>.from(_selectedItemIds),
      selectedConnectionId: selectedConnectionId,
      pinnedItemId: pinnedItemId,
      nextZIndex: _nextZIndex,
      legacyId: _legacyId,
      deletedBoardIds: Set<String>.from(_deletedBoardIds),
    );
  }

  void _recordHistory({String? coalesceKey}) {
    if (_restoringHistory) return;
    if (coalesceKey != null && coalesceKey == _coalesceKey) {
      _baseline = _captureSnapshot();
      return;
    }
    _undo.add(_baseline);
    while (_undo.length > _historyLimit) {
      _undo.removeAt(0);
    }
    _redo.clear();
    _coalesceKey = coalesceKey;
    _baseline = _captureSnapshot();
    _flushOrphanMedia();
  }

  void _restoreSnapshot(BoardHistorySnapshot snapshot) {
    final cameras = {
      for (final entry in _boards.entries) entry.key: entry.value.camera,
    };
    _boards
      ..clear()
      ..addAll({
        for (final entry in snapshot.boards.entries)
          entry.key: BoardModel(
            id: entry.value.id,
            title: entry.value.title,
            items: [
              for (final itemEntry in entry.value.items.entries)
                BoardItemMapCodec.itemFromMap(
                  itemEntry.value,
                  id: itemEntry.key,
                ),
            ],
            connections: [
              for (final connEntry in entry.value.connections.entries)
                BoardConnectionMapCodec.connectionFromMap(
                  connEntry.value,
                  id: connEntry.key,
                ),
            ],
            camera: cameras[entry.key],
            pageBounds: entry.value.pageBounds,
          ),
      });
    if (!_boards.containsKey(snapshot.currentBoardId) &&
        _boards.containsKey(snapshot.rootBoardId)) {
      _currentBoardId = snapshot.rootBoardId;
    } else {
      _currentBoardId = snapshot.currentBoardId;
    }
    _rootBoardId = snapshot.rootBoardId;
    _boardStack
      ..clear()
      ..addAll(snapshot.boardStack.where(_boards.containsKey));
    _selectedItemIds = Set<String>.from(snapshot.selectedItemIds)
      ..removeWhere((id) => _itemIndex(id) == -1);
    selectedConnectionId = snapshot.selectedConnectionId;
    pinnedItemId = snapshot.pinnedItemId;
    if (pinnedItemId != null && _itemIndex(pinnedItemId!) == -1) {
      pinnedItemId = null;
    }
    _nextZIndex = snapshot.nextZIndex;
    _legacyId = snapshot.legacyId;
    _deletedBoardIds
      ..clear()
      ..addAll(snapshot.deletedBoardIds);
    draggingItemId = null;
    _groupDragStartPositions = null;
    _connectionDraftFromId = null;
    _connectionDraftFromSide = null;
    _connectionDraftWorldEnd = null;
    if (liveDragPositions.value.isNotEmpty) {
      liveDragPositions.value = const {};
    }
    marqueeScreenRect = null;
    _invalidateSortedItems();
    _syncCameraNotifier();
  }

  void _queueMediaDelete(BoardItemModel item) {
    if (item is BoardVoiceModel) {
      _pendingMediaDeletes.add(_PendingMediaDelete(item.id, _MediaKind.voice));
    } else if (item is BoardImageModel) {
      _pendingMediaDeletes.add(_PendingMediaDelete(item.id, _MediaKind.image));
    } else if (item is BoardVideoModel) {
      _pendingMediaDeletes.add(_PendingMediaDelete(item.id, _MediaKind.video));
    } else if (item is BoardFileModel) {
      closeBoardFilePreviewDialog();
      _pendingMediaDeletes.add(_PendingMediaDelete(item.id, _MediaKind.file));
    }
  }

  Set<String> _historyItemIds() {
    final ids = <String>{};
    for (final snapshot in _undo) {
      ids.addAll(snapshot.itemIds);
    }
    for (final snapshot in _redo) {
      ids.addAll(snapshot.itemIds);
    }
    ids.addAll(_baseline.itemIds);
    for (final board in _boards.values) {
      for (final item in board.items) {
        ids.add(item.id);
      }
    }
    return ids;
  }

  void _flushOrphanMedia() {
    final live = _historyItemIds();
    final remain = <_PendingMediaDelete>[];
    for (final pending in _pendingMediaDeletes) {
      if (live.contains(pending.id)) {
        remain.add(pending);
        continue;
      }
      switch (pending.kind) {
        case _MediaKind.voice:
          unawaited(_voiceAudioService?.deleteVoiceFile(pending.id));
        case _MediaKind.image:
          unawaited(_imageAssetService?.deleteImageFile(pending.id));
        case _MediaKind.video:
          unawaited(_videoAssetService?.deleteVideoFile(pending.id));
        case _MediaKind.file:
          unawaited(_deleteBoardFileDisk(pending.id));
      }
    }
    _pendingMediaDeletes
      ..clear()
      ..addAll(remain);
  }

  BoardModel get _current => _boards[_currentBoardId]!;

  BoardGeometryModel get camera => _current.camera;

  Rect get pageBounds => _current.pageBounds;

  List<BoardNoteModel> get notes =>
      _current.items.whereType<BoardNoteModel>().toList(growable: false);

  List<BoardHeaderModel> get headers =>
      _current.items.whereType<BoardHeaderModel>().toList(growable: false);

  List<BoardTaskModel> get tasks =>
      _current.items.whereType<BoardTaskModel>().toList(growable: false);

  List<BoardColorModel> get colors =>
      _current.items.whereType<BoardColorModel>().toList(growable: false);

  List<BoardCalendarModel> get calendars =>
      _current.items.whereType<BoardCalendarModel>().toList(growable: false);

  List<BoardKanbanModel> get kanbans =>
      _current.items.whereType<BoardKanbanModel>().toList(growable: false);

  List<BoardVoiceModel> get voices =>
      _current.items.whereType<BoardVoiceModel>().toList(growable: false);

  List<BoardImageModel> get images =>
      _current.items.whereType<BoardImageModel>().toList(growable: false);

  List<BoardVideoModel> get videos =>
      _current.items.whereType<BoardVideoModel>().toList(growable: false);

  List<BoardEmbedModel> get embeds =>
      _current.items.whereType<BoardEmbedModel>().toList(growable: false);

  List<BoardFileModel> get files =>
      _current.items.whereType<BoardFileModel>().toList(growable: false);

  List<BoardItemModel> get items =>
      List<BoardItemModel>.unmodifiable(_current.items);

  List<BoardConnectionModel> get connections =>
      List<BoardConnectionModel>.unmodifiable(_current.connections);

  BoardItemModel? itemById(String id) {
    final index = _itemIndex(id);
    if (index == -1) return null;
    return _current.items[index];
  }

  /// Top-most item at [world] (highest zIndex wins).
  BoardItemModel? itemAtWorldPoint(
    Offset world, {
    String? excludeId,
    Map<String, Size>? liveSizes,
  }) {
    for (final item in itemsSorted.reversed) {
      if (item.id == excludeId) continue;
      final size = liveSizes?[item.id] ?? item.size;
      final rect = BoardConnectionGeometry.itemWorldRect(
        item,
        liveSize: size,
        livePosition: liveDragPositions.value[item.id],
      );
      if (rect.contains(world)) return item;
    }
    return null;
  }

  /// Card side a dragged arrow should attach to, when [world] is on or near one.
  ({BoardItemModel item, BoardConnectionSide side, Offset anchor})?
  connectionSnapAt(
    Offset world, {
    String? excludeId,
    Map<String, Size>? liveSizes,
    Rect? sourceRect,
  }) {
    ({BoardItemModel item, BoardConnectionSide side, Offset anchor})? nearest;
    var nearestDist = double.infinity;

    for (final item in itemsSorted.reversed) {
      if (item.id == excludeId) continue;
      final rect = BoardConnectionGeometry.itemWorldRect(
        item,
        liveSize: liveSizes?[item.id],
        livePosition: liveDragPositions.value[item.id],
      );
      final tie =
          sourceRect == null
              ? null
              : BoardConnectionGeometry.sideFacingPoint(
                sourceRect.center,
                rect.center,
              );
      final snap = BoardConnectionGeometry.snapOnSide(
        rect,
        world,
        tieBreak: tie,
      );
      if (snap == null) continue;
      if (rect.contains(world)) {
        return (item: item, side: snap.side, anchor: snap.anchor);
      }
      final dist = (snap.anchor - world).distance;
      if (dist < nearestDist) {
        nearestDist = dist;
        nearest = (item: item, side: snap.side, anchor: snap.anchor);
      }
    }
    return nearest;
  }

  /// Edge dots on the sole selected card; strokes share those anchor points.
  bool _connectionHandleClaimsTap(
    Offset world, {
    Map<String, Size>? liveSizes,
  }) {
    if (_selectedItemIds.length != 1) return false;
    final id = _selectedItemIds.first;
    if (draggingItemId == id) return false;
    final item = itemById(id);
    if (item == null) return false;
    final rect = BoardConnectionGeometry.itemWorldRect(
      item,
      liveSize: liveSizes?[id],
      livePosition: liveDragPositions.value[id],
    );
    final hitRadius = BoardConnectionGeometry.connectionHandleHitExtent / 2;
    for (final side in BoardConnectionSide.values) {
      final anchor = BoardConnectionGeometry.anchorPoint(rect, side);
      if ((anchor - world).distance <= hitRadius) return true;
    }
    return false;
  }

  String? connectionIdAtWorldPoint(
    Offset world, {
    Map<String, Size>? liveSizes,
  }) {
    if (itemAtWorldPoint(world, liveSizes: liveSizes) != null) {
      return null;
    }
    if (_connectionHandleClaimsTap(world, liveSizes: liveSizes)) {
      return null;
    }
    for (final connection in connections.reversed) {
      final from = itemById(connection.fromItemId);
      final to = itemById(connection.toItemId);
      if (from == null || to == null) continue;
      final path = BoardConnectionGeometry.connectionPathForItems(
        fromItem: from,
        toItem: to,
        fromSide: connection.fromSide,
        toSide: connection.toSide,
        fromLiveSize: liveSizes?[from.id],
        toLiveSize: liveSizes?[to.id],
        fromLivePosition: liveDragPositions.value[from.id],
        toLivePosition: liveDragPositions.value[to.id],
      );
      if (BoardConnectionGeometry.hitTestConnection(
        world,
        path,
        strokeWorld: BoardConnectionGeometry.hitStrokeWidthForConnection(
          connection.effectiveStrokeWidth,
        ),
      )) {
        return connection.id;
      }
    }
    return null;
  }

  void clearItemSelection() {
    if (_selectedItemIds.isEmpty && marqueeScreenRect == null) return;
    _selectedItemIds = {};
    marqueeScreenRect = null;
    notifyListeners();
  }

  void selectOnly(String id) {
    if (_itemIndex(id) == -1) return;
    _selectedItemIds = {id};
    clearConnectionSelection();
    notifyListeners();
  }

  void toggleSelected(String id) {
    if (_itemIndex(id) == -1) return;
    clearConnectionSelection();
    final next = Set<String>.from(_selectedItemIds);
    if (next.contains(id)) {
      next.remove(id);
    } else {
      next.add(id);
    }
    _selectedItemIds = next;
    notifyListeners();
  }

  void setMarqueePreview(Rect? screenRect) {
    if (marqueeScreenRect == screenRect) return;
    marqueeScreenRect = screenRect;
    notifyListeners();
  }

  Rect _screenRectToWorld(Rect screen) {
    final a = screenToWorld(screen.topLeft);
    final b = screenToWorld(screen.bottomRight);
    return Rect.fromPoints(a, b);
  }

  Set<String> itemIdsInWorldRect(Rect world, {Map<String, Size>? liveSizes}) {
    final sizes = liveSizes ?? _hitTestLiveSizes;
    final livePos = liveDragPositions.value;
    final ids = <String>{};
    for (final item in items) {
      final size = sizes[item.id] ?? item.size;
      final position = livePos[item.id] ?? item.position;
      final rect = Rect.fromLTWH(
        position.dx,
        position.dy,
        size.width,
        size.height,
      );
      if (world.overlaps(rect)) {
        ids.add(item.id);
      }
    }
    return ids;
  }

  void commitMarquee(Rect screenRect, {required bool additive}) {
    marqueeScreenRect = null;
    final world = _screenRectToWorld(screenRect);
    final hit = itemIdsInWorldRect(world);
    if (additive) {
      _selectedItemIds = {..._selectedItemIds, ...hit};
    } else {
      _selectedItemIds = hit;
    }
    if (_selectedItemIds.isNotEmpty) {
      selectedConnectionId = null;
    }
    notifyListeners();
  }

  void copySelectedItems() {
    if (_readOnly) return;
    if (_selectedItemIds.isEmpty) return;
    final maps = <Map<String, dynamic>>[];
    for (final item in itemsSorted) {
      if (!_selectedItemIds.contains(item.id)) continue;
      maps.add({'id': item.id, ...BoardItemMapCodec.itemToMap(item)});
    }
    final connections = <Map<String, dynamic>>[];
    for (final connection in _current.connections) {
      if (!_selectedItemIds.contains(connection.fromItemId)) continue;
      if (!_selectedItemIds.contains(connection.toItemId)) continue;
      connections.add(BoardConnectionMapCodec.connectionToMap(connection));
    }
    _itemClipboard = maps;
    _connectionClipboard = connections;
    try {
      Clipboard.setData(
        ClipboardData(
          text: jsonEncode({'items': maps, 'connections': connections}),
        ),
      );
    } catch (_) {}
  }

  /// Copies the selection, then removes it in one undo step.
  void cutSelectedItems() {
    if (_readOnly) return;
    if (_selectedItemIds.isEmpty) return;
    copySelectedItems();
    deleteSelection();
  }

  bool get canPasteItems =>
      canEditWorkspaceContent &&
      _itemClipboard != null &&
      _itemClipboard!.isNotEmpty;

  String _idPrefixForType(String type) {
    switch (type) {
      case 'task':
        return 'task-';
      case 'color':
        return 'color-';
      case 'calendar':
        return 'calendar-';
      case 'link':
        return 'link-';
      case 'voice':
        return 'voice-';
      case 'image':
        return 'image-';
      case 'video':
        return 'video-';
      case 'embed':
        return 'embed-';
      case 'file':
        return 'file-';
      case 'map':
        return 'map-';
      case 'kanban':
        return 'kanban-';
      case 'header':
        return 'header-';
      case 'note':
      default:
        return 'note-';
    }
  }

  Map<String, dynamic> _cloneMapForPaste(Map<String, dynamic> source) {
    final map = Map<String, dynamic>.from(source);
    final type = map['type']?.toString() ?? 'note';
    if (type == 'task') {
      final linesRaw = map['items'];
      if (linesRaw is List) {
        map['items'] = [
          for (final line in linesRaw)
            if (line is Map)
              {
                'id': _newId('task-item-'),
                'text': line['text'],
                'done': line['done'],
              },
        ];
      }
    } else if (type == 'calendar') {
      final eventsRaw = map['events'];
      if (eventsRaw is List) {
        map['events'] = [
          for (final event in eventsRaw)
            if (event is Map)
              {
                'id': _newId('cal-event-'),
                'year': event['year'],
                'month': event['month'],
                'day': event['day'],
                'title': event['title'],
                'colorValue': event['colorValue'],
              },
        ];
      }
    } else if (type == 'kanban') {
      final colIdMap = <String, String>{};
      final columnsRaw = map['columns'];
      if (columnsRaw is List) {
        final nextColumns = <Map<String, dynamic>>[];
        for (final col in columnsRaw) {
          if (col is! Map) continue;
          final oldId = col['id']?.toString() ?? '';
          final newId = _newId('kanban-col-');
          if (oldId.isNotEmpty) colIdMap[oldId] = newId;
          nextColumns.add({
            'id': newId,
            'title': col['title'],
            'colorValue': col['colorValue'],
            'sortIndex': col['sortIndex'],
            if (col['wipLimit'] != null) 'wipLimit': col['wipLimit'],
          });
        }
        map['columns'] = nextColumns;
      }
      final cardsRaw = map['cards'];
      if (cardsRaw is List) {
        map['cards'] = [
          for (final card in cardsRaw)
            if (card is Map)
              {
                'id': _newId('kanban-card-'),
                'columnId':
                    colIdMap[card['columnId']?.toString() ?? ''] ??
                    card['columnId'],
                'title': card['title'],
                'subtitle': card['subtitle'],
                'assignee': card['assignee'],
                if (card['dueDate'] != null) 'dueDate': card['dueDate'],
                'accentColorValue': card['accentColorValue'],
                'sortIndex': card['sortIndex'],
              },
        ];
      }
    }
    return map;
  }

  Future<void> pasteItemsAt(Offset screenTopLeft) async {
    if (_readOnly) return;
    final clipboard = _itemClipboard;
    if (clipboard == null || clipboard.isEmpty) return;

    final anchorWorld = screenToWorld(screenTopLeft);
    double minX = double.infinity;
    double minY = double.infinity;
    for (final map in clipboard) {
      final x = (map['x'] as num?)?.toDouble() ?? 0;
      final y = (map['y'] as num?)?.toDouble() ?? 0;
      if (x < minX) minX = x;
      if (y < minY) minY = y;
    }
    if (minX == double.infinity) {
      minX = 0;
      minY = 0;
    }

    final pastedIds = <String>{};
    final idMap = <String, String>{};
    for (final source in clipboard) {
      final type = source['type']?.toString() ?? 'note';
      final map = _cloneMapForPaste(source);
      final oldId = source['id']?.toString();
      final id = _newId(_idPrefixForType(type));
      if (oldId != null) {
        idMap[oldId] = id;
      }
      final offsetX = (map['x'] as num?)?.toDouble() ?? 0;
      final offsetY = (map['y'] as num?)?.toDouble() ?? 0;
      map['x'] = anchorWorld.dx + (offsetX - minX) + _pasteWorldOffset.dx;
      map['y'] = anchorWorld.dy + (offsetY - minY) + _pasteWorldOffset.dy;
      map['z'] = _nextZIndex++;

      var item = BoardItemMapCodec.itemFromMap(map, id: id);

      if (item is BoardImageModel && item.imagePath.isNotEmpty) {
        final imageAssets = _imageAssetService;
        if (imageAssets != null) {
          try {
            final imported = await imageAssets.importImageFromPath(
              id,
              item.imagePath,
            );
            item.imagePath = imported.path;
            item.sourceAspectRatio = imported.sourceAspectRatio;
          } catch (_) {}
        }
      } else if (item is BoardVideoModel && item.videoPath.isNotEmpty) {
        final videoAssets = _videoAssetService;
        if (videoAssets != null) {
          try {
            final imported = await videoAssets.importVideoFromPath(
              id,
              item.videoPath,
            );
            item.videoPath = imported.path;
            item.sourceAspectRatio = imported.sourceAspectRatio;
            item.durationMs = imported.durationMs;
          } catch (_) {}
        }
      } else if (item is BoardVoiceModel && item.audioPath.isNotEmpty) {
        final voiceAssets = _voiceAudioService;
        if (voiceAssets != null) {
          try {
            final imported = await voiceAssets.importAudioFromPath(
              id,
              item.audioPath,
            );
            item.audioPath = imported.path;
            item.durationMs = imported.durationMs;
            item.waveform = List<double>.from(imported.waveform);
          } catch (_) {}
        }
      } else if (item is BoardFileModel && item.filePath.isNotEmpty) {
        final fileAssets = _fileAssetService;
        if (fileAssets != null) {
          try {
            final imported = await fileAssets.importFileFromPath(
              id,
              item.filePath,
              displayName: item.fileName,
            );
            item.filePath = imported.path;
            item.fileName = imported.fileName;
            item.fileSizeBytes = imported.fileSizeBytes;
          } catch (_) {}
        }
      }

      _current.items.add(item);
      pastedIds.add(id);
    }

    final connectionClipboard = _connectionClipboard;
    if (connectionClipboard != null) {
      for (final connMap in connectionClipboard) {
        final fromOld = connMap['fromItemId']?.toString();
        final toOld = connMap['toItemId']?.toString();
        if (fromOld == null || toOld == null) continue;
        final fromId = idMap[fromOld];
        final toId = idMap[toOld];
        if (fromId == null || toId == null) continue;
        final map =
            Map<String, dynamic>.from(connMap)
              ..['fromItemId'] = fromId
              ..['toItemId'] = toId;
        _current.connections.add(
          BoardConnectionMapCodec.connectionFromMap(map, id: _newId('conn-')),
        );
      }
    }

    _selectedItemIds = pastedIds;
    selectedConnectionId = null;
    _growPageToFitItems(
      _current.items.where((item) => pastedIds.contains(item.id)),
    );
    _invalidateSortedItems();
    _notifyAndPersist();
    _schedulePersist();
  }

  void selectConnection(String? id) {
    if (selectedConnectionId == id) return;
    selectedConnectionId = id;
    if (id != null) {
      pinnedItemId = null;
      if (_selectedItemIds.isNotEmpty) {
        _selectedItemIds = {};
      }
    }
    notifyListeners();
  }

  void clearConnectionSelection() => selectConnection(null);

  BoardConnectionModel? connectionById(String id) {
    for (final connection in _current.connections) {
      if (connection.id == id) return connection;
    }
    return null;
  }

  void updateConnection(
    String id, {
    int? colorArgb,
    double? strokeWidth,
    bool resetColor = false,
  }) {
    if (_readOnly) return;
    final index = _current.connections.indexWhere((c) => c.id == id);
    if (index == -1) return;
    final old = _current.connections[index];
    _current.connections[index] = BoardConnectionModel(
      id: old.id,
      fromItemId: old.fromItemId,
      toItemId: old.toItemId,
      fromSide: old.fromSide,
      toSide: old.toSide,
      colorArgb: resetColor ? null : (colorArgb ?? old.colorArgb),
      strokeWidth: strokeWidth ?? old.strokeWidth,
    );
    _notifyAndPersist();
  }

  Offset? connectionMidpointWorld(String id, {Map<String, Size>? liveSizes}) {
    final connection = connectionById(id);
    if (connection == null) return null;
    final from = itemById(connection.fromItemId);
    final to = itemById(connection.toItemId);
    if (from == null || to == null) return null;
    final path = BoardConnectionGeometry.connectionPathForItems(
      fromItem: from,
      toItem: to,
      fromSide: connection.fromSide,
      toSide: connection.toSide,
      fromLiveSize: liveSizes?[from.id],
      toLiveSize: liveSizes?[to.id],
      fromLivePosition: liveDragPositions.value[from.id],
      toLivePosition: liveDragPositions.value[to.id],
    );
    return BoardConnectionGeometry.pathMidpoint(path);
  }

  Offset worldToScreen(Offset world) {
    final camera = _current.camera;
    return Offset(
      world.dx * camera.scale + camera.pan.dx,
      world.dy * camera.scale + camera.pan.dy,
    );
  }

  Offset screenToWorld(Offset screen) {
    final camera = _current.camera;
    if (camera.scale == 0) return screen;
    return Offset(
      (screen.dx - camera.pan.dx) / camera.scale,
      (screen.dy - camera.pan.dy) / camera.scale,
    );
  }

  void deleteSelectedConnection() {
    final id = selectedConnectionId;
    if (id == null) return;
    removeConnection(id);
  }

  /// Removes selected widgets in one undo step, or the selected connection.
  void deleteSelection() {
    if (_readOnly) return;
    if (_selectedItemIds.isNotEmpty) {
      final ids = _selectedItemIds.toList();
      for (final id in ids) {
        _removeItemCore(id);
      }
      _invalidateSortedItems();
      _notifyAndPersist();
      return;
    }
    deleteSelectedConnection();
  }

  void beginItemDrag(String id) {
    if (_readOnly) return;
    draggingItemId = id;
    if (_selectedItemIds.contains(id) && _selectedItemIds.length > 1) {
      _groupDragStartPositions = {
        for (final sid in _selectedItemIds)
          if (_itemIndex(sid) != -1)
            sid: _current.items[_itemIndex(sid)].position,
      };
    } else {
      _groupDragStartPositions = null;
      if (!_selectedItemIds.contains(id)) {
        selectOnly(id);
      }
    }
    if (pinnedItemId != id) {
      pinItem(id);
      return;
    }
    notifyListeners();
  }

  void clearItemDrag(String id) {
    setLiveDragPosition(id, null);
    if (draggingItemId != id) return;
    draggingItemId = null;
    _groupDragStartPositions = null;
    notifyListeners();
  }

  void setLiveDragPosition(String id, Offset? world) {
    final groupStarts = _groupDragStartPositions;
    if (world != null &&
        groupStarts != null &&
        draggingItemId == id &&
        groupStarts.containsKey(id)) {
      final delta = world - groupStarts[id]!;
      final next = <String, Offset>{};
      for (final sid in _selectedItemIds) {
        final start = groupStarts[sid];
        if (start == null) continue;
        next[sid] = start + delta;
      }
      liveDragPositions.value = next;
      return;
    }

    final current = liveDragPositions.value;
    if (world == null) {
      if (!current.containsKey(id)) return;
      final next = Map<String, Offset>.from(current)..remove(id);
      liveDragPositions.value = next;
      return;
    }
    if (current[id] == world) return;
    liveDragPositions.value = {...current, id: world};
  }

  void beginConnectionDraft({
    required String fromItemId,
    required BoardConnectionSide fromSide,
    required Offset worldStart,
  }) {
    if (_readOnly) return;
    if (_itemIndex(fromItemId) == -1) return;
    _connectionDraftFromId = fromItemId;
    _connectionDraftFromSide = fromSide;
    _connectionDraftWorldEnd = worldStart;
    selectedConnectionId = null;
    notifyListeners();
  }

  void updateConnectionDraft(Offset worldEnd) {
    if (_connectionDraftFromId == null) return;
    _connectionDraftWorldEnd = worldEnd;
    notifyListeners();
  }

  void cancelConnectionDraft() {
    if (_connectionDraftFromId == null &&
        _connectionDraftFromSide == null &&
        _connectionDraftWorldEnd == null) {
      return;
    }
    _connectionDraftFromId = null;
    _connectionDraftFromSide = null;
    _connectionDraftWorldEnd = null;
    notifyListeners();
  }

  void commitConnectionDraftAt(
    Offset world, {
    String? toItemId,
    BoardConnectionSide? toSide,
    Map<String, Size>? liveSizes,
  }) {
    final fromId = _connectionDraftFromId;
    final fromSide = _connectionDraftFromSide;
    if (fromId == null || fromSide == null) {
      cancelConnectionDraft();
      return;
    }
    final fromItem = itemById(fromId);
    if (fromItem == null) {
      cancelConnectionDraft();
      return;
    }

    var targetId = toItemId;
    var targetSide = toSide;
    final fromRect = BoardConnectionGeometry.itemWorldRect(
      fromItem,
      liveSize: liveSizes?[fromId],
      livePosition: liveDragPositions.value[fromId],
    );
    if (targetId == null) {
      final snap = connectionSnapAt(
        world,
        excludeId: fromId,
        liveSizes: liveSizes,
        sourceRect: fromRect,
      );
      if (snap == null) {
        cancelConnectionDraft();
        return;
      }
      targetId = snap.item.id;
      targetSide ??= snap.side;
    } else if (targetSide == null) {
      final target = itemById(targetId);
      if (target == null) {
        cancelConnectionDraft();
        return;
      }
      final toRect = BoardConnectionGeometry.itemWorldRect(
        target,
        liveSize: liveSizes?[target.id],
        livePosition: liveDragPositions.value[target.id],
      );
      targetSide = BoardConnectionGeometry.bestSideForTarget(
        fromRect,
        toRect,
        world,
      );
    }

    if (targetId == fromId) {
      cancelConnectionDraft();
      return;
    }

    addConnection(
      fromId: fromId,
      fromSide: fromSide,
      toId: targetId,
      toSide: targetSide,
    );
    cancelConnectionDraft();
  }

  void addConnection({
    required String fromId,
    required BoardConnectionSide fromSide,
    required String toId,
    required BoardConnectionSide toSide,
  }) {
    if (_readOnly) return;
    if (_tryAddConnection(
      fromId: fromId,
      fromSide: fromSide,
      toId: toId,
      toSide: toSide,
    )) {
      _notifyAndPersist();
    }
  }

  bool _itemsAlreadyConnected(String a, String b) {
    for (final existing in _current.connections) {
      if ((existing.fromItemId == a && existing.toItemId == b) ||
          (existing.fromItemId == b && existing.toItemId == a)) {
        return true;
      }
    }
    return false;
  }

  bool _tryAddConnection({
    required String fromId,
    required BoardConnectionSide fromSide,
    required String toId,
    required BoardConnectionSide toSide,
  }) {
    if (fromId == toId) return false;
    if (_itemIndex(fromId) == -1 || _itemIndex(toId) == -1) return false;
    for (final existing in _current.connections) {
      if (existing.matchesEndpoints(
        fromId: fromId,
        fromSide: fromSide,
        toId: toId,
        toSide: toSide,
      )) {
        return false;
      }
    }
    _current.connections.add(
      BoardConnectionModel(
        id: _newId('conn-'),
        fromItemId: fromId,
        toItemId: toId,
        fromSide: fromSide,
        toSide: toSide,
      ),
    );
    return true;
  }

  void removeConnection(String id) {
    if (_readOnly) return;
    final index = _current.connections.indexWhere((c) => c.id == id);
    if (index == -1) return;
    _current.connections.removeAt(index);
    if (selectedConnectionId == id) {
      selectedConnectionId = null;
    }
    _notifyAndPersist();
  }

  void _removeConnectionsReferencing(String itemId) {
    _current.connections.removeWhere((c) => c.referencesItem(itemId));
    if (selectedConnectionId != null &&
        !_current.connections.any((c) => c.id == selectedConnectionId)) {
      selectedConnectionId = null;
    }
  }

  /// Items sorted by [BoardItemModel.zIndex], cached until the list changes.
  List<BoardItemModel> get itemsSorted {
    if (_sortedItems != null) return _sortedItems!;
    final sorted = [..._current.items]
      ..sort((a, b) => a.zIndex.compareTo(b.zIndex));
    _sortedItems = sorted;
    return sorted;
  }

  void _invalidateSortedItems() => _sortedItems = null;

  void pinItem(String id) {
    if (pinnedItemId == id) return;
    pinnedItemId = id;
    selectedConnectionId = null;
    notifyListeners();
  }

  void unpinItem(String id) {
    if (pinnedItemId != id) return;
    pinnedItemId = null;
    notifyListeners();
  }

  /// When a focused website embed or map card is under [screenPoint], wheel and
  /// trackpad gestures should interact with that surface instead of zooming the board.
  bool embedConsumesPointerSignalsAt(Offset screenPoint) {
    final id = pinnedItemId;
    if (id == null) return false;
    final index = _itemIndex(id);
    if (index == -1) return false;
    final item = _current.items[index];
    if (item is! BoardEmbedModel || !item.hasUrl) {
      if (item is! BoardMapModel) return false;
    }
    final camera = _current.camera;
    if (camera.scale == 0) return false;
    final world = Offset(
      (screenPoint.dx - camera.pan.dx) / camera.scale,
      (screenPoint.dy - camera.pan.dy) / camera.scale,
    );
    return Rect.fromLTWH(
      item.position.dx,
      item.position.dy,
      item.size.width,
      item.size.height,
    ).contains(world);
  }

  String get currentBoardId => _currentBoardId;

  String get currentBoardTitle => _current.title;

  bool get canPopBoard => _boardStack.isNotEmpty;

  String? titleForBoard(String boardId) => _boards[boardId]?.title;

  int itemCountForBoard(String boardId) => _boards[boardId]?.items.length ?? 0;

  List<BoardPathSegment> get boardPath => [
    for (final id in _boardStack)
      BoardPathSegment(id: id, title: _boards[id]?.title ?? 'Board'),
    BoardPathSegment(id: _currentBoardId, title: _current.title),
  ];

  Size get syncedViewport => _viewport;

  bool get _isWidgetBuildPhase {
    try {
      final phase = WidgetsBinding.instance.schedulerPhase;
      return phase == SchedulerPhase.persistentCallbacks ||
          phase == SchedulerPhase.midFrameMicrotasks;
    } catch (_) {
      return false;
    }
  }

  void syncViewport(
    Size viewport, {
    double? canvasLeft,
    double? canvasBottom,
  }) {
    final nextLeft = canvasLeft ?? _canvasLeft;
    final nextBottom = canvasBottom ?? _canvasBottom;
    final viewportChanged = _viewport != viewport;
    final insetsChanged =
        _canvasLeft != nextLeft || _canvasBottom != nextBottom;
    if (!viewportChanged && !insetsChanged && !_pendingWidgetRecoveryAfterLoad) {
      return;
    }
    _viewport = viewport;
    _canvasLeft = nextLeft;
    _canvasBottom = nextBottom;
    final minPage = BoardPageGeometry.defaultPageBounds(_viewport);
    if (_current.pageBounds.width < minPage.width ||
        _current.pageBounds.height < minPage.height) {
      _current.pageBounds = Rect.fromLTWH(
        _current.pageBounds.left,
        _current.pageBounds.top,
        _current.pageBounds.width < minPage.width
            ? minPage.width
            : _current.pageBounds.width,
        _current.pageBounds.height < minPage.height
            ? minPage.height
            : _current.pageBounds.height,
      );
    }
    if (_pendingWidgetRecoveryAfterLoad) {
      _pendingWidgetRecoveryAfterLoad = false;
      if (_isWidgetBuildPhase) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_isDisposed) return;
          _runWidgetRecoveryAfterLoad();
        });
        return;
      }
      _runWidgetRecoveryAfterLoad();
      return;
    }
    if (viewportChanged) {
      _applyCamera(_current.camera, schedulePersist: false);
    }
  }

  /// Framing for workspace card PNG (outlier-trimmed cluster + card aspect).
  WorkspaceThumbnailFrame thumbnailFrameForCapture({double pixelRatio = 2.0}) {
    return WorkspaceThumbnailFraming.frameForThumbnail(
      items: List<BoardItemModel>.from(_current.items),
      windowViewport: _viewport,
      pixelRatio: pixelRatio,
    );
  }

  /// Camera that frames the main widget cluster for workspace card PNG.
  BoardGeometryModel cameraForWorkspaceThumbnail() {
    return thumbnailFrameForCapture().camera;
  }

  void panBy(Offset screenDelta) {
    if (screenDelta == Offset.zero) return;
    _applyCamera(_current.camera.panBy(screenDelta));
  }

  void fitPage() {
    if (_current.items.isNotEmpty) {
      _applyCamera(
        BoardPageGeometry.cameraFittingContent(
          items: _current.items,
          viewport: _viewport,
          canvasLeft: _canvasLeft,
          canvasBottom: _canvasBottom,
        ),
      );
      return;
    }
    _applyCamera(
      BoardPageGeometry.cameraFittingPage(
        viewport: _viewport,
        page: _current.pageBounds,
        canvasLeft: _canvasLeft,
        canvasBottom: _canvasBottom,
      ),
    );
  }

  void zoomAt(Offset screenPoint, double factor) {
    _applyCamera(_current.camera.zoomAt(screenPoint, factor));
  }

  void zoomAround({
    required Offset previousFocal,
    required Offset nextFocal,
    required double nextScale,
  }) {
    _applyCamera(
      _current.camera.zoomAround(
        previousFocal: previousFocal,
        nextFocal: nextFocal,
        nextScale: nextScale,
      ),
    );
  }

  void _applyCamera(
    BoardGeometryModel next, {
    bool schedulePersist = true,
    bool forceNotify = false,
    bool clampToPage = true,
  }) {
    if (clampToPage) {
      next = BoardPageGeometry.clampToPage(
        camera: next,
        viewport: _viewport,
        page: _current.pageBounds,
        canvasLeft: _canvasLeft,
        canvasBottom: _canvasBottom,
      );
    }
    final current = _current.camera;
    if (!forceNotify &&
        next.pan == current.pan &&
        next.scale == current.scale) {
      return;
    }
    _current.camera = next;
    cameraNotifier.value = _current.camera;
    if (schedulePersist) _scheduleCameraPersist();
  }

  void _migrateLoadedPages({bool markDirty = false}) {
    for (final entry in _boards.entries) {
      final before = entry.value.pageBounds;
      final next = BoardPageGeometry.resolvePage(
        saved: before,
        items: entry.value.items,
        viewport: _viewport,
      );
      entry.value.pageBounds = next;
      if (markDirty && before != next) {
        _markBoardDirty(entry.key);
      }
    }
  }

  void _recoverBoardSelectionIfEmpty() {
    if (_current.items.isNotEmpty) return;

    final root = _boards[_rootBoardId];
    if (root != null && root.items.isNotEmpty) {
      _currentBoardId = _rootBoardId;
      _boardStack.clear();
      _invalidateSortedItems();
      return;
    }

    String? bestId;
    var bestCount = 0;
    for (final entry in _boards.entries) {
      final count = entry.value.items.length;
      if (count > bestCount) {
        bestCount = count;
        bestId = entry.key;
      }
    }
    if (bestId != null && bestCount > 0) {
      _currentBoardId = bestId;
      _boardStack.clear();
      _invalidateSortedItems();
    }
  }

  /// After load: grow pages, pick a board that has widgets, frame them, save.
  void _runWidgetRecoveryAfterLoad() {
    _migrateLoadedPages(markDirty: true);
    _recoverBoardSelectionIfEmpty();

    for (final item in _current.items) {
      if (item is BoardHeaderModel) {
        fitHeader(item.id, notify: false);
      }
      _growPageToFitItemOn(_current, item);
    }

    if (_current.items.isNotEmpty) {
      _applyCamera(
        BoardPageGeometry.cameraFittingContent(
          items: _current.items,
          viewport: _viewport,
          canvasLeft: _canvasLeft,
          canvasBottom: _canvasBottom,
        ),
        schedulePersist: true,
        forceNotify: true,
      );
      _markBoardDirty(_currentBoardId);
      _schedulePersist();
      notifyListeners();
      return;
    }

    _applyCamera(_current.camera, schedulePersist: false, forceNotify: true);
    notifyListeners();
  }

  void _growPageToFitRectOn(BoardModel board, Rect rect) {
    final next = BoardPageGeometry.growPageToFit(
      board.pageBounds,
      rect,
      BoardPageGeometry.paddingFor(_viewport),
    );
    if (next == board.pageBounds) return;
    board.pageBounds = next;
  }

  void _growPageToFitItemOn(BoardModel board, BoardItemModel item) {
    _growPageToFitRectOn(board, BoardPageGeometry.itemRect(item));
  }

  void _growPageToFitItems(Iterable<BoardItemModel> items) {
    for (final item in items) {
      _growPageToFitItemOn(_current, item);
    }
  }

  void _growPageToFitCurrentItem(String id) {
    final index = _itemIndex(id);
    if (index == -1) return;
    _growPageToFitItemOn(_current, _current.items[index]);
  }

  /// Replaces the camera without touching board items (for tests and navigation).
  void setCamera(
    BoardGeometryModel camera, {
    bool schedulePersist = true,
    bool forceNotify = false,
    bool clampToPage = true,
  }) => _applyCamera(
    camera,
    schedulePersist: schedulePersist,
    forceNotify: forceNotify,
    clampToPage: clampToPage,
  );

  void _syncCameraNotifier() {
    cameraNotifier.value = _current.camera;
  }

  int _itemIndex(String id) =>
      _current.items.indexWhere((item) => item.id == id);

  /// Paints this item above the others in the stack.
  void bringNoteToFront(String id) {
    bringItemToFront(id);
  }

  void bringItemToFront(String id, {bool notify = true}) {
    if (_readOnly) return;
    final index = _itemIndex(id);
    if (index == -1) return;
    final item = _current.items[index];
    final topZ = _current.items.fold<int>(
      0,
      (max, n) => n.zIndex > max ? n.zIndex : max,
    );
    if (item.zIndex >= topZ) return;
    item.zIndex = _nextZIndex++;
    _invalidateSortedItems();
    if (notify) _notifyAndPersist(recordHistory: false);
  }

  /// Updates position while dragging; does not snap to the grid.
  void moveNote(String id, Offset worldTopLeft, {bool notify = true}) {
    moveItem(id, worldTopLeft, notify: notify);
  }

  void moveItem(String id, Offset worldTopLeft, {bool notify = true}) {
    if (_readOnly) return;
    final groupStarts = _groupDragStartPositions;
    if (groupStarts != null &&
        draggingItemId == id &&
        _selectedItemIds.length > 1 &&
        groupStarts.containsKey(id)) {
      final delta = worldTopLeft - groupStarts[id]!;
      for (final sid in _selectedItemIds) {
        final start = groupStarts[sid];
        if (start == null) continue;
        final index = _itemIndex(sid);
        if (index == -1) continue;
        _current.items[index].position = start + delta;
      }
      _growPageToFitItems(
        _current.items.where((item) => _selectedItemIds.contains(item.id)),
      );
      if (notify) _notifyAndPersist();
      return;
    }

    final index = _itemIndex(id);
    if (index == -1) return;
    if (_current.items[index].position == worldTopLeft) return;
    _current.items[index].position = worldTopLeft;
    _growPageToFitCurrentItem(id);
    if (notify) _notifyAndPersist();
  }

  /// Snaps the item position to the grid after a drag ends.
  void finishMoveNote(String id) {
    finishMoveItem(id);
  }

  void finishMoveItem(String id) {
    if (_readOnly) return;
    final groupStarts = _groupDragStartPositions;
    if (groupStarts != null &&
        draggingItemId == id &&
        _selectedItemIds.length > 1) {
      for (final sid in _selectedItemIds) {
        final index = _itemIndex(sid);
        if (index == -1) continue;
        final snapped = BoardGeometryModel.snapToGrid(
          _current.items[index].position,
          _viewport,
        );
        _current.items[index].position = snapped;
      }
      _groupDragStartPositions = null;
      _growPageToFitItems(
        _current.items.where((item) => _selectedItemIds.contains(item.id)),
      );
      _notifyAndPersist(coalesceKey: 'drag-$id');
      _schedulePersist();
      return;
    }

    final index = _itemIndex(id);
    if (index == -1) return;
    final snapped = BoardGeometryModel.snapToGrid(
      _current.items[index].position,
      _viewport,
    );
    if (_current.items[index].position == snapped) {
      _growPageToFitCurrentItem(id);
      _notifyAndPersist(coalesceKey: 'drag-$id');
      return;
    }
    _current.items[index].position = snapped;
    _growPageToFitCurrentItem(id);
    _notifyAndPersist(coalesceKey: 'drag-$id');
    _schedulePersist();
  }

  void updateText(String id, String text, {bool notify = true}) {
    if (_readOnly) return;
    final index = _itemIndex(id);
    if (index == -1) return;
    final item = _current.items[index];
    if (item is! BoardNoteModel || item.text == text) return;
    item.text = text;
    _recordHistory(coalesceKey: 'text-$id');
    if (notify) _notifyAndPersist(recordHistory: false);
  }

  void fitHeader(String id, {bool notify = true, bool isEditing = false}) {
    final index = _itemIndex(id);
    if (index == -1) return;
    final item = _current.items[index];
    if (item is! BoardHeaderModel) return;
    final next = BoardGeometryModel.headerFittedSize(
      item.text,
      viewport: _viewport,
      isEditing: isEditing || pinnedItemId == id,
    );
    if (item.size == next) return;
    item.size = next;
    _growPageToFitCurrentItem(id);
    if (notify) _notifyAndPersist();
  }

  void updateHeaderText(String id, String text, {bool notify = true}) {
    if (_readOnly) return;
    final index = _itemIndex(id);
    if (index == -1) return;
    final item = _current.items[index];
    if (item is! BoardHeaderModel || item.text == text) return;
    item.text = text;
    fitHeader(id, notify: false);
    _recordHistory(coalesceKey: 'header-text-$id');
    if (notify) _notifyAndPersist(recordHistory: false);
  }

  void updateHeaderTextColor(String id, int? colorArgb, {bool notify = true}) {
    if (_readOnly) return;
    final index = _itemIndex(id);
    if (index == -1) return;
    final item = _current.items[index];
    if (item is! BoardHeaderModel || item.textColorValue == colorArgb) return;
    item.textColorValue = colorArgb;
    _recordHistory(coalesceKey: 'header-color-$id');
    if (notify) _notifyAndPersist(recordHistory: false);
  }

  void updateNoteTitle(String id, String title, {bool notify = true}) {
    if (_readOnly) return;
    final index = _itemIndex(id);
    if (index == -1) return;
    final item = _current.items[index];
    if (item is! BoardNoteModel || item.title == title) return;
    item.title = title;
    _recordHistory(coalesceKey: 'note-title-$id');
    if (notify) _notifyAndPersist(recordHistory: false);
  }

  /// Sets the group bar name/color. Applies to the whole selection when [id]
  /// is one of several selected widgets.
  void updateItemGroup(
    String id, {
    String? groupName,
    int? groupColorValue,
    bool clear = false,
    bool notify = true,
  }) {
    if (_readOnly) return;
    final targetIds = _selectedItemIds.contains(id) && _selectedItemIds.length > 1
        ? _selectedItemIds
        : <String>{id};
    var changed = false;
    int? colorToRecord;
    for (final targetId in targetIds) {
      final item = itemById(targetId);
      if (item == null) continue;
      if (clear) {
        if (item.groupName.isEmpty && item.groupColorValue == null) continue;
        item.groupName = '';
        item.groupColorValue = null;
        changed = true;
        continue;
      }
      if (groupName != null && item.groupName != groupName) {
        item.groupName = groupName;
        changed = true;
      }
      if (groupColorValue != null) {
        colorToRecord = groupColorValue;
        if (item.groupColorValue != groupColorValue) {
          item.groupColorValue = groupColorValue;
          changed = true;
        }
      }
    }
    if (colorToRecord != null) {
      unawaited(
        _groupColorRecents.record(colorToRecord).then((_) {
          if (!_isDisposed) notifyListeners();
        }),
      );
    }
    if (!changed) return;
    final historyKey = targetIds.length == 1
        ? 'item-group-$id'
        : 'item-group-selection';
    _recordHistory(coalesceKey: historyKey);
    if (notify) _notifyAndPersist(recordHistory: false);
  }

  /// Updates size while resizing; does not snap to the grid.
  void resizeNote(String id, Size worldSize, {bool notify = true}) {
    resizeItem(id, worldSize, notify: notify);
  }

  void resizeItem(String id, Size worldSize, {bool notify = true}) {
    if (_readOnly) return;
    final index = _itemIndex(id);
    if (index == -1) return;
    final item = _current.items[index];
    final Size clamped;
    if (item is BoardImageModel ||
        item is BoardVideoModel ||
        item is BoardEmbedModel ||
        item is BoardMapModel) {
      final aspect =
          item is BoardImageModel
              ? item.resizeAspectRatio
              : item is BoardVideoModel
              ? item.resizeAspectRatio
              : item is BoardEmbedModel
              ? item.resizeAspectRatio
              : (item as BoardMapModel).resizeAspectRatio;
      clamped = BoardGeometryModel.clampImageItemSizePreservingAspect(
        worldSize,
        aspect,
        _viewport,
      );
    } else {
      clamped = BoardGeometryModel.clampItemSize(worldSize, _viewport);
    }
    if (_current.items[index].size == clamped) return;
    _current.items[index].size = clamped;
    _growPageToFitCurrentItem(id);
    if (notify) _notifyAndPersist();
  }

  /// Snaps width and height to the grid after a resize ends.
  void finishResizeNote(String id) {
    finishResizeItem(id);
  }

  void finishResizeItem(String id) {
    if (_readOnly) return;
    final index = _itemIndex(id);
    if (index == -1) return;
    final item = _current.items[index];
    Size size = item.size;
    if (item is BoardImageModel ||
        item is BoardVideoModel ||
        item is BoardEmbedModel ||
        item is BoardMapModel) {
      final aspect =
          item is BoardImageModel
              ? item.resizeAspectRatio
              : item is BoardVideoModel
              ? item.resizeAspectRatio
              : item is BoardEmbedModel
              ? item.resizeAspectRatio
              : (item as BoardMapModel).resizeAspectRatio;
      size = BoardGeometryModel.snapImageSizeToGridPreservingAspect(
        size,
        aspectRatio: aspect,
        viewport: _viewport,
      );
    } else if (item is BoardKanbanModel) {
      size = BoardGeometryModel.snapKanbanSizeToGrid(
        size,
        viewport: _viewport,
        columnCount: item.columns.length,
      );
    } else {
      size = BoardGeometryModel.snapSizeToGrid(size, viewport: _viewport);
    }
    if (_current.items[index].size == size) {
      _growPageToFitCurrentItem(id);
      _notifyAndPersist(coalesceKey: 'resize-$id');
      return;
    }
    _current.items[index].size = size;
    _growPageToFitCurrentItem(id);
    _notifyAndPersist(coalesceKey: 'resize-$id');
    _schedulePersist();
  }

  /// Adds many notes and board links on a grid in one batch (single rebuild).
  void seedCurrentBoard({
    required Size viewport,
    required int noteCount,
    required int linkCount,
  }) {
    if (noteCount <= 0 && linkCount <= 0) return;
    syncViewport(viewport);

    final grid = BoardGeometryModel.gridFor(viewport);
    final noteWidth = BoardGeometryModel.noteWidthFor(viewport);
    final noteHeight = BoardGeometryModel.noteHeightFor(viewport);
    final noteSize = Size(noteWidth, noteHeight);
    final linkSize = BoardGeometryModel.boardItemSizeFor(viewport);

    double gridStride(double worldExtent) {
      final steps = ((worldExtent + grid) / grid).ceil();
      return steps * grid;
    }

    final noteStrideX = gridStride(noteWidth);
    final noteStrideY = gridStride(noteHeight);
    const origin = Offset(1200, 120);
    final noteCols = noteCount == 0 ? 1 : (noteCount < 20 ? noteCount : 20);

    for (var i = 0; i < noteCount; i++) {
      final col = i % noteCols;
      final row = i ~/ noteCols;
      final topLeft = BoardGeometryModel.snapToGrid(
        origin + Offset(col * noteStrideX, row * noteStrideY),
        viewport,
      );
      _current.items.add(
        BoardNoteModel(
          id: _newId('note-'),
          position: topLeft,
          size: noteSize,
          text: '',
          zIndex: _nextZIndex++,
        ),
      );
    }

    final linkRows =
        noteCount == 0 ? 0 : (noteCount + noteCols - 1) ~/ noteCols;
    final linkOrigin = BoardGeometryModel.snapToGrid(
      origin + Offset(0, linkRows * noteStrideY + gridStride(noteHeight)),
      viewport,
    );
    final linkStrideX = gridStride(linkSize.width);
    final linkStrideY = gridStride(linkSize.height);
    final linkCols = linkCount == 0 ? 1 : (linkCount < 10 ? linkCount : 10);

    for (var i = 0; i < linkCount; i++) {
      final col = i % linkCols;
      final row = i ~/ linkCols;
      final topLeft = BoardGeometryModel.snapToGrid(
        linkOrigin + Offset(col * linkStrideX, row * linkStrideY),
        viewport,
      );
      final boardId = _newId('board-');
      final linkId = _newId('link-');
      _boards[boardId] = BoardModel(id: boardId, title: 'New Board');
      _current.items.add(
        BoardLinkModel(
          id: linkId,
          position: topLeft,
          size: linkSize,
          targetBoardId: boardId,
          zIndex: _nextZIndex++,
        ),
      );
    }

    _growPageToFitItems(_current.items);
    _invalidateSortedItems();
    _notifyAndPersist();
    _schedulePersist();
  }

  /// Removes every item on the current board. Nested boards behind links
  /// are dropped when they are not on the open path.
  void clearCurrentBoard() {
    if (_readOnly) return;
    if (_current.items.isEmpty && _current.connections.isEmpty) return;
    final links = _current.items.whereType<BoardLinkModel>().toList();
    _current.items.clear();
    _current.connections.clear();
    selectedConnectionId = null;
    _selectedItemIds = {};
    draggingItemId = null;
    if (liveDragPositions.value.isNotEmpty) {
      liveDragPositions.value = const {};
    }
    cancelConnectionDraft();
    for (final link in links) {
      _removeBoardTree(link.targetBoardId);
    }
    _invalidateSortedItems();
    _notifyAndPersist();
    _schedulePersist();
  }

  /// Removes one item from the current board. Nested boards behind links are
  /// dropped when they are not on the open path.
  void removeItem(String id) {
    if (_readOnly) return;
    if (_removeItemCore(id)) {
      _invalidateSortedItems();
      _notifyAndPersist();
      _schedulePersist();
    }
  }

  bool _removeItemCore(String id) {
    final index = _itemIndex(id);
    if (index == -1) return false;
    final item = _current.items.removeAt(index);
    if (item is BoardLinkModel) {
      _removeBoardTree(item.targetBoardId);
    }
    _queueMediaDelete(item);
    if (pinnedItemId == id) {
      pinnedItemId = null;
    }
    if (draggingItemId == id) {
      draggingItemId = null;
    }
    _selectedItemIds.remove(id);
    setLiveDragPosition(id, null);
    if (_connectionDraftFromId == id) {
      _connectionDraftFromId = null;
      _connectionDraftFromSide = null;
      _connectionDraftWorldEnd = null;
    }
    _removeConnectionsReferencing(id);
    return true;
  }

  void _removeBoardTree(String boardId) {
    if (boardId == _rootBoardId ||
        boardId == _currentBoardId ||
        _boardStack.contains(boardId)) {
      return;
    }
    final board = _boards.remove(boardId);
    if (board == null) return;
    _deletedBoardIds.add(boardId);
    for (final item in board.items) {
      _queueMediaDelete(item);
      if (item is BoardLinkModel) {
        _removeBoardTree(item.targetBoardId);
      }
    }
  }

  Offset _placementTopLeft({
    required Size viewport,
    required Size size,
    Offset? screenTopLeft,
  }) {
    final world =
        screenTopLeft != null
            ? _current.camera.screenToWorld(screenTopLeft)
            : _current.camera.screenToWorld(
                  Offset(viewport.width / 2, viewport.height / 2),
                ) -
                Offset(size.width / 2, size.height / 2);
    final snapped = BoardGeometryModel.snapToGrid(world, viewport);
    _growPageToFitRectOn(
      _current,
      Rect.fromLTWH(snapped.dx, snapped.dy, size.width, size.height),
    );
    return snapped;
  }

  void addTask(Size viewport, {Offset? screenTopLeft}) {
    if (_readOnly) return;
    final size = BoardGeometryModel.taskItemSizeFor(viewport);
    final topLeft = _placementTopLeft(
      viewport: viewport,
      size: size,
      screenTopLeft: screenTopLeft,
    );
    _current.items.add(
      BoardTaskModel(
        id: _newId('task-'),
        position: topLeft,
        size: size,
        items: [BoardTaskItem(id: _newId('task-item-'), text: '')],
        zIndex: _nextZIndex++,
      ),
    );
    _invalidateSortedItems();
    _notifyAndPersist();
    _schedulePersist();
  }

  BoardTaskModel? _taskById(String id) {
    final index = _itemIndex(id);
    if (index == -1) return null;
    final item = _current.items[index];
    return item is BoardTaskModel ? item : null;
  }

  BoardTaskItem? _taskItem(String taskId, String itemId) {
    final task = _taskById(taskId);
    if (task == null) return null;
    for (final item in task.items) {
      if (item.id == itemId) return item;
    }
    return null;
  }

  void fitTask(String id, {bool notify = true}) {
    final task = _taskById(id);
    if (task == null) return;
    final next = BoardGeometryModel.taskFittedSize(
      [for (final item in task.items) item.text],
      viewport: _viewport,
      title: task.title,
      description: task.description,
      isEditing: pinnedItemId == id,
    );
    if (task.size == next) return;
    task.size = next;
    if (notify) _notifyAndPersist();
  }

  void updateTaskTitle(String taskId, String title, {bool notify = true}) {
    if (_readOnly) return;
    final task = _taskById(taskId);
    if (task == null || task.title == title) return;
    task.title = title;
    fitTask(taskId, notify: false);
    _recordHistory(coalesceKey: 'task-title-$taskId');
    if (notify) _notifyAndPersist(recordHistory: false);
  }

  void updateTaskDescription(
    String taskId,
    String description, {
    bool notify = true,
  }) {
    if (_readOnly) return;
    final task = _taskById(taskId);
    if (task == null || task.description == description) return;
    task.description = description;
    fitTask(taskId, notify: false);
    _recordHistory(coalesceKey: 'task-desc-$taskId');
    if (notify) _notifyAndPersist(recordHistory: false);
  }

  /// Grows a task card to at least [size], capped by [maxTaskSizeFor].
  ///
  /// Width may grow up to the wrap limit; height grows after that when text
  /// actually wraps.
  void growTaskTo(String id, Size size, {bool notify = true}) {
    if (_readOnly) return;
    final task = _taskById(id);
    if (task == null) return;
    final max = BoardGeometryModel.maxTaskSizeFor(_viewport);
    final next = Size(
      BoardGeometryModel.fit(
        size.width > task.size.width ? size.width : task.size.width,
        0,
        max.width,
      ),
      BoardGeometryModel.fit(
        size.height > task.size.height ? size.height : task.size.height,
        0,
        max.height,
      ),
    );
    if (task.size == next) return;
    task.size = next;
    if (notify) _notifyAndPersist();
  }

  String? addTaskItem(String taskId, {String text = '', bool notify = true}) {
    if (_readOnly) return null;
    final task = _taskById(taskId);
    if (task == null) return null;
    final item = BoardTaskItem(id: _newId('task-item-'), text: text);
    task.items.add(item);
    fitTask(taskId, notify: false);
    _recordHistory(coalesceKey: 'task-add-$taskId');
    if (notify) _notifyAndPersist(recordHistory: false);
    return item.id;
  }

  void toggleTaskItem(String taskId, String itemId, {bool notify = true}) {
    if (_readOnly) return;
    final item = _taskItem(taskId, itemId);
    if (item == null) return;
    item.done = !item.done;
    _recordHistory(coalesceKey: 'task-toggle-$taskId-$itemId');
    if (notify) _notifyAndPersist(recordHistory: false);
  }

  void updateTaskItemText(
    String taskId,
    String itemId,
    String text, {
    bool notify = true,
  }) {
    if (_readOnly) return;
    final item = _taskItem(taskId, itemId);
    if (item == null || item.text == text) return;
    item.text = text;
    fitTask(taskId, notify: false);
    _recordHistory(coalesceKey: 'task-text-$taskId-$itemId');
    if (notify) _notifyAndPersist(recordHistory: false);
  }

  void removeTaskItem(String taskId, String itemId, {bool notify = true}) {
    if (_readOnly) return;
    final task = _taskById(taskId);
    if (task == null) return;
    final before = task.items.length;
    task.items.removeWhere((item) => item.id == itemId);
    if (task.items.length == before) return;
    fitTask(taskId, notify: false);
    if (notify) _notifyAndPersist();
  }

  static const int defaultColorValue = 0xFF75A4BE;

  void addColor(Size viewport, {Offset? screenTopLeft}) {
    if (_readOnly) return;
    final size = BoardGeometryModel.colorItemSizeFor(viewport);
    final topLeft = _placementTopLeft(
      viewport: viewport,
      size: size,
      screenTopLeft: screenTopLeft,
    );
    _current.items.add(
      BoardColorModel(
        id: _newId('color-'),
        position: topLeft,
        size: size,
        colorValue: defaultColorValue,
        zIndex: _nextZIndex++,
      ),
    );
    _invalidateSortedItems();
    _notifyAndPersist();
    _schedulePersist();
  }

  void updateColor(String id, Color color, {bool notify = true}) {
    if (_readOnly) return;
    final index = _itemIndex(id);
    if (index == -1) return;
    final item = _current.items[index];
    if (item is! BoardColorModel || item.color == color) return;
    item.color = color;
    if (notify) _notifyAndPersist();
  }

  void updateColorLabel(String id, String label, {bool notify = true}) {
    final index = _itemIndex(id);
    if (index == -1) return;
    final item = _current.items[index];
    if (item is! BoardColorModel || item.label == label) return;
    item.label = label;
    if (notify) _notifyAndPersist();
  }

  void addCalendar(Size viewport, {Offset? screenTopLeft, DateTime? now}) {
    if (_readOnly) return;
    final size = BoardGeometryModel.calendarItemSizeFor(viewport);
    final topLeft = _placementTopLeft(
      viewport: viewport,
      size: size,
      screenTopLeft: screenTopLeft,
    );
    final anchor = now ?? DateTime.now();
    _current.items.add(
      BoardCalendarModel(
        id: _newId('calendar-'),
        position: topLeft,
        size: size,
        year: anchor.year,
        month: anchor.month,
        zIndex: _nextZIndex++,
      ),
    );
    _invalidateSortedItems();
    _notifyAndPersist();
    _schedulePersist();
  }

  static const List<int> calendarEventPalette = [
    0xFF2BB3C0,
    0xFFC45C7A,
    0xFF7B7AE0,
    0xFF5B6CFF,
    0xFF75A4BE,
  ];

  void shiftCalendarMonth(String id, int delta, {bool notify = true}) {
    if (delta == 0) return;
    final calendar = _calendarById(id);
    if (calendar == null) return;
    var month = calendar.month + delta;
    var year = calendar.year;
    while (month < 1) {
      month += 12;
      year--;
    }
    while (month > 12) {
      month -= 12;
      year++;
    }
    if (calendar.month == month && calendar.year == year) return;
    calendar.month = month;
    calendar.year = year;
    calendar.syncRangeStart();
    fitCalendar(id, notify: false);
    if (notify) _notifyAndPersist();
  }

  void fitCalendar(String id, {bool notify = true}) {
    final calendar = _calendarById(id);
    if (calendar == null) return;
    final next = BoardGeometryModel.calendarFittedSize(
      _viewport,
      eventCount: calendar.eventsInStrip().length,
    );
    if (calendar.size == next) return;
    calendar.size = next;
    if (notify) _notifyAndPersist();
  }

  void growCalendarTo(String id, Size size, {bool notify = true}) {
    if (_readOnly) return;
    final calendar = _calendarById(id);
    if (calendar == null) return;
    final max = BoardGeometryModel.maxCalendarSizeFor(_viewport);
    final next = Size(
      BoardGeometryModel.fit(
        size.width > calendar.size.width ? size.width : calendar.size.width,
        calendar.size.width,
        max.width,
      ),
      BoardGeometryModel.fit(
        size.height > calendar.size.height ? size.height : calendar.size.height,
        calendar.size.height,
        max.height,
      ),
    );
    if (calendar.size == next) return;
    calendar.size = next;
    if (notify) _notifyAndPersist();
  }

  BoardCalendarModel? _calendarById(String id) {
    final index = _itemIndex(id);
    if (index == -1) return null;
    final item = _current.items[index];
    return item is BoardCalendarModel ? item : null;
  }

  BoardCalendarEvent? addCalendarEvent(
    String calendarId, {
    required int year,
    required int month,
    required int day,
    required String title,
    bool notify = true,
  }) {
    if (_readOnly) return null;
    final trimmed = title.trim();
    if (trimmed.isEmpty) return null;
    final calendar = _calendarById(calendarId);
    if (calendar == null) return null;
    final colorValue =
        calendarEventPalette[calendar.events.length %
            calendarEventPalette.length];
    final event = BoardCalendarEvent(
      id: _newId('cal-event-'),
      year: year,
      month: month,
      day: day,
      title: trimmed,
      colorValue: colorValue,
    );
    calendar.events.add(event);
    fitCalendar(calendarId, notify: false);
    if (notify) _notifyAndPersist();
    return event;
  }

  void updateCalendarEvent(
    String calendarId,
    String eventId,
    String title, {
    bool notify = true,
  }) {
    if (_readOnly) return;
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    final calendar = _calendarById(calendarId);
    if (calendar == null) return;
    final index = calendar.events.indexWhere((e) => e.id == eventId);
    if (index == -1) return;
    final event = calendar.events[index];
    if (event.title == trimmed) return;
    event.title = trimmed;
    _recordHistory(coalesceKey: 'cal-event-$calendarId-$eventId');
    if (notify) _notifyAndPersist(recordHistory: false);
  }

  void removeCalendarEvent(
    String calendarId,
    String eventId, {
    bool notify = true,
  }) {
    if (_readOnly) return;
    final calendar = _calendarById(calendarId);
    if (calendar == null) return;
    final before = calendar.events.length;
    calendar.events.removeWhere((e) => e.id == eventId);
    if (calendar.events.length == before) return;
    fitCalendar(calendarId, notify: false);
    if (notify) _notifyAndPersist();
  }

  static List<int> get _kanbanColumnPalette => [
    CustomColors.signature.value,
    CustomColors.purple.value,
    CustomColors.green.value,
    CustomColors.warning.value,
  ];

  void addKanban(Size viewport, {Offset? screenTopLeft}) {
    if (_readOnly) return;
    final size = BoardGeometryModel.kanbanItemSizeFor(viewport);
    final topLeft = _placementTopLeft(
      viewport: viewport,
      size: size,
      screenTopLeft: screenTopLeft,
    );
    final colIds = [
      _newId('kanban-col-'),
      _newId('kanban-col-'),
      _newId('kanban-col-'),
    ];
    final columns = [
      BoardKanbanColumn(
        id: colIds[0],
        title: 'To Do',
        colorValue: _kanbanColumnPalette[0],
        sortIndex: 0,
      ),
      BoardKanbanColumn(
        id: colIds[1],
        title: 'Doing',
        colorValue: _kanbanColumnPalette[1],
        sortIndex: 1,
        wipLimit: 3,
      ),
      BoardKanbanColumn(
        id: colIds[2],
        title: 'Done',
        colorValue: _kanbanColumnPalette[2],
        sortIndex: 2,
      ),
    ];
    _current.items.add(
      BoardKanbanModel(
        id: _newId('kanban-'),
        position: topLeft,
        size: size,
        columns: columns,
        zIndex: _nextZIndex++,
      ),
    );
    _invalidateSortedItems();
    _notifyAndPersist();
    _schedulePersist();
  }

  BoardKanbanModel? _kanbanById(String id) {
    final index = _itemIndex(id);
    if (index == -1) return null;
    final item = _current.items[index];
    return item is BoardKanbanModel ? item : null;
  }

  void _reindexKanbanCards(BoardKanbanModel kanban, String columnId) {
    final inColumn = kanban.cardsInColumn(columnId);
    for (var i = 0; i < inColumn.length; i++) {
      inColumn[i].sortIndex = i;
    }
  }

  String? addKanbanColumn(
    String kanbanId, {
    String title = 'New column',
    bool notify = true,
  }) {
    if (_readOnly) return null;
    final kanban = _kanbanById(kanbanId);
    if (kanban == null) return null;
    final index = kanban.columns.length;
    final color = _kanbanColumnPalette[index % _kanbanColumnPalette.length];
    final column = BoardKanbanColumn(
      id: _newId('kanban-col-'),
      title: title,
      colorValue: color,
      sortIndex: index,
    );
    kanban.columns.add(column);
    final currentExtent = BoardGeometryModel.kanbanColumnExtentFor(
      innerWidth:
          kanban.size.width - BoardGeometryModel.itemContentPadding * 2,
      columnCount: index < 1 ? 1 : index,
    );
    final extra = currentExtent +
        (index > 0 ? BoardGeometryModel.kanbanColumnGap : 0);
    kanban.size = Size(kanban.size.width + extra, kanban.size.height);
    _growPageToFitCurrentItem(kanbanId);
    if (notify) _notifyAndPersist();
    return column.id;
  }

  void renameKanbanColumn(
    String kanbanId,
    String columnId,
    String title, {
    bool notify = true,
  }) {
    if (_readOnly) return;
    final kanban = _kanbanById(kanbanId);
    if (kanban == null) return;
    final column = kanban.columns.where((c) => c.id == columnId).firstOrNull;
    if (column == null || column.title == title) return;
    column.title = title;
    _recordHistory(coalesceKey: 'kanban-col-$kanbanId-$columnId');
    if (notify) _notifyAndPersist(recordHistory: false);
  }

  void setKanbanWipLimit(
    String kanbanId,
    String columnId,
    int? limit, {
    bool notify = true,
  }) {
    if (_readOnly) return;
    final kanban = _kanbanById(kanbanId);
    if (kanban == null) return;
    final column = kanban.columns.where((c) => c.id == columnId).firstOrNull;
    if (column == null || column.wipLimit == limit) return;
    column.wipLimit = limit;
    if (notify) _notifyAndPersist();
  }

  void removeKanbanColumn(
    String kanbanId,
    String columnId, {
    bool deleteCards = true,
    bool notify = true,
  }) {
    if (_readOnly) return;
    final kanban = _kanbanById(kanbanId);
    if (kanban == null) return;
    final hasCards = kanban.cardCountInColumn(columnId) > 0;
    if (hasCards && !deleteCards) return;
    kanban.cards.removeWhere((c) => c.columnId == columnId);
    kanban.columns.removeWhere((c) => c.id == columnId);
    final sorted = kanban.columnsSorted;
    for (var i = 0; i < sorted.length; i++) {
      sorted[i].sortIndex = i;
    }
    if (notify) _notifyAndPersist();
  }

  String? addKanbanCard(
    String kanbanId,
    String columnId, {
    bool notify = true,
  }) {
    if (_readOnly) return null;
    final kanban = _kanbanById(kanbanId);
    if (kanban == null) return null;
    if (kanban.columns.every((c) => c.id != columnId)) return null;
    final index = kanban.cardCountInColumn(columnId);
    final accent =
        BoardKanbanModel.cardAccentPalette[kanban.cards.length %
            BoardKanbanModel.cardAccentPalette.length];
    final card = BoardKanbanCard(
      id: _newId('kanban-card-'),
      columnId: columnId,
      title: '',
      sortIndex: index,
      accentColorValue: accent,
    );
    kanban.cards.add(card);
    if (notify) _notifyAndPersist();
    return card.id;
  }

  void updateKanbanCard(
    String kanbanId,
    String cardId, {
    String? title,
    String? subtitle,
    String? assignee,
    DateTime? dueDate,
    bool clearDueDate = false,
    int? accentColorValue,
    bool notify = true,
  }) {
    if (_readOnly) return;
    final kanban = _kanbanById(kanbanId);
    if (kanban == null) return;
    final card = kanban.cards.where((c) => c.id == cardId).firstOrNull;
    if (card == null) return;
    var changed = false;
    if (title != null && card.title != title) {
      card.title = title;
      changed = true;
    }
    if (subtitle != null && card.subtitle != subtitle) {
      card.subtitle = subtitle;
      changed = true;
    }
    if (assignee != null && card.assignee != assignee) {
      card.assignee = assignee;
      changed = true;
    }
    if (clearDueDate && card.dueDate != null) {
      card.dueDate = null;
      changed = true;
    } else if (dueDate != null && card.dueDate != dueDate) {
      card.dueDate = dueDate;
      changed = true;
    }
    if (accentColorValue != null && card.accentColorValue != accentColorValue) {
      card.accentColorValue = accentColorValue;
      changed = true;
    }
    if (!changed) return;
    _recordHistory(coalesceKey: 'kanban-card-$kanbanId-$cardId');
    if (notify) _notifyAndPersist(recordHistory: false);
  }

  void reorderKanbanColumn(
    String kanbanId,
    String columnId,
    int insertIndex, {
    bool notify = true,
  }) {
    if (_readOnly) return;
    final kanban = _kanbanById(kanbanId);
    if (kanban == null) return;
    final sorted = kanban.columnsSorted;
    final from = sorted.indexWhere((c) => c.id == columnId);
    if (from == -1) return;
    final reordered = List<BoardKanbanColumn>.from(sorted);
    final column = reordered.removeAt(from);
    final clamped = insertIndex.clamp(0, reordered.length);
    reordered.insert(clamped, column);
    for (var i = 0; i < reordered.length; i++) {
      reordered[i].sortIndex = i;
    }
    if (notify) _notifyAndPersist();
  }

  void moveKanbanCard(
    String kanbanId,
    String cardId,
    String toColumnId,
    int insertIndex, {
    bool notify = true,
  }) {
    if (_readOnly) return;
    final kanban = _kanbanById(kanbanId);
    if (kanban == null) return;
    final card = kanban.cards.where((c) => c.id == cardId).firstOrNull;
    if (card == null) return;
    if (kanban.columns.every((c) => c.id != toColumnId)) return;
    final fromColumnId = card.columnId;
    card.columnId = toColumnId;

    final target =
        kanban.cardsInColumn(toColumnId).where((c) => c.id != cardId).toList();
    final clamped = insertIndex.clamp(0, target.length);
    target.insert(clamped, card);
    for (var i = 0; i < target.length; i++) {
      target[i].sortIndex = i;
    }
    if (fromColumnId != toColumnId) {
      _reindexKanbanCards(kanban, fromColumnId);
    }
    if (notify) _notifyAndPersist();
  }

  void removeKanbanCard(String kanbanId, String cardId, {bool notify = true}) {
    if (_readOnly) return;
    final kanban = _kanbanById(kanbanId);
    if (kanban == null) return;
    final card = kanban.cards.where((c) => c.id == cardId).firstOrNull;
    if (card == null) return;
    final columnId = card.columnId;
    kanban.cards.removeWhere((c) => c.id == cardId);
    _reindexKanbanCards(kanban, columnId);
    if (notify) _notifyAndPersist();
  }

  void resizeKanban(String id, Size worldSize, {bool notify = true}) {
    if (_readOnly) return;
    final kanban = _kanbanById(id);
    if (kanban == null) return;
    final next = BoardGeometryModel.clampKanbanSize(
      worldSize,
      _viewport,
      columnCount: kanban.columns.length,
    );
    if (kanban.size == next) return;
    kanban.size = next;
    _growPageToFitCurrentItem(id);
    if (notify) _notifyAndPersist();
  }

  void _ensureKanbanFitsColumns(BoardKanbanModel kanban) {
    final min = BoardGeometryModel.kanbanMinSizeFor(
      _viewport,
      columnCount: kanban.columns.length,
    );
    final next = Size(
      kanban.size.width < min.width ? min.width : kanban.size.width,
      kanban.size.height < min.height ? min.height : kanban.size.height,
    );
    if (kanban.size == next) return;
    kanban.size = next;
    _growPageToFitCurrentItem(kanban.id);
  }

  void addVoice(Size viewport, {Offset? screenTopLeft}) {
    if (_readOnly) return;
    final size = BoardGeometryModel.voiceItemSizeFor(viewport);
    final topLeft = _placementTopLeft(
      viewport: viewport,
      size: size,
      screenTopLeft: screenTopLeft,
    );
    _current.items.add(
      BoardVoiceModel(
        id: _newId('voice-'),
        position: topLeft,
        size: size,
        zIndex: _nextZIndex++,
      ),
    );
    _invalidateSortedItems();
    _notifyAndPersist();
    _schedulePersist();
  }

  BoardVoiceModel? _voiceById(String id) {
    final index = _itemIndex(id);
    if (index == -1) return null;
    final item = _current.items[index];
    return item is BoardVoiceModel ? item : null;
  }

  void updateVoiceTitle(String id, String title, {bool notify = true}) {
    if (_readOnly) return;
    final voice = _voiceById(id);
    if (voice == null || voice.title == title) return;
    voice.title = title;
    if (notify) {
      _notifyAndPersist();
      _schedulePersist();
    }
  }

  void updateVoiceRecording(
    String id, {
    required String audioPath,
    required int durationMs,
    required List<double> waveform,
    DateTime? recordedAt,
    bool notify = true,
  }) {
    if (_readOnly) return;
    final voice = _voiceById(id);
    if (voice == null) return;
    voice.audioPath = audioPath;
    voice.durationMs = durationMs;
    voice.waveform = List<double>.from(waveform);
    voice.recordedAt = recordedAt ?? DateTime.now();
    if (notify) {
      _notifyAndPersist();
      _schedulePersist();
    }
  }

  void updateVoiceSpeed(String id, double speed, {bool notify = true}) {
    if (_readOnly) return;
    final voice = _voiceById(id);
    if (voice == null || voice.playbackSpeed == speed) return;
    voice.playbackSpeed = speed;
    if (notify) {
      _notifyAndPersist();
      _schedulePersist();
    }
  }

  Future<void> clearVoiceRecording(String id) async {
    if (_readOnly) return;
    final voice = _voiceById(id);
    if (voice == null) return;
    if (_voiceAudioService?.activeItemId == id) {
      await _voiceAudioService?.stopPlayback();
    }
    await _voiceAudioService?.deleteVoiceFile(id);
    voice.audioPath = '';
    voice.durationMs = 0;
    voice.waveform = [];
    voice.recordedAt = null;
    _notifyAndPersist();
    _schedulePersist();
  }

  void addImage(Size viewport, {Offset? screenTopLeft}) {
    if (_readOnly) return;
    final size = BoardGeometryModel.imageItemSizeFor(viewport);
    final topLeft = _placementTopLeft(
      viewport: viewport,
      size: size,
      screenTopLeft: screenTopLeft,
    );
    _current.items.add(
      BoardImageModel(
        id: _newId('image-'),
        position: topLeft,
        size: size,
        zIndex: _nextZIndex++,
      ),
    );
    _invalidateSortedItems();
    _notifyAndPersist();
    _schedulePersist();
  }

  BoardImageModel? _imageById(String id) {
    final index = _itemIndex(id);
    if (index == -1) return null;
    final item = _current.items[index];
    return item is BoardImageModel ? item : null;
  }

  void updateImage(
    String id, {
    required String imagePath,
    double? sourceAspectRatio,
    int? pixelWidth,
    int? pixelHeight,
    bool resetCrop = true,
    bool resizeCardToImage = true,
    bool notify = true,
  }) {
    if (_readOnly) return;
    final image = _imageById(id);
    if (image == null) return;
    image.imagePath = imagePath;
    if (resetCrop) {
      image.cropLeft = 0;
      image.cropTop = 0;
      image.cropWidth = 1;
      image.cropHeight = 1;
    }

    void applySizeForAspect(double aspect, {int? pxW, int? pxH}) {
      image.sourceAspectRatio = aspect;
      if (resizeCardToImage && resetCrop && imagePath.isNotEmpty) {
        image.size = BoardGeometryModel.imageItemSizeForImportedImage(
          viewport: _viewport,
          sourceAspectRatio: aspect,
          pixelWidth: pxW,
          pixelHeight: pxH,
        );
      }
    }

    if (imagePath.isEmpty) {
      if (notify) {
        _notifyAndPersist();
        _schedulePersist();
      }
      return;
    }

    if (sourceAspectRatio != null) {
      applySizeForAspect(sourceAspectRatio, pxW: pixelWidth, pxH: pixelHeight);
    } else {
      readImageDimensions(imagePath).then((dims) {
        final current = _imageById(id);
        if (current == null || current.imagePath != imagePath) return;
        applySizeForAspect(dims.aspectRatio, pxW: dims.width, pxH: dims.height);
        _notifyAndPersist();
        _schedulePersist();
      });
    }

    if (notify) {
      _notifyAndPersist();
      _schedulePersist();
    }
  }

  void updateImageCrop(
    String id, {
    required double cropLeft,
    required double cropTop,
    required double cropWidth,
    required double cropHeight,
    bool notify = true,
  }) {
    if (_readOnly) return;
    final image = _imageById(id);
    if (image == null) return;
    image.cropLeft = cropLeft;
    image.cropTop = cropTop;
    image.cropWidth = cropWidth;
    image.cropHeight = cropHeight;
    image.size = BoardGeometryModel.imageCardSizeForCrop(
      width: image.size.width,
      cropWidth: cropWidth,
      cropHeight: cropHeight,
      sourceAspectRatio: image.sourceAspectRatio,
      viewport: _viewport,
    );
    if (notify) {
      _notifyAndPersist();
      _schedulePersist();
    }
  }

  Future<void> clearImage(String id) async {
    if (_readOnly) return;
    final image = _imageById(id);
    if (image == null) return;
    await _imageAssetService?.deleteImageFile(id);
    image.imagePath = '';
    image.cropLeft = 0;
    image.cropTop = 0;
    image.cropWidth = 1;
    image.cropHeight = 1;
    _notifyAndPersist();
    _schedulePersist();
  }

  void addVideo(Size viewport, {Offset? screenTopLeft}) {
    if (_readOnly) return;
    final size = BoardGeometryModel.imageItemSizeFor(viewport);
    final topLeft = _placementTopLeft(
      viewport: viewport,
      size: size,
      screenTopLeft: screenTopLeft,
    );
    _current.items.add(
      BoardVideoModel(
        id: _newId('video-'),
        position: topLeft,
        size: size,
        zIndex: _nextZIndex++,
      ),
    );
    _invalidateSortedItems();
    _notifyAndPersist();
    _schedulePersist();
  }

  BoardVideoModel? _videoById(String id) {
    final index = _itemIndex(id);
    if (index == -1) return null;
    final item = _current.items[index];
    return item is BoardVideoModel ? item : null;
  }

  void updateVideo(
    String id, {
    required String videoPath,
    double? sourceAspectRatio,
    int? durationMs,
    int? pixelWidth,
    int? pixelHeight,
    bool resetCrop = true,
    bool resetTrim = true,
    bool resizeCardToVideo = true,
    bool notify = true,
  }) {
    if (_readOnly) return;
    final video = _videoById(id);
    if (video == null) return;
    video.videoPath = videoPath;
    if (resetCrop) {
      video.cropLeft = 0;
      video.cropTop = 0;
      video.cropWidth = 1;
      video.cropHeight = 1;
    }
    if (resetTrim) {
      video.trimStartRatio = 0;
      video.trimEndRatio = 1;
    }

    void applySizeForAspect(
      double aspect, {
      int? pxW,
      int? pxH,
      int? duration,
    }) {
      video.sourceAspectRatio = aspect;
      if (duration != null) {
        video.durationMs = duration;
      }
      if (resizeCardToVideo && resetCrop && videoPath.isNotEmpty) {
        video.size = BoardGeometryModel.imageItemSizeForImportedImage(
          viewport: _viewport,
          sourceAspectRatio: aspect,
          pixelWidth: pxW,
          pixelHeight: pxH,
        );
      }
    }

    if (videoPath.isEmpty) {
      video.durationMs = 0;
      if (notify) {
        _notifyAndPersist();
        _schedulePersist();
      }
      return;
    }

    if (sourceAspectRatio != null) {
      applySizeForAspect(
        sourceAspectRatio,
        pxW: pixelWidth,
        pxH: pixelHeight,
        duration: durationMs,
      );
    } else {
      readVideoMetadata(videoPath).then((meta) {
        final current = _videoById(id);
        if (current == null || current.videoPath != videoPath) return;
        applySizeForAspect(
          meta.aspectRatio,
          pxW: meta.width,
          pxH: meta.height,
          duration: meta.durationMs,
        );
        _notifyAndPersist();
        _schedulePersist();
      });
    }

    if (notify) {
      _notifyAndPersist();
      _schedulePersist();
    }
  }

  void updateVideoEdit(
    String id, {
    required double cropLeft,
    required double cropTop,
    required double cropWidth,
    required double cropHeight,
    required double trimStartRatio,
    required double trimEndRatio,
    bool notify = true,
  }) {
    if (_readOnly) return;
    final video = _videoById(id);
    if (video == null) return;
    video.cropLeft = cropLeft;
    video.cropTop = cropTop;
    video.cropWidth = cropWidth;
    video.cropHeight = cropHeight;
    video.trimStartRatio = trimStartRatio.clamp(0.0, 1.0);
    video.trimEndRatio = trimEndRatio.clamp(0.0, 1.0);
    if (video.trimEndRatio <= video.trimStartRatio) {
      video.trimStartRatio = 0;
      video.trimEndRatio = 1;
    }
    video.size = BoardGeometryModel.imageCardSizeForCrop(
      width: video.size.width,
      cropWidth: cropWidth,
      cropHeight: cropHeight,
      sourceAspectRatio: video.sourceAspectRatio,
      viewport: _viewport,
    );
    if (notify) {
      _notifyAndPersist();
      _schedulePersist();
    }
  }

  Future<void> clearVideo(String id) async {
    if (_readOnly) return;
    final video = _videoById(id);
    if (video == null) return;
    await _videoAssetService?.deleteVideoFile(id);
    video.videoPath = '';
    video.durationMs = 0;
    video.cropLeft = 0;
    video.cropTop = 0;
    video.cropWidth = 1;
    video.cropHeight = 1;
    video.trimStartRatio = 0;
    video.trimEndRatio = 1;
    _notifyAndPersist();
    _schedulePersist();
  }

  void addEmbed(Size viewport, {Offset? screenTopLeft}) {
    if (_readOnly) return;
    final size = BoardGeometryModel.embedItemSizeFor(viewport);
    final topLeft = _placementTopLeft(
      viewport: viewport,
      size: size,
      screenTopLeft: screenTopLeft,
    );
    _current.items.add(
      BoardEmbedModel(
        id: _newId('embed-'),
        position: topLeft,
        size: size,
        zIndex: _nextZIndex++,
      ),
    );
    _invalidateSortedItems();
    _notifyAndPersist();
    _schedulePersist();
  }

  BoardEmbedModel? _embedById(String id) {
    final index = _itemIndex(id);
    if (index == -1) return null;
    final item = _current.items[index];
    return item is BoardEmbedModel ? item : null;
  }

  void updateEmbedUrl(String id, {required String url, bool notify = true}) {
    if (_readOnly) return;
    final embed = _embedById(id);
    if (embed == null) return;
    embed.url = url;
    if (notify) {
      _notifyAndPersist();
      _schedulePersist();
    }
  }

  void addMap(Size viewport, {Offset? screenTopLeft}) {
    if (_readOnly) return;
    final size = BoardGeometryModel.embedItemSizeFor(viewport);
    final topLeft = _placementTopLeft(
      viewport: viewport,
      size: size,
      screenTopLeft: screenTopLeft,
    );
    _current.items.add(
      BoardMapModel(
        id: _newId('map-'),
        position: topLeft,
        size: size,
        zIndex: _nextZIndex++,
      ),
    );
    _invalidateSortedItems();
    _notifyAndPersist();
    _schedulePersist();
  }

  BoardMapModel? _mapById(String id) {
    final index = _itemIndex(id);
    if (index == -1) return null;
    final item = _current.items[index];
    return item is BoardMapModel ? item : null;
  }

  void updateMapCoordinates(
    String id, {
    required double latitude,
    required double longitude,
    double? zoom,
    bool notify = true,
  }) {
    if (_readOnly) return;
    final mapItem = _mapById(id);
    if (mapItem == null) return;
    mapItem.latitude = latitude;
    mapItem.longitude = longitude;
    if (zoom != null) {
      mapItem.zoom = zoom;
    }
    if (notify) {
      _notifyAndPersist();
      _schedulePersist();
    }
  }

  void addFile(Size viewport, {Offset? screenTopLeft}) {
    if (_readOnly) return;
    final size = BoardGeometryModel.fileItemSizeFor(viewport);
    final topLeft = _placementTopLeft(
      viewport: viewport,
      size: size,
      screenTopLeft: screenTopLeft,
    );
    _current.items.add(
      BoardFileModel(
        id: _newId('file-'),
        position: topLeft,
        size: size,
        zIndex: _nextZIndex++,
      ),
    );
    _invalidateSortedItems();
    _notifyAndPersist();
    _schedulePersist();
  }

  BoardFileModel? _fileById(String id) {
    final index = _itemIndex(id);
    if (index == -1) return null;
    final item = _current.items[index];
    return item is BoardFileModel ? item : null;
  }

  void updateFile(
    String id, {
    required String filePath,
    required String fileName,
    required int fileSizeBytes,
    bool notify = true,
  }) {
    if (_readOnly) return;
    final file = _fileById(id);
    if (file == null) return;
    file.filePath = filePath;
    file.fileName = fileName;
    file.fileSizeBytes = fileSizeBytes;
    if (notify) {
      _notifyAndPersist();
      _schedulePersist();
    }
  }

  Future<void> clearFile(String id) async {
    if (_readOnly) return;
    final file = _fileById(id);
    if (file == null) return;
    closeBoardFilePreviewDialog();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await _fileAssetService?.deleteFile(id);
    file.filePath = '';
    file.fileName = '';
    file.fileSizeBytes = 0;
    _notifyAndPersist();
    _schedulePersist();
  }

  Future<void> _deleteBoardFileDisk(String id) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await _fileAssetService?.deleteFile(id);
  }

  void addNote(Size viewport, {Offset? screenTopLeft}) {
    if (_readOnly) return;
    final noteWidth = BoardGeometryModel.noteWidthFor(viewport);
    final noteHeight = BoardGeometryModel.noteHeightFor(viewport);
    final size = Size(noteWidth, noteHeight);
    final topLeft = _placementTopLeft(
      viewport: viewport,
      size: size,
      screenTopLeft: screenTopLeft,
    );
    _current.items.add(
      BoardNoteModel(
        id: _newId('note-'),
        position: topLeft,
        size: size,
        text: '',
        zIndex: _nextZIndex++,
      ),
    );
    _invalidateSortedItems();
    _notifyAndPersist();
    _schedulePersist();
  }

  void addHeader(Size viewport, {Offset? screenTopLeft}) {
    if (_readOnly) return;
    final size = BoardGeometryModel.headerItemSizeFor(viewport);
    final topLeft = _placementTopLeft(
      viewport: viewport,
      size: size,
      screenTopLeft: screenTopLeft,
    );
    _current.items.add(
      BoardHeaderModel(
        id: _newId('header-'),
        position: topLeft,
        size: size,
        text: '',
        zIndex: _nextZIndex++,
      ),
    );
    _invalidateSortedItems();
    _notifyAndPersist();
    _schedulePersist();
  }

  void addBoard(Size viewport, {Offset? screenTopLeft}) {
    if (_readOnly) return;
    final size = BoardGeometryModel.boardItemSizeFor(viewport);
    final topLeft = _placementTopLeft(
      viewport: viewport,
      size: size,
      screenTopLeft: screenTopLeft,
    );
    final boardId = _newId('board-');
    final linkId = _newId('link-');
    _boards[boardId] = BoardModel(id: boardId, title: 'New Board');
    _current.items.add(
      BoardLinkModel(
        id: linkId,
        position: topLeft,
        size: size,
        targetBoardId: boardId,
        zIndex: _nextZIndex++,
      ),
    );
    _invalidateSortedItems();
    _notifyAndPersist();
    _schedulePersist();
  }

  void openBoard(String boardId) {
    if (!_boards.containsKey(boardId) || boardId == _currentBoardId) return;
    _boardStack.add(_currentBoardId);
    _currentBoardId = boardId;
    _invalidateSortedItems();
    _applyCamera(_current.camera, schedulePersist: false, forceNotify: true);
    _notifyAndPersist(recordHistory: false);
    _schedulePersist(touchPrefs: true);
    _syncLiveSessionBoard();
  }

  void popBoard() {
    if (_boardStack.isEmpty) return;
    _currentBoardId = _boardStack.removeLast();
    _invalidateSortedItems();
    _applyCamera(_current.camera, schedulePersist: false, forceNotify: true);
    _notifyAndPersist(recordHistory: false);
    _schedulePersist(touchPrefs: true);
    _syncLiveSessionBoard();
  }

  /// Jumps to an ancestor board in [boardPath], dropping boards below it.
  void openBoardInPath(String boardId) {
    if (boardId == _currentBoardId) return;
    final index = _boardStack.indexOf(boardId);
    if (index == -1) return;
    _boardStack.removeRange(index, _boardStack.length);
    _currentBoardId = boardId;
    _invalidateSortedItems();
    _applyCamera(_current.camera, schedulePersist: false, forceNotify: true);
    _notifyAndPersist(recordHistory: false);
    _schedulePersist(touchPrefs: true);
    _syncLiveSessionBoard();
  }

  void updateBoardTitle(String text) {
    updateBoardTitleFor(_currentBoardId, text);
  }

  void updateBoardTitleFor(String boardId, String text) {
    if (_readOnly) return;
    final board = _boards[boardId];
    if (board == null || board.title == text) return;
    board.title = text;
    _notifyAndPersist();
    _schedulePersist();
  }

  /// Applies a confirmed assistant edit as a single undo step.
  ///
  /// Unknown types and missing ids are dropped. Returns false when nothing
  /// changed (empty edit, viewer, or every mutation was invalid).
  bool applyAssistantEdit(BoardAssistantEdit edit) {
    if (!canEditWorkspaceContent || edit.isEmpty) return false;

    final created = <BoardItemModel>[];
    for (final create in edit.creates) {
      final item = _buildAssistantItem(create);
      if (item == null) continue;
      _applyCreatedGroup(item, create);
      _current.items.add(item);
      created.add(item);
    }

    var updatedContent = false;
    for (final update in edit.updates) {
      if (_applyAssistantUpdate(update)) updatedContent = true;
    }

    var sortedContent = false;
    for (final sort in edit.contentSorts) {
      if (_applyAssistantContentSort(sort)) sortedContent = true;
    }

    var deleted = false;
    final seenDeletes = <String>{};
    for (final id in edit.deleteIds) {
      if (!seenDeletes.add(id)) continue;
      if (_removeItemCore(id)) deleted = true;
    }

    final toPlace = <BoardItemModel>[];
    final seen = <String>{};
    for (final id in edit.moveIds) {
      if (!seen.add(id) || seenDeletes.contains(id)) continue;
      final item = itemById(id);
      if (item == null) continue;
      toPlace.add(item);
    }
    toPlace.addAll(created.where((item) => !seenDeletes.contains(item.id)));

    if (toPlace.isNotEmpty) {
      _layoutAssistantItems(toPlace);
    }

    if (created.isEmpty &&
        toPlace.isEmpty &&
        !sortedContent &&
        !updatedContent &&
        !deleted) {
      return false;
    }

    _invalidateSortedItems();
    _notifyAndPersist();
    return true;
  }

  String _assistantItemId(String? id, String prefix) {
    final trimmed = id?.trim() ?? '';
    if (trimmed.isNotEmpty) return trimmed;
    return _newId(prefix);
  }

  BoardItemModel? _buildAssistantItem(BoardAssistantCreate create) {
    final requestedId = create.id?.trim() ?? '';
    if (requestedId.isNotEmpty && itemById(requestedId) != null) {
      return null;
    }
    switch (create.type) {
      case BoardAssistantWidgetType.header:
        return BoardHeaderModel(
          id: _assistantItemId(create.id, 'header-'),
          position: Offset.zero,
          size: BoardGeometryModel.headerFittedSize(
            create.text,
            viewport: _viewport,
          ),
          text: create.text,
          zIndex: _nextZIndex++,
        );
      case BoardAssistantWidgetType.note:
        final size = Size(
          BoardGeometryModel.noteWidthFor(_viewport),
          BoardGeometryModel.noteHeightFor(_viewport),
        );
        return BoardNoteModel(
          id: _assistantItemId(create.id, 'note-'),
          position: Offset.zero,
          size: size,
          title: create.title,
          text: create.text,
          zIndex: _nextZIndex++,
        );
      case BoardAssistantWidgetType.task:
        final items =
            create.items.isEmpty
                ? [BoardTaskItem(id: _newId('task-item-'), text: '')]
                : [
                  for (final text in create.items)
                    BoardTaskItem(id: _newId('task-item-'), text: text),
                ];
        final task = BoardTaskModel(
          id: _assistantItemId(create.id, 'task-'),
          position: Offset.zero,
          size: BoardGeometryModel.taskItemSizeFor(_viewport),
          title: create.title,
          description: create.description,
          items: items,
          zIndex: _nextZIndex++,
        );
        _current.items.add(task);
        fitTask(task.id, notify: false);
        _current.items.remove(task);
        return task;
      case BoardAssistantWidgetType.kanban:
        final usingDefaults = create.columns.isEmpty;
        final columnSpecs =
            usingDefaults
                ? const [
                  BoardAssistantKanbanColumnCreate(title: 'To Do'),
                  BoardAssistantKanbanColumnCreate(title: 'Doing'),
                  BoardAssistantKanbanColumnCreate(title: 'Done'),
                ]
                : create.columns;
        final columns = <BoardKanbanColumn>[];
        final cards = <BoardKanbanCard>[];
        for (var i = 0; i < columnSpecs.length; i++) {
          final spec = columnSpecs[i];
          final columnId = _newId('kanban-col-');
          columns.add(
            BoardKanbanColumn(
              id: columnId,
              title: spec.title.trim().isEmpty ? 'Column' : spec.title.trim(),
              colorValue: _kanbanColumnPalette[i % _kanbanColumnPalette.length],
              sortIndex: i,
              wipLimit: usingDefaults && i == 1 ? 3 : null,
            ),
          );
          for (var c = 0; c < spec.cards.length; c++) {
            final title = spec.cards[c].trim();
            if (title.isEmpty) continue;
            cards.add(
              BoardKanbanCard(
                id: _newId('kanban-card-'),
                columnId: columnId,
                title: title,
                sortIndex: c,
                accentColorValue:
                    BoardKanbanModel.cardAccentPalette[cards.length %
                        BoardKanbanModel.cardAccentPalette.length],
              ),
            );
          }
        }
        return BoardKanbanModel(
          id: _assistantItemId(create.id, 'kanban-'),
          position: Offset.zero,
          size: BoardGeometryModel.kanbanItemSizeFor(
            _viewport,
            columnCount: columns.length,
          ),
          columns: columns,
          cards: cards,
          zIndex: _nextZIndex++,
        );
      case BoardAssistantWidgetType.calendar:
        final anchor = DateTime.now();
        final calendar = BoardCalendarModel(
          id: _assistantItemId(create.id, 'calendar-'),
          position: Offset.zero,
          size: BoardGeometryModel.calendarItemSizeFor(_viewport),
          year: create.year ?? anchor.year,
          month: create.month ?? anchor.month,
          zIndex: _nextZIndex++,
        );
        for (final event in create.events) {
          final title = event.title.trim();
          if (title.isEmpty) continue;
          calendar.events.add(
            BoardCalendarEvent(
              id: _newId('cal-event-'),
              year: event.year,
              month: event.month,
              day: event.day,
              title: title,
              colorValue:
                  calendarEventPalette[calendar.events.length %
                      calendarEventPalette.length],
            ),
          );
        }
        _current.items.add(calendar);
        fitCalendar(calendar.id, notify: false);
        _current.items.remove(calendar);
        return calendar;
      case BoardAssistantWidgetType.color:
        return BoardColorModel(
          id: _assistantItemId(create.id, 'color-'),
          position: Offset.zero,
          size: BoardGeometryModel.colorItemSizeFor(_viewport),
          colorValue: create.colorValue ?? defaultColorValue,
          label: create.label.trim().isEmpty ? 'Color' : create.label.trim(),
          zIndex: _nextZIndex++,
        );
      case BoardAssistantWidgetType.map:
        return BoardMapModel(
          id: _assistantItemId(create.id, 'map-'),
          position: Offset.zero,
          size: BoardGeometryModel.embedItemSizeFor(_viewport),
          latitude: create.latitude ?? BoardMapModel.defaultLatitude,
          longitude: create.longitude ?? BoardMapModel.defaultLongitude,
          zoom: create.zoom ?? BoardMapModel.defaultZoom,
          zIndex: _nextZIndex++,
        );
      case BoardAssistantWidgetType.embed:
        return BoardEmbedModel(
          id: _assistantItemId(create.id, 'embed-'),
          position: Offset.zero,
          size: BoardGeometryModel.embedItemSizeFor(_viewport),
          url: create.url.trim(),
          zIndex: _nextZIndex++,
        );
      case BoardAssistantWidgetType.board:
        final boardId = _newId('board-');
        final title =
            create.title.trim().isEmpty ? 'New Board' : create.title.trim();
        _boards[boardId] = BoardModel(id: boardId, title: title);
        return BoardLinkModel(
          id: _assistantItemId(create.id, 'link-'),
          position: Offset.zero,
          size: BoardGeometryModel.boardItemSizeFor(_viewport),
          targetBoardId: boardId,
          zIndex: _nextZIndex++,
        );
      case BoardAssistantWidgetType.image:
        final image = BoardImageModel(
          id: _assistantItemId(create.id, 'image-'),
          position: Offset.zero,
          size: BoardGeometryModel.imageItemSizeFor(_viewport),
          zIndex: _nextZIndex++,
        );
        if (create.imagePath.isNotEmpty) {
          _applyAssistantImageFields(
            image,
            imagePath: create.imagePath,
            sourceAspectRatio: create.sourceAspectRatio,
            pixelWidth: create.pixelWidth,
            pixelHeight: create.pixelHeight,
          );
        }
        return image;
      case BoardAssistantWidgetType.voice:
        return BoardVoiceModel(
          id: _assistantItemId(create.id, 'voice-'),
          position: Offset.zero,
          size: BoardGeometryModel.voiceItemSizeFor(_viewport),
          title: create.title.trim(),
          zIndex: _nextZIndex++,
        );
      case BoardAssistantWidgetType.file:
        return BoardFileModel(
          id: _assistantItemId(create.id, 'file-'),
          position: Offset.zero,
          size: BoardGeometryModel.fileItemSizeFor(_viewport),
          zIndex: _nextZIndex++,
        );
      case BoardAssistantWidgetType.video:
        return BoardVideoModel(
          id: _assistantItemId(create.id, 'video-'),
          position: Offset.zero,
          size: BoardGeometryModel.imageItemSizeFor(_viewport),
          zIndex: _nextZIndex++,
        );
    }
  }

  void _applyAssistantImageFields(
    BoardImageModel image, {
    required String imagePath,
    double? sourceAspectRatio,
    int? pixelWidth,
    int? pixelHeight,
  }) {
    image.imagePath = imagePath;
    image.cropLeft = 0;
    image.cropTop = 0;
    image.cropWidth = 1;
    image.cropHeight = 1;
    if (imagePath.isEmpty) return;
    final aspect =
        sourceAspectRatio ?? BoardImageModel.defaultSourceAspectRatio;
    image.sourceAspectRatio = aspect;
    image.size = BoardGeometryModel.imageItemSizeForImportedImage(
      viewport: _viewport,
      sourceAspectRatio: aspect,
      pixelWidth: pixelWidth,
      pixelHeight: pixelHeight,
    );
  }

  void _applyCreatedGroup(BoardItemModel item, BoardAssistantCreate create) {
    if (create.groupName.isNotEmpty) item.groupName = create.groupName;
    if (create.groupColorValue != null) {
      item.groupColorValue = create.groupColorValue;
    }
  }

  bool _applyAssistantGroupFields(
    BoardItemModel item,
    BoardAssistantUpdate update,
  ) {
    var changed = false;
    if (update.groupName != null && item.groupName != update.groupName) {
      item.groupName = update.groupName!;
      changed = true;
    }
    if (update.groupColorValue != null &&
        item.groupColorValue != update.groupColorValue) {
      item.groupColorValue = update.groupColorValue;
      changed = true;
    }
    return changed;
  }

  bool _applyAssistantUpdate(BoardAssistantUpdate update) {
    final item = itemById(update.id);
    if (item == null) return false;
    final groupChanged = _applyAssistantGroupFields(item, update);
    switch (item) {
      case BoardHeaderModel header:
        if (update.text == null || header.text == update.text) {
          return groupChanged;
        }
        header.text = update.text!;
        fitHeader(header.id, notify: false);
        return true;
      case BoardNoteModel note:
        var changed = groupChanged;
        if (update.text != null && note.text != update.text) {
          note.text = update.text!;
          changed = true;
        }
        if (update.title != null && note.title != update.title) {
          note.title = update.title!;
          changed = true;
        }
        return changed;
      case BoardTaskModel task:
        return _applyAssistantTaskUpdate(task, update) || groupChanged;
      case BoardKanbanModel kanban:
        return _applyAssistantKanbanUpdate(kanban, update) || groupChanged;
      case BoardCalendarModel calendar:
        return _applyAssistantCalendarUpdate(calendar, update) || groupChanged;
      case BoardColorModel color:
        var changed = groupChanged;
        if (update.label != null && color.label != update.label) {
          color.label = update.label!;
          changed = true;
        }
        if (update.colorValue != null &&
            color.colorValue != update.colorValue) {
          color.color = Color(update.colorValue!);
          changed = true;
        }
        return changed;
      case BoardMapModel mapItem:
        var changed = groupChanged;
        if (update.latitude != null && mapItem.latitude != update.latitude) {
          mapItem.latitude = update.latitude!;
          changed = true;
        }
        if (update.longitude != null && mapItem.longitude != update.longitude) {
          mapItem.longitude = update.longitude!;
          changed = true;
        }
        if (update.zoom != null && mapItem.zoom != update.zoom) {
          mapItem.zoom = update.zoom!;
          changed = true;
        }
        return changed;
      case BoardEmbedModel embed:
        if (update.url == null) return groupChanged;
        final url = update.url!.trim();
        if (embed.url == url) return groupChanged;
        embed.url = url;
        return true;
      case BoardLinkModel link:
        if (update.title == null) return groupChanged;
        final title = update.title!.trim();
        if (title.isEmpty) return groupChanged;
        final nested = _boards[link.targetBoardId];
        if (nested == null || nested.title == title) return groupChanged;
        nested.title = title;
        return true;
      case BoardImageModel image:
        final path = update.imagePath?.trim() ?? '';
        if (path.isEmpty || image.imagePath == path) return groupChanged;
        _applyAssistantImageFields(
          image,
          imagePath: path,
          sourceAspectRatio: update.sourceAspectRatio,
          pixelWidth: update.pixelWidth,
          pixelHeight: update.pixelHeight,
        );
        return true;
      case BoardVoiceModel voice:
        if (update.title == null) return groupChanged;
        final title = update.title!.trim();
        if (voice.title == title) return groupChanged;
        voice.title = title;
        return true;
      default:
        return groupChanged;
    }
  }

  bool _applyAssistantTaskUpdate(
    BoardTaskModel task,
    BoardAssistantUpdate update,
  ) {
    var changed = false;
    if (update.title != null && task.title != update.title) {
      task.title = update.title!;
      changed = true;
    }
    if (update.description != null && task.description != update.description) {
      task.description = update.description!;
      changed = true;
    }
    if (update.items != null) {
      final byId = {for (final entry in task.items) entry.id: entry};
      final next = <BoardTaskItem>[];
      final seen = <String>{};
      for (final spec in update.items!) {
        if (spec.remove) {
          if (spec.id != null) seen.add(spec.id!);
          continue;
        }
        if (spec.id != null) {
          final existing = byId[spec.id];
          if (existing == null) continue;
          if (spec.text != null && existing.text != spec.text) {
            existing.text = spec.text!;
            changed = true;
          }
          if (spec.done != null && existing.done != spec.done) {
            existing.done = spec.done!;
            changed = true;
          }
          next.add(existing);
          seen.add(existing.id);
          continue;
        }
        next.add(
          BoardTaskItem(
            id: _newId('task-item-'),
            text: spec.text ?? '',
            done: spec.done ?? false,
          ),
        );
        changed = true;
      }
      for (final entry in task.items) {
        if (seen.add(entry.id)) next.add(entry);
      }
      if (next.length != task.items.length) {
        changed = true;
      } else {
        for (var i = 0; i < next.length; i++) {
          if (task.items[i].id != next[i].id) {
            changed = true;
            break;
          }
        }
      }
      task.items
        ..clear()
        ..addAll(next);
    }
    if (changed) fitTask(task.id, notify: false);
    return changed;
  }

  bool _applyAssistantKanbanUpdate(
    BoardKanbanModel kanban,
    BoardAssistantUpdate update,
  ) {
    if (update.columns == null) return false;
    var changed = false;
    var sortIndex = 0;
    final remaining = List<BoardKanbanColumn>.from(kanban.columns);
    for (final spec in update.columns!) {
      if (spec.remove) {
        final columnId = spec.id;
        if (columnId == null) continue;
        final beforeColumns = kanban.columns.length;
        kanban.cards.removeWhere((card) => card.columnId == columnId);
        kanban.columns.removeWhere((column) => column.id == columnId);
        remaining.removeWhere((column) => column.id == columnId);
        if (kanban.columns.length != beforeColumns) changed = true;
        continue;
      }
      BoardKanbanColumn column;
      if (spec.id != null) {
        final existing =
            kanban.columns.where((column) => column.id == spec.id).firstOrNull;
        if (existing == null) continue;
        column = existing;
        final title = spec.title?.trim();
        if (title != null && title.isNotEmpty && column.title != title) {
          column.title = title;
          changed = true;
        }
      } else {
        final title = (spec.title ?? 'Column').trim();
        column = BoardKanbanColumn(
          id: _newId('kanban-col-'),
          title: title.isEmpty ? 'Column' : title,
          colorValue:
              _kanbanColumnPalette[kanban.columns.length %
                  _kanbanColumnPalette.length],
          sortIndex: sortIndex,
        );
        kanban.columns.add(column);
        changed = true;
      }
      if (column.sortIndex != sortIndex) {
        column.sortIndex = sortIndex;
        changed = true;
      }
      sortIndex++;
      remaining.removeWhere((entry) => entry.id == column.id);
      if (_applyAssistantKanbanCardUpdates(kanban, column.id, spec.cards)) {
        changed = true;
      }
    }
    for (final column in remaining) {
      if (column.sortIndex != sortIndex) {
        column.sortIndex = sortIndex;
        changed = true;
      }
      sortIndex++;
    }
    if (changed) _ensureKanbanFitsColumns(kanban);
    return changed;
  }

  bool _applyAssistantKanbanCardUpdates(
    BoardKanbanModel kanban,
    String columnId,
    List<BoardAssistantKanbanCardUpdate> specs,
  ) {
    if (specs.isEmpty) return false;
    var changed = false;
    var cardIndex = 0;
    final assigned = <String>{};
    for (final spec in specs) {
      if (spec.remove) {
        final cardId = spec.id;
        if (cardId == null) continue;
        final before = kanban.cards.length;
        kanban.cards.removeWhere((card) => card.id == cardId);
        if (kanban.cards.length != before) changed = true;
        continue;
      }
      if (spec.id != null) {
        final card =
            kanban.cards.where((entry) => entry.id == spec.id).firstOrNull;
        if (card == null) continue;
        if (spec.title != null && card.title != spec.title) {
          card.title = spec.title!;
          changed = true;
        }
        if (card.columnId != columnId || card.sortIndex != cardIndex) {
          card.columnId = columnId;
          card.sortIndex = cardIndex;
          changed = true;
        }
        assigned.add(card.id);
        cardIndex++;
        continue;
      }
      final title = spec.title?.trim() ?? '';
      if (title.isEmpty) continue;
      final card = BoardKanbanCard(
        id: _newId('kanban-card-'),
        columnId: columnId,
        title: title,
        sortIndex: cardIndex++,
        accentColorValue:
            BoardKanbanModel.cardAccentPalette[kanban.cards.length %
                BoardKanbanModel.cardAccentPalette.length],
      );
      kanban.cards.add(card);
      assigned.add(card.id);
      changed = true;
    }
    final rest =
        kanban.cards
            .where(
              (card) =>
                  card.columnId == columnId && !assigned.contains(card.id),
            )
            .toList()
          ..sort((a, b) => a.sortIndex.compareTo(b.sortIndex));
    for (final card in rest) {
      if (card.sortIndex != cardIndex) {
        card.sortIndex = cardIndex;
        changed = true;
      }
      cardIndex++;
    }
    return changed;
  }

  bool _applyAssistantCalendarUpdate(
    BoardCalendarModel calendar,
    BoardAssistantUpdate update,
  ) {
    var changed = false;
    if (update.year != null || update.month != null) {
      final year = update.year ?? calendar.year;
      var month = update.month ?? calendar.month;
      if (month < 1) month = 1;
      if (month > 12) month = 12;
      if (calendar.year != year || calendar.month != month) {
        calendar.year = year;
        calendar.month = month;
        calendar.syncRangeStart();
        changed = true;
      }
    }
    if (update.events != null) {
      for (final spec in update.events!) {
        if (spec.remove) {
          final eventId = spec.id;
          if (eventId == null) continue;
          final before = calendar.events.length;
          calendar.events.removeWhere((event) => event.id == eventId);
          if (calendar.events.length != before) changed = true;
          continue;
        }
        if (spec.id != null) {
          final event =
              calendar.events.where((entry) => entry.id == spec.id).firstOrNull;
          if (event == null) continue;
          final title = spec.title?.trim();
          if (title != null && title.isNotEmpty && event.title != title) {
            event.title = title;
            changed = true;
          }
          continue;
        }
        final title = spec.title?.trim() ?? '';
        final year = spec.year;
        final month = spec.month;
        final day = spec.day;
        if (title.isEmpty || year == null || month == null || day == null) {
          continue;
        }
        calendar.events.add(
          BoardCalendarEvent(
            id: _newId('cal-event-'),
            year: year,
            month: month,
            day: day,
            title: title,
            colorValue:
                calendarEventPalette[calendar.events.length %
                    calendarEventPalette.length],
          ),
        );
        changed = true;
      }
    }
    if (changed) fitCalendar(calendar.id, notify: false);
    return changed;
  }

  bool _applyAssistantContentSort(BoardAssistantContentSort sort) {
    final item = itemById(sort.id);
    if (item is BoardTaskModel && sort.taskItemIds != null) {
      final byId = {for (final entry in item.items) entry.id: entry};
      final next = <BoardTaskItem>[];
      final seen = <String>{};
      for (final id in sort.taskItemIds!) {
        final entry = byId[id];
        if (entry == null || !seen.add(id)) continue;
        next.add(entry);
      }
      for (final entry in item.items) {
        if (seen.add(entry.id)) next.add(entry);
      }
      if (next.length != item.items.length) return false;
      var changed = false;
      for (var i = 0; i < next.length; i++) {
        if (item.items[i].id != next[i].id) {
          changed = true;
          break;
        }
      }
      if (!changed) return false;
      item.items
        ..clear()
        ..addAll(next);
      return true;
    }
    if (item is BoardKanbanModel && sort.kanbanColumns != null) {
      final knownColumns = {for (final column in item.columns) column.id};
      final knownCards = {for (final card in item.cards) card.id: card};
      final assigned = <String>{};
      var changed = false;
      for (final column in sort.kanbanColumns!) {
        if (!knownColumns.contains(column.columnId)) continue;
        var index = 0;
        for (final cardId in column.cardIds) {
          final card = knownCards[cardId];
          if (card == null || !assigned.add(cardId)) continue;
          if (card.columnId != column.columnId || card.sortIndex != index) {
            changed = true;
          }
          card.columnId = column.columnId;
          card.sortIndex = index++;
        }
      }
      if (!changed && assigned.isEmpty) return false;
      for (final column in item.columns) {
        final placed =
            item.cards
                .where(
                  (card) =>
                      card.columnId == column.id && assigned.contains(card.id),
                )
                .toList()
              ..sort((a, b) => a.sortIndex.compareTo(b.sortIndex));
        final rest =
            item.cards
                .where(
                  (card) =>
                      card.columnId == column.id && !assigned.contains(card.id),
                )
                .toList()
              ..sort((a, b) => a.sortIndex.compareTo(b.sortIndex));
        var index = 0;
        for (final card in [...placed, ...rest]) {
          card.sortIndex = index++;
        }
      }
      return true;
    }
    return false;
  }

  void _layoutAssistantItems(List<BoardItemModel> items) {
    if (items.isEmpty) return;
    final arranged = _arrangeItems(
      items,
      groupCenter: _current.camera.screenToWorld(
        Offset(_viewport.width / 2, _viewport.height / 2),
      ),
    );
    _applyArrangeResult(items, arranged);
  }

  /// Arranges the current selection around its center and connects neighbors
  /// where an arrow fits. One undo step.
  bool sortSelection() {
    if (!canEditWorkspaceContent || _selectedItemIds.length < 2) {
      return false;
    }
    return _arrangeGroup([
      for (final item in itemsSorted)
        if (_selectedItemIds.contains(item.id)) item,
    ]);
  }

  /// Arranges the selection when two or more widgets are selected, otherwise
  /// the whole board. One undo step.
  bool organizeBoard() {
    if (!canEditWorkspaceContent) return false;
    if (_selectedItemIds.length >= 2) return sortSelection();
    return _arrangeGroup(itemsSorted);
  }

  bool _arrangeGroup(List<BoardItemModel> items) {
    if (items.length < 2) return false;
    final bounds = _itemsWorldBounds(items);
    if (bounds == null) return false;
    final arranged = _arrangeItems(items, groupCenter: bounds.center);
    _applyArrangeResult(items, arranged);
    _invalidateSortedItems();
    _notifyAndPersist();
    return true;
  }

  Rect? selectionWorldBounds({Map<String, Offset>? livePositions}) {
    final items = [
      for (final item in _current.items)
        if (_selectedItemIds.contains(item.id)) item,
    ];
    if (items.length < 2) return null;
    return _itemsWorldBounds(items, livePositions: livePositions);
  }

  Rect? _itemsWorldBounds(
    List<BoardItemModel> items, {
    Map<String, Offset>? livePositions,
  }) {
    if (items.isEmpty) return null;
    final live = livePositions ?? liveDragPositions.value;
    Rect? bounds;
    for (final item in items) {
      final position = live[item.id] ?? item.position;
      final rect = Rect.fromLTWH(
        position.dx,
        position.dy,
        item.size.width,
        item.size.height,
      );
      bounds = bounds == null ? rect : bounds.expandToInclude(rect);
    }
    return bounds;
  }

  BoardArrangeResult _arrangeItems(
    List<BoardItemModel> items, {
    required Offset groupCenter,
  }) {
    final movingIds = {for (final item in items) item.id};
    final occupied = [
      for (final item in _current.items)
        if (!movingIds.contains(item.id))
          Rect.fromLTWH(
            item.position.dx,
            item.position.dy,
            item.size.width,
            item.size.height,
          ),
    ];
    return arrangeBoardItemClusters(
      clusters: [
        for (final cluster in partitionBoardItemsByGroup(items))
          [
            for (final item in cluster)
              BoardArrangeItem(
                id: item.id,
                size: item.size,
                role: boardArrangeRoleFor(item),
              ),
          ],
      ],
      viewport: _viewport,
      groupCenter: groupCenter,
      occupied: occupied,
      alreadyConnected: _itemsAlreadyConnected,
    );
  }

  void _applyArrangeResult(
    List<BoardItemModel> items,
    BoardArrangeResult arranged,
  ) {
    for (final item in items) {
      final position = arranged.positions[item.id];
      if (position == null) continue;
      item.position = position;
      _growPageToFitItemOn(_current, item);
    }
    for (final connection in arranged.connections) {
      _tryAddConnection(
        fromId: connection.fromId,
        fromSide: connection.fromSide,
        toId: connection.toId,
        toSide: connection.toSide,
      );
    }
  }

  bool get isOnWorkspaceRoot => _currentBoardId == _rootBoardId;

  /// Renames the workspace (root board title and stored workspace record).
  Future<void> renameWorkspaceTitle(String title) async {
    if (_readOnly) return;
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    updateBoardTitleFor(_rootBoardId, trimmed);
    if (!_enablePersistence || _workspaceId == null || _userId == null) return;
    final workspace = await _repository.getWorkspace(_workspaceId!);
    if (workspace == null) return;
    await _repository.saveWorkspace(
      workspace.copyWith(title: trimmed, updatedAt: DateTime.now()),
    );
  }
}

enum _MediaKind { voice, image, video, file }

class _PendingMediaDelete {
  const _PendingMediaDelete(this.id, this.kind);

  final String id;
  final _MediaKind kind;
}
