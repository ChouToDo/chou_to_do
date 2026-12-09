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

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:chou_to_do_core/utils/navigation_service.dart';

class AppLifecycleHelper {
  static final AppLifecycleHelper _singleton = AppLifecycleHelper._internal();

  factory AppLifecycleHelper() => _singleton;

  // Listen to lifecycle events
  AppLifecycleHelper._internal() {
    _widgetsBinding.addObserver(_LifecycleObserver(_lifecycleController));
  }

  AppLifecycleState _appLifecycleState = AppLifecycleState.resumed;
  bool _isAppLifeCycleInit = false;

  final _lifecycleController = StreamController<AppLifecycleState>.broadcast();
  final _widgetsBinding = WidgetsBinding.instance;

  // Getter for the stream
  // Stream<AppLifecycleState> get lifecycleStream => _lifecycleController.stream;
  AppLifecycleState get appLifecycleState => _appLifecycleState;

  void dispose() {
    _lifecycleController.close();
  }

  void checkAppLifeCycle() {
    if (_isAppLifeCycleInit) return;
    _isAppLifeCycleInit = true;

    // Listen to the lifecycle stream
    bool isGoToFirstView = false;
    _lifecycleController.stream.listen((AppLifecycleState state) {
      BuildContext context = NavigationService.navigatorKey.currentContext!;

      _appLifecycleState = state;

      // Handle the app lifecycle state changes
      switch (state) {
        case AppLifecycleState.resumed:
          debugPrint("App is in the foreground");
          break;
        case AppLifecycleState.inactive:
          debugPrint("App is inactive");
          break;
        case AppLifecycleState.paused:
          debugPrint("App is in the background");
          isGoToFirstView = true;
          break;
        case AppLifecycleState.detached:
          debugPrint("App is detached");
          isGoToFirstView = true;
          break;

        default:
          debugPrint("App is none");
      }
    });
  }
}

// Private class to handle lifecycle events
class _LifecycleObserver extends WidgetsBindingObserver {
  final StreamController<AppLifecycleState> _controller;

  _LifecycleObserver(this._controller);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _controller.add(state);
  }
}

