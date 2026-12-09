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

class BoardAssistantMessage {
  BoardAssistantMessage({
    required this.fromUser,
    required this.text,
    String? id,
    DateTime? createdAt,
  })  : id = id ?? _nextId(),
        createdAt = createdAt ?? DateTime.now();

  final String id;
  final bool fromUser;
  final String text;
  final DateTime createdAt;

  static int _seq = 0;

  static String _nextId() {
    _seq += 1;
    return 'asst-${DateTime.now().microsecondsSinceEpoch}-$_seq';
  }
}
