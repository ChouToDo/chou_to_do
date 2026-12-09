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

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:chou_to_do_core/controller/app_controllers.dart';
import 'package:chou_to_do_core/repository/workspace_cloud_checkpoint.dart';
import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:chou_to_do_core/controller/workspace_controller/controller_workspaces.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_model.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/app_shell_actions.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_canvas.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_connection_toolbar.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_header_toolbar.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_debug_drawer.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_sort_button.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_widget_bar.dart';
import 'package:chou_to_do_core/utils/workspace_thumbnail_capture.dart';
import 'package:chou_to_do_core/widgets/busy_overlay.dart';
import 'package:chou_to_do_core/widgets/offline_status_chip.dart';
import 'package:chou_to_do_core/widgets/workspace_rename_dialog.dart';

class WhiteboardView extends ConsumerStatefulWidget {
  const WhiteboardView({super.key});

  @override
  ConsumerState<WhiteboardView> createState() => _WhiteboardViewState();
}

class _WhiteboardViewState extends ConsumerState<WhiteboardView>
    with WidgetsBindingObserver {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final GlobalKey _canvasKey = GlobalKey();
  final GlobalKey _previewCaptureKey = GlobalKey();
  final GlobalKey _deleteBinKey = GlobalKey();
  final BoardFpsMonitor _fps = BoardFpsMonitor();
  bool _deleteBinHighlighted = false;
  int _deleteBinSwallowPulse = 0;
  bool _workspaceLoaded = false;
  bool _loadingWorkspace = false;
  String? _busyMessage;
  bool _assistantOpen = false;
  bool _teamChatOpen = false;
  ControllerBoard? _boardController;
  Timer? _previewCaptureTimer;
  static const _previewCaptureDebounce = Duration(seconds: 4);
  bool _boardPreviewListenerAttached = false;

  bool _hitDeleteBin(Offset global) {
    final box = _deleteBinKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return false;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    return rect.contains(global);
  }

  void _setDeleteBinHighlight(bool value) {
    if (_deleteBinHighlighted == value) return;
    setState(() => _deleteBinHighlighted = value);
  }

  void _onItemDeleted() {
    setState(() {
      _deleteBinHighlighted = false;
      _deleteBinSwallowPulse++;
    });
  }

  void _dropPaletteItem({
    required BuildContext context,
    required Size viewport,
    required Offset globalPointer,
    required Size worldSize,
    required void Function(Offset screenTopLeft) add,
  }) {
    final box = _canvasKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final local = box.globalToLocal(globalPointer);
    if (!(Offset.zero & box.size).contains(local)) return;
    if (!BoardWidgetBar.usesBottomLayout(context) &&
        local.dx < BoardWidgetBar.width) {
      return;
    }
    if (BoardWidgetBar.usesBottomLayout(context)) {
      final paletteTop =
          box.size.height - BoardWidgetBar.canvasInsetBottom(context);
      if (local.dy >= paletteTop) return;
    }

    final scale = ref.read(boardController).camera.scale;
    final screenSize = Size(worldSize.width * scale, worldSize.height * scale);
    add(local - Offset(screenSize.width / 2, screenSize.height / 2));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final isWidgetTest = WidgetsBinding.instance.runtimeType
        .toString()
        .contains('TestWidgets');
    if (kDebugMode && !isWidgetTest) {
      _fps.start();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_workspaceLoaded) return;
    _workspaceLoaded = true;
    _boardController = ref.read(boardController);
    final workspaceId = ModalRoute.of(context)?.settings.arguments as String?;
    if (workspaceId != null) {
      _loadingWorkspace = true;
      unawaited(
        _boardController!
            .loadWorkspace(workspaceId: workspaceId)
            .whenComplete(() {
          if (mounted) {
            setState(() => _loadingWorkspace = false);
          }
        }),
      );
    }
    ref.read(boardController).attachVoiceAudioService(
          ref.read(voiceAudioServiceProvider),
        );
    ref.read(boardController).attachImageAssetService(
          ref.read(imageAssetServiceProvider),
        );
    ref.read(boardController).attachVideoAssetService(
          ref.read(videoAssetServiceProvider),
        );
    ref.read(boardController).attachFileAssetService(
          ref.read(fileAssetServiceProvider),
        );
    if (!_boardPreviewListenerAttached) {
      _boardPreviewListenerAttached = true;
      ref.read(boardController).addListener(_scheduleWorkspacePreviewCapture);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      final board = ref.read(boardController);
      if (board.workspaceId != null) {
        board.persistNow();
        unawaited(flushWorkspaceCloudCheckpoint(injectedWorkspaceRepository));
        if (!_isWidgetTest && board.isOnWorkspaceRoot) {
          unawaited(_saveWorkspacePreview());
        }
      }
    }
  }

  void _scheduleWorkspacePreviewCapture() {
    if (_isWidgetTest) return;
    final board = _boardController;
    if (board == null || !board.isOnWorkspaceRoot) return;
    _previewCaptureTimer?.cancel();
    _previewCaptureTimer = Timer(_previewCaptureDebounce, () {
      unawaited(_saveWorkspacePreview());
    });
  }

  Future<void> _runBusyAction(
    String message,
    Future<void> Function() action,
  ) async {
    if (_busyMessage != null) return;
    setState(() => _busyMessage = message);
    try {
      await action();
    } finally {
      if (mounted) {
        setState(() => _busyMessage = null);
      }
    }
  }

  Future<void> _saveWorkspacePreview({bool showSnackBar = false}) async {
    final board = _boardController;
    if (board == null) return;
    final saved = await captureAndSaveWorkspaceThumbnail(
      boundaryKey: _previewCaptureKey,
      board: board,
    );
    if (!mounted) return;
    if (showSnackBar && saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Workspace preview image saved',
            style: TextStyle(color: CustomColors.text),
          ),
          backgroundColor: CustomColors.foreground,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  bool get _isWidgetTest =>
      WidgetsBinding.instance.runtimeType.toString().contains('TestWidgets');

  void _closeBoardAssistant() {
    if (!_assistantOpen) return;
    setState(() => _assistantOpen = false);
  }

  void _closeTeamChat() {
    if (!_teamChatOpen) return;
    setState(() => _teamChatOpen = false);
  }

  bool _closeOpenSidePanel() {
    if (_teamChatOpen) {
      _closeTeamChat();
      return true;
    }
    if (_assistantOpen) {
      _closeBoardAssistant();
      return true;
    }
    return false;
  }

  Future<void> _onBoardOverlayBack(BuildContext context) async {
    if (_closeOpenSidePanel()) return;
    final controller = ref.read(boardController);
    if (controller.canPopBoard) {
      controller.popBoard();
      return;
    }
    if (!_isWidgetTest && controller.isOnWorkspaceRoot) {
      await _saveWorkspacePreview();
    }
    if (context.mounted) {
      Navigator.of(context).maybePop();
    }
  }

  void _onShareWorkspace(BuildContext context) {
    final id = ref.read(boardController).workspaceId;
    if (id == null) return;
    unawaited(workspaceShareSheetHook!(context, id));
  }

  void _toggleBoardAssistant() {
    setState(() {
      _assistantOpen = !_assistantOpen;
      if (_assistantOpen) _teamChatOpen = false;
    });
  }

  void _toggleTeamChat() {
    setState(() {
      _teamChatOpen = !_teamChatOpen;
      if (_teamChatOpen) _assistantOpen = false;
    });
  }

  List<Widget> _boardOverlayRowChildren({
    required BuildContext context,
    required bool compact,
    required bool canEdit,
    required bool showWorkspaceActions,
    required bool signedIn,
    required bool showAssistant,
    required bool showTeamChat,
  }) {
    final fitPage = () => ref.read(boardController).fitPage();
    final organize = () => ref.read(boardController).organizeBoard();
    final showShare =
        signedIn && showWorkspaceActions && workspaceShareSheetHook != null;

    if (compact) {
      return [
        _OverlayButton(
          tooltip: 'Back',
          icon: Icons.arrow_back,
          onPressed: () => unawaited(_onBoardOverlayBack(context)),
        ),
        const SizedBox(width: 6),
        const Expanded(child: _BoardPathBar()),
        const SizedBox(width: 6),
        const OfflineStatusChip(),
        const SizedBox(width: 6),
        _BoardOverlayActionsMenu(
          canEdit: canEdit,
          showWorkspaceActions: showWorkspaceActions,
          showShare: showShare,
          showAssistant: showAssistant,
          assistantOpen: _assistantOpen,
          showTeamChat: showTeamChat,
          teamChatOpen: _teamChatOpen,
          onFitPage: fitPage,
          onOrganize: organize,
          onSavePreview: () => unawaited(
            _runBusyAction(
              'Saving workspace preview…',
              () => _saveWorkspacePreview(showSnackBar: true),
            ),
          ),
          onShareWorkspace: () => _onShareWorkspace(context),
          onToggleAssistant: _toggleBoardAssistant,
          onToggleTeamChat: _toggleTeamChat,
        ),
      ];
    }

    return [
      _OverlayButton(
        tooltip: 'Back',
        icon: Icons.arrow_back,
        onPressed: () => unawaited(_onBoardOverlayBack(context)),
      ),
      const SizedBox(width: 6),
      _OverlayButton(
        tooltip: 'Find widgets',
        icon: Icons.fit_screen,
        onPressed: fitPage,
      ),
      if (canEdit) ...[
        const SizedBox(width: 6),
        _OverlayButton(
          key: const Key('board-organize'),
          tooltip: 'Organize',
          icon: Icons.auto_fix_high,
          onPressed: organize,
        ),
      ],
      if (showWorkspaceActions) ...[
        const SizedBox(width: 6),
        _OverlayButton(
          tooltip: 'Save workspace preview image',
          icon: Icons.photo_camera_outlined,
          onPressed: () => unawaited(
            _runBusyAction(
              'Saving workspace preview…',
              () => _saveWorkspacePreview(showSnackBar: true),
            ),
          ),
        ),
        if (showShare) ...[
          const SizedBox(width: 6),
          _OverlayButton(
            tooltip: 'Share workspace',
            icon: Icons.group_outlined,
            onPressed: () => _onShareWorkspace(context),
          ),
        ],
      ],
      const SizedBox(width: 8),
      const OfflineStatusChip(),
      const SizedBox(width: 8),
      const Expanded(child: _BoardPathBar()),
      if (showTeamChat) ...[
        const SizedBox(width: 8),
        _OverlayButton(
          key: const Key('board-team-chat-toggle'),
          tooltip: 'Team chat',
          icon: Icons.chat_outlined,
          highlighted: _teamChatOpen,
          onPressed: _toggleTeamChat,
        ),
      ],
      if (showAssistant) ...[
        const SizedBox(width: 8),
        _OverlayButton(
          key: const Key('board-assistant-toggle'),
          tooltip: 'Board assistant',
          icon: Icons.auto_awesome,
          highlighted: _assistantOpen,
          onPressed: _toggleBoardAssistant,
        ),
      ],
    ];
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _previewCaptureTimer?.cancel();
    if (_boardPreviewListenerAttached) {
      _boardController?.removeListener(_scheduleWorkspacePreviewCapture);
    }
    final board = _boardController;
    if (board != null && board.workspaceId != null) {
      unawaited(board.persistNow());
      unawaited(flushWorkspaceCloudCheckpoint(injectedWorkspaceRepository));
    }
    _fps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(themeController);
    final padding = MediaQuery.paddingOf(context);

    final shell = AppShellActions.maybeOf(context);
    final signedIn =
        (shell?.isSignedIn ?? false) || ref.watch(isSignedInProvider);
    final assistantBuilder = shell?.boardAssistantBuilder;
    final teamChatBuilder = shell?.teamChatBuilder;
    final canEdit = ref.watch(
      boardController.select((board) => board.canEditWorkspaceContent),
    );
    final showAssistant = assistantBuilder != null && canEdit;
    final hasWorkspace = ref.watch(
      boardController.select((board) => board.workspaceId != null),
    );
    final showTeamChat = signedIn && teamChatBuilder != null && hasWorkspace;
    final showWorkspaceActions = ref.watch(
      boardController.select(
        (board) => board.isOnWorkspaceRoot && board.workspaceId != null,
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(constraints.maxWidth, constraints.maxHeight);
        final insetH = viewport.width * 0.03;
        final insetV = viewport.height * 0.02;
        final fabRight = viewport.width * 0.04;
        final bottomBar = BoardWidgetBar.usesBottomLayout(context);
        final paletteBottom = BoardWidgetBar.canvasInsetBottom(context);
        final fabBottom =
            bottomBar ? paletteBottom + insetV : padding.bottom + insetV;
        final panelWidth = viewport.width < 520
            ? (viewport.width -
                    BoardWidgetBar.canvasInsetStart(context) -
                    insetH * 2)
                .clamp(240.0, 360.0)
                .toDouble()
            : 360.0;
        final panelBlocksBack = (showAssistant && _assistantOpen) ||
            (showTeamChat && _teamChatOpen);
        return PopScope(
          canPop: !panelBlocksBack && !_loadingWorkspace && _busyMessage == null,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop || !panelBlocksBack || _loadingWorkspace || _busyMessage != null) {
              return;
            }
            _closeOpenSidePanel();
          },
          child: BusyBlockingOverlay(
            busy: _loadingWorkspace || _busyMessage != null,
            message: _busyMessage ?? 'Loading workspace…',
            child: Scaffold(
          key: _scaffoldKey,
          backgroundColor: CustomColors.boardBackground,
          resizeToAvoidBottomInset: false,
          endDrawerEnableOpenDragGesture: false,
          endDrawer: kDebugMode
              ? BoardDebugDrawer(
                  viewport: viewport,
                  fps: _fps,
                )
              : null,
          body: Stack(
            fit: StackFit.expand,
            children: [
              BoardCanvas(
                key: _canvasKey,
                previewCaptureKey: _previewCaptureKey,
                hitDeleteBin: _hitDeleteBin,
                onDeleteBinHover: _setDeleteBinHighlight,
                onItemDeleted: _onItemDeleted,
              ),
              BoardConnectionToolbar(
                viewport: viewport,
                safePadding: padding,
              ),
              BoardHeaderToolbar(
                viewport: viewport,
                safePadding: padding,
              ),
              BoardSortButton(
                viewport: viewport,
                safePadding: padding,
              ),
              Positioned(
                left: 0,
                top: bottomBar ? null : 0,
                right: bottomBar ? 0 : null,
                bottom: 0,
                child: ref.watch(
                      boardController.select((b) => b.canEditWorkspaceContent),
                    )
                    ? BoardWidgetBar(
                  viewport: viewport,
                  deleteBinKey: _deleteBinKey,
                  deleteBinHighlighted: _deleteBinHighlighted,
                  deleteBinSwallowPulse: _deleteBinSwallowPulse,
                  onDeleteSelected: () {
                    final board = ref.read(boardController);
                    if (board.selectedItemIds.isEmpty) return;
                    board.deleteSelection();
                    _onItemDeleted();
                  },
                  cameraScale: () => ref.read(boardController).camera.scale,
                  onAddNote: () => ref.read(boardController).addNote(viewport),
                  onAddHeader: () =>
                      ref.read(boardController).addHeader(viewport),
                  onAddTask: () => ref.read(boardController).addTask(viewport),
                  onAddKanban: () =>
                      ref.read(boardController).addKanban(viewport),
                  onAddBoard: () => ref.read(boardController).addBoard(viewport),
                  onAddColor: () => ref.read(boardController).addColor(viewport),
                  onAddCalendar: () =>
                      ref.read(boardController).addCalendar(viewport),
                  onAddVoice: () => ref.read(boardController).addVoice(viewport),
                  onAddImage: () => ref.read(boardController).addImage(viewport),
                  onAddVideo: () => ref.read(boardController).addVideo(viewport),
                  onAddEmbed: () => ref.read(boardController).addEmbed(viewport),
                  onAddMap: () => ref.read(boardController).addMap(viewport),
                  onAddFile: () => ref.read(boardController).addFile(viewport),
                  onDropNote: (global) => _dropPaletteItem(
                    context: context,
                    viewport: viewport,
                    globalPointer: global,
                    worldSize: Size(
                      BoardGeometryModel.noteWidthFor(viewport),
                      BoardGeometryModel.noteHeightFor(viewport),
                    ),
                    add: (screenTopLeft) => ref
                        .read(boardController)
                        .addNote(viewport, screenTopLeft: screenTopLeft),
                  ),
                  onDropHeader: (global) => _dropPaletteItem(
                    context: context,
                    viewport: viewport,
                    globalPointer: global,
                    worldSize: BoardGeometryModel.headerItemSizeFor(viewport),
                    add: (screenTopLeft) => ref
                        .read(boardController)
                        .addHeader(viewport, screenTopLeft: screenTopLeft),
                  ),
                  onDropTask: (global) => _dropPaletteItem(
                    context: context,
                    viewport: viewport,
                    globalPointer: global,
                    worldSize: BoardGeometryModel.taskItemSizeFor(viewport),
                    add: (screenTopLeft) => ref
                        .read(boardController)
                        .addTask(viewport, screenTopLeft: screenTopLeft),
                  ),
                  onDropKanban: (global) => _dropPaletteItem(
                    context: context,
                    viewport: viewport,
                    globalPointer: global,
                    worldSize: BoardGeometryModel.kanbanItemSizeFor(viewport),
                    add: (screenTopLeft) => ref
                        .read(boardController)
                        .addKanban(viewport, screenTopLeft: screenTopLeft),
                  ),
                  onDropBoard: (global) => _dropPaletteItem(
                    context: context,
                    viewport: viewport,
                    globalPointer: global,
                    worldSize: BoardGeometryModel.boardItemSizeFor(viewport),
                    add: (screenTopLeft) => ref
                        .read(boardController)
                        .addBoard(viewport, screenTopLeft: screenTopLeft),
                  ),
                  onDropColor: (global) => _dropPaletteItem(
                    context: context,
                    viewport: viewport,
                    globalPointer: global,
                    worldSize: BoardGeometryModel.colorItemSizeFor(viewport),
                    add: (screenTopLeft) => ref
                        .read(boardController)
                        .addColor(viewport, screenTopLeft: screenTopLeft),
                  ),
                  onDropCalendar: (global) => _dropPaletteItem(
                    context: context,
                    viewport: viewport,
                    globalPointer: global,
                    worldSize:
                        BoardGeometryModel.calendarItemSizeFor(viewport),
                    add: (screenTopLeft) => ref
                        .read(boardController)
                        .addCalendar(viewport, screenTopLeft: screenTopLeft),
                  ),
                  onDropVoice: (global) => _dropPaletteItem(
                    context: context,
                    viewport: viewport,
                    globalPointer: global,
                    worldSize: BoardGeometryModel.voiceItemSizeFor(viewport),
                    add: (screenTopLeft) => ref
                        .read(boardController)
                        .addVoice(viewport, screenTopLeft: screenTopLeft),
                  ),
                  onDropImage: (global) => _dropPaletteItem(
                    context: context,
                    viewport: viewport,
                    globalPointer: global,
                    worldSize: BoardGeometryModel.imageItemSizeFor(viewport),
                    add: (screenTopLeft) => ref
                        .read(boardController)
                        .addImage(viewport, screenTopLeft: screenTopLeft),
                  ),
                  onDropVideo: (global) => _dropPaletteItem(
                    context: context,
                    viewport: viewport,
                    globalPointer: global,
                    worldSize: BoardGeometryModel.imageItemSizeFor(viewport),
                    add: (screenTopLeft) => ref
                        .read(boardController)
                        .addVideo(viewport, screenTopLeft: screenTopLeft),
                  ),
                  onDropEmbed: (global) => _dropPaletteItem(
                    context: context,
                    viewport: viewport,
                    globalPointer: global,
                    worldSize: BoardGeometryModel.embedItemSizeFor(viewport),
                    add: (screenTopLeft) => ref
                        .read(boardController)
                        .addEmbed(viewport, screenTopLeft: screenTopLeft),
                  ),
                  onDropMap: (global) => _dropPaletteItem(
                    context: context,
                    viewport: viewport,
                    globalPointer: global,
                    worldSize: BoardGeometryModel.embedItemSizeFor(viewport),
                    add: (screenTopLeft) => ref
                        .read(boardController)
                        .addMap(viewport, screenTopLeft: screenTopLeft),
                  ),
                  onDropFile: (global) => _dropPaletteItem(
                    context: context,
                    viewport: viewport,
                    globalPointer: global,
                    worldSize: BoardGeometryModel.fileItemSizeFor(viewport),
                    add: (screenTopLeft) => ref
                        .read(boardController)
                        .addFile(viewport, screenTopLeft: screenTopLeft),
                  ),
                )
                    : const SizedBox.shrink(),
              ),
              Positioned(
                left: BoardWidgetBar.overlayInsetStart(context),
                top: padding.top + insetV,
                right: insetH,
                child: Row(
                  children: _boardOverlayRowChildren(
                    context: context,
                    compact: bottomBar,
                    canEdit: canEdit,
                    showWorkspaceActions: showWorkspaceActions,
                    signedIn: signedIn,
                    showAssistant: showAssistant,
                    showTeamChat: showTeamChat,
                  ),
                ),
              ),
              if (showAssistant && _assistantOpen && assistantBuilder != null)
                Positioned(
                  key: const Key('board-assistant-panel'),
                  top: padding.top + insetV + 56,
                  right: insetH,
                  bottom: fabBottom,
                  width: panelWidth,
                  child: assistantBuilder(context),
                ),
              if (showTeamChat && _teamChatOpen && teamChatBuilder != null)
                Positioned(
                  key: const Key('board-team-chat-panel'),
                  top: padding.top + insetV + 56,
                  right: insetH,
                  bottom: fabBottom,
                  width: panelWidth,
                  child: teamChatBuilder(context),
                ),
              // if (kDebugMode)
              //   Positioned(
              //     right: fabRight,
              //     top: padding.top + insetV + 56,
              //     child: BoardFpsChip(fps: _fps),
              //   ),
              // if (kDebugMode)
              //   Positioned(
              //     right: fabRight,
              //     bottom: fabBottom,
              //     child: FloatingActionButton(
              //       heroTag: 'debug-tools',
              //       tooltip: 'Debug tools',
              //       backgroundColor: const Color(0xFFE8A317),
              //       onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
              //       child: const Icon(Icons.bolt),
              //     ),
              //   ),
            ],
          ),
        ),
        ),
        );
      },
    );
  }
}

