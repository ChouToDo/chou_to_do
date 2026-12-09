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
import 'package:chou_to_do_core/controller/app_controllers.dart';
import 'package:chou_to_do_core/utils/core_assets.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/utils/custom_text_size.dart';
import 'package:chou_to_do_core/widgets/precise_color_picker.dart';

// ============================================================================
// ONBOARDING FEATURES LIST
// ============================================================================
// Easily add, remove, or modify items in this list to update the features
// displayed in the typewriter animation on the welcome screen.
// ============================================================================
const List<String> kOnboardingFeatures = [
  'Organize Spatial Workspaces',
  'Manage Tasks & Checklists',
  'Brainstorm on Infinite Whiteboards',
  'Record Voice Notes & Audio Memos',
  'Connect Ideas with Visual Links',
  'Embed Web Pages, Files & Media',
];

class OnboardingWelcomeView extends StatefulWidget {
  const OnboardingWelcomeView({super.key});

  @override
  State<OnboardingWelcomeView> createState() => _OnboardingWelcomeViewState();
}

class _OnboardingWelcomeViewState extends State<OnboardingWelcomeView>
    with TickerProviderStateMixin {
  // Phase 0 = Welcome Animation Intro, Phase 1 = Theme Setup
  int _currentPhase = 0;

  // Selected Theme mode: 'dark', 'light', 'custom'
  String _selectedMode = 'dark';

  // In Custom mode: current color step (0 to 4)
  // 0: Background, 1: Foreground, 2: Board Background, 3: Text, 4: Signature
  int _customColorStep = 0;

  // Animation controllers for Welcome Screen
  late AnimationController _pulseController;
  late AnimationController _fadeSlideController;
  late Animation<double> _logoScale;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  // 5 Custom Colors state
  late Color _customBg;
  late Color _customFg;
  late Color _customBoardBg;
  late Color _customText;
  late Color _customSignature;

  // Curated color swatches for each of the 5 roles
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

  final List<Map<String, String>> _colorStepInfo = [
    {
      'title': 'Background Color',
      'role': 'App Backdrop Canvas',
      'desc':
          'The foundational atmosphere that wraps around your boards, grids, and workspace.',
      'icon': '🌌',
    },
    {
      'title': 'Foreground Color',
      'role': 'Cards, Headers & Panels',
      'desc':
          'Elevated surfaces that house your tasks, board cards, app bars, and dialogs.',
      'icon': '🗂️',
    },
    {
      'title': 'Board Background',
      'role': 'Whiteboard Canvas & Previews',
      'desc':
          'The infinite spatial canvas where ideas, drawings, and preview thumbnails live.',
      'icon': '📋',
    },
    {
      'title': 'Text Color',
      'role': 'Headings & Typography',
      'desc':
          'The high-contrast voice for all your board titles, descriptions, and metadata.',
      'icon': '✍️',
    },
    {
      'title': 'Signature Accent',
      'role': 'Buttons, Badges & Glow',
      'desc':
          'The vibrant identity color for active tabs, primary actions, and glowing borders.',
      'icon': '⚡',
    },
  ];

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    )..repeat(reverse: true);

    _fadeSlideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _logoScale = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(
        parent: _fadeSlideController,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOutBack),
      ),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _fadeSlideController,
        curve: const Interval(0.2, 0.8, curve: Curves.easeOut),
      ),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.15),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _fadeSlideController,
        curve: const Interval(0.2, 0.9, curve: Curves.easeOutCubic),
      ),
    );

    _fadeSlideController.forward();

    _customBg = CustomColors.darkPalette['background']!;
    _customFg = CustomColors.darkPalette['foreground']!;
    _customBoardBg = CustomColors.darkPalette['boardBackground']!;
    _customText = CustomColors.darkPalette['text']!;
    _customSignature = CustomColors.darkPalette['signature']!;
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _fadeSlideController.dispose();
    super.dispose();
  }

  void _applyAndFinish() {
    final theme = ProviderScope.containerOf(context).read(themeController);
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

    theme.markOnboardingComplete();
    Navigator.pushReplacementNamed(context, '/HomeView');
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

  Color _getColorForIndex(int index) {
    switch (index) {
      case 0:
        return _customBg;
      case 1:
        return _customFg;
      case 2:
        return _customBoardBg;
      case 3:
        return _customText;
      case 4:
      default:
        return _customSignature;
    }
  }

  void _setColorForIndex(int index, Color newColor) {
    setState(() {
      switch (index) {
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
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);

    return Scaffold(
      backgroundColor: _currentDisplayBg,
      body: Stack(
        children: [
          //* Ambient glowing backdrop
          Positioned(
            top: -size.height * 0.2,
            right: -size.width * 0.15,
            child: AnimatedBuilder(
              animation: _pulseController,
              builder: (context, _) {
                final pulse = _pulseController.value;
                return Container(
                  width: size.width * 0.6,
                  height: size.width * 0.6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        _currentDisplaySignature.withValues(
                          alpha: 0.15 + pulse * 0.08,
                        ),
                        Colors.transparent,
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned(
            bottom: -size.height * 0.2,
            left: -size.width * 0.15,
            child: Container(
              width: size.width * 0.5,
              height: size.width * 0.5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    _currentDisplaySignature.withValues(alpha: 0.1),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          //* Main Screen View
          SafeArea(
            child:
                _currentPhase == 0
                    ? _buildWelcomePhase(context, size)
                    : _buildThemeSetupPhase(context, size),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // PHASE 0: WELCOME INTRO (ROWS & COLUMNS WITH HORIZONTAL CURSOR TYPEWRITER)
  // ===========================================================================
  Widget _buildWelcomePhase(BuildContext context, Size size) {
    final bool isWide = size.width >= 768 && size.height >= 500;

    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 28.0, vertical: 24.0),
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: SlideTransition(
            position: _slideAnimation,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isWide ? 1040 : 540),
              child:
                  isWide
                      ? _buildWideWelcomeLayout(context)
                      : _buildCompactWelcomeLayout(context),
            ),
          ),
        ),
      ),
    );
  }

  /// Wide layout using a balanced side-by-side Row
  Widget _buildWideWelcomeLayout(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Left Column: App Preview backdrop with the bigger Logo floating in front
        Expanded(
          flex: 5,
          child: Center(child: _buildWelcomeLogoWithBackdrop(isWide: true)),
        ),
        const SizedBox(width: 48),

        // Right Column: Title, Subtitle, Typewriter, CTA Button
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Badge
              Text(
                'WELCOME TO',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: _customSignature,
                  letterSpacing: 1,
                ),
              ),

              // Title
              Text(
                'Chou To Do',
                style: TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w800,
                  color: _currentDisplayText,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),

              // Subtitle
              Text(
                'Your spatial workspace to',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  color: _currentDisplayText.withValues(alpha: 0.7),
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 12),

              // Typewriter: No background, signature color, horizontal cursor
              _FeatureTypewriter(
                features: kOnboardingFeatures,
                color: _currentDisplaySignature,
                fontSize: 24,
                textAlign: TextAlign.start,
              ),

              const SizedBox(height: 36),

              // CTA Row
              Row(
                children: [
                  Flexible(child: _buildGetStartedButton(isCompact: false)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Compact layout for mobile screens using a centered Column
  Widget _buildCompactWelcomeLayout(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // App Preview backdrop with the bigger Logo floating in front
        _buildWelcomeLogoWithBackdrop(isWide: false),
        const SizedBox(height: 28),

        Text(
          'Chou To Do',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            color: _currentDisplayText,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),

        Text(
          'Your spatial workspace to',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: _currentDisplayText.withValues(alpha: 0.7),
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 12),

        // Typewriter: No background, signature color, horizontal cursor
        _FeatureTypewriter(
          features: kOnboardingFeatures,
          color: _currentDisplaySignature,
          fontSize: 20,
          textAlign: TextAlign.center,
        ),

        const SizedBox(height: 36),

        _buildGetStartedButton(isCompact: true),
      ],
    );
  }

  /// App Preview backdrop with the bigger Logo layered in front
  Widget _buildWelcomeLogoWithBackdrop({required bool isWide}) {
    final double backdropWidth = isWide ? 460 : 350;
    final double backdropHeight = isWide ? 290 : 220;
    final double logoSize = isWide ? 154 : 128;

    return ScaleTransition(
      scale: _logoScale,
      child: SizedBox(
        width: backdropWidth,
        height: backdropHeight,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            // 1. App Preview Card behind the logo
            Container(
              width: backdropWidth,
              height: backdropHeight,
              decoration: BoxDecoration(
                color: _currentDisplayFg,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: _currentDisplaySignature.withValues(alpha: 0.35),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: _currentDisplaySignature.withValues(alpha: 0.20),
                    blurRadius: 32,
                    offset: const Offset(0, 10),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.32),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Preview image
                    Image.asset(
                      'assets/images/home_view/app_preview.png',
                      package: CoreAssets.package,
                      fit: BoxFit.fill,
                    ),

                    // Atmospheric gradient overlay for contrast and theme blending
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            _currentDisplayBg.withValues(alpha: 0.30),
                            _currentDisplayBg.withValues(alpha: 0.70),
                          ],
                        ),
                      ),
                    ),

                    // Ambient glow in signature color
                    Center(
                      child: Container(
                        width: logoSize * 1.6,
                        height: logoSize * 1.6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              _currentDisplaySignature.withValues(alpha: 0.28),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 2. The prominent Logo floating in front (made bigger)
            Container(
              width: logoSize,
              height: logoSize,
              decoration: BoxDecoration(
                color: _currentDisplayFg,
                borderRadius: BorderRadius.circular(logoSize * 0.28),
                border: Border.all(
                  color: _currentDisplaySignature.withValues(alpha: 0.45),
                  width: 2.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: _currentDisplaySignature.withValues(alpha: 0.32),
                    blurRadius: 28,
                    offset: const Offset(0, 8),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.45),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              padding: EdgeInsets.all(logoSize * 0.15),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(logoSize * 0.16),
                child: Image.asset(
                  'assets/images/logo/logo_512x512.png',
                  package: CoreAssets.package,
                  fit: BoxFit.contain,
                  errorBuilder:
                      (context, error, stackTrace) => Icon(
                        Icons.dashboard_customize_rounded,
                        size: logoSize * 0.55,
                        color: _currentDisplaySignature,
                      ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGetStartedButton({required bool isCompact}) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: isCompact ? 320 : 240,
        minHeight: 52,
      ),
      child: SizedBox(
        width: isCompact ? double.infinity : null,
        height: 52,
        child: ElevatedButton(
          key: const Key('onboarding-get-started'),
          onPressed: () => setState(() => _currentPhase = 1),
          style: ElevatedButton.styleFrom(
            backgroundColor: _currentDisplaySignature,
            foregroundColor: _currentDisplayBg,
            elevation: 3,
            shadowColor: _currentDisplaySignature.withValues(alpha: 0.35),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  'Get Started',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              SizedBox(width: 8),
              Icon(Icons.arrow_forward_rounded, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // PHASE 1: THEME SETUP (LOCKED LIVE PREVIEW + IN-PLACE SECTION SWITCHER)
  // ===========================================================================
  Widget _buildThemeSetupPhase(BuildContext context, Size size) {
    return Column(
      children: [
        //* Top Nav Header
        _buildThemeTopBar(context),

        //* Body with STATIONARY LOCKED preview at top and isolated section switcher in a centered COLUMN
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20.0,
                  vertical: 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    //* The STATIONARY LOCKED Live Preview Mockup
                    _buildLivePreviewBox(
                      context,
                      highlightIndex:
                          _selectedMode == 'custom' ? _customColorStep : null,
                    ),
                    const SizedBox(height: 20),

                    //* The Controls Section (Mode cards, presets, and color picker)
                    _buildDynamicControlSection(context),
                  ],
                ),
              ),
            ),
          ),
        ),

        //* Bottom Navigation Buttons
        _buildBottomNavigationBar(context),
      ],
    );
  }

  Widget _buildThemeTopBar(BuildContext context) {
    final isCustom = _selectedMode == 'custom';
    final stepTitle =
        isCustom
            ? "Color ${_customColorStep + 1} of 5: ${_colorStepInfo[_customColorStep]['title']}"
            : "Theme Selection";

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: _currentDisplayFg.withValues(alpha: 0.4),
        border: Border(
          bottom: BorderSide(
            color: _currentDisplayText.withValues(alpha: 0.08),
          ),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () {
              if (isCustom && _customColorStep > 0) {
                setState(() => _customColorStep--);
              } else {
                setState(() => _currentPhase = 0);
              }
            },
            icon: Icon(
              Icons.arrow_back_rounded,
              color: _currentDisplayText,
              size: 20,
            ),
            tooltip: "Back",
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stepTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _currentDisplayText,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  isCustom
                      ? "Customize each layer with precise values or hex paste"
                      : "Step 2: Choose preset or design your 5 colors",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _currentDisplayText.withValues(alpha: 0.6),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _currentDisplaySignature.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              _selectedMode.toUpperCase(),
              style: TextStyle(
                color: _currentDisplaySignature,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The dynamic section that swaps/animates while preview stays stationary
  Widget _buildDynamicControlSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        //* 3 Mode Selector Cards (Dark, Light, Custom)
        Row(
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
            const SizedBox(width: 10),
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
            const SizedBox(width: 10),
            Expanded(
              child: _buildModeCard(
                modeKey: 'custom',
                title: "Custom",
                subtitle: "5-Step Wizard",
                icon: Icons.tune_rounded,
                isSpecial: true,
                palette: [_customBg, _customFg, _customSignature],
              ),
            ),
          ],
        ),

        //* Curated Presets Bar (Warm, Cold, Nature, Cyberpunk, Royal, Slate)
        if (_selectedMode == 'custom') ...[
          const SizedBox(height: 18),
          _buildPresetsRow(context),
          const SizedBox(height: 16),
          _buildStepNavigationTabs(context),
        ],

        const SizedBox(height: 18),

        //* In-Place Animated Switcher for the color editor
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) {
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.04, 0),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            );
          },
          child:
              _selectedMode == 'custom'
                  ? _buildCurrentColorStepCard(context, _customColorStep)
                  : _buildPresetInfoCard(context),
        ),
      ],
    );
  }

  Widget _buildPresetsRow(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _currentDisplayFg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _currentDisplayText.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                size: 16,
                color: _currentDisplaySignature,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  "Presets (Warm, Cold, Nature, Cyberpunk...)",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _currentDisplayText,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                "Tap to load",
                style: TextStyle(
                  color: _currentDisplayText.withValues(alpha: 0.5),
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
                    ? _currentDisplaySignature.withValues(alpha: 0.2)
                    : _currentDisplayBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color:
                  isMatching
                      ? _currentDisplaySignature
                      : _currentDisplayText.withValues(alpha: 0.15),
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
                      isMatching
                          ? _currentDisplaySignature
                          : _currentDisplayText,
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

  Widget _buildStepNavigationTabs(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (int i = 0; i < 5; i++) ...[
            _buildStepTab(i),
            if (i < 4) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildStepTab(int index) {
    final isSelected = _customColorStep == index;
    final color = _getColorForIndex(index);
    final label = _colorStepInfo[index]['title']!.split(' ').first;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => setState(() => _customColorStep = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color:
                isSelected
                    ? _currentDisplaySignature.withValues(alpha: 0.2)
                    : _currentDisplayFg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color:
                  isSelected
                      ? _currentDisplaySignature
                      : _currentDisplayText.withValues(alpha: 0.1),
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _currentDisplayText.withValues(alpha: 0.3),
                    width: 0.8,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                "${index + 1}. $label",
                style: TextStyle(
                  color:
                      isSelected
                          ? _currentDisplaySignature
                          : _currentDisplayText.withValues(alpha: 0.8),
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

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
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color:
                isSelected
                    ? _currentDisplayFg
                    : _currentDisplayFg.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color:
                  isSelected
                      ? _currentDisplaySignature
                      : (isSpecial
                          ? _currentDisplaySignature.withValues(alpha: 0.3)
                          : _currentDisplayText.withValues(alpha: 0.1)),
              width: isSelected ? 2 : 1,
            ),
            boxShadow:
                isSelected
                    ? [
                      BoxShadow(
                        color: _currentDisplaySignature.withValues(alpha: 0.15),
                        blurRadius: 14,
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
                    size: 18,
                    color:
                        isSelected
                            ? _currentDisplaySignature
                            : _currentDisplayText.withValues(alpha: 0.7),
                  ),
                  if (isSelected)
                    Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: _currentDisplaySignature,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: TextStyle(
                  color: _currentDisplayText,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  color: _currentDisplayText.withValues(alpha: 0.6),
                  fontSize: 10,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final c in palette)
                    Container(
                      margin: const EdgeInsets.only(right: 4),
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _currentDisplayText.withValues(alpha: 0.2),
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

  Widget _buildPresetInfoCard(BuildContext context) {
    final isDark = _selectedMode == 'dark';
    return Container(
      key: ValueKey("preset_$_selectedMode"),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _currentDisplayFg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _currentDisplayText.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isDark ? Icons.nights_stay_rounded : Icons.wb_sunny_rounded,
                color: _currentDisplaySignature,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isDark ? "Obsidian Dark Preset" : "Minimal Daylight Preset",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _currentDisplayText,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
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
              color: _currentDisplayText.withValues(alpha: 0.7),
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          _buildPresetColorRow(
            "Background",
            isDark
                ? CustomColors.darkPalette['background']!
                : CustomColors.lightPalette['background']!,
          ),
          _buildPresetColorRow(
            "Foreground",
            isDark
                ? CustomColors.darkPalette['foreground']!
                : CustomColors.lightPalette['foreground']!,
          ),
          _buildPresetColorRow(
            "Board Canvas",
            isDark
                ? CustomColors.darkPalette['boardBackground']!
                : CustomColors.lightPalette['boardBackground']!,
          ),
          _buildPresetColorRow(
            "Typography",
            isDark
                ? CustomColors.darkPalette['text']!
                : CustomColors.lightPalette['text']!,
          ),
          _buildPresetColorRow(
            "Signature Accent",
            isDark
                ? CustomColors.darkPalette['signature']!
                : CustomColors.lightPalette['signature']!,
          ),
        ],
      ),
    );
  }

  Widget _buildPresetColorRow(String label, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: _currentDisplayText.withValues(alpha: 0.2),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
              color: _currentDisplayText.withValues(alpha: 0.7),
              fontSize: 12,
            ),
          ),
          const Spacer(),
          Text(
            "#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}",
            style: TextStyle(
              color: _currentDisplayText.withValues(alpha: 0.5),
              fontSize: 11,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // THE SINGLE COLOR STEP CARD (WITH PRECISE PICKER & HEX INPUT)
  // ===========================================================================
  Widget _buildCurrentColorStepCard(BuildContext context, int stepIndex) {
    final info = _colorStepInfo[stepIndex];
    final activeColor = _getColorForIndex(stepIndex);

    return Container(
      key: ValueKey("color_step_$stepIndex"),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _currentDisplayFg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _currentDisplaySignature.withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          //* Step progress row
          Row(
            children: [
              Text(info['icon']!, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      info['title']!,
                      style: TextStyle(
                        color: _currentDisplayText,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      info['role']!,
                      style: TextStyle(
                        color: _currentDisplaySignature,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              //* Step Counter Pill
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _currentDisplaySignature.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  "${stepIndex + 1} / 5",
                  style: TextStyle(
                    color: _currentDisplaySignature,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            info['desc']!,
            style: TextStyle(
              color: _currentDisplayText.withValues(alpha: 0.7),
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),

          //* PRECISE COLOR PICKER (2D Saturation-Value Box + Hue Slider + Hex TextField with Paste + Swatches)
          PreciseColorPicker(
            color: activeColor,
            onColorChanged:
                (newColor) => _setColorForIndex(stepIndex, newColor),
            swatches: _curatedSwatches[stepIndex],
            textColor: _currentDisplayText,
            surfaceColor: _currentDisplayBg,
            signatureColor: _currentDisplaySignature,
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // THE LOCKED LIVE PREVIEW MOCKUP
  // ===========================================================================
  Widget _buildLivePreviewBox(BuildContext context, {int? highlightIndex}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _currentDisplayFg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _currentDisplaySignature.withValues(alpha: 0.35),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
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
              Expanded(
                child: Text(
                  "LIVE WORKSPACE PREVIEW",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _currentDisplaySignature,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              if (highlightIndex != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _currentDisplaySignature.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    "Layer ${highlightIndex + 1}",
                    style: TextStyle(
                      color: _currentDisplaySignature,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),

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
          const SizedBox(height: 12),

          //* Simulated Project Card
          Container(
            height: 165,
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
          const SizedBox(height: 12),

          //* Mini Color Chips
          Row(
            children: [
              Expanded(
                child: _buildMiniColorIndicator(
                  "Bg",
                  _currentDisplayBg,
                  highlightIndex == 0,
                ),
              ),
              Expanded(
                child: _buildMiniColorIndicator(
                  "Fg",
                  _currentDisplayFg,
                  highlightIndex == 1,
                ),
              ),
              Expanded(
                child: _buildMiniColorIndicator(
                  "Board",
                  _currentDisplayBoardBg,
                  highlightIndex == 2,
                ),
              ),
              Expanded(
                child: _buildMiniColorIndicator(
                  "Text",
                  _currentDisplayText,
                  highlightIndex == 3,
                ),
              ),
              Expanded(
                child: _buildMiniColorIndicator(
                  "Accent",
                  _currentDisplaySignature,
                  highlightIndex == 4,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMiniColorIndicator(String name, Color color, bool isFocused) {
    return Column(
      children: [
        Container(
          width: isFocused ? 22 : 18,
          height: isFocused ? 22 : 18,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color:
                  isFocused
                      ? _currentDisplaySignature
                      : _currentDisplayText.withValues(alpha: 0.25),
              width: isFocused ? 2.5 : 1,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            color:
                isFocused
                    ? _currentDisplaySignature
                    : _currentDisplayText.withValues(alpha: 0.6),
            fontSize: 10,
            fontWeight: isFocused ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // BOTTOM NAVIGATION BAR (PREVIOUS & NEXT)
  // ===========================================================================
  Widget _buildBottomNavigationBar(BuildContext context) {
    final isCustom = _selectedMode == 'custom';
    final isCompact = MediaQuery.sizeOf(context).width < 400;

    String leftLabel = "Previous";
    VoidCallback onLeft;

    if (isCustom && _customColorStep > 0) {
      onLeft = () => setState(() => _customColorStep--);
    } else {
      onLeft = () => setState(() => _currentPhase = 0);
    }

    String rightLabel;
    VoidCallback onRight;

    if (!isCustom) {
      rightLabel = isCompact ? "Launch" : "Launch Workspace 🚀";
      onRight = _applyAndFinish;
    } else if (_customColorStep < 4) {
      rightLabel = isCompact ? "Next →" : "Next Color →";
      onRight = () => setState(() => _customColorStep++);
    } else {
      rightLabel = isCompact ? "Launch" : "Launch Workspace 🚀";
      onRight = _applyAndFinish;
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 16 : 24,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: _currentDisplayFg,
        border: Border(
          top: BorderSide(color: _currentDisplayText.withValues(alpha: 0.08)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          OutlinedButton.icon(
            onPressed: onLeft,
            icon: Icon(
              Icons.arrow_back_rounded,
              color: _currentDisplayText,
              size: 16,
            ),
            label: Text(
              leftLabel,
              style: TextStyle(
                color: _currentDisplayText,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(
                color: _currentDisplayText.withValues(alpha: 0.2),
              ),
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 14 : 20,
                vertical: 12,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              key: const Key('onboarding-launch'),
              behavior: HitTestBehavior.opaque,
              onTap: onRight,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                alignment: Alignment.center,
                padding: EdgeInsets.symmetric(
                  horizontal: isCompact ? 16 : 26,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: _currentDisplaySignature,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: _currentDisplaySignature.withValues(alpha: 0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Text(
                  rightLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _currentDisplayBg,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TYPEWRITER ANIMATION WIDGET
// ============================================================================
// Displays text in the app signature color with NO background and a horizontal
// blinking cursor bar at the baseline.
// ============================================================================
class _FeatureTypewriter extends StatefulWidget {
  final List<String> features;
  final Color color;
  final double fontSize;
  final TextAlign textAlign;

  const _FeatureTypewriter({
    required this.features,
    required this.color,
    this.fontSize = 20,
    this.textAlign = TextAlign.center,
  });

  @override
  State<_FeatureTypewriter> createState() => _FeatureTypewriterState();
}

class _FeatureTypewriterState extends State<_FeatureTypewriter>
    with SingleTickerProviderStateMixin {
  int _featureIndex = 0;
  int _charIndex = 0;
  bool _isDeleting = false;
  Timer? _typingTimer;

  late AnimationController _cursorController;

  static const Duration _typingInterval = Duration(milliseconds: 50);
  static const Duration _deletingInterval = Duration(milliseconds: 22);
  static const Duration _pauseInterval = Duration(milliseconds: 2200);
  static const Duration _switchInterval = Duration(milliseconds: 320);

  @override
  void initState() {
    super.initState();
    _cursorController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..repeat(reverse: true);

    _scheduleNextTick(_switchInterval);
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    _cursorController.dispose();
    super.dispose();
  }

  void _scheduleNextTick(Duration delay) {
    _typingTimer?.cancel();
    _typingTimer = Timer(delay, _handleTick);
  }

  void _handleTick() {
    if (!mounted || widget.features.isEmpty) return;

    final currentPhrase =
        widget.features[_featureIndex % widget.features.length];

    if (!_isDeleting) {
      if (_charIndex < currentPhrase.length) {
        setState(() {
          _charIndex++;
        });
        _scheduleNextTick(_typingInterval);
      } else {
        // Full phrase typed. Pause before backspacing.
        _scheduleNextTick(_pauseInterval);
        _isDeleting = true;
      }
    } else {
      if (_charIndex > 0) {
        setState(() {
          _charIndex--;
        });
        _scheduleNextTick(_deletingInterval);
      } else {
        // Finished deleting. Advance to next phrase.
        _isDeleting = false;
        setState(() {
          _featureIndex = (_featureIndex + 1) % widget.features.length;
        });
        _scheduleNextTick(_switchInterval);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.features.isEmpty) return const SizedBox.shrink();

    final currentPhrase =
        widget.features[_featureIndex % widget.features.length];
    final displayedText = currentPhrase.substring(0, _charIndex);

    // Dynamic horizontal cursor width and thickness based on font size
    final double cursorWidth = widget.fontSize * 0.65;
    final double cursorHeight = (widget.fontSize * 0.14).clamp(2.5, 4.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
          widget.textAlign == TextAlign.start
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.center,
      children: [
        // Pure text with horizontal cursor, NO container background
        Container(
          constraints: BoxConstraints(minHeight: widget.fontSize * 1.5),
          alignment:
              widget.textAlign == TextAlign.start
                  ? Alignment.centerLeft
                  : Alignment.center,
          child: Text.rich(
            TextSpan(
              children: [
                // Typed feature string in signature color
                TextSpan(
                  text: displayedText,
                  style: TextStyle(
                    fontSize: widget.fontSize,
                    fontWeight: FontWeight.w700,
                    color: widget.color,
                    letterSpacing: 0.2,
                    height: 1.25,
                  ),
                ),
                // Horizontal blinking cursor placed precisely at the font baseline
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: AnimatedBuilder(
                    animation: _cursorController,
                    builder: (context, child) {
                      final isVisible = _cursorController.value > 0.45;
                      return Opacity(
                        opacity: isVisible ? 1.0 : 0.0,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 3.0),
                          child: Container(
                            width: cursorWidth,
                            height: cursorHeight,
                            decoration: BoxDecoration(
                              color: widget.color,
                              borderRadius: BorderRadius.circular(1.5),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            textAlign: widget.textAlign,
          ),
        ),

        const SizedBox(height: 12),

        // Indicator progress dots Row
        Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment:
              widget.textAlign == TextAlign.start
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.center,
          children: List.generate(widget.features.length, (index) {
            final isCurrent = index == (_featureIndex % widget.features.length);
            return AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              margin: const EdgeInsets.symmetric(horizontal: 2.5),
              width: isCurrent ? 18 : 6,
              height: 5,
              decoration: BoxDecoration(
                color:
                    isCurrent
                        ? widget.color
                        : widget.color.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(3),
              ),
            );
          }),
        ),
      ],
    );
  }
}
