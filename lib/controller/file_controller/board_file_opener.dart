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
import 'package:open_filex/open_filex.dart';

import 'package:chou_to_do_core/widgets/board_widgets/board_file_preview_dialog.dart';

class BoardFileOpener {
  BoardFileOpener._();

  static Future<void> openExternally(
    BuildContext context, {
    required String path,
  }) async {
    final result = await OpenFilex.open(path);
    if (!context.mounted) return;
    if (result.type != ResultType.done) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.message.isNotEmpty
                ? result.message
                : 'Could not open file',
          ),
        ),
      );
    }
  }

  static Future<void> openBoardFile(
    BuildContext context, {
    required String path,
    required String fileName,
  }) async {
    await showBoardFilePreviewDialog(
      context,
      path: path,
      fileName: fileName,
    );
  }
}
