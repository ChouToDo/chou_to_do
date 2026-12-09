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

class BoardLiveItemPatch {
  const BoardLiveItemPatch({
    required this.workspaceId,
    required this.boardId,
    required this.itemId,
    required this.payload,
    this.deleted = false,
    this.updatedAtMillis,
    this.senderUid,
  });

  final String workspaceId;
  final String boardId;
  final String itemId;
  final Map<String, dynamic> payload;
  final bool deleted;
  final int? updatedAtMillis;
  final String? senderUid;
}

class BoardLiveConnectionPatch {
  const BoardLiveConnectionPatch({
    required this.workspaceId,
    required this.boardId,
    required this.connectionId,
    required this.payload,
    this.deleted = false,
    this.updatedAtMillis,
    this.senderUid,
  });

  final String workspaceId;
  final String boardId;
  final String connectionId;
  final Map<String, dynamic> payload;
  final bool deleted;
  final int? updatedAtMillis;
  final String? senderUid;
}

class BoardLiveCursor {
  const BoardLiveCursor({
    required this.uid,
    required this.displayName,
    required this.x,
    required this.y,
  });

  final String uid;
  final String displayName;
  final double x;
  final double y;

  @override
  bool operator ==(Object other) {
    return other is BoardLiveCursor &&
        other.uid == uid &&
        other.displayName == displayName &&
        other.x == x &&
        other.y == y;
  }

  @override
  int get hashCode => Object.hash(uid, displayName, x, y);
}

/// Firebase-free port for realtime board collaboration (RTDB in product app).
abstract class BoardLiveSync {
  Future<void> joinSession({
    required String workspaceId,
    required String uid,
    required String displayName,
    required String boardId,
  });

  Future<void> leaveSession();

  Future<void> setSessionBoard(String boardId);

  void publishItemPatch(BoardLiveItemPatch patch);

  void publishConnectionPatch(BoardLiveConnectionPatch patch);

  Stream<BoardLiveItemPatch> get onRemoteItemPatches;

  Stream<BoardLiveConnectionPatch> get onRemoteConnectionPatches;

  Stream<List<BoardLiveCursor>> get remoteCursors;

  void publishPresence({
    required double worldX,
    required double worldY,
  });
}

class NoOpBoardLiveSync implements BoardLiveSync {
  @override
  Future<void> joinSession({
    required String workspaceId,
    required String uid,
    required String displayName,
    required String boardId,
  }) async {}

  @override
  Future<void> leaveSession() async {}

  @override
  Future<void> setSessionBoard(String boardId) async {}

  @override
  void publishItemPatch(BoardLiveItemPatch patch) {}

  @override
  void publishConnectionPatch(BoardLiveConnectionPatch patch) {}

  @override
  Stream<BoardLiveItemPatch> get onRemoteItemPatches => const Stream.empty();

  @override
  Stream<BoardLiveConnectionPatch> get onRemoteConnectionPatches =>
      const Stream.empty();

  @override
  Stream<List<BoardLiveCursor>> get remoteCursors => const Stream.empty();

  @override
  void publishPresence({required double worldX, required double worldY}) {}
}
