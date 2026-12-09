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

import 'package:chou_to_do_core/assistant/board_assistant_snapshot.dart';
import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('snapshot includes editable fields for every widget type', () {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addNote(viewport);
    board.updateNoteTitle(board.notes.single.id, 'Heading');
    board.updateText(board.notes.single.id, 'Hello');
    board.addColor(viewport);
    board.addMap(viewport);
    board.addEmbed(viewport);
    board.addVoice(viewport);
    board.addImage(viewport);
    board.addFile(viewport);
    board.addVideo(viewport);
    board.addBoard(viewport);

    final snapshot = boardAssistantSnapshot(board);
    final items = snapshot['items'] as List;
    final types = {
      for (final item in items) (item as Map)['type'] as String,
    };
    expect(
      types,
      containsAll([
        'note',
        'color',
        'map',
        'embed',
        'voice',
        'image',
        'file',
        'video',
        'board',
      ]),
    );
    board.notes.single.groupName = 'Sprint';
    board.notes.single.groupColorValue = 0xFF4CD7F6;
    final snapshotWithGroup = boardAssistantSnapshot(board);
    final itemsWithGroup = snapshotWithGroup['items'] as List;
    final note = itemsWithGroup
        .cast<Map>()
        .firstWhere((item) => item['type'] == 'note');
    expect(note['title'], 'Heading');
    expect(note['text'], 'Hello');
    expect(note['group'], 'Sprint');
    expect(note['groupColor'], '#4CD7F6');
    final nested =
        items.cast<Map>().firstWhere((item) => item['type'] == 'board');
    expect(nested['title'], 'New Board');
  });
}
