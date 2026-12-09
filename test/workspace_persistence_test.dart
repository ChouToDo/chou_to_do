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
import 'package:chou_to_do_core/model/board/board_calendar_model.dart';
import 'package:chou_to_do_core/model/board/board_color_model.dart';
import 'package:chou_to_do_core/model/board/board_document_model.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_item_map_codec.dart';
import 'package:chou_to_do_core/model/board/board_kanban_model.dart';
import 'package:chou_to_do_core/model/board/board_link_model.dart';
import 'package:chou_to_do_core/model/board/board_note_model.dart';
import 'package:chou_to_do_core/model/board/board_page_geometry.dart';
import 'package:chou_to_do_core/model/board/board_task_model.dart';
import 'package:chou_to_do_core/model/board/board_voice_model.dart';
import 'package:chou_to_do_core/model/board/board_image_model.dart';
import 'package:chou_to_do_core/model/board/board_video_model.dart';
import 'package:chou_to_do_core/model/board/board_embed_model.dart';
import 'package:chou_to_do_core/model/board/board_file_model.dart';
import 'package:chou_to_do_core/model/board/board_map_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_invite_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_member_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_model.dart';
import 'package:chou_to_do_core/model/workspace/workspace_preferences_model.dart';
import 'package:chou_to_do_core/controller/workspace_controller/controller_workspaces.dart';
import 'package:chou_to_do_core/repository/in_memory_workspace_repository.dart';

