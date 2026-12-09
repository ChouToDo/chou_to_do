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

/// Camera and grid math for the whiteboard.
///
/// Screen position is `world * scale + pan`. [pan] is where the world origin
/// sits on screen. Pan is clamped to the board page.
class BoardGeometryModel {
  const BoardGeometryModel({required this.pan, required this.scale});

  static const double minScale = 0.05;
  static const double maxScale = 2.5;

  /// Reference viewport (800×600) used to derive percentage fractions.
  static const Size referenceViewport = Size(800, 600);

  static double gridFor(Size viewport) =>
      (viewport.width * 0.025).roundToDouble();

  static double noteWidthFor(Size viewport) => viewport.width * 0.30;

  static double noteHeightFor(Size viewport) =>
      viewport.height * (160 / referenceViewport.height);

  static const String headerPlaceholder = 'Heading';

  /// Milanote-style heading: a bit more than double the note body size.
  static double get headerFontSize => fit(itemTextFontSize * 2.45, 28, 42);

  static const double headerContentPadding = 14;

  static TextStyle headerTextStyleFor(Size viewport) => TextStyle(
        fontSize: headerFontSize,
        height: 1.12,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
      );

  /// World size that hugs heading text (placeholder when empty).
  static Size headerFittedSize(
    String text, {
    required Size viewport,
    bool isEditing = false,
  }) {
    final pad = headerContentPadding;
    final vPad = pad * 0.65;
    final chromeW = pad * 2;
    final chromeH = vPad * 2;
    final style = headerTextStyleFor(viewport);
    final source = text.isEmpty ? headerPlaceholder : text;
    final typingPad = isEditing ? headerFontSize * 0.2 : 0.0;
    const slack = 2.0;

    var maxLineWidth = 0.0;
    for (final line in source.split('\n')) {
      final lineText =
          line.isEmpty && text.isEmpty ? headerPlaceholder : line;
      final painter = TextPainter(
        text: TextSpan(text: lineText, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      if (painter.width > maxLineWidth) maxLineWidth = painter.width;
      painter.dispose();
    }

    final blockPainter = TextPainter(
      text: TextSpan(text: source, style: style),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: double.infinity);
    final textHeight = blockPainter.height;
    blockPainter.dispose();

    final width = chromeW + maxLineWidth + slack + typingPad;
    final height = chromeH + textHeight + slack;
    final maxSize = maxItemSizeFor(viewport);
    return Size(
      fit(width, 1, maxSize.width),
      fit(height, 1, maxSize.height),
    );
  }

  static Size headerItemSizeFor(Size viewport) =>
      headerFittedSize('', viewport: viewport);

  static double headerWidthFor(Size viewport) =>
      headerItemSizeFor(viewport).width;

  static double headerHeightFor(Size viewport) =>
      headerItemSizeFor(viewport).height;

  static const String taskAddLabel = 'Add a task';
  static const String taskItemHint = 'Task';
  static const double taskTextHeightFactor = 1.3;

  static double taskScaleFor(Size viewport) =>
      (gridFor(viewport) / 20.0).clamp(1.0, 3.0);

  static double taskFontFor(Size viewport) =>
      15.5 * taskScaleFor(viewport);

  static double taskPaddingFor(Size viewport) =>
      16.0 * taskScaleFor(viewport);

  static double taskCheckboxExtentFor(Size viewport) =>
      taskFontFor(viewport) * 1.22;

  static double taskCheckboxGapFor(Size viewport) =>
      taskFontFor(viewport) * 0.50;

  static double taskItemSpacingFor(Size viewport) =>
      taskFontFor(viewport) * 0.60;

  static double taskCheckboxTopPadFor(Size viewport) =>
      taskFontFor(viewport) * 0.12;

  static TextStyle taskTextStyleFor(Size viewport) => TextStyle(
        fontSize: taskFontFor(viewport),
        height: taskTextHeightFactor,
      );

  static double get taskCheckboxExtent => itemTextFontSize * 1.15;

  static double get taskCheckboxGap => itemTextFontSize * 0.45;

  static double get taskItemSpacing => itemTextFontSize * 0.4;

  static double get taskCheckboxTopPad => itemTextFontSize * 0.12;

  static TextStyle get taskTextStyle => TextStyle(
        fontSize: itemTextFontSize,
        height: taskTextHeightFactor,
      );

  /// New task card: one empty task plus the add row.
  static Size taskItemSizeFor(Size viewport) =>
      taskFittedSize(const [''], viewport: viewport);

  /// Default checklist width matching the other board widgets (~11.5 grid cells).
  static double taskMinWidthFor(Size viewport) {
    final grid = gridFor(viewport);
    final s = taskScaleFor(viewport);
    final style = taskTextStyleFor(viewport);
    final painter = TextPainter(
      text: TextSpan(text: taskAddLabel, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final addWidth = painter.width;
    painter.dispose();
    final compact =
        taskPaddingFor(viewport) * 2 +
        taskCheckboxExtentFor(viewport) +
        taskCheckboxGapFor(viewport) +
        addWidth +
        taskFitSlackX * s;
    final gridBase = grid * 11.5;
    final minW = compact > gridBase ? compact : gridBase;
    return fit(minW, minW, maxItemSizeFor(viewport).width);
  }

  /// Longest a task card can grow before text wraps to a new line.
  static const double taskMaxWidthFactor = 3;

  static double taskMaxWidthFor(Size viewport) {
    final minWidth = taskMinWidthFor(viewport);
    return fit(
      minWidth * taskMaxWidthFactor,
      minWidth,
      maxItemSizeFor(viewport).width,
    );
  }

  static Size maxTaskSizeFor(Size viewport) {
    return Size(taskMaxWidthFor(viewport), viewport.height * 3);
  }

  /// Card size that hugs checklist text up to [taskMaxWidthFor], then wraps.
  static Size taskFittedSize(
    List<String> texts, {
    required Size viewport,
    String title = '',
    String description = '',
    bool isEditing = false,
  }) {
    final grid = gridFor(viewport);
    final s = taskScaleFor(viewport);
    final font = taskFontFor(viewport);
    final style = taskTextStyleFor(viewport);
    final titleStyle = TextStyle(
      fontSize: font * 1.12,
      fontWeight: FontWeight.w700,
      height: taskTextHeightFactor,
    );
    final descStyle = TextStyle(
      fontSize: font * 0.92,
      height: taskTextHeightFactor,
    );
    final checkbox = taskCheckboxExtentFor(viewport);
    final gap = taskCheckboxGapFor(viewport);
    final itemSpacing = taskItemSpacingFor(viewport);
    final topPad = taskCheckboxTopPadFor(viewport);
    final chrome = taskPaddingFor(viewport) * 2;
    final caretMargin = taskCaretMargin * s;
    final typingPad = font + caretMargin;
    final slackX = taskFitSlackX * s;
    final slackY = grid * 2.2;
    final minWidth = taskMinWidthFor(viewport);
    final maxSize = maxTaskSizeFor(viewport);
    final showFullHeader =
        isEditing || title.trim().isNotEmpty || description.trim().isNotEmpty;
    final showDescription = isEditing || description.trim().isNotEmpty;

    double lineWidth(String text, [TextStyle? customStyle]) {
      final source = text.isEmpty ? taskItemHint : text;
      var widest = 0.0;
      for (final line in source.split('\n')) {
        final painter = TextPainter(
          text: TextSpan(text: line, style: customStyle ?? style),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
        if (painter.width > widest) widest = painter.width;
        painter.dispose();
      }
      return widest;
    }

    var longest = lineWidth(taskAddLabel);
    for (final text in texts) {
      final width = lineWidth(text);
      if (width > longest) longest = width;
    }
    if (title.trim().isNotEmpty) {
      final w = lineWidth(title, titleStyle) + font * 1.6;
      if (w > longest) longest = w;
    }
    if (description.trim().isNotEmpty) {
      final w = lineWidth(description, descStyle);
      if (w > longest) longest = w;
    }

    final width = fit(
      chrome + checkbox + gap + longest + slackX + typingPad,
      minWidth,
      maxSize.width,
    );
    // TextField wraps a few pixels earlier than TextPainter because of the
    // caret, so wrap against the final inner width minus that margin.
    final innerText = width - chrome - checkbox - gap - caretMargin;
    final wrapWidth = innerText < 0 ? 0.0 : innerText;
    final fullInnerWrap =
        (width - chrome - caretMargin).clamp(0.0, double.infinity);
    final titleWrap =
        (fullInnerWrap - font * 2.8).clamp(0.0, double.infinity);
    final addHeight =
        font * taskTextHeightFactor > checkbox
            ? font * taskTextHeightFactor
            : checkbox;

    double itemHeight(String text) {
      final painter = TextPainter(
        text: TextSpan(
          text: text.isEmpty ? taskItemHint : text,
          style: style,
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: wrapWidth);
      final textH = painter.height;
      painter.dispose();
      final checkH = checkbox + topPad;
      final row = textH > checkH ? textH : checkH;
      return row + itemSpacing;
    }

    double headerHeight() {
      if (!showFullHeader) {
        return font * 1.25 + font * 0.55;
      }
      final titlePainter = TextPainter(
        text: TextSpan(
          text: title.isEmpty ? 'Title' : title,
          style: titleStyle,
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: titleWrap);
      final tH = titlePainter.height;
      titlePainter.dispose();

      var dH = 0.0;
      if (showDescription) {
        final descPainter = TextPainter(
          text: TextSpan(
            text: description.isEmpty ? 'Description' : description,
            style: descStyle,
          ),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: fullInnerWrap);
        dH = font * 0.45 + descPainter.height;
        descPainter.dispose();
      }
      return tH + dH + font * 0.70;
    }

    var height = chrome + headerHeight() + addHeight;
    for (final text in texts) {
      height += itemHeight(text);
    }
    return Size(
      width,
      fit(height + slackY, chrome + addHeight, maxSize.height),
    );
  }

  /// Painter metrics sit a few pixels under the real Row/TextField layout.
  static const double taskFitSlackX = 16;
  static const double taskFitSlackY = 20;

  /// Space [TextField] keeps for the caret, which can wrap an extra line.
  static const double taskCaretMargin = 4;

  /// Extra width while typing so the caret does not push the last character
  /// onto a new line before the card has reached [taskMaxWidthFor].
  static double get taskTypingPad => itemTextFontSize + taskCaretMargin;

  /// Color card: framed swatch card with top header.
  static Size colorItemSizeFor(Size viewport) {
    final grid = gridFor(viewport);
    final width = grid * 11;
    final height = grid * 11;
    return Size(width, height);
  }

  /// Two-week calendar strip plus event list and add row.
  static Size calendarItemSizeFor(Size viewport) =>
      calendarFittedSize(viewport, eventCount: 0);

  static Size calendarFittedSize(Size viewport, {required int eventCount}) {
    final grid = gridFor(viewport);
    final width = grid * 18;
    final u = (width / 18.6667).clamp(13.5, 46.0);
    final chrome = u * 19.8;
    final eventRow = u * 3.25;
    final height = fit(
      chrome + eventCount * eventRow,
      grid * 12,
      grid * 34,
    );
    return Size(width, height);
  }

  static Size maxCalendarSizeFor(Size viewport) {
    return Size(
      calendarItemSizeFor(viewport).width,
      viewport.height * 0.75,
    );
  }

  /// ClickUp-style kanban: wide enough for [columnCount] full-width columns.
  static Size kanbanItemSizeFor(Size viewport, {int columnCount = 3}) {
    final min = kanbanMinSizeFor(viewport, columnCount: columnCount);
    final grid = gridFor(viewport);
    return Size(min.width, fit(grid * 14, min.height, min.height + grid * 20));
  }

  static Size kanbanMinSizeFor(Size viewport, {int columnCount = 3}) {
    final n = columnCount < 1 ? 1 : columnCount;
    final width = itemContentPadding * 2 + kanbanInnerWidthFor(n);
    final height = itemContentPadding * 2 +
        kanbanBoardHeaderHeight +
        kanbanBoardHeaderGap +
        kanbanColumnChromeHeight +
        kanbanCardMinHeight;
    return Size(width, height);
  }

  static Size clampKanbanSize(
    Size size,
    Size viewport, {
    int columnCount = 3,
  }) {
    final min = kanbanMinSizeFor(viewport, columnCount: columnCount);
    final width = size.width.isFinite ? size.width : min.width;
    final height = size.height.isFinite ? size.height : min.height;
    return Size(
      width < min.width ? min.width : width,
      height < min.height ? min.height : height,
    );
  }

  static Size snapKanbanSizeToGrid(
    Size size, {
    required Size viewport,
    int columnCount = 3,
  }) {
    final grid = gridFor(viewport);
    double snapAxis(double value) {
      return (value / grid).roundToDouble() * grid;
    }

    return clampKanbanSize(
      Size(snapAxis(size.width), snapAxis(size.height)),
      viewport,
      columnCount: columnCount,
    );
  }

  /// Natural column width. Columns never shrink below this.
  static double get kanbanColumnWidth =>
      itemTextFontSize * 10.5;

  static const double kanbanColumnGap = 10;
  static const double kanbanBoardHeaderHeight = 28;
  static const double kanbanBoardHeaderGap = 8;

  /// Column padding, title row, list gaps, and the add-task control.
  static double get kanbanColumnChromeHeight =>
      7 + 8 + 26 + 6 + 6 + 28;

  static double kanbanInnerWidthFor(int columnCount) {
    final n = columnCount < 1 ? 1 : columnCount;
    return kanbanColumnWidth * n + kanbanColumnGap * (n - 1);
  }

  /// Share extra board width across columns, but never go below
  /// [kanbanColumnWidth].
  static double kanbanColumnExtentFor({
    required double innerWidth,
    required int columnCount,
  }) {
    if (columnCount <= 0) return kanbanColumnWidth;
    final share =
        (innerWidth - kanbanColumnGap * (columnCount - 1)) / columnCount;
    return share > kanbanColumnWidth ? share : kanbanColumnWidth;
  }

  static double get kanbanCardMinHeight =>
      itemTextFontSize * 3.6;

  /// Square board-link size: icon tile on top, title and count below.
  ///
  /// Uses the shorter note side so tall phones do not get a huge tile.
  /// Label stack is one title line plus the card-count line, with no extra
  /// chrome padding around the tile.
  static Size boardItemSizeFor(Size viewport) {
    final noteW = noteWidthFor(viewport);
    final noteH = noteHeightFor(viewport);
    final tile = noteW < noteH ? noteW : noteH;
    final labels = itemTextFontSize * 2.75;
    return Size(tile, tile + labels);
  }

  /// Voice memo player card: compact horizontal strip (~11×5 grid cells).
  static Size voiceItemSizeFor(Size viewport) {
    final grid = gridFor(viewport);
    return Size(grid * 11, grid * 5);
  }

  /// Photo card: landscape ~12×9 grid cells (4:3).
  static Size imageItemSizeFor(Size viewport) {
    final grid = gridFor(viewport);
    return Size(grid * 12, grid * 9);
  }

  /// Website embed card: same default footprint as photo/video (4:3).
  static Size embedItemSizeFor(Size viewport) => imageItemSizeFor(viewport);

  /// Attachment card: framed file upload card (~11×11 grid cells, matching Color).
  static Size fileItemSizeFor(Size viewport) {
    final grid = gridFor(viewport);
    return Size(grid * 11, grid * 11);
  }

  /// Board size for a newly imported image: same scale as default photo width,
  /// height from pixel dimensions (aspect preserved, clamped and grid-snapped).
  static Size imageItemSizeForImportedImage({
    required Size viewport,
    required double sourceAspectRatio,
    int? pixelWidth,
    int? pixelHeight,
  }) {
    final aspect = sourceAspectRatio.clamp(0.01, 100.0);
    final reference = imageItemSizeFor(viewport);
    late Size size;
    if (pixelWidth != null &&
        pixelHeight != null &&
        pixelWidth > 0 &&
        pixelHeight > 0) {
      final scale = reference.width / pixelWidth;
      size = Size(
        pixelWidth * scale,
        pixelHeight * scale,
      );
    } else {
      size = Size(reference.width, reference.width / aspect);
    }
    size = clampItemSizePreservingAspect(size, aspect, viewport);
    return snapSizeToGridPreservingAspect(
      size,
      aspectRatio: aspect,
      viewport: viewport,
    );
  }

  /// Figma-style corner resize: one scale from [startSize] and cumulative [totalDelta].
  static Size proportionalResizeSize({
    required Size startSize,
    required Offset totalDelta,
    required double aspectRatio,
    required Size viewport,
    bool imageItem = false,
  }) {
    final aspect = aspectRatio.clamp(0.001, 1000.0);
    final startW = startSize.width;
    final startH = startSize.height;
    if (startW <= 0 || startH <= 0) {
      return imageItem
          ? clampImageItemSizePreservingAspect(startSize, aspect, viewport)
          : clampItemSize(startSize, viewport);
    }
    final scaleX = (startW + totalDelta.dx) / startW;
    final scaleY = (startH + totalDelta.dy) / startH;
    final heightLed = totalDelta.dy.abs() > totalDelta.dx.abs();
    final scale = heightLed ? scaleY : scaleX;
    late Size size;
    if (heightLed) {
      final newH = startH * scale;
      size = Size(newH * aspect, newH);
    } else {
      final newW = startW * scale;
      size = Size(newW, newW / aspect);
    }
    return imageItem
        ? clampImageItemSizePreservingAspect(size, aspect, viewport)
        : clampItemSizePreservingAspect(size, aspect, viewport);
  }

  /// Keeps [aspectRatio] (width ÷ height) after min/max clamping.
  static Size clampItemSizePreservingAspect(
    Size size,
    double aspectRatio,
    Size viewport,
  ) {
    final aspect = aspectRatio.clamp(0.01, 100.0);
    var result = clampItemSize(size, viewport);
    if (_aspectMatches(result, aspect)) return result;

    final widthLed = clampItemSize(
      Size(result.width, result.width / aspect),
      viewport,
    );
    if (_aspectMatches(widthLed, aspect)) return widthLed;

    return clampItemSize(
      Size(result.height * aspect, result.height),
      viewport,
    );
  }

  static bool _aspectMatches(Size size, double aspect) {
    if (size.height <= 0) return false;
    return (size.width / size.height - aspect).abs() < 0.001;
  }

  /// Snaps width to the grid and derives height from [aspectRatio].
  static Size snapSizeToGridPreservingAspect(
    Size size, {
    required double aspectRatio,
    required Size viewport,
    int minGridSteps = 4,
  }) {
    final aspect = aspectRatio.clamp(0.01, 100.0);
    final grid = gridFor(viewport);
    final min = grid * minGridSteps;

    double snapAxis(double value) {
      final snapped = (value / grid).roundToDouble() * grid;
      return snapped < min ? min : snapped;
    }

    var width = snapAxis(size.width);
    var height = width / aspect;
    var result = clampItemSizePreservingAspect(
      Size(width, height),
      aspect,
      viewport,
    );
    if (_aspectMatches(result, aspect)) return result;

    height = snapAxis(size.height);
    width = height * aspect;
    result = clampItemSizePreservingAspect(Size(width, height), aspect, viewport);
    if (_aspectMatches(result, aspect)) return result;

    width = result.height * aspect;
    width = snapAxis(width);
    height = width / aspect;
    return clampItemSizePreservingAspect(Size(width, height), aspect, viewport);
  }

  /// Full-image layout size for cropped preview (uniform scale, no stretch).
  static ({double fullW, double fullH, double padX, double padY})
      imageCropPreviewLayout({
    required double boxWidth,
    required double boxHeight,
    required double sourceAspectRatio,
    required double cropWidth,
    required double cropHeight,
  }) {
    final cw = cropWidth.clamp(0.01, 1.0);
    final ch = cropHeight.clamp(0.01, 1.0);
    final aspect = sourceAspectRatio.clamp(0.01, 100.0);
    final fullW = boxWidth / cw;
    final fullH = fullW / aspect;
    late double fullWOut;
    late double fullHOut;
    if (fullH * ch <= boxHeight + 0.5) {
      fullWOut = fullW;
      fullHOut = fullH;
    } else {
      fullHOut = boxHeight / ch;
      fullWOut = fullHOut * aspect;
    }
    final cropDisplayW = cw * fullWOut;
    final cropDisplayH = ch * fullHOut;
    final padX = cropDisplayW < boxWidth ? (boxWidth - cropDisplayW) / 2.0 : 0.0;
    final padY = cropDisplayH < boxHeight ? (boxHeight - cropDisplayH) / 2.0 : 0.0;
    return (fullW: fullWOut, fullH: fullHOut, padX: padX, padY: padY);
  }

  /// Fits card size to the visible crop while keeping [width].
  static Size imageCardSizeForCrop({
    required double width,
    required double cropWidth,
    required double cropHeight,
    required double sourceAspectRatio,
    required Size viewport,
  }) {
    final cw = cropWidth.clamp(0.01, 1.0);
    final ch = cropHeight.clamp(0.01, 1.0);
    final aspect =
        (cw / ch) * sourceAspectRatio.clamp(0.001, 1000.0);
    final size = clampImageItemSizePreservingAspect(
      Size(width, width / aspect),
      aspect,
      viewport,
    );
    return snapImageSizeToGridPreservingAspect(
      size,
      aspectRatio: aspect,
      viewport: viewport,
    );
  }

  /// Note text size in logical pixels at camera scale 1.
  ///
  /// Card resize does not change this value. Multiply by camera scale when
  /// painting so zoom keeps the text proportional to the note.
  static double get itemTextFontSize {
    final height = noteHeightFor(referenceViewport);
    return fit(height * 0.094, 12, 16);
  }

  static double itemTextFontSizeAt(double scale) => itemTextFontSize * scale;

  static const double itemContentPadding = 8;

  static double itemContentPaddingAt(double scale) =>
      itemContentPadding * scale;

  /// Smallest allowed board item size in world space.
  static Size minItemSizeFor(Size viewport) {
    final grid = gridFor(viewport);
    final defaultW = noteWidthFor(viewport);
    final defaultH = noteHeightFor(viewport);
    return Size(
      fit(defaultW * 0.55, grid * 8, defaultW),
      fit(defaultH * 0.55, grid * 8, defaultH),
    );
  }

  /// Largest allowed board item size in world space.
  static Size maxItemSizeFor(Size viewport) {
    final defaultW = noteWidthFor(viewport);
    final defaultH = noteHeightFor(viewport);
    return Size(
      fit(viewport.width * 0.85, defaultW, defaultW * 3),
      fit(viewport.height * 0.7, defaultH, defaultH * 3),
    );
  }

  static Size clampItemSize(Size size, Size viewport) {
    final min = minItemSizeFor(viewport);
    final max = maxItemSizeFor(viewport);
    return Size(
      fit(size.width, min.width, max.width),
      fit(size.height, min.height, max.height),
    );
  }

  /// Short-edge minimum for image cards (notes use separate width/height mins).
  static double imageMinShortEdgeFor(Size viewport) {
    final grid = gridFor(viewport);
    return grid * 2;
  }

  /// Clamps image cards while preserving aspect; allows thin/wide crop strips.
  static Size clampImageItemSizePreservingAspect(
    Size size,
    double aspectRatio,
    Size viewport,
  ) {
    final aspect = aspectRatio.clamp(0.001, 1000.0);
    var w = size.width;
    var h = size.height;
    if (w <= 0 || h <= 0) {
      w = imageMinShortEdgeFor(viewport) * aspect;
      h = imageMinShortEdgeFor(viewport);
      if (aspect >= 1) {
        w = imageMinShortEdgeFor(viewport) * aspect;
        h = imageMinShortEdgeFor(viewport);
      } else {
        w = imageMinShortEdgeFor(viewport);
        h = imageMinShortEdgeFor(viewport) / aspect;
      }
    } else {
      final current = w / h;
      if ((current - aspect).abs() > 0.001) {
        if (current > aspect) {
          h = w / aspect;
        } else {
          w = h * aspect;
        }
      }
    }

    void enforceMinShort() {
      final minShort = imageMinShortEdgeFor(viewport);
      final short = w < h ? w : h;
      if (short < minShort) {
        final scale = minShort / short;
        w *= scale;
        h *= scale;
      }
    }

    void enforceMax() {
      final max = maxItemSizeFor(viewport);
      if (w <= max.width && h <= max.height) return;
      final scaleW = max.width / w;
      final scaleH = max.height / h;
      final scale = scaleW < scaleH ? scaleW : scaleH;
      w *= scale;
      h *= scale;
    }

    enforceMinShort();
    enforceMax();
    enforceMinShort();
    return Size(w, h);
  }

  /// Grid snap for image cards; min applies to short edge only.
  static Size snapImageSizeToGridPreservingAspect(
    Size size, {
    required double aspectRatio,
    required Size viewport,
  }) {
    final aspect = aspectRatio.clamp(0.001, 1000.0);
    final grid = gridFor(viewport);

    double snapAxis(double value) {
      if (value <= 0) return grid;
      final snapped = (value / grid).roundToDouble() * grid;
      return snapped < grid ? grid : snapped;
    }

    var width = snapAxis(size.width);
    var height = width / aspect;
    var result = clampImageItemSizePreservingAspect(
      Size(width, height),
      aspect,
      viewport,
    );
    if (_aspectMatches(result, aspect)) return result;

    height = snapAxis(size.height);
    width = height * aspect;
    return clampImageItemSizePreservingAspect(
      Size(width, height),
      aspect,
      viewport,
    );
  }

  final Offset pan;
  final double scale;

  Offset screenToWorld(Offset screen) => (screen - pan) / scale;

  Offset worldToScreen(Offset world) => world * scale + pan;

  /// World-space rectangle currently visible on screen, expanded by [marginWorld].
  Rect visibleWorldRect(Size viewport, {double marginWorld = 0}) {
    final topLeft = screenToWorld(Offset(-marginWorld, -marginWorld));
    final bottomRight = screenToWorld(
      Offset(viewport.width + marginWorld, viewport.height + marginWorld),
    );
    return Rect.fromPoints(topLeft, bottomRight);
  }

  /// Whether a world-space item overlaps the visible screen (with margin).
  bool itemVisibleOnScreen({
    required Offset position,
    required Size size,
    required Size viewport,
    double marginWorld = 0,
  }) {
    final itemRect = Rect.fromLTWH(
      position.dx,
      position.dy,
      size.width,
      size.height,
    );
    return itemRect.overlaps(visibleWorldRect(viewport, marginWorld: marginWorld));
  }

  /// Extra screen pixels around the viewport used as a cull overscan.
  /// About one viewport so a pan during a camera gesture still covers widgets
  /// that slide in from the edge.
  static double cullMarginWorld(Size viewport, double scale) {
    assert(scale.isNaN || scale.isFinite);
    return viewport.width > viewport.height ? viewport.width : viewport.height;
  }

  static Offset snapToGrid(Offset world, Size viewport) {
    final grid = gridFor(viewport);
    return Offset(
      (world.dx / grid).roundToDouble() * grid,
      (world.dy / grid).roundToDouble() * grid,
    );
  }

  /// Rounds [size] to grid steps with at least [minGridSteps] per axis.
  static Size snapSizeToGrid(
    Size size, {
    required Size viewport,
    int minGridSteps = 4,
  }) {
    final grid = gridFor(viewport);
    final min = grid * minGridSteps;

    double snapAxis(double value) {
      final snapped = (value / grid).roundToDouble() * grid;
      return snapped < min ? min : snapped;
    }

    final snapped = Size(snapAxis(size.width), snapAxis(size.height));
    return clampItemSize(snapped, viewport);
  }

  /// Limits [value] to [lower]..[upper].
  ///
  /// Dart's [num.clamp] throws when [lower] is greater than [upper]. That
  /// happens while zoomed out, when a minimum size no longer fits in the card.
  /// An inverted range returns [upper] so layout stays inside the space it has.
  static double fit(double value, double lower, double upper) {
    if (lower > upper) return upper;
    if (value < lower) return lower;
    if (value > upper) return upper;
    return value;
  }

  BoardGeometryModel panBy(Offset screenDelta) {
    return BoardGeometryModel(pan: pan + screenDelta, scale: scale);
  }

  /// Zooms around [screenPoint] so the world point under the pointer stays put.
  BoardGeometryModel zoomAt(Offset screenPoint, double factor) {
    return zoomAround(
      previousFocal: screenPoint,
      nextFocal: screenPoint,
      nextScale: scale * factor,
    );
  }

  /// Moves [previousFocal] to [nextFocal] and applies [nextScale].
  ///
  /// The world point under [previousFocal] stays under [nextFocal], which is
  /// how a pinch both pans and zooms.
  BoardGeometryModel zoomAround({
    required Offset previousFocal,
    required Offset nextFocal,
    required double nextScale,
  }) {
    final clamped = fit(nextScale, minScale, maxScale);
    if (clamped == scale && previousFocal == nextFocal) return this;
    final world = screenToWorld(previousFocal);
    return BoardGeometryModel(pan: nextFocal - world * clamped, scale: clamped);
  }
}
