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
// along with Chou To Do. If it does not, see <https://www.gnu.org/licenses/>.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';
import 'package:chou_to_do_core/controller/app_controllers.dart';
import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:chou_to_do_core/controller/file_controller/file_asset_service.dart';
import 'package:chou_to_do_core/controller/image_controller/image_asset_service.dart';
import 'package:chou_to_do_core/controller/video_controller/video_asset_service.dart';
import 'package:chou_to_do_core/controller/voice_controller/voice_audio_service.dart';
import 'package:chou_to_do_core/controller/workspace_controller/controller_workspaces.dart';
import 'package:chou_to_do_core/model/workspace/workspace_model.dart';
import 'package:chou_to_do_core/repository/in_memory_workspace_repository.dart';
import 'package:chou_to_do_core/utils/navigation_service.dart';
import 'package:chou_to_do_core/view/home_view.dart';
import 'package:chou_to_do_core/view/whiteboard_view.dart';
import 'package:chou_to_do_core/widgets/project_widget.dart';

class _HomeHarness {
  _HomeHarness({
    required this.container,
    required this.repository,
  });

  final ProviderContainer container;
  final InMemoryWorkspaceRepository repository;

  ControllerBoard get board => container.read(boardController);
  ControllerWorkspaces get workspaces => container.read(workspacesController);
}

