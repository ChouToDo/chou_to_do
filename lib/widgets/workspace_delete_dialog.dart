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

import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_dialog_theme.dart';

/// Returns true if the user confirmed deletion after the cooldown.
Future<bool> showWorkspaceDeleteDialog(
  BuildContext context, {
  required String workspaceTitle,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _WorkspaceDeleteDialog(workspaceTitle: workspaceTitle),
  );
  return result == true;
}

class _WorkspaceDeleteDialog extends StatefulWidget {
  const _WorkspaceDeleteDialog({required this.workspaceTitle});

  final String workspaceTitle;

  @override
  State<_WorkspaceDeleteDialog> createState() => _WorkspaceDeleteDialogState();
}

class _WorkspaceDeleteDialogState extends State<_WorkspaceDeleteDialog> {
  static const _cooldownSeconds = 5;
  int _secondsLeft = _cooldownSeconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        timer.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft -= 1);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canDelete = _secondsLeft == 0;
    final theme = Theme.of(context);

    return Theme(
      data: boardDialogTheme(theme),
      child: AlertDialog(
        backgroundColor: CustomColors.foreground,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'Delete workspace?',
          style: TextStyle(color: CustomColors.text),
        ),
        content: Text(
          '“${widget.workspaceTitle}” and all of its boards will be removed. '
          'This cannot be undone.',
          style: TextStyle(color: CustomColors.textDimmed),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed:
                canDelete ? () => Navigator.of(context).pop(true) : null,
            style: FilledButton.styleFrom(
              backgroundColor: CustomColors.red,
              disabledBackgroundColor: CustomColors.red.withValues(alpha: 0.35),
              foregroundColor: CustomColors.background,
            ),
            child: Text(
              canDelete ? 'Delete' : 'Delete ($_secondsLeft)',
            ),
          ),
        ],
      ),
    );
  }
}