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

import 'package:chou_to_do_core/model/board/board_calendar_model.dart';
import 'package:chou_to_do_core/model/board/board_color_model.dart';
import 'package:chou_to_do_core/model/board/board_embed_model.dart';
import 'package:chou_to_do_core/model/board/board_file_model.dart';
import 'package:chou_to_do_core/model/board/board_image_model.dart';
import 'package:chou_to_do_core/model/board/board_item_model.dart';
import 'package:chou_to_do_core/model/board/board_kanban_model.dart';
import 'package:chou_to_do_core/model/board/board_link_model.dart';
import 'package:chou_to_do_core/model/board/board_map_model.dart';
import 'package:chou_to_do_core/model/board/board_header_model.dart';
import 'package:chou_to_do_core/model/board/board_note_model.dart';
import 'package:chou_to_do_core/model/board/board_task_model.dart';
import 'package:chou_to_do_core/model/board/board_video_model.dart';
import 'package:chou_to_do_core/model/board/board_voice_model.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';

/// Zoomed-out schematic of board items for workspace cards.
class WorkspaceBoardPreview extends StatelessWidget {
  const WorkspaceBoardPreview({
    super.key,
    required this.items,
  });

  final List<BoardItemModel> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return ColoredBox(color: CustomColors.cardSurface);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return CustomPaint(
          size: Size(constraints.maxWidth, constraints.maxHeight),
          painter: _WorkspaceBoardPreviewPainter(
            items: items,
            background: CustomColors.cardSurface,
          ),
        );
      },
    );
  }
}

class _WorkspaceBoardPreviewPainter extends CustomPainter {
  _WorkspaceBoardPreviewPainter({
    required this.items,
    required this.background,
  });

  final List<BoardItemModel> items;
  final Color background;

  static Color _fillFor(BoardItemModel item) {
    return switch (item) {
      BoardColorModel color => color.color,
      BoardHeaderModel header =>
        (header.textColor ?? CustomColors.text).withValues(alpha: 0.55),
      BoardNoteModel _ => CustomColors.warning.withValues(alpha: 0.85),
      BoardTaskModel _ => CustomColors.signature.withValues(alpha: 0.75),
      BoardKanbanModel _ => CustomColors.green.withValues(alpha: 0.7),
      BoardLinkModel _ => CustomColors.textDimmed.withValues(alpha: 0.45),
      BoardCalendarModel _ => CustomColors.red.withValues(alpha: 0.55),
      BoardVoiceModel _ => CustomColors.textDimmed.withValues(alpha: 0.5),
      BoardImageModel _ => CustomColors.text.withValues(alpha: 0.25),
      BoardVideoModel _ => CustomColors.text.withValues(alpha: 0.35),
      BoardEmbedModel _ => CustomColors.signature.withValues(alpha: 0.4),
      BoardMapModel _ => CustomColors.green.withValues(alpha: 0.45),
      BoardFileModel _ => CustomColors.textDimmed.withValues(alpha: 0.4),
      _ => CustomColors.text.withValues(alpha: 0.2),
    };
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);

    const pad = 6.0;
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = double.negativeInfinity;
    var maxY = double.negativeInfinity;
    for (final item in items) {
      final left = item.position.dx;
      final top = item.position.dy;
      final right = left + item.size.width;
      final bottom = top + item.size.height;
      if (left < minX) minX = left;
      if (top < minY) minY = top;
      if (right > maxX) maxX = right;
      if (bottom > maxY) maxY = bottom;
    }

    final contentW = maxX - minX;
    final contentH = maxY - minY;
    if (contentW <= 0 || contentH <= 0) return;

    final innerW = size.width - pad * 2;
    final innerH = size.height - pad * 2;
    final scale = (innerW / contentW) < (innerH / contentH)
        ? innerW / contentW
        : innerH / contentH;

    final sorted = List<BoardItemModel>.from(items)
      ..sort((a, b) => a.zIndex.compareTo(b.zIndex));

    final paint = Paint()..style = PaintingStyle.fill;
    for (final item in sorted) {
      final dx = pad + (item.position.dx - minX) * scale;
      final dy = pad + (item.position.dy - minY) * scale;
      final w = item.size.width * scale;
      final h = item.size.height * scale;
      if (w < 1 || h < 1) continue;
      paint.color = _fillFor(item);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(dx, dy, w, h),
        const Radius.circular(2),
      );
      canvas.drawRRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WorkspaceBoardPreviewPainter oldDelegate) {
    return oldDelegate.items != items;
  }
}