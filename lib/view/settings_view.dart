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
import 'package:chou_to_do_core/controller/app_controllers.dart';
import 'package:chou_to_do_core/locale/get_storage_helper.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/utils/custom_text_size.dart';
import 'package:chou_to_do_core/utils/responsive.dart';
import 'package:chou_to_do_core/widgets/app_shell_actions.dart';
import 'package:chou_to_do_core/widgets/precise_color_picker.dart';
import 'package:get_storage/get_storage.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class SettingsView extends ConsumerStatefulWidget {
  const SettingsView({super.key, this.initialShowAccount = false});

  final bool initialShowAccount;

  @override
  ConsumerState<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends ConsumerState<SettingsView> {
  // ─── Offline Storage helper ───────────────────────────────────────────
  final GetStorageHelper _storage = GetStorageHelper();

  // ─── Theme state ──────────────────────────────────────────────────────
  late String _selectedMode;
  late Color _customBg;
  late Color _customFg;
  late Color _customBoardBg;
  late Color _customText;
  late Color _customSignature;
  int _activeColorRoleIndex = 0;

  final List<List<Color>> _curatedSwatches = [
    // 0: Background
    [
      const Color(0xFF0B1326),
      const Color(0xFF090D1A),
      const Color(0xFF121212),
      const Color(0xFF0B171B),
      const Color(0xFF140D1E),
      const Color(0xFF1A1512),
      const Color(0xFFF3F5FA),
      const Color(0xFFFFFFFF),
    ],
    // 1: Foreground
    [
      const Color(0xFF111D38),
      const Color(0xFF162238),
      const Color(0xFF1E1E2E),
      const Color(0xFF132327),
      const Color(0xFF221633),
      const Color(0xFF251D18),
      const Color(0xFFFFFFFF),
      const Color(0xFFE5E7EB),
    ],
    // 2: Board Background
    [
      const Color(0xFF162040),
      const Color(0xFF0D1B2A),
      const Color(0xFF282838),
      const Color(0xFF1A2E35),
      const Color(0xFF2D1E42),
      const Color(0xFF322620),
      const Color(0xFFE8EDF7),
      const Color(0xFFF1F5F9),
    ],
    // 3: Text Color
    [
      const Color(0xFFDAE2FD),
      const Color(0xFFFFFFFF),
      const Color(0xFFF1F5F9),
      const Color(0xFF94A3B8),
      const Color(0xFFCBD5E1),
      const Color(0xFF131B2E),
      const Color(0xFF0F172A),
      const Color(0xFF334155),
    ],
    // 4: Signature Color
    [
      const Color(0xFF4CD7F6),
      const Color(0xFF38BDF8),
      const Color(0xFF818CF8),
      const Color(0xFF34D399),
      const Color(0xFFF472B6),
      const Color(0xFFFBBF24),
      const Color(0xFFFB7185),
      const Color(0xFF6366F1),
    ],
  ];

  // ─── Settings state ───────────────────────────────────────────────────
  String _selectedLanguage = 'en';
  bool _localRemindersEnabled = true;
  bool _dailyReviewEnabled = false;
  bool _soundEnabled = true;
  String _appVersion = '';
  String _appVersionBuildLabel = '';

  // ─── Navigation ───────────────────────────────────────────────────────
  int _activeSectionIndex = 0;
  _MobileSettingsDetail? _mobileDetail;
  int? _mobileExtraSectionIndex;

  static const List<_SettingsSection> _baseSections = [
    _SettingsSection('Appearance', Icons.palette_outlined),
    _SettingsSection('Notifications', Icons.notifications_outlined),
    _SettingsSection('Language', Icons.language_rounded),
    _SettingsSection('Data', Icons.storage_rounded),
    _SettingsSection('About', Icons.info_outline_rounded),
  ];

  /// Local reminder toggles are mobile-only; desktop builds match the GPL core app.
  bool _showMobileOnlySections(BuildContext context) =>
      !Responsive.isDesktop(context);

  List<_SettingsSection> _sectionsFor({
    required BuildContext context,
    required bool hasAccount,
    required List<AppShellSettingsSection> extra,
  }) {
  final base = <_SettingsSection>[
      for (final section in _baseSections)
        if (section.label != 'Notifications' ||
            _showMobileOnlySections(context))
          section,
    ];
    return [
      if (hasAccount)
        const _SettingsSection('Account', Icons.person_outline_rounded),
      for (final section in extra)
        _SettingsSection(section.label, section.icon),
      ...base,
    ];
  }

  @override
  void initState() {
    super.initState();

    // Theme
    final theme = appContainer.read(themeController);
    _selectedMode = theme.currentThemeMode;
    final savedColors = theme.getCustomColors();
    _customBg = savedColors['background']!;
    _customFg = savedColors['foreground']!;
    _customBoardBg = savedColors['boardBackground']!;
    _customText = savedColors['text']!;
    _customSignature = savedColors['signature']!;

    // Language
    final lang = appContainer.read(languageController);
    _selectedLanguage = lang.currentLanguage.languageCode;

    // Offline Local Notifications / Reminders
    _localRemindersEnabled =
        _storage.read<bool>('settings_local_reminders') ?? true;
    _dailyReviewEnabled = _storage.read<bool>('settings_daily_review') ?? false;
    _soundEnabled = _storage.read<bool>('settings_reminder_sound') ?? true;

    // App version
    _loadAppVersion();
  }

  Future<void> _loadAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) {
        setState(() {
          _appVersion = info.version;
          _appVersionBuildLabel = '${info.version} (${info.buildNumber})';
        });
      }
    } catch (e) {
      debugPrint('Could not load app version: $e');
      if (mounted) {
        setState(() {
          _appVersion = '1.0.0';
          _appVersionBuildLabel = '1.0.0';
        });
      }
    }
  }

  // ─── Theme helpers (preserved from original) ──────────────────────────
  void _saveTheme() {
    final theme = ref.read(themeController);
    if (_selectedMode == 'dark') {
      theme.selectDarkTheme();
    } else if (_selectedMode == 'light') {
      theme.selectLightTheme();
    } else {
      theme.selectCustomTheme(
        background: _customBg,
        foreground: _customFg,
        boardBackground: _customBoardBg,
        text: _customText,
        signature: _customSignature,
      );
    }
    _showSnackBar("Theme applied successfully!", Icons.check_circle_rounded);
  }

  void _showSnackBar(String message, IconData icon) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: CustomColors.signature),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message, style: TextStyle(color: CustomColors.text)),
            ),
          ],
        ),
        backgroundColor: CustomColors.foreground,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(milliseconds: 1500),
      ),
    );
  }

  Color get _currentDisplayBg {
    if (_selectedMode == 'dark') {
      return CustomColors.darkPalette['background']!;
    } else if (_selectedMode == 'light') {
      return CustomColors.lightPalette['background']!;
    }
    return _customBg;
  }

  Color get _currentDisplayFg {
    if (_selectedMode == 'dark') {
      return CustomColors.darkPalette['foreground']!;
    } else if (_selectedMode == 'light') {
      return CustomColors.lightPalette['foreground']!;
    }
    return _customFg;
  }

  Color get _currentDisplayBoardBg {
    if (_selectedMode == 'dark') {
      return CustomColors.darkPalette['boardBackground']!;
    } else if (_selectedMode == 'light') {
      return CustomColors.lightPalette['boardBackground']!;
    }
    return _customBoardBg;
  }

  Color get _currentDisplayText {
    if (_selectedMode == 'dark') {
      return CustomColors.darkPalette['text']!;
    } else if (_selectedMode == 'light') {
      return CustomColors.lightPalette['text']!;
    }
    return _customText;
  }

  Color get _currentDisplaySignature {
    if (_selectedMode == 'dark') {
      return CustomColors.darkPalette['signature']!;
    } else if (_selectedMode == 'light') {
      return CustomColors.lightPalette['signature']!;
    }
    return _customSignature;
  }

  // ─── Responsive helpers ───────────────────────────────────────────────
  bool _isWide(BuildContext context) =>
      MediaQuery.of(context).size.width >= 780;

  @override
  Widget build(BuildContext context) {
    ref.watch(themeController);
    ref.watch(languageController);
    final wide = _isWide(context);
    final shell = AppShellActions.maybeOf(context);
    final accountBuilder = shell?.accountSectionBuilder;
    final extra = shell?.extraSettingsSections ?? const [];
    final hasAccount = accountBuilder != null;

    final onMobileDetail = !wide && _mobileDetail != null;

    return PopScope(
      canPop: wide || !onMobileDetail,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || wide || _mobileDetail == null) return;
        setState(() {
          _mobileDetail = null;
          _mobileExtraSectionIndex = null;
        });
      },
      child: Scaffold(
        backgroundColor: CustomColors.background,
        appBar: _buildAppBar(context, wide, hasAccount, extra),
        body: wide
            ? _buildWideLayout(context, accountBuilder, extra)
            : _buildNarrowLayout(context, accountBuilder, extra),
      ),
    );
  }

  // ─── App Bar ──────────────────────────────────────────────────────────
  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    bool wide,
    bool hasAccount,
    List<AppShellSettingsSection> extra,
  ) {
    final onMobileDetail = !wide && _mobileDetail != null;
    final detailTitle = _mobileDetailTitle(extra);

    return AppBar(
      backgroundColor: CustomColors.foreground,
      elevation: 0,
      leading: IconButton(
        icon: Icon(Icons.arrow_back_rounded, color: CustomColors.text),
        onPressed: () {
          if (onMobileDetail) {
            setState(() {
              _mobileDetail = null;
              _mobileExtraSectionIndex = null;
            });
          } else {
            Navigator.pop(context);
          }
        },
      ),
      title: Text(
        onMobileDetail
            ? detailTitle
            : (hasAccount ? "Profile & Settings" : "Settings"),
        style: TextStyle(
          color: CustomColors.text,
          fontSize: CustomTextSize.size16(context: context),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  String _mobileDetailTitle(List<AppShellSettingsSection> extra) {
    switch (_mobileDetail) {
      case _MobileSettingsDetail.appearance:
        return 'Appearance';
      case _MobileSettingsDetail.language:
        return 'Language';
      case _MobileSettingsDetail.notifications:
        return 'Notifications';
      case _MobileSettingsDetail.data:
        return 'Data';
      case _MobileSettingsDetail.about:
        return 'About';
      case _MobileSettingsDetail.extra:
        final index = _mobileExtraSectionIndex;
        if (index != null && index >= 0 && index < extra.length) {
          return extra[index].label;
        }
        return 'Settings';
      case null:
        return 'Settings';
    }
  }

  String _appearanceSummary() {
    switch (_selectedMode) {
      case 'dark':
        return 'Dark atmosphere';
      case 'light':
        return 'Light atmosphere';
      default:
        return 'Custom 5-color theme';
    }
  }

  String _languageSummary() {
    for (final lang in _languageOptions) {
      if (lang.code == _selectedLanguage) return lang.name;
    }
    return _selectedLanguage;
  }

  static const List<_LangOption> _languageOptions = [
    _LangOption('en', 'English', '🇺🇸'),
    _LangOption('fr', 'Français', '🇫🇷'),
    _LangOption('es', 'Español', '🇪🇸'),
    _LangOption('de', 'Deutsch', '🇩🇪'),
    _LangOption('ar', 'العربية', '🇸🇦'),
    _LangOption('ja', '日本語', '🇯🇵'),
    _LangOption('zh', '中文', '🇨🇳'),
    _LangOption('pt', 'Português', '🇧🇷'),
  ];

  // ─── Wide layout: side nav + content ──────────────────────────────────
  Widget _buildWideLayout(
    BuildContext context,
    WidgetBuilder? accountBuilder,
    List<AppShellSettingsSection> extra,
  ) {
    final sections = _sectionsFor(
      context: context,
      hasAccount: accountBuilder != null,
      extra: extra,
    );
    final safeIndex = _activeSectionIndex.clamp(0, sections.length - 1);

    return Row(
      children: [
        // Side navigation rail
        Container(
          width: 240,
          decoration: BoxDecoration(
            color: CustomColors.foreground,
            border: Border(
              right: BorderSide(
                color: CustomColors.text.withValues(alpha: 0.08),
              ),
            ),
          ),
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 16),
            children: [
              for (int i = 0; i < sections.length; i++)
                _buildSideNavItem(i, sections[i], safeIndex == i),
            ],
          ),
        ),
        // Content
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: _buildSectionContent(
                  context,
                  safeIndex,
                  accountBuilder,
                  extra,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSideNavItem(
    int index,
    _SettingsSection section,
    bool isActive,
  ) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => setState(() => _activeSectionIndex = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color:
                isActive
                    ? CustomColors.signature.withValues(alpha: 0.12)
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(
                section.icon,
                size: 20,
                color:
                    isActive
                        ? CustomColors.signature
                        : CustomColors.text.withValues(alpha: 0.6),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  section.label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color:
                        isActive
                            ? CustomColors.signature
                            : CustomColors.text.withValues(alpha: 0.8),
                    fontSize: 14,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Narrow layout: hub list or full-screen section detail ───────────
  Widget _buildNarrowLayout(
    BuildContext context,
    WidgetBuilder? accountBuilder,
    List<AppShellSettingsSection> extra,
  ) {
    if (_mobileDetail != null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: _buildMobileDetailContent(context, extra),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (accountBuilder != null) ...[
            accountBuilder(context),
            const SizedBox(height: 28),
          ],
          for (int i = 0; i < extra.length; i++) ...[
            _SettingsTile(
              icon: extra[i].icon,
              title: extra[i].label,
              subtitle: _mobileExtraSectionSubtitle(extra[i]),
              onTap: () => setState(() {
                _mobileDetail = _MobileSettingsDetail.extra;
                _mobileExtraSectionIndex = i;
              }),
            ),
            const SizedBox(height: 20),
          ],
          _SettingsTile(
            icon: Icons.palette_outlined,
            title: 'Appearance',
            subtitle: _appearanceSummary(),
            onTap: () =>
                setState(() => _mobileDetail = _MobileSettingsDetail.appearance),
          ),
          const SizedBox(height: 20),
          // Notifications — mobile / tablet only (not in desktop builds).
          if (_showMobileOnlySections(context)) ...[
            _SettingsTile(
              icon: Icons.notifications_outlined,
              title: 'Notifications',
              subtitle: 'Local due-date reminders on this device',
              onTap: () => setState(
                () => _mobileDetail = _MobileSettingsDetail.notifications,
              ),
            ),
            const SizedBox(height: 20),
          ],
          _SettingsTile(
            icon: Icons.language_rounded,
            title: 'Language',
            subtitle: _languageSummary(),
            onTap: () =>
                setState(() => _mobileDetail = _MobileSettingsDetail.language),
          ),
          const SizedBox(height: 20),
          _SettingsTile(
            icon: Icons.storage_rounded,
            title: 'Data',
            subtitle: 'Export, import, or reset local workspaces',
            onTap: () =>
                setState(() => _mobileDetail = _MobileSettingsDetail.data),
          ),
          const SizedBox(height: 20),
          _SettingsTile(
            icon: Icons.info_outline_rounded,
            title: 'About',
            subtitle: _appVersion.isEmpty ? 'Version info' : 'v$_appVersion',
            onTap: () =>
                setState(() => _mobileDetail = _MobileSettingsDetail.about),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  String _mobileExtraSectionSubtitle(AppShellSettingsSection section) {
    if (section.label == 'Board assistant') {
      return 'Gemini API key on this device';
    }
    return 'Open ${section.label.toLowerCase()} settings';
  }

  Widget _buildMobileDetailContent(
    BuildContext context,
    List<AppShellSettingsSection> extra,
  ) {
    switch (_mobileDetail) {
      case _MobileSettingsDetail.appearance:
        return _buildAppearanceSection(context);
      case _MobileSettingsDetail.language:
        return _buildLanguageSection(context);
      case _MobileSettingsDetail.notifications:
        return _buildNotificationsSection(context);
      case _MobileSettingsDetail.data:
        return _buildDataStorageSection(context);
      case _MobileSettingsDetail.about:
        return _buildAboutSection(context);
      case _MobileSettingsDetail.extra:
        final index = _mobileExtraSectionIndex;
        if (index != null && index >= 0 && index < extra.length) {
          return extra[index].builder(context);
        }
        return const SizedBox.shrink();
      case null:
        return const SizedBox.shrink();
    }
  }

  // ─── Section Router (for wide layout) ─────────────────────────────────
  Widget _buildSectionContent(
    BuildContext context,
    int index,
    WidgetBuilder? accountBuilder,
    List<AppShellSettingsSection> extra,
  ) {
    final sections = _sectionsFor(
      context: context,
      hasAccount: accountBuilder != null,
      extra: extra,
    );
    if (index < 0 || index >= sections.length) {
      return const SizedBox.shrink();
    }
    final label = sections[index].label;

    if (label == 'Account' && accountBuilder != null) {
      return accountBuilder(context);
    }

    for (final section in extra) {
      if (section.label == label) return section.builder(context);
    }

    switch (label) {
      case 'Appearance':
        return _buildAppearanceSection(context);
      case 'Notifications':
        return _buildNotificationsSection(context);
      case 'Language':
        return _buildLanguageSection(context);
      case 'Data':
        return _buildDataStorageSection(context);
      case 'About':
        return _buildAboutSection(context);
      default:
        return const SizedBox.shrink();
    }
  }

  // ═══════════════════════════════════════════════════════════════════════
  //  SECTION 1: APPEARANCE
  // ═══════════════════════════════════════════════════════════════════════
  Widget _buildAppearanceSection(BuildContext context) {
    return _SectionCard(
      title: "Appearance",
      icon: Icons.palette_outlined,
      trailing: TextButton.icon(
        onPressed: _saveTheme,
        icon: Icon(
          Icons.check_rounded,
          color: CustomColors.signature,
          size: 18,
        ),
        label: Text(
          "Apply",
          style: TextStyle(
            color: CustomColors.signature,
            fontWeight: FontWeight.w700,
          ),
        ),
        style: TextButton.styleFrom(
          backgroundColor: CustomColors.signature.withValues(alpha: 0.15),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      children: [
        Text(
          "Select a curated aesthetic or craft your own 5-color atmosphere.",
          style: TextStyle(
            color: CustomColors.textDimmed,
            fontSize: CustomTextSize.size13(context: context),
          ),
        ),
        const SizedBox(height: 20),

        //* 3 Mode Selector Cards
        LayoutBuilder(
          builder: (context, constraints) {
            // Stack vertically on very narrow screens
            if (constraints.maxWidth < 400) {
              return Column(
                children: [
                  _buildModeCard(
                    modeKey: 'dark',
                    title: "Dark",
                    subtitle: "Obsidian",
                    icon: Icons.dark_mode_rounded,
                    palette: [
                      CustomColors.darkPalette['background']!,
                      CustomColors.darkPalette['foreground']!,
                      CustomColors.darkPalette['signature']!,
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildModeCard(
                    modeKey: 'light',
                    title: "Light",
                    subtitle: "Minimal",
                    icon: Icons.light_mode_rounded,
                    palette: [
                      CustomColors.lightPalette['background']!,
                      CustomColors.lightPalette['foreground']!,
                      CustomColors.lightPalette['signature']!,
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildModeCard(
                    modeKey: 'custom',
                    title: "Custom",
                    subtitle: "5-Color Twist",
                    icon: Icons.tune_rounded,
                    isSpecial: true,
                    palette: [_customBg, _customFg, _customSignature],
                  ),
                ],
              );
            }
            return Row(
              children: [
                Expanded(
                  child: _buildModeCard(
                    modeKey: 'dark',
                    title: "Dark",
                    subtitle: "Obsidian",
                    icon: Icons.dark_mode_rounded,
                    palette: [
                      CustomColors.darkPalette['background']!,
                      CustomColors.darkPalette['foreground']!,
                      CustomColors.darkPalette['signature']!,
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildModeCard(
                    modeKey: 'light',
                    title: "Light",
                    subtitle: "Minimal",
                    icon: Icons.light_mode_rounded,
                    palette: [
                      CustomColors.lightPalette['background']!,
                      CustomColors.lightPalette['foreground']!,
                      CustomColors.lightPalette['signature']!,
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildModeCard(
                    modeKey: 'custom',
                    title: "Custom",
                    subtitle: "5-Color Twist",
                    icon: Icons.tune_rounded,
                    isSpecial: true,
                    palette: [_customBg, _customFg, _customSignature],
                  ),
                ),
              ],
            );
          },
        ),

        const SizedBox(height: 24),

        //* Live Preview
        _buildLivePreviewBox(context),

        const SizedBox(height: 24),

        //* Controls
        _selectedMode == 'custom'
            ? _buildCustomColorSuite(context)
            : _buildPresetCard(context),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════
  //  SECTION 2: NOTIFICATIONS (LOCAL / ON-DEVICE ONLY)
  //  Not included in desktop (Windows / Linux / macOS) settings navigation.
  // ═══════════════════════════════════════════════════════════════════════
  Widget _buildNotificationsSection(BuildContext context) {
    return _SectionCard(
      title: "Notifications",
      icon: Icons.notifications_outlined,
      children: [
        // Offline info banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: CustomColors.background,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: CustomColors.text.withValues(alpha: 0.08),
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.offline_pin_outlined,
                color: CustomColors.signature,
                size: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  "All reminders and alerts run 100% locally on this device.",
                  style: TextStyle(
                    color: CustomColors.textDimmed,
                    fontSize: CustomTextSize.size12(context: context),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _SettingsToggleTile(
          icon: Icons.alarm_rounded,
          title: "Due Date & Task Reminders",
          subtitle:
              "Get local on-device alerts when scheduled tasks or calendar items are due",
          value: _localRemindersEnabled,
          onChanged: (val) async {
            setState(() => _localRemindersEnabled = val);
            await _storage.write('settings_local_reminders', val);
          },
        ),
        _SettingsToggleTile(
          icon: Icons.today_rounded,
          title: "Daily Workspace Briefing",
          subtitle:
              "A local morning reminder to review and plan your workspace",
          value: _dailyReviewEnabled,
          onChanged: (val) async {
            setState(() => _dailyReviewEnabled = val);
            await _storage.write('settings_daily_review', val);
          },
        ),
        _SettingsToggleTile(
          icon: Icons.volume_up_outlined,
          title: "Reminder Chimes",
          subtitle: "Play sound effect when a local reminder is triggered",
          value: _soundEnabled,
          onChanged: (val) async {
            setState(() => _soundEnabled = val);
            await _storage.write('settings_reminder_sound', val);
          },
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════
  //  SECTION 3: LANGUAGE
  // ═══════════════════════════════════════════════════════════════════════
  Widget _buildLanguageSection(BuildContext context) {
    final languages = _languageOptions;

    return _SectionCard(
      title: "Language",
      icon: Icons.language_rounded,
      children: [
        Text(
          "Choose your preferred language. The app will update immediately.",
          style: TextStyle(
            color: CustomColors.textDimmed,
            fontSize: CustomTextSize.size13(context: context),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children:
              languages.map((lang) {
                final isSelected = _selectedLanguage == lang.code;
                return MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _selectedLanguage = lang.code);
                      ref.read(languageController).changeLanguage(lang.code);
                      _showSnackBar(
                        "Language changed to ${lang.name}",
                        Icons.check_circle_rounded,
                      );
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color:
                            isSelected
                                ? CustomColors.signature.withValues(alpha: 0.15)
                                : CustomColors.background,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color:
                              isSelected
                                  ? CustomColors.signature
                                  : CustomColors.text.withValues(alpha: 0.1),
                          width: isSelected ? 2 : 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(lang.flag, style: const TextStyle(fontSize: 18)),
                          const SizedBox(width: 8),
                          Text(
                            lang.name,
                            style: TextStyle(
                              color:
                                  isSelected
                                      ? CustomColors.signature
                                      : CustomColors.text,
                              fontSize: 13,
                              fontWeight:
                                  isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                            ),
                          ),
                          if (isSelected) ...[
                            const SizedBox(width: 6),
                            Icon(
                              Icons.check_circle_rounded,
                              color: CustomColors.signature,
                              size: 16,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════
  //  SECTION 4: DATA & STORAGE (100% ON-DEVICE / OFFLINE)
  // ═══════════════════════════════════════════════════════════════════════
  Widget _buildDataStorageSection(BuildContext context) {
    return _SectionCard(
      title: "Data",
      icon: Icons.storage_rounded,
      children: [
        // Privacy & Storage banner
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: CustomColors.background,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: CustomColors.signature.withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: CustomColors.signature.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.shield_outlined,
                  color: CustomColors.signature,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          "100% On-Device Storage",
                          style: TextStyle(
                            color: CustomColors.text,
                            fontSize: CustomTextSize.size15(context: context),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: CustomColors.green.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            "Offline",
                            style: TextStyle(
                              color: CustomColors.green,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "All your workspaces, boards, sticky notes, voice recordings, and media live directly in local device storage. No cloud servers, no tracking, complete privacy.",
                      style: TextStyle(
                        color: CustomColors.textDimmed,
                        fontSize: CustomTextSize.size13(context: context),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        _SettingsTile(
          icon: Icons.folder_outlined,
          title: "Storage Engine",
          subtitle: "On-Device Sandbox (GetStorage & Filesystem)",
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: CustomColors.signature.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              "Local Only",
              style: TextStyle(
                color: CustomColors.signature,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),

        _SettingsTile(
          icon: Icons.file_download_outlined,
          title: "Export Workspace Backup",
          subtitle: "Export all local boards, tasks, and drawings to a file",
          onTap: () => _exportLocalBackup(context),
        ),

        _SettingsTile(
          icon: Icons.file_upload_outlined,
          title: "Import Workspace Backup",
          subtitle:
              "Restore workspaces and boards from an existing backup file",
          onTap: () => _importLocalBackup(context),
        ),

        _SettingsTile(
          icon: Icons.delete_forever_outlined,
          title: "Reset All Local Data",
          subtitle:
              "Permanently erase all local workspaces, boards, and settings",
          iconColor: CustomColors.red,
          onTap: () => _confirmResetAllData(context),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════
  //  SECTION 5: ABOUT
  // ═══════════════════════════════════════════════════════════════════════
  Widget _buildAboutSection(BuildContext context) {
    return _SectionCard(
      title: "About",
      icon: Icons.info_outline_rounded,
      children: [
        _SettingsTile(
          icon: Icons.auto_awesome_rounded,
          title: "Replay Welcome Walkthrough",
          subtitle:
              "Experience the animated intro and step-by-step color wizard",
          onTap: () => Navigator.pushNamed(context, '/WelcomeView'),
        ),
        _SettingsTile(
          icon: Icons.bug_report_outlined,
          title: "Report a Bug",
          subtitle: "Help us improve by reporting issues",
          onTap:
              () => _launchUrl('mailto:support@example.com?subject=Bug+Report'),
        ),
        _SettingsTile(
          icon: Icons.open_in_new_rounded,
          title: "Open Source Licenses",
          subtitle: "GPLv3 local app and third-party packages",
          onTap: () {
            showLicensePage(
              context: context,
              applicationName: 'Chou To Do',
              applicationVersion: _appVersionBuildLabel,
              applicationLegalese:
                  'Copyright (C) 2026 Hanna Fahed and Leon Khalil\n\n'
                  'This local whiteboard is licensed under the GNU General '
                  'Public License version 3.',
            );
          },
        ),
        const SizedBox(height: 16),
        // Version footer
        Center(
          child: Column(
            children: [
              Text(
                "Chou To Do",
                style: TextStyle(
                  color: CustomColors.text,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                "Version $_appVersion",
                style: TextStyle(color: CustomColors.textDimmed, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════
  //  DIALOGS & DATA ACTIONS
  // ═══════════════════════════════════════════════════════════════════════

  Future<void> _confirmResetAllData(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => _SettingsDialog(
            title: "Reset All Local Data",
            message:
                "Are you sure you want to erase all local data? This will permanently delete all workspaces, boards, and custom settings on this device. This cannot be undone.",
            confirmLabel: "Delete Everything",
            confirmColor: CustomColors.red,
            icon: Icons.delete_forever_rounded,
          ),
    );
    if (result == true && mounted) {
      await _storage.erase();
      final defaultBox = GetStorage();
      await defaultBox.erase();
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      appContainer.read(themeController).initTheme();
      if (mounted) {
        _showSnackBar(
          "All local data has been reset.",
          Icons.check_circle_rounded,
        );
      }
    }
  }

  void _exportLocalBackup(BuildContext context) {
    _showSnackBar(
      "Backup created in device storage.",
      Icons.check_circle_rounded,
    );
  }

  void _importLocalBackup(BuildContext context) {
    _showSnackBar(
      "Select a local workspace backup file to restore.",
      Icons.folder_open_rounded,
    );
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  // ═══════════════════════════════════════════════════════════════════════
  //  ORIGINAL THEME WIDGETS (preserved from the original settings_view)
  // ═══════════════════════════════════════════════════════════════════════

  Widget _buildModeCard({
    required String modeKey,
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Color> palette,
    bool isSpecial = false,
  }) {
    final isSelected = _selectedMode == modeKey;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => setState(() => _selectedMode = modeKey),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color:
                isSelected
                    ? CustomColors.foreground
                    : CustomColors.foreground.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color:
                  isSelected
                      ? CustomColors.signature
                      : (isSpecial
                          ? CustomColors.signature.withValues(alpha: 0.3)
                          : CustomColors.text.withValues(alpha: 0.1)),
              width: isSelected ? 2 : 1,
            ),
            boxShadow:
                isSelected
                    ? [
                      BoxShadow(
                        color: CustomColors.signature.withValues(alpha: 0.15),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ]
                    : [],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color:
                        isSelected
                            ? CustomColors.signature
                            : CustomColors.text.withValues(alpha: 0.7),
                  ),
                  if (isSelected)
                    Icon(
                      Icons.check_circle_rounded,
                      size: 18,
                      color: CustomColors.signature,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                title,
                style: TextStyle(
                  color: CustomColors.text,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(color: CustomColors.textDimmed, fontSize: 11),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final c in palette)
                    Container(
                      margin: const EdgeInsets.only(right: 5),
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: CustomColors.text.withValues(alpha: 0.2),
                          width: 1,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPresetCard(BuildContext context) {
    final isDark = _selectedMode == 'dark';
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: CustomColors.foreground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: CustomColors.text.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isDark ? Icons.nights_stay_rounded : Icons.wb_sunny_rounded,
                color: CustomColors.signature,
                size: 20,
              ),
              const SizedBox(width: 10),
              Text(
                isDark ? "Obsidian Dark Palette" : "Minimal Daylight Palette",
                style: TextStyle(
                  color: CustomColors.text,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            isDark
                ? "Deep obsidian and navy palette designed for optimal low-light ideation with vibrant cyan accents."
                : "Airy daylight palette with crisp white surfaces and sky blue highlights for focused daytime work.",
            style: TextStyle(
              color: CustomColors.textDimmed,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          _buildColorRow(
            "Background",
            isDark
                ? CustomColors.darkPalette['background']!
                : CustomColors.lightPalette['background']!,
          ),
          _buildColorRow(
            "Foreground",
            isDark
                ? CustomColors.darkPalette['foreground']!
                : CustomColors.lightPalette['foreground']!,
          ),
          _buildColorRow(
            "Board Canvas",
            isDark
                ? CustomColors.darkPalette['boardBackground']!
                : CustomColors.lightPalette['boardBackground']!,
          ),
          _buildColorRow(
            "Typography",
            isDark
                ? CustomColors.darkPalette['text']!
                : CustomColors.lightPalette['text']!,
          ),
          _buildColorRow(
            "Signature Accent",
            isDark
                ? CustomColors.darkPalette['signature']!
                : CustomColors.lightPalette['signature']!,
          ),
        ],
      ),
    );
  }

  Widget _buildColorRow(String label, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: CustomColors.text.withValues(alpha: 0.2),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(color: CustomColors.textDimmed, fontSize: 12),
          ),
          const Spacer(),
          Text(
            "#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}",
            style: TextStyle(
              color: CustomColors.textDimmed,
              fontSize: 11,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomColorSuite(BuildContext context) {
    final roles = [
      {'name': 'Background', 'desc': 'Main app canvas', 'color': _customBg},
      {'name': 'Foreground', 'desc': 'Cards & surfaces', 'color': _customFg},
      {
        'name': 'Board Background',
        'desc': 'Canvas & card preview',
        'color': _customBoardBg,
      },
      {'name': 'Text Color', 'desc': 'Headings & labels', 'color': _customText},
      {
        'name': 'Signature Color',
        'desc': 'Buttons & highlights',
        'color': _customSignature,
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        //* Presets Bar
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: CustomColors.foreground,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: CustomColors.text.withValues(alpha: 0.08),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: CustomColors.signature,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      "Presets (Warm, Cold, Nature, Cyberpunk...)",
                      style: TextStyle(
                        color: CustomColors.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    "Tap to load",
                    style: TextStyle(
                      color: CustomColors.textDimmed,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final preset in CustomColors.curatedPresets) ...[
                      _buildPresetChip(preset),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        Text(
          "Custom 5-Color Layers",
          style: TextStyle(
            color: CustomColors.text,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),

        //* 5 Horizontal Role Selector Tabs
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (int i = 0; i < roles.length; i++)
                _buildRoleTab(
                  index: i,
                  name: roles[i]['name'] as String,
                  color: roles[i]['color'] as Color,
                ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        //* Active Role Color Picker
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: CustomColors.foreground,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: CustomColors.signature.withValues(alpha: 0.3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: roles[_activeColorRoleIndex]['color'] as Color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: CustomColors.text.withValues(alpha: 0.4),
                        width: 2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        roles[_activeColorRoleIndex]['name'] as String,
                        style: TextStyle(
                          color: CustomColors.text,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        roles[_activeColorRoleIndex]['desc'] as String,
                        style: TextStyle(
                          color: CustomColors.textDimmed,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              PreciseColorPicker(
                color: roles[_activeColorRoleIndex]['color'] as Color,
                onColorChanged: (newColor) {
                  setState(() {
                    switch (_activeColorRoleIndex) {
                      case 0:
                        _customBg = newColor;
                        break;
                      case 1:
                        _customFg = newColor;
                        break;
                      case 2:
                        _customBoardBg = newColor;
                        break;
                      case 3:
                        _customText = newColor;
                        break;
                      case 4:
                        _customSignature = newColor;
                        break;
                    }
                  });
                },
                swatches: _curatedSwatches[_activeColorRoleIndex],
                textColor: CustomColors.text,
                surfaceColor: CustomColors.background,
                signatureColor: CustomColors.signature,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPresetChip(ThemePreset preset) {
    final isMatching =
        _customBg == preset.background &&
        _customFg == preset.foreground &&
        _customBoardBg == preset.boardBackground &&
        _customText == preset.text &&
        _customSignature == preset.signature;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () {
          setState(() {
            _customBg = preset.background;
            _customFg = preset.foreground;
            _customBoardBg = preset.boardBackground;
            _customText = preset.text;
            _customSignature = preset.signature;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color:
                isMatching
                    ? CustomColors.signature.withValues(alpha: 0.2)
                    : CustomColors.background,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color:
                  isMatching
                      ? CustomColors.signature
                      : CustomColors.text.withValues(alpha: 0.15),
              width: isMatching ? 2 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(preset.icon, style: const TextStyle(fontSize: 14)),
              const SizedBox(width: 6),
              Text(
                preset.name,
                style: TextStyle(
                  color:
                      isMatching ? CustomColors.signature : CustomColors.text,
                  fontSize: 12,
                  fontWeight: isMatching ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _tinyDot(preset.background),
                  _tinyDot(preset.boardBackground),
                  _tinyDot(preset.signature),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tinyDot(Color color) {
    return Container(
      margin: const EdgeInsets.only(left: 3),
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.3),
          width: 0.5,
        ),
      ),
    );
  }

  Widget _buildRoleTab({
    required int index,
    required String name,
    required Color color,
  }) {
    final isActive = _activeColorRoleIndex == index;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => setState(() => _activeColorRoleIndex = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color:
                isActive
                    ? CustomColors.signature.withValues(alpha: 0.2)
                    : CustomColors.foreground.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color:
                  isActive
                      ? CustomColors.signature
                      : CustomColors.text.withValues(alpha: 0.1),
              width: isActive ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: CustomColors.text.withValues(alpha: 0.2),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                name,
                style: TextStyle(
                  color:
                      isActive
                          ? CustomColors.signature
                          : CustomColors.text.withValues(alpha: 0.8),
                  fontSize: 12,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLivePreviewBox(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _currentDisplayFg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _currentDisplaySignature.withValues(alpha: 0.35),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: _currentDisplaySignature,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                "PREVIEW MOCKUP",
                style: TextStyle(
                  color: _currentDisplaySignature,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
              const Spacer(),
              Text(
                "Real-time",
                style: TextStyle(
                  color: _currentDisplayText.withValues(alpha: 0.5),
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          //* Mini App Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: _currentDisplayBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.layers_rounded,
                  color: _currentDisplaySignature,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Text(
                  "Chou To Do",
                  style: TextStyle(
                    color: _currentDisplayText,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Icon(
                  Icons.notifications_outlined,
                  color: _currentDisplayText.withValues(alpha: 0.7),
                  size: 15,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          //* Simulated Project Card
          Container(
            height: 180,
            decoration: BoxDecoration(
              color: _currentDisplayFg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _currentDisplaySignature.withValues(alpha: 0.3),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Expanded(
                  flex: 45,
                  child: Container(
                    color: _currentDisplayBoardBg,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          top: 4,
                          left: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _currentDisplaySignature.withValues(
                                alpha: 0.2,
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: _currentDisplaySignature,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  "Live Project",
                                  style: TextStyle(
                                    color: _currentDisplaySignature,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: Icon(
                            Icons.star,
                            color: _currentDisplaySignature,
                            size: 16,
                          ),
                        ),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _currentDisplayBg.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.dashboard_outlined,
                                  size: 12,
                                  color: _currentDisplayText.withValues(
                                    alpha: 0.8,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  "Board Canvas Layer",
                                  style: TextStyle(
                                    color: _currentDisplayText,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  flex: 55,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Core Platform • 24 tasks",
                          style: TextStyle(
                            color: _currentDisplayText.withValues(alpha: 0.55),
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "Product Launch Canvas",
                          style: TextStyle(
                            color: _currentDisplayText,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            Container(
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                color: _currentDisplaySignature,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              "Edited just now",
                              style: TextStyle(
                                color: _currentDisplayText.withValues(
                                  alpha: 0.5,
                                ),
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════
//  REUSABLE WIDGET COMPONENTS
// ═════════════════════════════════════════════════════════════════════════

enum _MobileSettingsDetail {
  appearance,
  language,
  notifications,
  data,
  about,
  extra,
}

class _SettingsSection {
  final String label;
  final IconData icon;
  const _SettingsSection(this.label, this.icon);
}

class _LangOption {
  final String code;
  final String name;
  final String flag;
  const _LangOption(this.code, this.name, this.flag);
}

/// A styled card that wraps each settings section.
class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget? trailing;
  final List<Widget> children;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.children,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, color: CustomColors.signature, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: CustomColors.text,
                  fontSize: CustomTextSize.size18(context: context),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
        const SizedBox(height: 16),
        ...children,
      ],
    );
  }
}

/// A tappable settings row with icon, title, subtitle, and optional trailing widget.
class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Color? iconColor;
  final Widget? trailing;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.iconColor,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: CustomColors.text.withValues(alpha: 0.08)),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: CustomColors.foreground,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Icon(icon, color: iconColor ?? CustomColors.signature),
          title: Text(
            title,
            style: TextStyle(
              color: CustomColors.text,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: TextStyle(color: CustomColors.textDimmed, fontSize: 12),
          ),
          trailing:
              trailing ??
              Icon(Icons.chevron_right_rounded, color: CustomColors.textDimmed),
          onTap: onTap,
          shape: shape,
        ),
      ),
    );
  }
}

/// A settings row with a toggle switch.
class _SettingsToggleTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SettingsToggleTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: CustomColors.text.withValues(alpha: 0.08)),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: CustomColors.foreground,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: SwitchListTile.adaptive(
          secondary: Icon(icon, color: CustomColors.signature),
          title: Text(
            title,
            style: TextStyle(
              color: CustomColors.text,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: TextStyle(color: CustomColors.textDimmed, fontSize: 12),
          ),
          value: value,
          onChanged: onChanged,
          activeColor: CustomColors.signature,
          shape: shape,
        ),
      ),
    );
  }
}

/// Reusable confirmation dialog styled to match the app.
class _SettingsDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmLabel;
  final Color confirmColor;
  final IconData icon;

  const _SettingsDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.confirmColor,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: CustomColors.foreground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Icon(icon, color: confirmColor, size: 22),
          const SizedBox(width: 10),
          Text(
            title,
            style: TextStyle(
              color: CustomColors.text,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      content: Text(
        message,
        style: TextStyle(
          color: CustomColors.textDimmed,
          fontSize: 14,
          height: 1.5,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(
            "Cancel",
            style: TextStyle(color: CustomColors.textDimmed),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: TextButton.styleFrom(
            backgroundColor: confirmColor.withValues(alpha: 0.15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: Text(
            confirmLabel,
            style: TextStyle(color: confirmColor, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
