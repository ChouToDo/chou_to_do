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

import 'package:chou_to_do_core/utils/helper/app_life_cycle_helper.dart';
import 'package:chou_to_do_core/utils/platform/watch_online.dart';
import 'package:flutter/material.dart';

class ControllerNetwork extends ChangeNotifier {
  bool _isNetworkInit = false;

  bool _continueOffline = false;
  bool _isOnline = false;
  StreamSubscription<bool>? _subscriptionInternetStatus;

  bool get isOnline => _isOnline;

  bool get continueOffline => _continueOffline;

  set continueOffline(bool value) {
    _continueOffline = value;
    notifyListeners();
  }

  Future<void> cancelStreamNetwork() async {
    if (_subscriptionInternetStatus != null) {
      await _subscriptionInternetStatus!.cancel();
      _subscriptionInternetStatus = null;
    }
  }

  Future<void> initConnectivity() async {
    debugPrint("init Connectivity");
    if (_isNetworkInit) return;
    _isNetworkInit = true;
    try {
      await cancelStreamNetwork();
      _subscriptionInternetStatus = watchIsOnline(
        interval: const Duration(seconds: 15),
      ).listen((bool online) {
        if (online) {
          debugPrint("Online");
          _continueOffline = false;
          _isOnline = true;
          notifyListeners();
          return;
        }

        debugPrint("Offline");
        _isOnline = false;
        notifyListeners();

        if (AppLifecycleHelper().appLifecycleState !=
            AppLifecycleState.resumed) {
          return;
        }
      });
    } catch (e) {
      _isOnline = false;
      notifyListeners();
      debugPrint("Couldn't check connectivity status $e");
    }
  }
}
