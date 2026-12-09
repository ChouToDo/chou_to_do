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

import 'package:chou_to_do_core/model/project_model/project_model.dart';
import 'package:flutter/material.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/utils/custom_text_size.dart';
import 'package:chou_to_do_core/widgets/workspace_board_preview.dart';

class ProjectWidget extends StatefulWidget {
  final ProjectModel projectModel;
  final VoidCallback? onTap;
  final VoidCallback? onFavoriteTap;
  final VoidCallback? onRename;
  final VoidCallback? onDelete;
  final VoidCallback? onShare;

  const ProjectWidget({
    super.key,
    required this.projectModel,
    this.onTap,
    this.onFavoriteTap,
    this.onRename,
    this.onDelete,
    this.onShare,
  });

  @override
  State<ProjectWidget> createState() => _ProjectWidgetState();
}

class _ProjectWidgetState extends State<ProjectWidget>
    with SingleTickerProviderStateMixin {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = constraints.maxWidth;
        final cardHeight =
            constraints.hasBoundedHeight
                ? constraints.maxHeight
                : cardWidth * 0.85;
        final previewHeight = cardHeight * 0.45;
        final contentHeight = cardHeight * 0.55;
        final borderRadius = (cardWidth * 0.045).clamp(10.0, 16.0);

        return MouseRegion(
          onEnter: (_) => setState(() => _isHovered = true),
          onExit: (_) => setState(() => _isHovered = false),
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                color: CustomColors.foreground,
                borderRadius: BorderRadius.circular(borderRadius),
                border: Border.all(
                  color:
                      _isHovered
                          ? CustomColors.signature.withValues(alpha: 0.4)
                          : CustomColors.text.withValues(alpha: 0.08),
                  width: 1,
                ),
                boxShadow:
                    _isHovered
                        ? [
                          BoxShadow(
                            color: CustomColors.signature.withValues(
                              alpha: 0.08,
                            ),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          ),
                        ]
                        : [],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  //* Preview area — takes ~45% of card
                  Expanded(
                    flex: 45,
                    child: _buildPreviewArea(context, cardWidth, previewHeight),
                  ),
                  //* Card content — takes ~55% of card
                  Expanded(
                    flex: 55,
                    child: _buildCardContent(context, cardWidth, contentHeight),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPreviewArea(
    BuildContext context,
    double cardWidth,
    double previewHeight,
  ) {
    final tagPadH = (cardWidth * 0.025).clamp(6.0, 10.0);
    final tagPadV = (previewHeight * 0.035).clamp(3.0, 6.0);
    final tagDotSize = (cardWidth * 0.02).clamp(5.0, 8.0);
    final starSize = CustomTextSize.size20(context: context);
    final starPadTop = (previewHeight * 0.08).clamp(8.0, 14.0);
    final starPadRight = (cardWidth * 0.035).clamp(8.0, 14.0);
    final tagPadTop = (previewHeight * 0.08).clamp(8.0, 14.0);
    final tagPadLeft = (cardWidth * 0.035).clamp(8.0, 14.0);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(color: CustomColors.cardSurface),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.projectModel.previewImageBytes != null)
            Image.memory(
              widget.projectModel.previewImageBytes!,
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
            )
          else
            WorkspaceBoardPreview(items: widget.projectModel.previewItems),
          //* Tag
          Positioned(
            top: tagPadTop,
            left: tagPadLeft,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: tagPadH,
                vertical: tagPadV,
              ),
              decoration: BoxDecoration(
                color: widget.projectModel.tagColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(
                  (cardWidth * 0.015).clamp(3.0, 6.0),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: tagDotSize,
                    height: tagDotSize,
                    decoration: BoxDecoration(
                      color: widget.projectModel.tagColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  SizedBox(width: (cardWidth * 0.018).clamp(4.0, 8.0)),
                  Text(
                    widget.projectModel.tagLabel,
                    style: TextStyle(
                      color: widget.projectModel.tagColor,
                      fontSize: CustomTextSize.size12(context: context),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
          //* Favorite star + rename
          Positioned(
            top: starPadTop,
            right: starPadRight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.topRight,
              child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.onDelete != null)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onDelete,
                    child: Icon(
                      Icons.delete_outline,
                      color: CustomColors.red.withValues(alpha: 0.75),
                      size: starSize * 0.9,
                    ),
                  ),
                if (widget.onDelete != null)
                  SizedBox(width: (cardWidth * 0.02).clamp(4.0, 10.0)),
                if (widget.onRename != null)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onRename,
                    child: Icon(
                      Icons.drive_file_rename_outline,
                      color: CustomColors.text.withValues(alpha: 0.42),
                      size: starSize * 0.9,
                    ),
                  ),
                if (widget.onRename != null)
                  SizedBox(width: (cardWidth * 0.02).clamp(4.0, 10.0)),
                if (widget.onShare != null)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onShare,
                    child: Icon(
                      Icons.group_outlined,
                      color: CustomColors.text.withValues(alpha: 0.42),
                      size: starSize * 0.9,
                    ),
                  ),
                if (widget.onShare != null)
                  SizedBox(width: (cardWidth * 0.02).clamp(4.0, 10.0)),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onFavoriteTap,
                  child: Icon(
                    widget.projectModel.isFavorite
                        ? Icons.star
                        : Icons.star_border,
                    color:
                        widget.projectModel.isFavorite
                            ? CustomColors.warning
                            : CustomColors.text.withValues(alpha: 0.3),
                    size: starSize,
                  ),
                ),
              ],
            ),
            ),
          ),
          //* Preview content (centered icon+label chip)
          if (widget.projectModel.previewLabel != null)
            Center(
              child: Container(
                margin: EdgeInsets.symmetric(horizontal: cardWidth * 0.05),
                padding: EdgeInsets.symmetric(
                  horizontal: (cardWidth * 0.04).clamp(8.0, 16.0),
                  vertical: (previewHeight * 0.06).clamp(5.0, 10.0),
                ),
                decoration: BoxDecoration(
                  color: CustomColors.background.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(
                    (cardWidth * 0.025).clamp(6.0, 10.0),
                  ),
                  border: Border.all(
                    color: CustomColors.text.withValues(alpha: 0.1),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.projectModel.previewIcon != null) ...[
                      Icon(
                        widget.projectModel.previewIcon,
                        color: CustomColors.text.withValues(alpha: 0.7),
                        size: (cardWidth * 0.05).clamp(14.0, 18.0),
                      ),
                      SizedBox(width: (cardWidth * 0.02).clamp(4.0, 8.0)),
                    ],
                    Flexible(
                      child: Text(
                        widget.projectModel.previewLabel!,
                        style: TextStyle(
                          color: CustomColors.text.withValues(alpha: 0.7),
                          fontSize: CustomTextSize.size12(context: context),
                          fontWeight: FontWeight.w500,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCardContent(
    BuildContext context,
    double cardWidth,
    double contentHeight,
  ) {
    final hPad = (cardWidth * 0.045).clamp(10.0, 18.0);
    final topPad = (contentHeight * 0.06).clamp(6.0, 12.0);
    final btmPad = (contentHeight * 0.08).clamp(8.0, 14.0);

    final avatarSize = (contentHeight * 0.2).clamp(20.0, 26.0);
    final avatarOverlap = avatarSize * 0.58;
    final avatarCount = widget.projectModel.avatarColors.length;

    return Padding(
      padding: EdgeInsets.fromLTRB(hPad, topPad, hPad, btmPad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          //* Category + Task Count row
          Row(
            children: [
              Flexible(
                child: Text(
                  widget.projectModel.category,
                  style: TextStyle(
                    color: CustomColors.textDimmed,
                    fontSize: CustomTextSize.size12(context: context),
                    fontWeight: FontWeight.w400,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(width: (cardWidth * 0.025).clamp(4.0, 8.0)),
              Text(
                "${widget.projectModel.taskCount} tasks",
                style: TextStyle(
                  color: CustomColors.textDimmed,
                  fontSize: CustomTextSize.size12(context: context),
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
          SizedBox(height: (contentHeight * 0.035).clamp(3.0, 7.0)),
          //* Title
          Flexible(
            child: Text(
              widget.projectModel.title,
              style: TextStyle(
                color: CustomColors.text,
                fontSize: CustomTextSize.size15(context: context),
                fontWeight: FontWeight.w600,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(height: (contentHeight * 0.025).clamp(2.0, 5.0)),
          if (widget.projectModel.description.isNotEmpty)
            Text(
              widget.projectModel.description,
              style: TextStyle(
                color: CustomColors.textDimmed,
                fontSize: CustomTextSize.size12(context: context),
                fontWeight: FontWeight.w400,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          const Spacer(),
          //* Bottom row: avatars + edited time
          Row(
            children: [
              //* Avatar stack
              if (avatarCount > 0)
                SizedBox(
                  height: avatarSize,
                  width: (avatarCount - 1) * avatarOverlap + avatarSize,
                  child: Stack(
                    children: [
                      for (int i = 0; i < avatarCount; i++)
                        Positioned(
                          left: i * avatarOverlap,
                          child: Container(
                            width: avatarSize,
                            height: avatarSize,
                            decoration: BoxDecoration(
                              color: widget.projectModel.avatarColors[i],
                              shape: BoxShape.circle,
                              image: i < widget.projectModel.avatarPhotoUrls.length &&
                                      widget.projectModel.avatarPhotoUrls[i]
                                          .isNotEmpty
                                  ? DecorationImage(
                                      image: NetworkImage(
                                        widget.projectModel.avatarPhotoUrls[i],
                                      ),
                                      fit: BoxFit.cover,
                                    )
                                  : null,
                              border: Border.all(
                                color: CustomColors.foreground,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              const Spacer(),
              Text(
                widget.projectModel.editedAgo,
                style: TextStyle(
                  color: CustomColors.textDimmed,
                  fontSize: CustomTextSize.size12(context: context),
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Create workspace" card shown at the end of the home grid.
class CreateBoardCard extends StatefulWidget {
  final VoidCallback? onTap;
  final bool isLoading;

  const CreateBoardCard({
    super.key,
    this.onTap,
    this.isLoading = false,
  });

  @override
  State<CreateBoardCard> createState() => _CreateBoardCardState();
}

class _CreateBoardCardState extends State<CreateBoardCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = constraints.maxWidth;
        final cardHeight =
            constraints.hasBoundedHeight
                ? constraints.maxHeight
                : cardWidth * 0.85;
        final borderRadius = (cardWidth * 0.045).clamp(10.0, 16.0);
        final circleSize = (cardWidth * 0.16).clamp(36.0, 52.0);
        final addIconSize = (circleSize * 0.5).clamp(18.0, 26.0);
        final hPadding = (cardWidth * 0.08).clamp(14.0, 28.0);

        return MouseRegion(
          onEnter: (_) => setState(() => _isHovered = true),
          onExit: (_) => setState(() => _isHovered = false),
          cursor: (widget.onTap == null || widget.isLoading)
              ? SystemMouseCursors.basic
              : SystemMouseCursors.click,
          child: GestureDetector(
            onTap: widget.isLoading ? null : widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                color: CustomColors.foreground.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(borderRadius),
                border: Border.all(
                  color:
                      _isHovered
                          ? CustomColors.signature.withValues(alpha: 0.4)
                          : CustomColors.text.withValues(alpha: 0.1),
                  width: 1,
                  strokeAlign: BorderSide.strokeAlignInside,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: circleSize,
                    height: circleSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: CustomColors.text.withValues(alpha: 0.06),
                      border: Border.all(
                        color: CustomColors.text.withValues(alpha: 0.12),
                      ),
                    ),
                    child: widget.isLoading
                        ? Padding(
                            padding: EdgeInsets.all(circleSize * 0.28),
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: CustomColors.signature,
                            ),
                          )
                        : Icon(
                            Icons.add,
                            color: CustomColors.text.withValues(alpha: 0.5),
                            size: addIconSize,
                          ),
                  ),
                  SizedBox(height: (cardHeight * 0.05).clamp(8.0, 16.0)),
                  Text(
                    widget.isLoading ? "Creating workspace…" : "New Workspace",
                    style: TextStyle(
                      color: CustomColors.text,
                      fontSize: CustomTextSize.size14(context: context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: (cardHeight * 0.025).clamp(4.0, 8.0)),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: hPadding),
                    child: Text(
                      "Start with an infinite spatial grid and drawing tools.",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: CustomColors.textDimmed,
                        fontSize: CustomTextSize.size12(context: context),
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
