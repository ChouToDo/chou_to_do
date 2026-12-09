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

import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_dialog_theme.dart';

class WorkspaceEditResult {
  const WorkspaceEditResult({
    required this.title,
    required this.description,
  });

  final String title;
  final String description;
}

/// Edit workspace title and description; returns null if cancelled.
Future<WorkspaceEditResult?> showWorkspaceRenameDialog(
  BuildContext context, {
  required String currentTitle,
  String currentDescription = '',
}) {
  return showDialog<WorkspaceEditResult>(
    context: context,
    builder: (context) => _WorkspaceRenameDialog(
      currentTitle: currentTitle,
      currentDescription: currentDescription,
    ),
  );
}

class _WorkspaceRenameDialog extends StatefulWidget {
  const _WorkspaceRenameDialog({
    required this.currentTitle,
    required this.currentDescription,
  });

  final String currentTitle;
  final String currentDescription;

  @override
  State<_WorkspaceRenameDialog> createState() => _WorkspaceRenameDialogState();
}

class _WorkspaceRenameDialogState extends State<_WorkspaceRenameDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.currentTitle);
    _descriptionController =
        TextEditingController(text: widget.currentDescription);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _titleController.text.trim();
    if (trimmed.isEmpty) return;
    Navigator.of(context).pop(
      WorkspaceEditResult(
        title: trimmed,
        description: _descriptionController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: boardDialogTheme(Theme.of(context)),
      child: AlertDialog(
        backgroundColor: CustomColors.foreground,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'Edit workspace',
          style: TextStyle(color: CustomColors.text),
        ),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _titleController,
                autofocus: true,
                maxLength: 80,
                style: TextStyle(color: CustomColors.text),
                decoration: const InputDecoration(
                  labelText: 'Name',
                ),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _descriptionController,
                maxLength: 280,
                maxLines: 3,
                minLines: 2,
                style: TextStyle(color: CustomColors.text),
                decoration: const InputDecoration(
                  labelText: 'Description',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _submit,
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
