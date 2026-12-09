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

import 'package:chou_to_do_core/assistant/board_assistant_parser.dart';
import 'package:chou_to_do_core/model/board/board_assistant_edit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses a full assistant JSON payload', () {
    const raw = '''
```json
{
  "reply": "I laid out a sprint board.",
  "layout": "grid",
  "creates": [
    { "type": "note", "text": "Goals", "group": "Sprint", "groupColor": "#4CD7F6" },
    {
      "type": "task",
      "title": "Today",
      "description": "Focus",
      "items": ["Write", "Review"]
    },
    {
      "type": "kanban",
      "columns": [
        { "title": "To Do", "cards": ["Alpha"] },
        { "title": "Doing", "cards": [] }
      ]
    },
    {
      "type": "calendar",
      "year": 2026,
      "month": 11,
      "events": [{ "year": 2026, "month": 11, "day": 20, "title": "Demo" }]
    },
    { "type": "image", "prompt": "a sunset over water" },
    { "type": "color", "label": "Brand", "color": "#75A4BE" },
    { "type": "map", "latitude": 48.86, "longitude": 2.29, "zoom": 12 },
    { "type": "embed", "url": "https://example.com" },
    { "type": "board", "title": "Nested" },
    { "type": "voice", "title": "Standup" },
    { "type": "file" },
    { "type": "video" }
  ],
  "updates": [
    { "id": "note-1", "text": "Updated goal", "group": "Sprint" },
    {
      "id": "task-1",
      "items": [
        { "id": "a", "text": "Write", "done": true },
        { "text": "Ship" }
      ]
    }
  ],
  "moves": ["note-1", "", "note-2"],
  "deletes": ["task-old", "", "note-gone"],
  "contentSorts": [
    { "id": "task-1", "itemIds": ["b", "a"] },
    {
      "id": "kanban-1",
      "columns": [{ "columnId": "col-a", "cardIds": ["c1"] }]
    }
  ]
}
```
''';
    final proposal = parseBoardAssistantResponse(raw);
    expect(proposal.reply, 'I laid out a sprint board.');
    expect(proposal.hasEdits, isTrue);
    expect(proposal.edit.layout, BoardAssistantLayoutHint.grid);
    expect(proposal.edit.creates, hasLength(12));
    expect(proposal.edit.creates[0].type, BoardAssistantWidgetType.note);
    expect(proposal.edit.creates[0].text, 'Goals');
    expect(proposal.edit.creates[0].groupName, 'Sprint');
    expect(proposal.edit.creates[0].groupColorValue, 0xFF4CD7F6);
    expect(proposal.edit.creates[1].items, ['Write', 'Review']);
    expect(proposal.edit.creates[2].columns.first.cards, ['Alpha']);
    expect(proposal.edit.creates[3].events.single.title, 'Demo');
    expect(proposal.edit.creates[4].type, BoardAssistantWidgetType.image);
    expect(proposal.edit.creates[4].prompt, 'a sunset over water');
    expect(proposal.edit.creates[5].colorValue, 0xFF75A4BE);
    expect(proposal.edit.creates[6].latitude, 48.86);
    expect(proposal.edit.creates[7].url, 'https://example.com');
    expect(proposal.edit.creates[8].type, BoardAssistantWidgetType.board);
    expect(proposal.edit.unresolvedImagePromptCount, 1);
    expect(proposal.edit.updates, hasLength(2));
    expect(proposal.edit.updates[0].text, 'Updated goal');
    expect(proposal.edit.updates[0].groupName, 'Sprint');
    expect(proposal.edit.updates[1].items, hasLength(2));
    expect(proposal.edit.moveIds, ['note-1', 'note-2']);
    expect(proposal.edit.deleteIds, ['task-old', 'note-gone']);
    expect(proposal.edit.contentSorts, hasLength(2));
    expect(proposal.edit.contentSorts[0].taskItemIds, ['b', 'a']);
    expect(proposal.edit.contentSorts[1].kanbanColumns!.single.cardIds, ['c1']);
  });

  test('chat-only replies have no edit', () {
    final proposal = parseBoardAssistantResponse(
      '{"reply": "This board has two notes."}',
    );
    expect(proposal.reply, 'This board has two notes.');
    expect(proposal.hasEdits, isFalse);
  });

  test('rejects responses with no JSON object', () {
    expect(
      () => parseBoardAssistantResponse('sorry, I cannot help'),
      throwsFormatException,
    );
  });
}
