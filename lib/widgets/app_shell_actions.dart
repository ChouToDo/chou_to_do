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

/// Product-only Settings page injected after Account.
class AppShellSettingsSection {
  const AppShellSettingsSection({
    required this.label,
    required this.icon,
    required this.builder,
  });

  final String label;
  final IconData icon;
  final WidgetBuilder builder;
}

/// Optional product hooks (account, notifications) without importing Firebase
/// into core. The local app leaves these null.
class AppShellActions extends InheritedWidget {
  const AppShellActions({
    super.key,
    this.isSignedIn = false,
    this.onAccountTap,
    this.onNotificationsTap,
    this.accountSectionBuilder,
    this.boardAssistantBuilder,
    this.teamChatBuilder,
    this.extraSettingsSections = const [],
    this.accountLabel = 'A',
    this.unreadCount = 0,
    required super.child,
  });

  final bool isSignedIn;
  final void Function(BuildContext context)? onAccountTap;
  final void Function(BuildContext context)? onNotificationsTap;
  final WidgetBuilder? accountSectionBuilder;
  final WidgetBuilder? boardAssistantBuilder;
  final WidgetBuilder? teamChatBuilder;
  final List<AppShellSettingsSection> extraSettingsSections;
  final String accountLabel;
  final int unreadCount;

  static AppShellActions? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppShellActions>();
  }

  @override
  bool updateShouldNotify(AppShellActions oldWidget) {
    return isSignedIn != oldWidget.isSignedIn ||
        onAccountTap != oldWidget.onAccountTap ||
        onNotificationsTap != oldWidget.onNotificationsTap ||
        accountSectionBuilder != oldWidget.accountSectionBuilder ||
        boardAssistantBuilder != oldWidget.boardAssistantBuilder ||
        teamChatBuilder != oldWidget.teamChatBuilder ||
        extraSettingsSections != oldWidget.extraSettingsSections ||
        accountLabel != oldWidget.accountLabel ||
        unreadCount != oldWidget.unreadCount;
  }
}
