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
import 'package:flutter_test/flutter_test.dart';
import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:chou_to_do_core/model/board/board_assistant_edit.dart';
import 'package:chou_to_do_core/model/board/board_file_model.dart';
import 'package:chou_to_do_core/model/board/board_kanban_model.dart';
import 'package:chou_to_do_core/model/board/board_link_model.dart';
import 'package:chou_to_do_core/model/board/board_map_model.dart';
import 'package:chou_to_do_core/model/board/board_video_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ControllerBoard boardWithViewport() {
    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    return board;
  }

  test('applyAssistantEdit creates widgets, moves, sorts kanban, and undoes in one step',
      () {
    final board = boardWithViewport();
    const viewport = Size(800, 600);
    board.addNote(viewport);
    board.addKanban(viewport);
    final note = board.notes.single;
    final kanban = board.kanbans.single;
    final todo = kanban.columnsSorted.first;
    final doing = kanban.columnsSorted[1];
    final firstCardId = board.addKanbanCard(kanban.id, todo.id)!;
    final secondCardId = board.addKanbanCard(kanban.id, todo.id)!;
    board.updateKanbanCard(kanban.id, firstCardId, title: 'Alpha');
    board.updateKanbanCard(kanban.id, secondCardId, title: 'Beta');
    final noteStart = note.position;
    final itemCountBefore = board.items.length;

    final applied = board.applyAssistantEdit(
      BoardAssistantEdit(
        layout: BoardAssistantLayoutHint.row,
        creates: const [
          BoardAssistantCreate(
            type: BoardAssistantWidgetType.note,
            text: 'Sprint goals',
          ),
          BoardAssistantCreate(
            type: BoardAssistantWidgetType.task,
            title: 'Today',
            items: ['Write', 'Review'],
          ),
        ],
        moveIds: [note.id],
        contentSorts: [
          BoardAssistantContentSort(
            id: kanban.id,
            kanbanColumns: [
              BoardAssistantKanbanColumnSort(
                columnId: doing.id,
                cardIds: [secondCardId, firstCardId],
              ),
            ],
          ),
        ],
      ),
    );

    expect(applied, isTrue);
    expect(board.items.length, itemCountBefore + 2);
    expect(
      board.notes.any((item) => item.text == 'Sprint goals'),
      isTrue,
    );
    final task = board.tasks.single;
    expect(task.title, 'Today');
    expect(task.items.map((item) => item.text), ['Write', 'Review']);
    expect(note.position, isNot(noteStart));
    final movedKanban = board.itemById(kanban.id)! as BoardKanbanModel;
    expect(
      movedKanban.cardsInColumn(doing.id).map((card) => card.id).toList(),
      [secondCardId, firstCardId],
    );

    board.undo();
    expect(board.items.length, itemCountBefore);
    expect(board.notes.single.id, note.id);
    expect(board.notes.single.position, noteStart);
    expect(board.tasks, isEmpty);
    final restored = board.itemById(kanban.id)! as BoardKanbanModel;
    expect(
      restored.cardsInColumn(todo.id).map((card) => card.id).toList(),
      [firstCardId, secondCardId],
    );
  });

  test('applyAssistantEdit drops invalid ids and empty edits', () {
    final board = boardWithViewport();
    const viewport = Size(800, 600);
    board.addNote(viewport);
    final before = board.items.single.position;

    expect(board.applyAssistantEdit(const BoardAssistantEdit()), isFalse);
    expect(
      board.applyAssistantEdit(
        const BoardAssistantEdit(moveIds: ['missing-id']),
      ),
      isFalse,
    );
    expect(board.items.single.position, before);
    expect(board.canUndo, isTrue);
    board.undo();
    expect(board.notes, isEmpty);
  });

  test('applyAssistantEdit reorders task checklist lines', () {
    final board = boardWithViewport();
    const viewport = Size(800, 600);
    board.addTask(viewport);
    final task = board.tasks.single;
    board.updateTaskItemText(task.id, task.items.single.id, 'First');
    final secondId = board.addTaskItem(task.id, text: 'Second')!;
    final firstId = task.items.first.id;

    expect(
      board.applyAssistantEdit(
        BoardAssistantEdit(
          contentSorts: [
            BoardAssistantContentSort(
              id: task.id,
              taskItemIds: [secondId, firstId],
            ),
          ],
        ),
      ),
      isTrue,
    );
    expect(task.items.map((item) => item.id).toList(), [secondId, firstId]);

    board.undo();
    expect(
      board.tasks.single.items.map((item) => item.id).toList(),
      [firstId, secondId],
    );
  });

  test('applyAssistantEdit creates every widget type and undoes them', () {
    final board = boardWithViewport();
    final itemCountBefore = board.items.length;

    expect(
      board.applyAssistantEdit(
        const BoardAssistantEdit(
          creates: [
            BoardAssistantCreate(type: BoardAssistantWidgetType.note, text: 'A'),
            BoardAssistantCreate(
              type: BoardAssistantWidgetType.color,
              label: 'Brand',
              colorValue: 0xFF75A4BE,
            ),
            BoardAssistantCreate(
              type: BoardAssistantWidgetType.map,
              latitude: 40.7,
              longitude: -74.0,
              zoom: 11,
            ),
            BoardAssistantCreate(
              type: BoardAssistantWidgetType.embed,
              url: 'https://example.com',
            ),
            BoardAssistantCreate(
              type: BoardAssistantWidgetType.board,
              title: 'Nested',
            ),
            BoardAssistantCreate(
              type: BoardAssistantWidgetType.image,
              id: 'image-gen-1',
              imagePath: '/fake/images/image-gen-1.png',
              sourceAspectRatio: 4 / 3,
              pixelWidth: 1600,
              pixelHeight: 1200,
            ),
            BoardAssistantCreate(
              type: BoardAssistantWidgetType.voice,
              title: 'Standup',
            ),
            BoardAssistantCreate(type: BoardAssistantWidgetType.file),
            BoardAssistantCreate(type: BoardAssistantWidgetType.video),
          ],
        ),
      ),
      isTrue,
    );

    expect(board.items.length, itemCountBefore + 9);
    expect(board.notes.single.text, 'A');
    expect(board.colors.single.label, 'Brand');
    expect(board.colors.single.colorValue, 0xFF75A4BE);
    final mapItem = board.items.whereType<BoardMapModel>().single;
    expect(mapItem.latitude, 40.7);
    expect(mapItem.longitude, -74.0);
    expect(board.embeds.single.url, 'https://example.com');
    final link = board.items.whereType<BoardLinkModel>().single;
    expect(board.titleForBoard(link.targetBoardId), 'Nested');
    expect(board.images.single.id, 'image-gen-1');
    expect(board.images.single.imagePath, '/fake/images/image-gen-1.png');
    expect(board.voices.single.title, 'Standup');
    expect(board.items.whereType<BoardFileModel>(), hasLength(1));
    expect(board.items.whereType<BoardVideoModel>(), hasLength(1));

    board.undo();
    expect(board.items.length, itemCountBefore);
    expect(board.notes, isEmpty);
    expect(board.images, isEmpty);
  });

  test('applyAssistantEdit updates existing widget content and undoes', () {
    final board = boardWithViewport();
    const viewport = Size(800, 600);
    board.addNote(viewport);
    board.addTask(viewport);
    board.addColor(viewport);
    board.addMap(viewport);
    board.addEmbed(viewport);
    board.addVoice(viewport);
    board.addImage(viewport);
    board.addCalendar(viewport);
    board.addBoard(viewport);
    final note = board.notes.single;
    final task = board.tasks.single;
    board.updateTaskItemText(task.id, task.items.single.id, 'First');
    final firstItemId = task.items.single.id;
    final color = board.colors.single;
    final mapItem = board.items.whereType<BoardMapModel>().single;
    final embed = board.embeds.single;
    final voice = board.voices.single;
    final image = board.images.single;
    final calendar = board.calendars.single;
    final link = board.items.whereType<BoardLinkModel>().single;
    final originalBoardTitle = board.titleForBoard(link.targetBoardId);

    expect(
      board.applyAssistantEdit(
        BoardAssistantEdit(
          updates: [
            BoardAssistantUpdate(
              id: note.id,
              title: 'Heading',
              text: 'Edited note',
            ),
            BoardAssistantUpdate(
              id: task.id,
              title: 'Today',
              items: [
                BoardAssistantTaskItemUpdate(
                  id: firstItemId,
                  text: 'First done',
                  done: true,
                ),
                const BoardAssistantTaskItemUpdate(text: 'Second'),
              ],
            ),
            BoardAssistantUpdate(
              id: color.id,
              label: 'Sky',
              colorValue: 0xFF2BB3C0,
            ),
            BoardAssistantUpdate(
              id: mapItem.id,
              latitude: 51.5,
              longitude: -0.12,
              zoom: 10,
            ),
            BoardAssistantUpdate(
              id: embed.id,
              url: 'https://edited.example',
            ),
            BoardAssistantUpdate(id: voice.id, title: 'Retro'),
            BoardAssistantUpdate(
              id: image.id,
              imagePath: '/fake/images/${image.id}.png',
              sourceAspectRatio: 4 / 3,
              pixelWidth: 800,
              pixelHeight: 600,
            ),
            BoardAssistantUpdate(
              id: calendar.id,
              year: 2027,
              month: 2,
              events: const [
                BoardAssistantCalendarEventUpdate(
                  year: 2027,
                  month: 2,
                  day: 14,
                  title: 'Ship',
                ),
              ],
            ),
            BoardAssistantUpdate(id: link.id, title: 'Renamed board'),
          ],
        ),
      ),
      isTrue,
    );

    expect(note.title, 'Heading');
    expect(note.text, 'Edited note');
    expect(task.title, 'Today');
    expect(task.items.map((item) => item.text), ['First done', 'Second']);
    expect(task.items.first.done, isTrue);
    expect(color.label, 'Sky');
    expect(color.colorValue, 0xFF2BB3C0);
    expect(mapItem.latitude, 51.5);
    expect(embed.url, 'https://edited.example');
    expect(voice.title, 'Retro');
    expect(image.hasImage, isTrue);
    expect(calendar.year, 2027);
    expect(calendar.month, 2);
    expect(calendar.events.single.title, 'Ship');
    expect(board.titleForBoard(link.targetBoardId), 'Renamed board');

    board.undo();
    expect(board.notes.single.text, isEmpty);
    expect(board.tasks.single.title, isEmpty);
    expect(board.colors.single.label, 'Color');
    expect(board.titleForBoard(link.targetBoardId), originalBoardTitle);
    expect(board.images.single.hasImage, isFalse);
  });

  test('applyAssistantEdit updates kanban columns and cards in one undo step', () {
    final board = boardWithViewport();
    const viewport = Size(800, 600);
    board.addKanban(viewport);
    final kanban = board.kanbans.single;
    final todo = kanban.columnsSorted.first;
    final firstCardId = board.addKanbanCard(kanban.id, todo.id)!;
    board.updateKanbanCard(kanban.id, firstCardId, title: 'Alpha');

    expect(
      board.applyAssistantEdit(
        BoardAssistantEdit(
          updates: [
            BoardAssistantUpdate(
              id: kanban.id,
              columns: [
                BoardAssistantKanbanColumnUpdate(
                  id: todo.id,
                  title: 'Backlog',
                  cards: [
                    BoardAssistantKanbanCardUpdate(
                      id: firstCardId,
                      title: 'Alpha edited',
                    ),
                    const BoardAssistantKanbanCardUpdate(title: 'Beta'),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
      isTrue,
    );

    expect(todo.title, 'Backlog');
    expect(
      kanban.cardsInColumn(todo.id).map((card) => card.title),
      ['Alpha edited', 'Beta'],
    );

    board.undo();
    expect(board.kanbans.single.columnsSorted.first.title, 'To Do');
    expect(
      board.kanbans.single.cardsInColumn(todo.id).single.title,
      'Alpha',
    );
  });

  test('applyAssistantEdit deletes widgets and undoes in one step', () {
    final board = boardWithViewport();
    const viewport = Size(800, 600);
    board.addNote(viewport);
    board.addTask(viewport);
    final noteId = board.notes.single.id;
    final taskId = board.tasks.single.id;

    expect(
      board.applyAssistantEdit(
        BoardAssistantEdit(deleteIds: [taskId, 'missing-id', taskId]),
      ),
      isTrue,
    );
    expect(board.tasks, isEmpty);
    expect(board.notes.single.id, noteId);

    board.undo();
    expect(board.tasks.single.id, taskId);
    expect(board.notes.single.id, noteId);
  });

  test('applyAssistantEdit arranges a created group with arrows and undoes', () {
    final board = boardWithViewport();
    expect(
      board.applyAssistantEdit(
        const BoardAssistantEdit(
          creates: [
            BoardAssistantCreate(
              type: BoardAssistantWidgetType.note,
              text: 'Goals',
            ),
            BoardAssistantCreate(
              type: BoardAssistantWidgetType.task,
              title: 'Today',
              items: ['Write'],
            ),
          ],
        ),
      ),
      isTrue,
    );

    expect(board.notes, hasLength(1));
    expect(board.tasks, hasLength(1));
    expect(
      board.notes.single.position.dy == board.tasks.single.position.dy,
      isFalse,
    );
    expect(board.connections, isNotEmpty);
    final noteId = board.notes.single.id;
    final taskId = board.tasks.single.id;
    expect(
      board.connections.any(
        (connection) =>
            (connection.fromItemId == noteId &&
                connection.toItemId == taskId) ||
            (connection.fromItemId == taskId &&
                connection.toItemId == noteId),
      ),
      isTrue,
    );

    board.undo();
    expect(board.notes, isEmpty);
    expect(board.tasks, isEmpty);
    expect(board.connections, isEmpty);
  });

  test('applyAssistantEdit sets group fields on creates and updates', () {
    final board = boardWithViewport();
    const viewport = Size(800, 600);
    board.addNote(viewport);
    board.addTask(viewport);
    final note = board.notes.single;
    final task = board.tasks.single;

    expect(
      board.applyAssistantEdit(
        BoardAssistantEdit(
          creates: const [
            BoardAssistantCreate(
              type: BoardAssistantWidgetType.header,
              text: 'Sprint',
              groupName: 'Work',
              groupColorValue: 0xFF4CD7F6,
            ),
          ],
          updates: [
            BoardAssistantUpdate(
              id: note.id,
              groupName: 'Work',
              groupColorValue: 0xFF4CD7F6,
            ),
            BoardAssistantUpdate(
              id: task.id,
              groupName: 'Home',
              groupColorValue: 0xFF22C55E,
            ),
          ],
        ),
      ),
      isTrue,
    );

    expect(note.groupName, 'Work');
    expect(note.groupColorValue, 0xFF4CD7F6);
    expect(task.groupName, 'Home');
    expect(board.headers.single.groupName, 'Work');
    expect(board.headers.single.groupColorValue, 0xFF4CD7F6);

    board.undo();
    expect(board.notes.single.groupName, isEmpty);
    expect(board.headers, isEmpty);
  });
}
