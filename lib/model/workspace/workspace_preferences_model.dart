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
class WorkspacePreferencesModel {
  WorkspacePreferencesModel({
    required this.workspaceId,
    this.isFavorite = false,
    required this.lastOpenedBoardId,
    List<String>? boardStack,
  }) : boardStack = List<String>.unmodifiable(boardStack ?? const []);

  final String workspaceId;
  bool isFavorite;
  String lastOpenedBoardId;
  final List<String> boardStack;

  Map<String, dynamic> toMap() {
    return {
      'workspaceId': workspaceId,
      'isFavorite': isFavorite,
      'lastOpenedBoardId': lastOpenedBoardId,
      'boardStack': boardStack.toList(),
    };
  }

  factory WorkspacePreferencesModel.fromMap(Map<String, dynamic> map) {
    final stackRaw = map['boardStack'];
    final stack = stackRaw is List
        ? stackRaw.map((e) => e.toString()).toList()
        : <String>[];
    return WorkspacePreferencesModel(
      workspaceId: map['workspaceId']?.toString() ?? '',
      isFavorite: map['isFavorite'] as bool? ?? false,
      lastOpenedBoardId: map['lastOpenedBoardId']?.toString() ?? '',
      boardStack: stack,
    );
  }

  WorkspacePreferencesModel copyWith({
    bool? isFavorite,
    String? lastOpenedBoardId,
    List<String>? boardStack,
  }) {
    return WorkspacePreferencesModel(
      workspaceId: workspaceId,
      isFavorite: isFavorite ?? this.isFavorite,
      lastOpenedBoardId: lastOpenedBoardId ?? this.lastOpenedBoardId,
      boardStack: boardStack ?? this.boardStack,
    );
  }
}