void main() {
  late Directory docsDir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    docsDir = Directory.systemTemp.createTempSync('chou-ws-home');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getApplicationDocumentsDirectory') {
        return docsDir.path;
      }
      return null;
    });
    await GetStorage.init();
  });

  tearDownAll(() {
    try {
      if (docsDir.existsSync()) {
        docsDir.deleteSync(recursive: true);
      }
    } on FileSystemException {
      // Windows can keep a handle on the temp directory until process exit.
    }
  });

  Future<_HomeHarness> pumpHome(WidgetTester tester) async {
    final repository = InMemoryWorkspaceRepository(fixedUserId: 'home-user');
    final container = ProviderContainer(
      overrides: [
        workspacesController.overrideWith(
          (ref) => ControllerWorkspaces(repository: repository),
        ),
        boardController.overrideWith(
          (ref) => ControllerBoard(
            enablePersistence: true,
            repository: repository,
          ),
        ),
        voiceAudioServiceProvider.overrideWithValue(FakeVoiceAudioService()),
        imageAssetServiceProvider.overrideWithValue(FakeImageAssetService()),
        videoAssetServiceProvider.overrideWithValue(FakeVideoAssetService()),
        fileAssetServiceProvider.overrideWithValue(FakeFileAssetService()),
      ],
    );
    addTearDown(container.dispose);
    await container.read(workspacesController).initialize();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          navigatorKey: NavigationService.navigatorKey,
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          initialRoute: '/HomeView',
          routes: {
            '/HomeView': (_) => const HomeView(),
            '/WhiteboardView': (_) => const WhiteboardView(),
          },
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1));
    return _HomeHarness(container: container, repository: repository);
  }

  Future<void> waitUntil(
    WidgetTester tester,
    bool Function() predicate, {
    String message = 'condition not met',
  }) async {
    for (var i = 0; i < 50; i++) {
      if (predicate()) return;
      await tester.pump(const Duration(milliseconds: 20));
    }
    fail(message);
  }

  Future<void> goBackHome(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
  }

  Future<void> openNewWorkspace(WidgetTester tester) async {
    await tester.tap(find.text('New Workspace').first);
    await waitUntil(
      tester,
      () => find.byType(WhiteboardView).evaluate().isNotEmpty,
      message: 'whiteboard did not open',
    );
  }

  testWidgets('create workspace opens the whiteboard and back shows the card', (
    tester,
  ) async {
    await pumpHome(tester);

    await openNewWorkspace(tester);
    expect(find.byType(WhiteboardView), findsOneWidget);

    await goBackHome(tester);
    expect(find.byType(WhiteboardView), findsNothing);
    expect(find.text('Workspaces'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ProjectWidget),
        matching: find.text('New Workspace'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('tapping a workspace card opens that workspace', (tester) async {
    final harness = await pumpHome(tester);

    await openNewWorkspace(tester);
    await waitUntil(
      tester,
      () => harness.board.workspaceId != null,
      message: 'created workspace did not load',
    );
    final createdId = harness.board.workspaceId!;
    await harness.board.persistNow();

    await goBackHome(tester);
    expect(find.byType(ProjectWidget), findsOneWidget);

    await tester.tap(find.byType(ProjectWidget));
    await tester.pump();
    await tester.pump();
    await waitUntil(
      tester,
      () =>
          find.byType(WhiteboardView).evaluate().isNotEmpty &&
          harness.board.workspaceId == createdId,
      message: 'existing workspace did not reopen',
    );
    expect(find.byType(WhiteboardView), findsOneWidget);
  });

  testWidgets('switching workspaces restores each board', (tester) async {
    final harness = await pumpHome(tester);

    await openNewWorkspace(tester);
    await waitUntil(
      tester,
      () => harness.board.workspaceId != null,
      message: 'workspace A did not load',
    );
    final idA = harness.board.workspaceId!;
    final viewport = tester.getSize(find.byType(WhiteboardView));
    harness.board.addNote(viewport);
    await harness.board.persistNow();
    await tester.pump();
    expect(harness.board.notes, isNotEmpty);

    await goBackHome(tester);
    await harness.workspaces.renameWorkspace(idA, 'Alpha');
    await tester.pump();

    await openNewWorkspace(tester);
    await waitUntil(
      tester,
      () => harness.board.workspaceId != null && harness.board.workspaceId != idA,
      message: 'workspace B did not load',
    );
    final idB = harness.board.workspaceId!;
    await harness.board.persistNow();

    await goBackHome(tester);
    await harness.workspaces.renameWorkspace(idB, 'Beta');
    await tester.pump();

    await tester.tap(find.text('Alpha'));
    await tester.pump();
    await tester.pump();
    await waitUntil(
      tester,
      () => harness.board.workspaceId == idA && harness.board.notes.isNotEmpty,
      message: 'workspace A notes were not restored',
    );

    await goBackHome(tester);
    await tester.tap(find.text('Beta'));
    await tester.pump();
    await tester.pump();
    await waitUntil(
      tester,
      () => harness.board.workspaceId == idB && harness.board.notes.isEmpty,
      message: 'workspace B was not empty',
    );
  });

  testWidgets('delete dialog cancel leaves the workspace', (tester) async {
    final harness = await pumpHome(tester);

    await openNewWorkspace(tester);
    await waitUntil(
      tester,
      () => harness.board.workspaceId != null,
      message: 'workspace did not load',
    );
    final id = harness.board.workspaceId!;
    await harness.board.persistNow();
    await goBackHome(tester);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pump();
    expect(find.text('Delete workspace?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pump();

    expect(find.text('Delete workspace?'), findsNothing);
    expect(find.byType(ProjectWidget), findsOneWidget);
    expect(await harness.repository.getWorkspace(id), isNotNull);
  });

  testWidgets('Shared tab lists only workspaces with more than one member', (
    tester,
  ) async {
    final harness = await pumpHome(tester);
    final uid = await harness.repository.getOrCreateLocalUserId();
    final shared = await harness.repository.createWorkspace(
      uid: uid,
      title: 'Team board',
    );
    await harness.repository.saveWorkspace(
      WorkspaceModel(
        id: shared.id,
        title: shared.title,
        ownerId: shared.ownerId,
        memberIds: [uid, 'other-user'],
        rootBoardId: shared.rootBoardId,
        createdAt: shared.createdAt,
        updatedAt: DateTime.now(),
      ),
    );
    await harness.repository.createWorkspace(uid: uid, title: 'Solo board');
    await harness.workspaces.refresh();
    await tester.pump();

    expect(find.text('Team board'), findsOneWidget);
    expect(find.text('Solo board'), findsOneWidget);

    await tester.tap(find.byKey(const Key('home-tab-2')));
    await tester.pump();

    expect(find.text('Team board'), findsOneWidget);
    expect(find.text('Solo board'), findsNothing);
  });

  testWidgets('delete dialog confirm removes the workspace', (tester) async {
    final harness = await pumpHome(tester);

    await openNewWorkspace(tester);
    await waitUntil(
      tester,
      () => harness.board.workspaceId != null,
      message: 'workspace did not load',
    );
    final id = harness.board.workspaceId!;
    await harness.board.persistNow();
    await goBackHome(tester);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pump();
    expect(find.text('Delete workspace?'), findsOneWidget);

    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('Delete'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.pump();

    expect(find.byType(ProjectWidget), findsNothing);
    expect(await harness.repository.getWorkspace(id), isNull);
  });

  testWidgets(
      'rapidly tapping New Workspace while creation is pending creates only one workspace',
      (tester) async {
    final gate = Completer<void>();
    final slowRepo = _DelayedCreateRepository(gate.future);
    final container = ProviderContainer(
      overrides: [
        workspacesController.overrideWith(
          (ref) => ControllerWorkspaces(repository: slowRepo),
        ),
        boardController.overrideWith(
          (ref) => ControllerBoard(enablePersistence: true, repository: slowRepo),
        ),
        voiceAudioServiceProvider.overrideWithValue(FakeVoiceAudioService()),
        imageAssetServiceProvider.overrideWithValue(FakeImageAssetService()),
        videoAssetServiceProvider.overrideWithValue(FakeVideoAssetService()),
        fileAssetServiceProvider.overrideWithValue(FakeFileAssetService()),
      ],
    );
    addTearDown(container.dispose);
    await container.read(workspacesController).initialize();

    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          navigatorKey: NavigationService.navigatorKey,
          routes: {
            '/HomeView': (_) => const HomeView(),
            '/WhiteboardView': (_) => const WhiteboardView(),
          },
          home: const HomeView(),
        ),
      ),
    );
    await tester.pump();

    // Tap New Workspace 3 times before the repository finishes creating.
    await tester.tap(find.text('New Workspace').first);
    await tester.pump();
    await tester.tap(find.text('New Workspace').first, warnIfMissed: false);
    await tester.tap(find.text('New Workspace').first, warnIfMissed: false);
    await tester.pump();

    expect(find.text('Creating workspace…'), findsWidgets);
    expect(slowRepo.createCalls, 1);

    gate.complete();
    await tester.pumpAndSettle();
    expect(slowRepo.createCalls, 1);
  });

  testWidgets(
      'opening an older workspace moves it to the top locally right away',
      (tester) async {
    final harness = await pumpHome(tester);
    final uid = await harness.repository.getOrCreateLocalUserId();
    final older = await harness.repository.createWorkspace(
      uid: uid,
      title: 'Older Board',
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await harness.repository.createWorkspace(
      uid: uid,
      title: 'Newer Board',
    );
    await harness.workspaces.refresh();
    await tester.pumpAndSettle();

    final olderCardText = find.descendant(
      of: find.byType(ProjectWidget),
      matching: find.text('Older Board'),
    );
    final newerCardText = find.descendant(
      of: find.byType(ProjectWidget),
      matching: find.text('Newer Board'),
    );

    expect(
      tester.getTopLeft(newerCardText).dx,
      lessThan(tester.getTopLeft(olderCardText).dx),
    );

    await tester.tap(olderCardText);
    await tester.pumpAndSettle();
    await waitUntil(
      tester,
      () => harness.board.workspaceId == older.id,
      message: 'older workspace did not open',
    );

    await goBackHome(tester);

    final orderedTitles = tester
        .widgetList<ProjectWidget>(find.byType(ProjectWidget))
        .map((w) => w.projectModel.title)
        .toList();
    expect(orderedTitles, ['Older Board', 'Newer Board']);
    expect(harness.workspaces.entries.first.workspace.id, older.id);
    expect(
      tester.getTopLeft(olderCardText).dx,
      lessThan(tester.getTopLeft(newerCardText).dx),
    );
  });

  test('refresh publishes local workspaces immediately before awaiting cloud sync',
      () async {
    final repo = InMemoryWorkspaceRepository(fixedUserId: 'sync-user');
    final uid = await repo.getOrCreateLocalUserId();
    await repo.createWorkspace(uid: uid, title: 'Cached Board');

    final cloudGate = Completer<void>();
    final prevHook = workspaceListRefreshHook;
    final prevCloudEnabled = workspaceCloudRefreshEnabled;
    final prevSignedIn = appContainer.read(isSignedInProvider);
    appContainer.read(isSignedInProvider.notifier).state = true;
    workspaceCloudRefreshEnabled = () => true;
    workspaceListRefreshHook = (_) => cloudGate.future;
    addTearDown(() {
      workspaceListRefreshHook = prevHook;
      workspaceCloudRefreshEnabled = prevCloudEnabled;
      appContainer.read(isSignedInProvider.notifier).state = prevSignedIn;
    });

    final controller = ControllerWorkspaces(repository: repo);
    var localEmittedWhileLoading = false;
    controller.addListener(() {
      if (controller.isLoading && controller.entries.isNotEmpty) {
        localEmittedWhileLoading = true;
      }
    });

    final refreshFuture = controller.refresh();
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(localEmittedWhileLoading, isTrue);
    expect(controller.entries.map((e) => e.workspace.title), ['Cached Board']);
    expect(controller.isLoading, isTrue);

    cloudGate.complete();
    await refreshFuture;
    expect(controller.isLoading, isFalse);
  });

  testWidgets(
      'sync overlay shows success when cloud sync finishes and generic error on failure',
      (tester) async {
    final harness = await pumpHome(tester);
    final uid = await harness.repository.getOrCreateLocalUserId();
    await harness.repository.createWorkspace(uid: uid, title: 'Synced Board');

    final prevHook = workspaceListRefreshHook;
    final prevCloudEnabled = workspaceCloudRefreshEnabled;
    final prevSignedIn = appContainer.read(isSignedInProvider);
    var gate = Completer<void>();
    appContainer.read(isSignedInProvider.notifier).state = true;
    workspaceCloudRefreshEnabled = () => true;
    workspaceListRefreshHook = (_) => gate.future;
    addTearDown(() {
      workspaceListRefreshHook = prevHook;
      workspaceCloudRefreshEnabled = prevCloudEnabled;
      appContainer.read(isSignedInProvider.notifier).state = prevSignedIn;
    });

    final successFuture = harness.workspaces.refresh();
    await tester.pump(const Duration(milliseconds: 10));
    expect(find.text('Syncing workspaces…'), findsOneWidget);

    gate.complete();
    await successFuture;
    await tester.pump();
    expect(find.text('Workspaces synced'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Workspaces synced'), findsNothing);

    gate = Completer<void>();
    final failFuture = harness.workspaces.refresh();
    await tester.pump(const Duration(milliseconds: 10));
    expect(find.text('Syncing workspaces…'), findsOneWidget);

    gate.completeError(Exception('sensitive-internal-details'));
    await failFuture;
    await tester.pump();
    expect(find.text('Failed to sync workspaces'), findsOneWidget);
    expect(find.textContaining('sensitive-internal-details'), findsNothing);

    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Failed to sync workspaces'), findsNothing);
  });
}

class _DelayedCreateRepository extends InMemoryWorkspaceRepository {
  _DelayedCreateRepository(this._gate) : super(fixedUserId: 'slow-user');

  final Future<void> _gate;
  int createCalls = 0;

  @override
  Future<WorkspaceModel> createWorkspace({
    required String uid,
    required String title,
  }) async {
    createCalls += 1;
    await _gate;
    return super.createWorkspace(uid: uid, title: title);
  }
}
