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

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:chou_to_do_core/controller/app_controllers.dart';
import 'package:chou_to_do_core/utils/navigation_service.dart';
import 'package:chou_to_do_core/view/board_assistant_panel.dart';
import 'package:chou_to_do_core/view/board_assistant_settings_card.dart';
import 'package:chou_to_do_core/view/home_view.dart';
import 'package:chou_to_do_core/view/no_internet_view.dart';
import 'package:chou_to_do_core/view/whiteboard_view.dart';
import 'package:chou_to_do_core/view/onboarding_welcome_view.dart';
import 'package:chou_to_do_core/view/settings_view.dart';
import 'package:chou_to_do_core/widgets/app_shell_actions.dart';

class ChouToDoApp extends StatelessWidget {
  const ChouToDoApp({
    super.key,
    this.isSignedIn = false,
    this.extraRoutes = const {},
    this.provideScope = true,
    this.onAccountTap,
    this.onNotificationsTap,
    this.accountSectionBuilder,
    this.boardAssistantBuilder,
    this.teamChatBuilder,
    this.extraSettingsSections = const [],
    this.accountLabel = 'A',
    this.unreadCount = 0,
  });

  final bool isSignedIn;
  final Map<String, WidgetBuilder> extraRoutes;
  final bool provideScope;
  final void Function(BuildContext context)? onAccountTap;
  final void Function(BuildContext context)? onNotificationsTap;
  final WidgetBuilder? accountSectionBuilder;
  final WidgetBuilder? boardAssistantBuilder;
  final WidgetBuilder? teamChatBuilder;
  final List<AppShellSettingsSection> extraSettingsSections;
  final String accountLabel;
  final int unreadCount;

  List<AppShellSettingsSection> get _settingsSections {
    if (extraSettingsSections.any((section) => section.label == 'Board assistant')) {
      return extraSettingsSections;
    }
    return [
      AppShellSettingsSection(
        label: 'Board assistant',
        icon: Icons.auto_awesome,
        builder: (context) => const BoardAssistantSettingsCard(),
      ),
      ...extraSettingsSections,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final app = AppShellActions(
      isSignedIn: isSignedIn,
      onAccountTap: onAccountTap,
      onNotificationsTap: onNotificationsTap,
      accountSectionBuilder: accountSectionBuilder,
      boardAssistantBuilder:
          boardAssistantBuilder ?? (context) => const BoardAssistantPanel(),
      teamChatBuilder: teamChatBuilder,
      extraSettingsSections: _settingsSections,
      accountLabel: accountLabel,
      unreadCount: unreadCount,
      child: _AppMaterial(extraRoutes: extraRoutes),
    );
    if (!provideScope) return app;
    return UncontrolledProviderScope(
      container: appContainer,
      child: app,
    );
  }
}

class _AppMaterial extends ConsumerWidget {
  const _AppMaterial({required this.extraRoutes});

  final Map<String, WidgetBuilder> extraRoutes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeController);
    final language = ref.watch(languageController);

    return MaterialApp(
      navigatorKey: NavigationService.navigatorKey,
      title: "Chou To Do",
      debugShowCheckedModeBanner: false,
      scrollBehavior: const AppScrollBehavior(),
      themeMode: theme.themeMode,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorSchemeSeed: Colors.blue,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: Colors.blue,
      ),
      locale: language.currentLanguage,
      supportedLocales: const [
        Locale('en', 'US'),
        Locale('en'),
        Locale('ar'),
        Locale('fr'),
        Locale('es'),
        Locale('de'),
        Locale('zh'),
      ],
      localizationsDelegates: const [
        _FallbackMaterialLocalizationsDelegate(),
        _FallbackCupertinoLocalizationsDelegate(),
        DefaultWidgetsLocalizations.delegate,
      ],
      localeResolutionCallback: (locale, supportedLocales) =>
          const Locale('en', 'US'),
      initialRoute: theme.hasCompletedOnboarding ? '/HomeView' : '/WelcomeView',
      routes: {
        '/WelcomeView': (context) => const OnboardingWelcomeView(),
        '/HomeView': (context) => const HomeView(),
        '/SettingsView': (context) => const SettingsView(),
        '/NoInternetView': (context) => const NoInternetView(),
        '/WhiteboardView': (context) => const WhiteboardView(),
        ...extraRoutes,
      },
    );
  }
}

class _FallbackMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _FallbackMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      DefaultMaterialLocalizations.load(const Locale('en', 'US'));

  @override
  bool shouldReload(_FallbackMaterialLocalizationsDelegate old) => false;
}

class _FallbackCupertinoLocalizationsDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const _FallbackCupertinoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      DefaultCupertinoLocalizations.load(const Locale('en', 'US'));

  @override
  bool shouldReload(_FallbackCupertinoLocalizationsDelegate old) => false;
}

class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.unknown,
  };
}
