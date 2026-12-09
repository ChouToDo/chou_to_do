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

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_storage/get_storage.dart';
import 'package:chou_to_do_core/controller/app_controllers.dart';
import 'package:chou_to_do_core/utils/core_assets.dart';
import 'package:fvp/fvp.dart' as fvp;

/// Logs framework and uncaught async errors so they are not silent.
void installAppErrorHandlers() {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint(
      'FlutterError: ${details.exceptionAsString()}\n${details.stack}',
    );
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Uncaught: $error\n$stack');
    return true;
  };
}

/// Runs [app]. Requires [installAppErrorHandlers] first (e.g. [bootstrapLocalApp]).
///
/// Does not use [runZonedGuarded]: bindings are initialized in the root zone, and
/// Flutter 3+ asserts that [runApp] runs in the same zone.
void runGuardedApp(Widget app) {
  runApp(app);
}

Future<void> bootstrapLocalApp({
  bool initializeWorkspaces = true,
  bool embedCoreAssetsFromPackage = false,
}) async {
  CoreAssets.embedInHostApp = embedCoreAssetsFromPackage;
  WidgetsFlutterBinding.ensureInitialized();
  installAppErrorHandlers();

  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux)) {
    fvp.registerWith();
  }

  await GetStorage.init();
  await GetStorage.init('localStorage');

  if (_lockPortrait) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  appContainer.read(deepLinkController);
  appContainer.read(networkController).initConnectivity();
  if (initializeWorkspaces) {
    await appContainer.read(workspacesController).initialize();
  }
}

bool get _lockPortrait =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);
