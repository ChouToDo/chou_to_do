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

class ControllerNavigator extends ChangeNotifier {
  int _currentIndex = 0;

  int get currentIndex => _currentIndex;

  void changePage(int index) {
    if (_currentIndex != index) {
      _currentIndex = index;
      notifyListeners();
    }
  }

  void goToHome(BuildContext context) {
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil('/HomeView', (route) => false);
  }

  Future<T?> goToWhiteboardView<T>(
    BuildContext context, {
    String? workspaceId,
  }) {
    return Navigator.of(context).pushNamed<T>(
      '/WhiteboardView',
      arguments: workspaceId,
    );
  }

  void goToMaintenanceView(BuildContext context) {
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil('/MaintenanceView', (route) => false);
  }

  void goToNoInternetView(BuildContext context) {
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil('/NoInternetView', (route) => false);
  }

  void goToOldAppVersionView(BuildContext context) {
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil('/OldAppVersionView', (route) => false);
  }

  void goToSettingsView(BuildContext context) {
    Navigator.of(context).pushNamed('/SettingsView');
  }

  void goToWelcomeView(BuildContext context) {
    Navigator.of(context).pushNamed('/WelcomeView');
  }
}
