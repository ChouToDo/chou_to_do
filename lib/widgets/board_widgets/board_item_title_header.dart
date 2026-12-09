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

/// Grip + editable title used by media widgets (image, video, file, embed).
class BoardItemTitleHeader extends StatelessWidget {
  const BoardItemTitleHeader({
    super.key,
    required this.title,
    required this.editing,
    required this.controller,
    required this.focusNode,
    required this.fontSize,
    required this.tapRegionGroupId,
    required this.onTap,
    required this.onStopEdit,
  });

  final String title;
  final bool editing;
  final TextEditingController controller;
  final FocusNode focusNode;
  final double fontSize;
  final Object tapRegionGroupId;
  final VoidCallback onTap;
  final VoidCallback onStopEdit;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      color: CustomColors.text,
    );
    final hintStyle = style.copyWith(color: CustomColors.textDimmed);
    final empty = title.trim().isEmpty;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Row(
        children: [
          Icon(
            Icons.drag_indicator,
            size: fontSize * 1.08,
            color: CustomColors.textDimmed.withValues(alpha: 0.72),
          ),
          SizedBox(width: fontSize * 0.25),
          Expanded(
            child: editing
                ? TextField(
                    controller: controller,
                    focusNode: focusNode,
                    groupId: tapRegionGroupId,
                    maxLines: 1,
                    style: style,
                    decoration: InputDecoration(
                      isCollapsed: true,
                      isDense: true,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                      hintText: 'Title',
                      hintStyle: hintStyle,
                    ),
                    onSubmitted: (_) => onStopEdit(),
                    onTapOutside: (_) => onStopEdit(),
                  )
                : Text(
                    empty ? 'Title' : title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: empty ? hintStyle : style,
                  ),
          ),
        ],
      ),
    );
  }
}
