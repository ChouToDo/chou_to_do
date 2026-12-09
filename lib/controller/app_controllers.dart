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
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
export 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:chou_to_do_core/controller/deep_link_controller/controller_deep_link.dart';
import 'package:chou_to_do_core/controller/download_controller/controller_download.dart';
import 'package:chou_to_do_core/controller/navigator_controller/controller_navigator.dart';
import 'package:chou_to_do_core/controller/network_controller/controller_network.dart';
import 'package:chou_to_do_core/controller/rate_app_controller/controller_rate_app.dart';
import 'package:chou_to_do_core/controller/settings_controller/controller_language.dart';
import 'package:chou_to_do_core/controller/workspace_controller/controller_workspaces.dart';
import 'package:chou_to_do_core/repository/local_workspace_repository.dart';
import 'package:chou_to_do_core/repository/workspace_repository.dart';
import 'package:chou_to_do_core/controller/settings_controller/controller_theme.dart';
import 'package:chou_to_do_core/controller/voice_controller/voice_audio_service.dart';
import 'package:chou_to_do_core/controller/image_controller/image_asset_service.dart';
import 'package:chou_to_do_core/controller/video_controller/video_asset_service.dart';
import 'package:chou_to_do_core/assistant/board_assistant_api_key_store.dart';
import 'package:chou_to_do_core/assistant/board_assistant_chat_store.dart';
import 'package:chou_to_do_core/assistant/board_assistant_client.dart';
import 'package:chou_to_do_core/controller/board_assistant_controller/controller_board_assistant.dart';
import 'package:chou_to_do_core/controller/file_controller/file_asset_service.dart';

/// Shared with the widget tree via [UncontrolledProviderScope] in ChouToDoApp.
final ProviderContainer appContainer = ProviderContainer();

/// Reactive sign-in flag for cloud-backed builds (false in local builds and
/// when browsing as a guest).
final isSignedInProvider = StateProvider<bool>((ref) => false);

/// Current global signed-in state.
bool get isSignedIn => appContainer.read(isSignedInProvider);

/// Product app sets this before [workspacesController] / [boardController] are read.
WorkspaceRepository? injectedWorkspaceRepository;

/// Optional hook (product app): pull cloud workspaces before home refresh.
Future<void> Function(String uid)? workspaceListRefreshHook;

/// Product app: skip the cloud refresh hook while the device is offline.
bool Function()? workspaceCloudRefreshEnabled;

/// Optional hook (product app): open workspace share / members UI.
Future<void> Function(BuildContext context, String workspaceId)?
    workspaceShareSheetHook;

/// Optional hook (product app): open "Join team workspace via invite link" UI.
Future<void> Function(BuildContext context)? workspaceJoinInviteHook;

/// Product app can replace local GetStorage chat with Firestore.
BoardAssistantChatStore? injectedBoardAssistantChatStore;

/// Product app: persist assistant chat only while signed in.
bool Function()? injectedBoardAssistantCanPersistChat;

WorkspaceRepository defaultWorkspaceRepository() =>
  injectedWorkspaceRepository ?? LocalWorkspaceRepository();

final navigatorController = ChangeNotifierProvider<ControllerNavigator>(
  (ref) => ControllerNavigator(),
);

final themeController = ChangeNotifierProvider<ControllerTheme>((ref) {
  return ControllerTheme()..initTheme();
});

final languageController = ChangeNotifierProvider<ControllerLanguage>((ref) {
  return ControllerLanguage()..initLanguage();
});

final rateAppController = ChangeNotifierProvider<ControllerRateApp>(
  (ref) => ControllerRateApp(),
);

final downloadController = ChangeNotifierProvider<ControllerDownload>(
  (ref) => ControllerDownload(),
);

final deepLinkController = ChangeNotifierProvider<ControllerDeepLink>((ref) {
  return ControllerDeepLink()..initAppLinks();
});

final networkController = ChangeNotifierProvider<ControllerNetwork>((ref) {
  return ControllerNetwork();
});

final workspacesController = ChangeNotifierProvider<ControllerWorkspaces>(
  (ref) => ControllerWorkspaces(repository: defaultWorkspaceRepository()),
);

final boardController = ChangeNotifierProvider<ControllerBoard>(
  (ref) => ControllerBoard(
    enablePersistence: true,
    repository: defaultWorkspaceRepository(),
  ),
);

final voiceAudioServiceProvider = Provider<VoiceAudioService>((ref) {
  return VoiceAudioServiceImpl();
});

final imageAssetServiceProvider = Provider<ImageAssetService>((ref) {
  return ImageAssetServiceImpl();
});

final videoAssetServiceProvider = Provider<VideoAssetService>((ref) {
  return VideoAssetServiceImpl();
});

final fileAssetServiceProvider = Provider<FileAssetService>((ref) {
  return FileAssetServiceImpl();
});

final boardAssistantController =
    ChangeNotifierProvider<ControllerBoardAssistant>((ref) {
  final store = BoardAssistantApiKeyStore();
  return ControllerBoardAssistant(
    client: GeminiBoardAssistantClient(apiKey: store.read),
    board: () => ref.read(boardController),
    apiKey: store.read,
    imageAssets: () => ref.read(imageAssetServiceProvider),
    chatStore:
        injectedBoardAssistantChatStore ?? LocalBoardAssistantChatStore(),
    canPersistChat: injectedBoardAssistantCanPersistChat,
  );
});