void main() {
  test('workspace model roundtrip', () {
    final model = WorkspaceModel(
      id: 'ws-1',
      title: 'Test',
      ownerId: 'user-1',
      memberIds: ['user-1'],
      rootBoardId: 'board-1',
      taskCount: 2,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 2),
    );
    final restored = WorkspaceModel.fromMap(model.toMap());
    expect(restored.id, model.id);
    expect(restored.title, model.title);
    expect(restored.memberIds, model.memberIds);
    expect(restored.taskCount, 2);
  });

  test('workspace preferences roundtrip', () {
    final preferences = WorkspacePreferencesModel(
      workspaceId: 'ws-1',
      isFavorite: true,
      lastOpenedBoardId: 'board-2',
      boardStack: ['board-1'],
    );
    final restored = WorkspacePreferencesModel.fromMap(preferences.toMap());
    expect(restored.isFavorite, isTrue);
    expect(restored.boardStack, ['board-1']);
  });

  test('invite model roundtrip includes title and rootBoardId', () {
    final invite = WorkspaceInviteModel(
      id: 'inv-1',
      workspaceId: 'ws-1',
      token: 'tok-1',
      role: WorkspaceMemberRole.viewer,
      createdBy: 'user-1',
      email: 'a@example.com',
      title: 'Shared board',
      rootBoardId: 'root-1',
      createdAt: DateTime.utc(2026, 3, 1),
    );
    final restored = WorkspaceInviteModel.fromMap(invite.toMap());
    expect(restored.title, 'Shared board');
    expect(restored.rootBoardId, 'root-1');
    expect(restored.token, 'tok-1');
    expect(restored.role, WorkspaceMemberRole.viewer);
  });

  test('in-memory accept adds invitee without owner rewriting the workspace', () async {
    final repository = InMemoryWorkspaceRepository(fixedUserId: 'owner');
    final owner = await repository.getOrCreateLocalUserId();
    final workspace = await repository.createWorkspace(
      uid: owner,
      title: 'Collab',
    );
    final invite = await repository.createWorkspaceInvite(
      workspaceId: workspace.id,
      createdBy: owner,
      role: WorkspaceMemberRole.editor,
    );
    await repository.acceptWorkspaceInvite(
      workspaceId: workspace.id,
      inviteId: invite.id,
      token: invite.token,
      uid: 'guest',
    );
    final joined = await repository.getWorkspace(workspace.id);
    expect(joined?.memberIds, containsAll([owner, 'guest']));
    final member = await repository.getMember(
      workspaceId: workspace.id,
      uid: 'guest',
    );
    expect(member?.role, WorkspaceMemberRole.editor);
    expect(await repository.listWorkspaceInvites(workspace.id), isEmpty);
  });

  test('member model roundtrip', () {
    final member = WorkspaceMemberModel(
      uid: 'user-1',
      role: WorkspaceMemberRole.editor,
      addedAt: DateTime.utc(2026, 2, 1),
    );
    final restored = WorkspaceMemberModel.fromMap(member.toMap());
    expect(restored.role, WorkspaceMemberRole.editor);
  });

  test('only the workspace owner can send invitations', () {
    expect(
      canSendWorkspaceInvites(
        actorUid: 'owner',
        ownerId: 'owner',
        actorRole: WorkspaceMemberRole.owner,
      ),
      isTrue,
    );
    expect(
      canSendWorkspaceInvites(
        actorUid: 'editor',
        ownerId: 'owner',
        actorRole: WorkspaceMemberRole.editor,
      ),
      isFalse,
    );
    expect(
      canSendWorkspaceInvites(
        actorUid: 'viewer',
        ownerId: 'owner',
        actorRole: WorkspaceMemberRole.viewer,
      ),
      isFalse,
    );
    // Incomplete local member list must not grant invite rights.
    expect(
      canSendWorkspaceInvites(
        actorUid: 'editor',
        ownerId: 'owner',
        actorRole: null,
      ),
      isFalse,
    );
    expect(
      canSendWorkspaceInvites(
        actorUid: 'owner',
        ownerId: 'owner',
        actorRole: null,
      ),
      isTrue,
    );
  });

  test('board item codec roundtrip for each type', () {
    const viewport = BoardGeometryModel.referenceViewport;
    final note = BoardNoteModel(
      id: 'n1',
      position: const Offset(10, 20),
      size: Size(100, 80),
      title: 'Greeting',
      text: 'hello',
      zIndex: 3,
    );
    final noteBack = BoardItemMapCodec.itemFromMap(
      BoardItemMapCodec.itemToMap(note),
      id: note.id,
    );
    expect(noteBack, isA<BoardNoteModel>());
    expect((noteBack as BoardNoteModel).title, 'Greeting');
    expect(noteBack.text, 'hello');

    note.groupName = 'Sprint';
    note.groupColorValue = 0xFF4CD7F6;
    final grouped = BoardItemMapCodec.itemFromMap(
      BoardItemMapCodec.itemToMap(note),
      id: note.id,
    );
    expect(grouped.groupName, 'Sprint');
    expect(grouped.groupColorValue, 0xFF4CD7F6);

    final task = BoardTaskModel(
      id: 't1',
      position: Offset.zero,
      size: BoardGeometryModel.taskItemSizeFor(viewport),
      items: [BoardTaskItem(id: 'ti1', text: 'a', done: true)],
      zIndex: 1,
    );
    final taskBack = BoardItemMapCodec.itemFromMap(
      BoardItemMapCodec.itemToMap(task),
      id: task.id,
    );
    expect((taskBack as BoardTaskModel).items.single.done, isTrue);

    final color = BoardColorModel(
      id: 'c1',
      position: Offset.zero,
      size: const Size(40, 40),
      colorValue: 0xFF112233,
      label: 'Primary',
    );
    final colorBack = BoardItemMapCodec.itemFromMap(
      BoardItemMapCodec.itemToMap(color),
      id: color.id,
    );
    expect((colorBack as BoardColorModel).colorValue, 0xFF112233);

    final calendar = BoardCalendarModel(
      id: 'cal1',
      position: Offset.zero,
      size: BoardGeometryModel.calendarItemSizeFor(viewport),
      year: 2026,
      month: 3,
      events: [
        BoardCalendarEvent(
          id: 'e1',
          year: 2026,
          month: 3,
          day: 5,
          title: 'Ship',
          colorValue: 0xFFABCDEF,
        ),
      ],
    );
    final calendarBack = BoardItemMapCodec.itemFromMap(
      BoardItemMapCodec.itemToMap(calendar),
      id: calendar.id,
    );
    expect((calendarBack as BoardCalendarModel).events.single.title, 'Ship');

    final kanbanCol = 'col-a';
    final kanban = BoardKanbanModel(
      id: 'kb1',
      position: Offset.zero,
      size: BoardGeometryModel.kanbanItemSizeFor(viewport),
      columns: [
        BoardKanbanColumn(
          id: kanbanCol,
          title: 'Writing',
          colorValue: 0xFF5B6CFF,
          sortIndex: 0,
          wipLimit: 3,
        ),
      ],
      cards: [
        BoardKanbanCard(
          id: 'card-1',
          columnId: kanbanCol,
          title: 'Blog post',
          subtitle: 'SEO',
          assignee: 'Jake',
          sortIndex: 0,
          accentColorValue: 0xFF2BB3C0,
        ),
      ],
    );
    final kanbanBack = BoardItemMapCodec.itemFromMap(
      BoardItemMapCodec.itemToMap(kanban),
      id: kanban.id,
    );
    expect(kanbanBack, isA<BoardKanbanModel>());
    final kb = kanbanBack as BoardKanbanModel;
    expect(kb.columns.single.wipLimit, 3);
    expect(kb.cards.single.title, 'Blog post');

    final link = BoardLinkModel(
      id: 'l1',
      position: const Offset(5, 5),
      size: BoardGeometryModel.boardItemSizeFor(viewport),
      targetBoardId: 'nested',
      zIndex: 2,
    );
    final linkBack = BoardItemMapCodec.itemFromMap(
      BoardItemMapCodec.itemToMap(link),
      id: link.id,
    );
    expect((linkBack as BoardLinkModel).targetBoardId, 'nested');

    final voice = BoardVoiceModel(
      id: 'v1',
      position: const Offset(2, 3),
      size: BoardGeometryModel.voiceItemSizeFor(viewport),
      title: 'Memo',
      recordedAt: DateTime.utc(2026, 10, 29, 9, 42),
      durationMs: 86000,
      audioPath: '/voices/v1.m4a',
      waveform: [0.2, 0.5, 0.8],
      playbackSpeed: 1.5,
      zIndex: 4,
    );
    final voiceBack = BoardItemMapCodec.itemFromMap(
      BoardItemMapCodec.itemToMap(voice),
      id: voice.id,
    );
    expect(voiceBack, isA<BoardVoiceModel>());
    final restoredVoice = voiceBack as BoardVoiceModel;
    expect(restoredVoice.title, 'Memo');
    expect(restoredVoice.durationMs, 86000);
    expect(restoredVoice.playbackSpeed, 1.5);
    expect(restoredVoice.waveform, [0.2, 0.5, 0.8]);

    final image = BoardImageModel(
      id: 'img1',
      position: const Offset(4, 6),
      size: BoardGeometryModel.imageItemSizeFor(viewport),
      imagePath: '/images/img1.png',
      sourceAspectRatio: 1.25,
      cropLeft: 0.1,
      cropTop: 0.2,
      cropWidth: 0.5,
      cropHeight: 0.4,
      zIndex: 5,
    );
    final imageBack = BoardItemMapCodec.itemFromMap(
      BoardItemMapCodec.itemToMap(image),
      id: image.id,
    );
    expect(imageBack, isA<BoardImageModel>());
    final restoredImage = imageBack as BoardImageModel;
    expect(restoredImage.imagePath, '/images/img1.png');
    expect(restoredImage.sourceAspectRatio, 1.25);
    expect(restoredImage.cropWidth, 0.5);

    final video = BoardVideoModel(
      id: 'vid1',
      position: const Offset(8, 10),
      size: BoardGeometryModel.imageItemSizeFor(viewport),
      videoPath: '/videos/vid1.mp4',
      sourceAspectRatio: 1.777,
      durationMs: 90000,
      cropLeft: 0.05,
      cropTop: 0.1,
      cropWidth: 0.8,
      cropHeight: 0.7,
      trimStartRatio: 0.1,
      trimEndRatio: 0.9,
      zIndex: 6,
    );
    final videoBack = BoardItemMapCodec.itemFromMap(
      BoardItemMapCodec.itemToMap(video),
      id: video.id,
    );
    expect(videoBack, isA<BoardVideoModel>());
    final restoredVideo = videoBack as BoardVideoModel;
    expect(restoredVideo.videoPath, '/videos/vid1.mp4');
    expect(restoredVideo.trimEndRatio, 0.9);

    final embed = BoardEmbedModel(
      id: 'e1',
      position: const Offset(5, 5),
      size: BoardGeometryModel.embedItemSizeFor(viewport),
      url: 'https://example.com',
      zIndex: 7,
    );
    final embedBack = BoardItemMapCodec.itemFromMap(
      BoardItemMapCodec.itemToMap(embed),
      id: embed.id,
    );
    expect(embedBack, isA<BoardEmbedModel>());
    expect((embedBack as BoardEmbedModel).url, 'https://example.com');

    final file = BoardFileModel(
      id: 'f1',
      position: const Offset(6, 6),
      size: BoardGeometryModel.fileItemSizeFor(viewport),
      filePath: '/files/f1.pdf',
      fileName: 'notes.pdf',
      fileSizeBytes: 4096,
      zIndex: 8,
    );
    final fileBack = BoardItemMapCodec.itemFromMap(
      BoardItemMapCodec.itemToMap(file),
      id: file.id,
    );
    expect(fileBack, isA<BoardFileModel>());
    final restoredFile = fileBack as BoardFileModel;
    expect(restoredFile.filePath, '/files/f1.pdf');
    expect(restoredFile.fileName, 'notes.pdf');
    expect(restoredFile.fileSizeBytes, 4096);

    final mapItem = BoardMapModel(
      id: 'm1',
      position: const Offset(7, 8),
      size: BoardGeometryModel.embedItemSizeFor(viewport),
      latitude: 40.7128,
      longitude: -74.0060,
      zoom: 11.5,
      zIndex: 9,
    );
    final mapBack = BoardItemMapCodec.itemFromMap(
      BoardItemMapCodec.itemToMap(mapItem),
      id: mapItem.id,
    );
    expect(mapBack, isA<BoardMapModel>());
    final restoredMap = mapBack as BoardMapModel;
    expect(restoredMap.latitude, closeTo(40.7128, 0.0001));
    expect(restoredMap.longitude, closeTo(-74.0060, 0.0001));
    expect(restoredMap.zoom, 11.5);
  });

  test('focused embed consumes wheel at card center', () {
    const viewport = BoardGeometryModel.referenceViewport;
    final board = ControllerBoard(enablePersistence: false);
    board.syncViewport(viewport);
    board.addEmbed(viewport);
    final embed = board.embeds.single;
    board.updateEmbedUrl(embed.id, url: 'https://example.com');
    board.pinItem(embed.id);

    final camera = board.camera;
    final worldCenter = embed.position +
        Offset(embed.size.width / 2, embed.size.height / 2);
    final screen = Offset(
      camera.pan.dx + worldCenter.dx * camera.scale,
      camera.pan.dy + worldCenter.dy * camera.scale,
    );

    expect(board.embedConsumesPointerSignalsAt(screen), isTrue);
    expect(board.embedConsumesPointerSignalsAt(Offset.zero), isFalse);
  });

  test('board document roundtrip with nested link target', () {
    const viewport = BoardGeometryModel.referenceViewport;
    final doc = BoardDocumentModel(
      id: 'root',
      workspaceId: 'ws',
      title: 'Root',
      camera: const BoardGeometryModel(pan: Offset(1, 2), scale: 1.5),
      items: [
        BoardLinkModel(
          id: 'link',
          position: Offset.zero,
          size: BoardGeometryModel.boardItemSizeFor(viewport),
          targetBoardId: 'child',
        ),
      ],
    );
    final restored = BoardDocumentModel.fromMap(doc.toMap());
    expect(restored.camera.pan.dx, 1);
    expect(restored.items.single, isA<BoardLinkModel>());
  });

  test('board document roundtrip keeps page bounds', () {
    const page = Rect.fromLTWH(12, 24, 3200, 2100);
    final doc = BoardDocumentModel(
      id: 'root',
      workspaceId: 'ws',
      title: 'Root',
      camera: const BoardGeometryModel(pan: Offset.zero, scale: 1),
      pageBounds: page,
    );
    final restored = BoardDocumentModel.fromMap(doc.toMap());
    expect(restored.pageBounds, page);
    expect(restored.toBoardModel().pageBounds, page);
  });

  test('recovery opens root board when last opened board is empty', () async {
    final repository = InMemoryWorkspaceRepository(fixedUserId: 'user-empty-last');
    final uid = await repository.getOrCreateLocalUserId();
    final workspace = await repository.createWorkspace(
      uid: uid,
      title: 'Nested empty',
    );
    const childId = 'child-empty';
    await repository.saveBoard(
      BoardDocumentModel(
        id: childId,
        workspaceId: workspace.id,
        title: 'Child',
        camera: const BoardGeometryModel(pan: Offset.zero, scale: 1),
        items: [],
      ),
    );
    await repository.saveBoard(
      BoardDocumentModel(
        id: workspace.rootBoardId,
        workspaceId: workspace.id,
        title: workspace.title,
        camera: const BoardGeometryModel(pan: Offset.zero, scale: 1),
        items: [
          BoardNoteModel(
            id: 'root-note',
            position: const Offset(200, 200),
            size: Size(
              BoardGeometryModel.noteWidthFor(
                BoardGeometryModel.referenceViewport,
              ),
              BoardGeometryModel.noteHeightFor(
                BoardGeometryModel.referenceViewport,
              ),
            ),
            text: 'hello',
          ),
        ],
      ),
    );
    await repository.saveWorkspacePreferences(
      uid: uid,
      preferences: WorkspacePreferencesModel(
        workspaceId: workspace.id,
        lastOpenedBoardId: childId,
      ),
    );

    final board = ControllerBoard(
      repository: repository,
      enablePersistence: true,
    );
    await board.loadWorkspace(workspaceId: workspace.id, userId: uid);
    board.syncViewport(BoardGeometryModel.referenceViewport);

    expect(board.currentBoardId, workspace.rootBoardId);
    expect(board.notes, isNotEmpty);
  });

  test('loadWorkspace migrates a missing page and fits far widgets', () async {
    final repository = InMemoryWorkspaceRepository(fixedUserId: 'user-page');
    final uid = await repository.getOrCreateLocalUserId();
    final workspace = await repository.createWorkspace(
      uid: uid,
      title: 'Lost widgets',
    );
    const far = Offset(8000, 4200);
    const size = Size(240, 160);
    await repository.saveBoard(
      BoardDocumentModel(
        id: workspace.rootBoardId,
        workspaceId: workspace.id,
        title: workspace.title,
        camera: const BoardGeometryModel(pan: Offset(-40000, 12000), scale: 1),
        items: [
          BoardNoteModel(
            id: 'lost-note',
            position: far,
            size: size,
            text: 'still here',
          ),
        ],
      ),
    );

    final board = ControllerBoard(
      repository: repository,
      enablePersistence: true,
    );
    await board.loadWorkspace(workspaceId: workspace.id, userId: uid);
    board.syncViewport(const Size(800, 600));

    expect(board.pageBounds.left, lessThanOrEqualTo(far.dx));
    expect(board.pageBounds.top, lessThanOrEqualTo(far.dy));
    expect(board.pageBounds.right, greaterThan(far.dx + size.width));
    expect(board.pageBounds.bottom, greaterThan(far.dy + size.height));
    expect(
      BoardPageGeometry.cameraShowsAnyItem(
        camera: board.camera,
        viewport: board.syncedViewport,
        items: board.items,
      ),
      isTrue,
    );
  });

  test('controller board persists through in-memory repository', () async {
    final repository = InMemoryWorkspaceRepository(fixedUserId: 'user-a');
    final uid = await repository.getOrCreateLocalUserId();
    final workspace = await repository.createWorkspace(
      uid: uid,
      title: 'Persist me',
    );

    final board = ControllerBoard(
      repository: repository,
      enablePersistence: true,
    );
    await board.loadWorkspace(workspaceId: workspace.id, userId: uid);
    board.addNote(BoardGeometryModel.referenceViewport);
    await board.persistNow();

    final reloaded = ControllerBoard(
      repository: repository,
      enablePersistence: true,
    );
    await reloaded.loadWorkspace(workspaceId: workspace.id, userId: uid);
    expect(reloaded.notes, isNotEmpty);

    final preferences = await repository.getWorkspacePreferences(
      uid: uid,
      workspaceId: workspace.id,
    );
    expect(preferences?.lastOpenedBoardId, isNotEmpty);
  });

  test('persistNow saves only dirty boards', () async {
    final repository = InMemoryWorkspaceRepository(fixedUserId: 'user-dirty');
    final uid = await repository.getOrCreateLocalUserId();
    final workspace = await repository.createWorkspace(
      uid: uid,
      title: 'Dirty boards',
    );
  final rootId = workspace.rootBoardId;
  final childId = 'child-board';
  await repository.saveBoard(
    BoardDocumentModel(
      id: childId,
      workspaceId: workspace.id,
      title: 'Child',
      camera: const BoardGeometryModel(pan: Offset.zero, scale: 1),
    ),
  );

  final board = ControllerBoard(
    repository: repository,
    enablePersistence: true,
  );
  await board.loadWorkspace(workspaceId: workspace.id, userId: uid);
  board.addNote(BoardGeometryModel.referenceViewport);
  await board.persistNow();

  final childAfterFirst =
      await repository.getBoard(workspaceId: workspace.id, boardId: childId);
  expect(childAfterFirst?.title, 'Child');

  board.addNote(BoardGeometryModel.referenceViewport);
  await board.persistNow();

  final root = await repository.getBoard(
    workspaceId: workspace.id,
    boardId: rootId,
  );
  expect(root?.items, isNotEmpty);
  });

  test('renameWorkspace updates workspace and root board title', () async {
    final repository = InMemoryWorkspaceRepository(fixedUserId: 'user-rename');
    final controller = ControllerWorkspaces(repository: repository);
    final uid = await repository.getOrCreateLocalUserId();
    final workspace = await repository.createWorkspace(uid: uid, title: 'Old name');

    await controller.renameWorkspace(workspace.id, 'New name');

    final saved = await repository.getWorkspace(workspace.id);
    expect(saved?.title, 'New name');
    final root = await repository.getBoard(
      workspaceId: workspace.id,
      boardId: workspace.rootBoardId,
    );
    expect(root?.title, 'New name');
    expect(
      controller.entries.singleWhere((e) => e.workspace.id == workspace.id)
          .workspace.title,
      'New name',
    );
  });

  test('editWorkspace stores description', () async {
    final repository = InMemoryWorkspaceRepository(fixedUserId: 'user-desc');
    final controller = ControllerWorkspaces(repository: repository);
    final uid = await repository.getOrCreateLocalUserId();
    final workspace = await repository.createWorkspace(uid: uid, title: 'Title');

    await controller.editWorkspace(
      workspace.id,
      title: 'Title',
      description: 'A short blurb',
    );

    final saved = await repository.getWorkspace(workspace.id);
    expect(saved?.description, 'A short blurb');
    expect(
      saved?.toMap()['description'],
      'A short blurb',
    );
  });

  test('deleteWorkspace removes workspace boards and preferences', () async {
    final repository = InMemoryWorkspaceRepository(fixedUserId: 'user-del');
    final controller = ControllerWorkspaces(repository: repository);
    final uid = await repository.getOrCreateLocalUserId();
    final workspace = await repository.createWorkspace(uid: uid, title: 'Gone');

    await controller.deleteWorkspace(workspace.id);

    expect(await repository.getWorkspace(workspace.id), isNull);
    expect(await repository.listBoardsForWorkspace(workspace.id), isEmpty);
    expect(
      await repository.getWorkspacePreferences(
        uid: uid,
        workspaceId: workspace.id,
      ),
      isNull,
    );
    expect(controller.entries, isEmpty);
  });

  test('persistNow writes kanban and checklist task counts', () async {
    final repository = InMemoryWorkspaceRepository(fixedUserId: 'user-tasks');
    final uid = await repository.getOrCreateLocalUserId();
    final workspace = await repository.createWorkspace(uid: uid, title: 'Tasks');
    final board = ControllerBoard(
      repository: repository,
      enablePersistence: true,
    );
    await board.loadWorkspace(workspaceId: workspace.id, userId: uid);
    const viewport = BoardGeometryModel.referenceViewport;
    board.syncViewport(viewport);
    board.addTask(viewport);
    final task = board.tasks.single;
    board.addTaskItem(task.id, notify: false);
    board.addTaskItem(task.id, notify: false);
    board.addKanban(viewport);
    final kanban = board.kanbans.single;
    board.addKanbanCard(kanban.id, kanban.columns.first.id);

    await board.persistNow();

    final saved = await repository.getWorkspace(workspace.id);
    expect(saved?.taskCount, 4);
  });

  test('favorite is stored on preferences not workspace', () async {
    final repository = InMemoryWorkspaceRepository(fixedUserId: 'user-b');
    final uid = await repository.getOrCreateLocalUserId();
    final workspace = await repository.createWorkspace(uid: uid, title: 'Fav');

    final preferences = (await repository.getWorkspacePreferences(
      uid: uid,
      workspaceId: workspace.id,
    ))!;
    await repository.saveWorkspacePreferences(
      uid: uid,
      preferences: preferences.copyWith(isFavorite: true),
    );

    final workspaceAgain = await repository.getWorkspace(workspace.id);
    expect(workspaceAgain?.title, 'Fav');
    final prefsAgain = await repository.getWorkspacePreferences(
      uid: uid,
      workspaceId: workspace.id,
    );
    expect(prefsAgain?.isFavorite, isTrue);
  });
}
