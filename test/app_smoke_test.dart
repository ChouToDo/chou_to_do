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

import 'dart:io';

import 'package:chou_to_do_core/chou_to_do_app.dart';
import 'package:chou_to_do_core/controller/app_controllers.dart';
import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:chou_to_do_core/controller/file_controller/file_asset_service.dart';
import 'package:chou_to_do_core/controller/image_controller/image_asset_service.dart';
import 'package:chou_to_do_core/controller/settings_controller/controller_theme.dart';
import 'package:chou_to_do_core/controller/video_controller/video_asset_service.dart';
import 'package:chou_to_do_core/controller/voice_controller/voice_audio_service.dart';
import 'package:chou_to_do_core/controller/workspace_controller/controller_workspaces.dart';
import 'package:chou_to_do_core/repository/in_memory_workspace_repository.dart';
import 'package:chou_to_do_core/utils/navigation_service.dart';
import 'package:chou_to_do_core/view/home_view.dart';
import 'package:chou_to_do_core/view/no_internet_view.dart';
import 'package:chou_to_do_core/view/onboarding_welcome_view.dart';
import 'package:chou_to_do_core/view/settings_view.dart';
import 'package:chou_to_do_core/view/whiteboard_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';

void failOnFlutterErrors() {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    previous?.call(details);
    fail('${details.exceptionAsString()}\n${details.stack}');
  };
  addTearDown(() => FlutterError.onError = previous);
}

void main() {
  late Directory docsDir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    docsDir = Directory.systemTemp.createTempSync('chou-smoke');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getApplicationDocumentsDirectory') {
        return docsDir.path;
      }
      return null;
    });
    await GetStorage.init();
    await GetStorage.init('localStorage');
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

  setUp(() async {
    failOnFlutterErrors();
    await GetStorage().erase();
  });

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    required bool onboardingComplete,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    GetStorage().write(
      ControllerTheme.keyOnboardingCompleted,
      onboardingComplete,
    );
    final repository = InMemoryWorkspaceRepository(fixedUserId: 'smoke-user');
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
        child: const ChouToDoApp(provideScope: false),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    return container;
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

  testWidgets('welcome walkthrough reaches home without Flutter errors', (
    tester,
  ) async {
    await pumpApp(tester, onboardingComplete: false);

    expect(find.byType(OnboardingWelcomeView), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.byKey(const Key('onboarding-get-started')), findsOneWidget);

    await tester.tap(find.byKey(const Key('onboarding-get-started')));
    await tester.pump();
    expect(find.byKey(const Key('onboarding-launch')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('onboarding-launch')));
    await tester.tap(find.byKey(const Key('onboarding-launch')));
    await waitUntil(
      tester,
      () => find.byType(HomeView).evaluate().isNotEmpty,
      message: 'home did not open after launch',
    );
  });

  testWidgets('home, whiteboard, settings, and offline screens pump', (
    tester,
  ) async {
    await pumpApp(tester, onboardingComplete: true);

    expect(find.byType(HomeView), findsOneWidget);
    expect(find.text('Workspaces'), findsOneWidget);

    await tester.tap(find.text('New Workspace').first);
    await waitUntil(
      tester,
      () => find.byType(WhiteboardView).evaluate().isNotEmpty,
      message: 'whiteboard did not open',
    );
    expect(find.byType(WhiteboardView), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(HomeView), findsOneWidget);

    final navigator = NavigationService.navigatorKey.currentState!;
    navigator.pushNamed('/SettingsView');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(SettingsView), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Board assistant'), findsWidgets);
    expect(find.byKey(const Key('board-assistant-api-key')), findsOneWidget);

    navigator.pop();
    await tester.pump();
    expect(find.byType(HomeView), findsOneWidget);

    navigator.pushNamed('/NoInternetView');
    await waitUntil(
      tester,
      () => find.byType(NoInternetView).evaluate().isNotEmpty,
      message: 'offline screen did not open',
    );
    expect(find.text('No Connection'), findsOneWidget);

    await tester.tap(find.text('Try Again'));
    await tester.pump();
    expect(find.byType(HomeView), findsOneWidget);
  });
}
