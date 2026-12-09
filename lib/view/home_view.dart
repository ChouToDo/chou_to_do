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

import 'package:chou_to_do_core/controller/workspace_controller/controller_workspaces.dart'
    show ControllerWorkspaces, WorkspaceListEntry, WorkspaceSyncStatus;
import 'package:chou_to_do_core/model/workspace/workspace_member_model.dart';
import 'package:chou_to_do_core/widgets/app_bar/home_page_app_bar.dart';
import 'package:chou_to_do_core/widgets/app_shell_actions.dart';
import 'package:chou_to_do_core/widgets/project_widget.dart';
import 'package:flutter/material.dart';
import 'package:chou_to_do_core/controller/app_controllers.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/utils/custom_text_size.dart';
import 'package:chou_to_do_core/utils/responsive.dart';
import 'package:chou_to_do_core/widgets/busy_overlay.dart';
import 'package:chou_to_do_core/widgets/workspace_delete_dialog.dart';
import 'package:chou_to_do_core/widgets/workspace_rename_dialog.dart';

class HomeView extends ConsumerStatefulWidget {
  const HomeView({super.key});

  @override
  ConsumerState<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends ConsumerState<HomeView> {
  int _selectedTab = 0; // 0 = All, 1 = Favorite, 2 = Shared
  final TextEditingController _searchController = TextEditingController();
  String? _busyMessage;
  bool _openingWorkspace = false;
  WorkspaceSyncStatus? _visibleSyncNotice;
  int _lastSyncResultSeq = 0;
  Timer? _syncNoticeTimer;

  bool get _isBusy => _busyMessage != null || _openingWorkspace;

  void _showSyncNotice(WorkspaceSyncStatus status) {
    _syncNoticeTimer?.cancel();
    setState(() => _visibleSyncNotice = status);
    _syncNoticeTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() => _visibleSyncNotice = null);
    });
  }

  Future<T?> _runBusyAction<T>(
    String message,
    Future<T> Function() action,
  ) async {
    if (_isBusy) return null;
    setState(() => _busyMessage = message);
    try {
      return await action();
    } finally {
      if (mounted) {
        setState(() => _busyMessage = null);
      }
    }
  }

  Future<void> _createWorkspaceAndOpen() async {
    final workspace = await _runBusyAction(
      'Creating workspace…',
      () => ref.read(workspacesController).createWorkspace(),
    );
    if (workspace == null || !mounted) return;
    _openWorkspace(workspace.id);
  }

  void _openWorkspace(String workspaceId) {
    if (_isBusy) return;
    _openingWorkspace = true;
    unawaited(ref.read(workspacesController).markWorkspaceOpened(workspaceId));
    ref
        .read(navigatorController)
        .goToWhiteboardView(context, workspaceId: workspaceId)
        .then((_) {
          if (mounted) {
            setState(() => _openingWorkspace = false);
          } else {
            _openingWorkspace = false;
          }
          _refreshWorkspacesAfterBoard();
        });
  }

  Future<void> _refreshWorkspacesAfterBoard() async {
    if (!mounted) return;
    await ref.read(workspacesController).refresh();
  }

  Future<void> _toggleFavorite(String workspaceId, bool isFavorite) async {
    await _runBusyAction(
      isFavorite ? 'Removing from favorites…' : 'Adding to favorites…',
      () => ref
          .read(workspacesController)
          .setFavorite(workspaceId, !isFavorite),
    );
  }

  Future<void> _editWorkspace(
    String workspaceId,
    String currentTitle,
    String currentDescription,
  ) async {
    if (_isBusy) return;
    final next = await showWorkspaceRenameDialog(
      context,
      currentTitle: currentTitle,
      currentDescription: currentDescription,
    );
    if (next == null || !mounted) return;
    await _runBusyAction(
      'Updating workspace…',
      () => ref.read(workspacesController).editWorkspace(
            workspaceId,
            title: next.title,
            description: next.description,
          ),
    );
  }

  Future<void> _deleteWorkspace(String workspaceId, String title) async {
    if (_isBusy) return;
    final confirmed = await showWorkspaceDeleteDialog(
      context,
      workspaceTitle: title,
    );
    if (!confirmed || !mounted) return;
    await _runBusyAction(
      'Deleting workspace…',
      () => ref.read(workspacesController).deleteWorkspace(workspaceId),
    );
  }

  @override
  void dispose() {
    _syncNoticeTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  /// Breakpoint helpers based on width (works on all platforms).
  bool _isCompact(double width) => width < 600;
  bool _isMedium(double width) => width >= 600 && width < 1000;
  // bool _isExpanded(double width) => width >= 1000;

  @override
  Widget build(BuildContext context) {
    ref.listen<ControllerWorkspaces>(workspacesController, (_, next) {
      final seq = next.syncResultSeq;
      if (seq != _lastSyncResultSeq) {
        _lastSyncResultSeq = seq;
        if (next.syncStatus == WorkspaceSyncStatus.succeeded ||
            next.syncStatus == WorkspaceSyncStatus.failed) {
          _showSyncNotice(next.syncStatus);
        }
      }
    });
    final workspaces = ref.watch(workspacesController);
    final signedIn =
        (AppShellActions.maybeOf(context)?.isSignedIn ?? false) ||
        ref.watch(isSignedInProvider);
    final entries = workspaces.entries;
    final width = MediaQuery.of(context).size.width;
    final isMobile = Responsive.isMobile(context);
    final compact = _isCompact(width);

    final hPadding = compact ? 16.0 : width * 0.04;

    return BusyBlockingOverlay(
      busy: _busyMessage != null,
      message: _busyMessage,
      child: Scaffold(
        backgroundColor: CustomColors.background,
        appBar: const HomePageAppBar(),
        //* FAB for mobile — quick "New Workspace" access
        floatingActionButton:
            compact
                ? FloatingActionButton(
                  backgroundColor: CustomColors.signature,
                  onPressed: _isBusy ? null : _createWorkspaceAndOpen,
                  child: Icon(Icons.add, color: CustomColors.background),
                )
                : null,
        body: Stack(
          fit: StackFit.expand,
          children: [
            SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: hPadding,
                vertical: compact ? 14 : 20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  //* Header section
                  _buildHeaderSection(
                    context,
                    width,
                    compact,
                    entries.length,
                    signedIn,
                  ),
                  SizedBox(height: compact ? 12 : 16),
                  //* Tab bar + Search row
                  _buildTabAndSearchRow(context, width, compact),
                  SizedBox(height: compact ? 16 : 24),
                  //* Board cards grid
                  _buildBoardGrid(
                    context,
                    width,
                    compact,
                    isMobile,
                    entries,
                    signedIn,
                    workspaces.isLoading,
                  ),
                ],
              ),
            ),
            if ((workspaces.isLoading && entries.isNotEmpty) ||
                _visibleSyncNotice != null)
              Positioned(
                right: compact ? 16 : 24,
                bottom: compact ? 88 : 20,
                child: SafeArea(
                  child: IgnorePointer(
                    child: _buildSyncOverlayPill(
                      context,
                      syncing: workspaces.isLoading && entries.isNotEmpty,
                      notice: _visibleSyncNotice,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSyncOverlayPill(
    BuildContext context, {
    required bool syncing,
    required WorkspaceSyncStatus? notice,
  }) {
    final isFailed = !syncing && notice == WorkspaceSyncStatus.failed;
    final isSuccess = !syncing && notice == WorkspaceSyncStatus.succeeded;
    final borderColor = isFailed
        ? CustomColors.red.withValues(alpha: 0.45)
        : (isSuccess
            ? CustomColors.green.withValues(alpha: 0.45)
            : CustomColors.signature.withValues(alpha: 0.25));
    final label = syncing
        ? 'Syncing workspaces…'
        : (isFailed ? 'Failed to sync workspaces' : 'Workspaces synced');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: CustomColors.foreground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (syncing)
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: CustomColors.signature,
              ),
            )
          else
            Icon(
              isFailed
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_outline_rounded,
              size: 16,
              color: isFailed ? CustomColors.red : CustomColors.green,
            ),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: CustomColors.text,
              fontSize: CustomTextSize.size12(context: context),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderSection(
    BuildContext context,
    double width,
    bool compact,
    int workspaceCount,
    bool signedIn,
  ) {
    final showInvites = signedIn && workspaceJoinInviteHook != null;
    if (compact) {
      //* Mobile: stack title and buttons vertically
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTitleBlock(context, workspaceCount),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _buildNewBoardButton(context),
              if (showInvites) _buildJoinInviteButton(context),
            ],
          ),
        ],
      );
    }

    //* Desktop/tablet: title left, buttons right
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _buildTitleBlock(context, workspaceCount)),
        if (showInvites) ...[
          _buildJoinInviteButton(context),
          const SizedBox(width: 10),
        ],
        _buildNewBoardButton(context),
      ],
    );
  }

  Widget _buildJoinInviteButton(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          final hook = workspaceJoinInviteHook;
          if (hook != null) {
            unawaited(hook(context));
          }
        },
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: CustomColors.foreground,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: CustomColors.signature.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.mail_outline_rounded,
                color: CustomColors.signature,
                size: 18,
              ),
              const SizedBox(width: 6),
              Text(
                "Invitations",
                style: TextStyle(
                  color: CustomColors.text,
                  fontSize: CustomTextSize.size13(context: context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTitleBlock(BuildContext context, int workspaceCount) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 6,
          children: [
            Text(
              "Workspaces",
              style: TextStyle(
                color: CustomColors.text,
                fontSize: CustomTextSize.size24(context: context),
                fontWeight: FontWeight.w700,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: CustomColors.text.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                "$workspaceCount workspaces",
                style: TextStyle(
                  color: CustomColors.textDimmed,
                  fontSize: CustomTextSize.size12(context: context),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildNewBoardButton(BuildContext context) {
    final disabled = _isBusy;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: disabled ? null : _createWorkspaceAndOpen,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: disabled ? 0.6 : 1.0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: CustomColors.signature,
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: CustomColors.signature.withValues(alpha: 0.3),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add, color: CustomColors.background, size: 18),
                const SizedBox(width: 6),
                Text(
                  "New Workspace",
                  style: TextStyle(
                    color: CustomColors.background,
                    fontSize: CustomTextSize.size13(context: context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabAndSearchRow(
    BuildContext context,
    double width,
    bool compact,
  ) {
    final tabBar = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: CustomColors.text.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildTabButton(context: context, label: "All Workspaces", index: 0),
          _buildTabButton(
            context: context,
            label: "Favorite",
            index: 1,
            icon: Icons.star_outline,
          ),
          _buildTabButton(
            context: context,
            label: "Shared",
            index: 2,
            icon: Icons.group_outlined,
          ),
        ],
      ),
    );

    final searchField = SizedBox(
      width: compact ? double.infinity : (width < 1000 ? 200 : width * 0.2),
      height: 40,
      child: TextField(
        controller: _searchController,
        onChanged: (_) => setState(() {}),
        style: TextStyle(
          color: CustomColors.text,
          fontSize: CustomTextSize.size13(context: context),
        ),
        decoration: InputDecoration(
          hintText: "Search workspaces...",
          hintStyle: TextStyle(
            color: CustomColors.textDimmed,
            fontSize: CustomTextSize.size13(context: context),
          ),
          prefixIcon: Icon(
            Icons.search,
            color: CustomColors.textDimmed,
            size: 18,
          ),
          filled: true,
          fillColor: CustomColors.text.withValues(alpha: 0.06),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 0,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: CustomColors.text.withValues(alpha: 0.08),
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: CustomColors.text.withValues(alpha: 0.08),
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: CustomColors.signature.withValues(alpha: 0.5),
            ),
          ),
        ),
      ),
    );

    if (compact) {
      //* Mobile: stack tabs and search vertically
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [tabBar, const SizedBox(height: 12), searchField],
      );
    }

    //* Desktop/tablet: tabs left, search right
    return Row(
      children: [
        Flexible(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: tabBar,
          ),
        ),
        const SizedBox(width: 12),
        searchField,
      ],
    );
  }

  Widget _buildTabButton({
    required BuildContext context,
    required String label,
    required int index,
    IconData? icon,
  }) {
    final isSelected = _selectedTab == index;
    return GestureDetector(
      key: Key('home-tab-$index'),
      onTap: () => setState(() => _selectedTab = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        decoration: BoxDecoration(
          color:
              isSelected
                  ? CustomColors.signature.withValues(alpha: 0.15)
                  : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border:
              isSelected
                  ? Border.all(
                    color: CustomColors.signature.withValues(alpha: 0.3),
                  )
                  : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                color:
                    isSelected
                        ? CustomColors.signature
                        : CustomColors.textDimmed,
                size: 14,
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                color:
                    isSelected
                        ? CustomColors.signature
                        : CustomColors.textDimmed,
                fontSize: CustomTextSize.size12(context: context),
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBoardGrid(
    BuildContext context,
    double width,
    bool compact,
    bool isMobile,
    List<WorkspaceListEntry> entries,
    bool signedIn,
    bool isLoadingWorkspaces,
  ) {
    if (isLoadingWorkspaces && entries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 64),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            decoration: BoxDecoration(
              color: CustomColors.foreground,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: CustomColors.text.withValues(alpha: 0.08),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 30,
                  height: 30,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.8,
                    color: CustomColors.signature,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Loading workspaces…',
                  style: TextStyle(
                    color: CustomColors.text,
                    fontSize: CustomTextSize.size14(context: context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final query = _searchController.text.trim().toLowerCase();
    var sortedEntries = List<WorkspaceListEntry>.from(entries);
    sortedEntries.sort((a, b) {
      final fav = (b.preferences.isFavorite ? 1 : 0) -
          (a.preferences.isFavorite ? 1 : 0);
      if (fav != 0) return fav;
      final au = a.workspace.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bu = b.workspace.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bu.compareTo(au);
    });
    var cards = sortedEntries.map((e) => e.toProjectModel()).toList();
    if (query.isNotEmpty) {
      cards = cards
          .where(
            (b) =>
                b.title.toLowerCase().contains(query) ||
                b.description.toLowerCase().contains(query),
          )
          .toList();
    }
    final filteredBoards = switch (_selectedTab) {
      1 => cards.where((b) => b.isFavorite).toList(),
      2 => cards.where((b) => b.tagLabel == 'Shared').toList(),
      _ => cards,
    };

    // Responsive column count + aspect ratio
    int crossAxisCount;
    double childAspectRatio;
    double crossAxisSpacing;
    double mainAxisSpacing;

    if (compact) {
      // Phone portrait
      crossAxisCount = 1;
      childAspectRatio = 1.3;
      crossAxisSpacing = 0;
      mainAxisSpacing = 14;
    } else if (_isMedium(width)) {
      // Tablet / small desktop
      crossAxisCount = 2;
      childAspectRatio = 1.05;
      crossAxisSpacing = 16;
      mainAxisSpacing = 16;
    } else {
      // Large desktop / web
      crossAxisCount = 3;
      childAspectRatio = 1.15;
      crossAxisSpacing = width * 0.018;
      mainAxisSpacing = 20;
    }

    final itemCount = filteredBoards.length + 1; // +1 for Create Blank Board
    final entriesById = {
      for (final entry in entries) entry.workspace.id: entry,
    };
    final currentUid = ref.read(workspacesController).currentUserId;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: crossAxisSpacing,
        mainAxisSpacing: mainAxisSpacing,
        childAspectRatio: childAspectRatio,
      ),
      itemCount: itemCount,
      itemBuilder: (context, index) {
        if (index < filteredBoards.length) {
          final project = filteredBoards[index];
          final entry = entriesById[project.uid];
          final selfRole = entry?.memberSummaries
              .where((m) => m.uid == currentUid)
              .map((m) => m.role)
              .firstOrNull;
          final isViewer = selfRole == WorkspaceMemberRole.viewer ||
              (selfRole == null &&
                  entry != null &&
                  currentUid != null &&
                  entry.workspace.ownerId.isNotEmpty &&
                  entry.workspace.ownerId != currentUid &&
                  entry.workspace.memberIds.length > 1);
          return ProjectWidget(
            projectModel: project,
            onTap: () => _openWorkspace(project.uid),
            onFavoriteTap: () => _toggleFavorite(project.uid, project.isFavorite),
            onRename: isViewer
                ? null
                : () => _editWorkspace(
                      project.uid,
                      project.title,
                      project.description,
                    ),
            onDelete: isViewer
                ? null
                : () => _deleteWorkspace(project.uid, project.title),
            onShare: (!signedIn || workspaceShareSheetHook == null)
                ? null
                : () => unawaited(
                      workspaceShareSheetHook!(context, project.uid),
                    ),
          );
        } else {
          return CreateBoardCard(
            onTap: _isBusy ? null : _createWorkspaceAndOpen,
            isLoading: _busyMessage == 'Creating workspace…',
          );
        }
      },
    );
  }
}
