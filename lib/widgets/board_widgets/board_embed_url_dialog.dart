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
import 'package:chou_to_do_core/utils/embed_url_helper.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_dialog_theme.dart';

/// Dialog to enter or edit an embed URL.
Future<String?> showBoardEmbedUrlDialog(
  BuildContext context, {
  String initialUrl = '',
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _BoardEmbedUrlDialog(initialUrl: initialUrl),
  );
}

class _BoardEmbedUrlDialog extends StatefulWidget {
  const _BoardEmbedUrlDialog({required this.initialUrl});

  final String initialUrl;

  @override
  State<_BoardEmbedUrlDialog> createState() => _BoardEmbedUrlDialogState();
}

class _BoardEmbedUrlDialogState extends State<_BoardEmbedUrlDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialUrl);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final normalized = normalizeEmbedUrl(_controller.text);
    if (normalized == null) {
      setState(() => _error = 'Enter a valid http or https link');
      return;
    }
    Navigator.of(context).pop(normalized);
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: boardDialogTheme(Theme.of(context)),
      child: AlertDialog(
        backgroundColor: CustomColors.foreground,
        surfaceTintColor: Colors.transparent,
        title: Text('Website link', style: TextStyle(color: CustomColors.text)),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.url,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          hintText: 'https://example.com',
          errorText: _error,
        ),
        onSubmitted: (_) => _submit(),
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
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