class _BoardPathBar extends ConsumerWidget {
  const _BoardPathBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(themeController);
    final board = ref.watch(boardController);
    final path = board.boardPath;
    final canRenameWorkspace =
        board.canEditWorkspaceContent &&
        board.workspaceId != null &&
        board.isOnWorkspaceRoot &&
        !board.canPopBoard;
    return Material(
      key: const Key('board-path'),
      color: CustomColors.foreground,
      elevation: 3,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < path.length; i++) ...[
                if (i > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      '/',
                      style: TextStyle(
                        color: CustomColors.textDimmed,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                _PathSegmentLabel(
                  segment: path[i],
                  isCurrent: i == path.length - 1,
                  onSelect: (id) =>
                      ref.read(boardController).openBoardInPath(id),
                  onRename: canRenameWorkspace && i == path.length - 1
                      ? () async {
                          final current = path[i].title.isEmpty
                              ? 'New Board'
                              : path[i].title;
                          final workspaceId = board.workspaceId;
                          WorkspaceListEntry? entry;
                          if (workspaceId != null) {
                            for (final e
                                in ref.read(workspacesController).entries) {
                              if (e.workspace.id == workspaceId) {
                                entry = e;
                                break;
                              }
                            }
                          }
                          final next = await showWorkspaceRenameDialog(
                            context,
                            currentTitle: current,
                            currentDescription:
                                entry?.workspace.description ?? '',
                          );
                          if (next == null || !context.mounted) return;
                          final state = context
                              .findAncestorStateOfType<_WhiteboardViewState>();
                          await state?._runBusyAction(
                            'Updating workspace…',
                            () async {
                              if (workspaceId != null) {
                                await ref
                                    .read(workspacesController)
                                    .editWorkspace(
                                      workspaceId,
                                      title: next.title,
                                      description: next.description,
                                    );
                              }
                              if (!context.mounted) return;
                              await ref
                                  .read(boardController)
                                  .renameWorkspaceTitle(next.title);
                            },
                          );
                        }
                      : null,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PathSegmentLabel extends StatelessWidget {
  const _PathSegmentLabel({
    required this.segment,
    required this.isCurrent,
    required this.onSelect,
    this.onRename,
  });

  final BoardPathSegment segment;
  final bool isCurrent;
  final ValueChanged<String> onSelect;
  final VoidCallback? onRename;

  @override
  Widget build(BuildContext context) {
    final title = segment.title.isEmpty ? 'New Board' : segment.title;
    return InkWell(
      key: ValueKey('board-path-${segment.id}'),
      onTap: isCurrent
          ? onRename
          : () => onSelect(segment.id),
      onDoubleTap: onRename,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: TextStyle(
                color: isCurrent ? CustomColors.text : CustomColors.signature,
                fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
            if (onRename != null) ...[
              const SizedBox(width: 4),
              Icon(
                Icons.edit_outlined,
                size: 14,
                color: CustomColors.textDimmed,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum _BoardOverlayMenuAction {
  fitPage,
  organize,
  savePreview,
  shareWorkspace,
  teamChat,
  boardAssistant,
}

class _BoardOverlayActionsMenu extends StatelessWidget {
  const _BoardOverlayActionsMenu({
    required this.canEdit,
    required this.showWorkspaceActions,
    required this.showShare,
    required this.showAssistant,
    required this.assistantOpen,
    required this.showTeamChat,
    required this.teamChatOpen,
    required this.onFitPage,
    required this.onOrganize,
    required this.onSavePreview,
    required this.onShareWorkspace,
    required this.onToggleAssistant,
    required this.onToggleTeamChat,
  });

  final bool canEdit;
  final bool showWorkspaceActions;
  final bool showShare;
  final bool showAssistant;
  final bool assistantOpen;
  final bool showTeamChat;
  final bool teamChatOpen;
  final VoidCallback onFitPage;
  final VoidCallback onOrganize;
  final VoidCallback onSavePreview;
  final VoidCallback onShareWorkspace;
  final VoidCallback onToggleAssistant;
  final VoidCallback onToggleTeamChat;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CustomColors.foreground,
      elevation: 3,
      shadowColor: Colors.black26,
      shape: const CircleBorder(),
      child: PopupMenuButton<_BoardOverlayMenuAction>(
        key: const Key('board-overlay-actions-menu'),
        tooltip: 'Board actions',
        icon: Icon(Icons.more_vert, color: CustomColors.text),
        color: CustomColors.cardSurface,
        onSelected: (action) {
          switch (action) {
            case _BoardOverlayMenuAction.fitPage:
              onFitPage();
            case _BoardOverlayMenuAction.organize:
              onOrganize();
            case _BoardOverlayMenuAction.savePreview:
              onSavePreview();
            case _BoardOverlayMenuAction.shareWorkspace:
              onShareWorkspace();
            case _BoardOverlayMenuAction.teamChat:
              onToggleTeamChat();
            case _BoardOverlayMenuAction.boardAssistant:
              onToggleAssistant();
          }
        },
        itemBuilder: (context) => [
          PopupMenuItem(
            value: _BoardOverlayMenuAction.fitPage,
            child: _BoardOverlayMenuRow(
              icon: Icons.fit_screen,
              label: 'Find widgets',
            ),
          ),
          if (canEdit)
            PopupMenuItem(
              key: const Key('board-organize'),
              value: _BoardOverlayMenuAction.organize,
              child: _BoardOverlayMenuRow(
                icon: Icons.auto_fix_high,
                label: 'Organize',
              ),
            ),
          if (showWorkspaceActions)
            PopupMenuItem(
              value: _BoardOverlayMenuAction.savePreview,
              child: _BoardOverlayMenuRow(
                icon: Icons.photo_camera_outlined,
                label: 'Save workspace preview',
              ),
            ),
          if (showShare)
            PopupMenuItem(
              value: _BoardOverlayMenuAction.shareWorkspace,
              child: _BoardOverlayMenuRow(
                icon: Icons.group_outlined,
                label: 'Share workspace',
              ),
            ),
          if (showTeamChat)
            PopupMenuItem(
              key: const Key('board-team-chat-toggle'),
              value: _BoardOverlayMenuAction.teamChat,
              child: _BoardOverlayMenuRow(
                icon: Icons.chat_outlined,
                label: 'Team chat',
                highlighted: teamChatOpen,
                trailing: teamChatOpen
                    ? Icon(Icons.check, color: CustomColors.signature, size: 20)
                    : null,
              ),
            ),
          if (showAssistant)
            PopupMenuItem(
              key: const Key('board-assistant-toggle'),
              value: _BoardOverlayMenuAction.boardAssistant,
              child: _BoardOverlayMenuRow(
                icon: Icons.auto_awesome,
                label: 'Board assistant',
                highlighted: assistantOpen,
                trailing: assistantOpen
                    ? Icon(Icons.check, color: CustomColors.signature, size: 20)
                    : null,
              ),
            ),
        ],
      ),
    );
  }
}

class _BoardOverlayMenuRow extends StatelessWidget {
  const _BoardOverlayMenuRow({
    required this.icon,
    required this.label,
    this.highlighted = false,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final bool highlighted;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final accent = highlighted ? CustomColors.signature : CustomColors.text;
    return Row(
      children: [
        Icon(icon, color: accent, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: CustomColors.text,
              fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _OverlayButton extends StatelessWidget {
  const _OverlayButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.highlighted = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: highlighted ? CustomColors.signature : CustomColors.foreground,
      elevation: 3,
      shadowColor: Colors.black26,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        icon: Icon(
          icon,
          color: highlighted ? CustomColors.background : CustomColors.text,
        ),
        onPressed: onPressed,
      ),
    );
  }
}
