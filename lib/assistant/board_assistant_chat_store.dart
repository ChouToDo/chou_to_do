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

import 'package:chou_to_do_core/assistant/board_assistant_message.dart';
import 'package:get_storage/get_storage.dart';

abstract class BoardAssistantChatStore {
  Future<List<BoardAssistantMessage>> load(String workspaceId);

  Future<void> append(String workspaceId, BoardAssistantMessage message);
}

class MemoryBoardAssistantChatStore implements BoardAssistantChatStore {
  final Map<String, List<BoardAssistantMessage>> threads = {};

  @override
  Future<List<BoardAssistantMessage>> load(String workspaceId) async {
    return List.unmodifiable(threads[workspaceId] ?? const []);
  }

  @override
  Future<void> append(
    String workspaceId,
    BoardAssistantMessage message,
  ) async {
    final thread = threads.putIfAbsent(workspaceId, () => []);
    thread.removeWhere((existing) => existing.id == message.id);
    thread.add(message);
  }
}

/// Device-local assistant thread. Used by the open-source app.
class LocalBoardAssistantChatStore implements BoardAssistantChatStore {
  LocalBoardAssistantChatStore({GetStorage? box})
      : _box = box ?? GetStorage('localStorage');

  static const String keyPrefix = 'board_assistant_chat_';

  final GetStorage _box;

  String _key(String workspaceId) => '$keyPrefix$workspaceId';

  @override
  Future<List<BoardAssistantMessage>> load(String workspaceId) async {
    final raw = _box.read(_key(workspaceId));
    if (raw is! List) return const [];
    return [
      for (final entry in raw)
        if (entry is Map)
          BoardAssistantMessage(
            id: entry['id']?.toString() ?? '',
            fromUser: entry['fromUser'] == true,
            text: entry['text']?.toString() ?? '',
            createdAt: DateTime.tryParse(entry['createdAt']?.toString() ?? '') ??
                DateTime.now(),
          ),
    ];
  }

  @override
  Future<void> append(
    String workspaceId,
    BoardAssistantMessage message,
  ) async {
    final current = [...await load(workspaceId)];
    current.removeWhere((existing) => existing.id == message.id);
    current.add(message);
    await _box.write(_key(workspaceId), [
      for (final item in current)
        {
          'id': item.id,
          'fromUser': item.fromUser,
          'text': item.text,
          'createdAt': item.createdAt.toUtc().toIso8601String(),
        },
    ]);
  }
}
