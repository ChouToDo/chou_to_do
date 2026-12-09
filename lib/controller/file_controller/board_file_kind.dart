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
import 'package:path/path.dart' as p;

enum BoardFileOpenRoute { pdf, text, image, office, fallback }

const List<String> boardFileTextExtensions = [
  'txt',
  'md',
  'csv',
  'json',
  'log',
];

const List<String> boardFileImageExtensions = [
  'jpg',
  'jpeg',
  'png',
  'gif',
  'webp',
  'bmp',
  'heic',
  'tif',
  'tiff',
];

const List<String> boardFileOfficeExtensions = [
  'doc',
  'docx',
  'xls',
  'xlsx',
  'ppt',
  'pptx',
  'odt',
  'ods',
  'odp',
  'rtf',
];

const List<String> boardFileOfficeModernExtensions = [
  'docx',
  'xlsx',
  'pptx',
];

BoardFileOpenRoute boardFileOpenRouteForPath(String path) {
  final ext = p.extension(path).toLowerCase();
  if (ext.isEmpty) return BoardFileOpenRoute.fallback;
  final bare = ext.substring(1);
  if (bare == 'pdf') return BoardFileOpenRoute.pdf;
  if (boardFileTextExtensions.contains(bare)) {
    return BoardFileOpenRoute.text;
  }
  if (boardFileImageExtensions.contains(bare)) {
    return BoardFileOpenRoute.image;
  }
  if (boardFileOfficeExtensions.contains(bare)) {
    return BoardFileOpenRoute.office;
  }
  return BoardFileOpenRoute.fallback;
}

bool boardFileOfficeSupportsInAppPreview(String path) {
  final ext = p.extension(path).toLowerCase();
  if (ext.length < 2) return false;
  return boardFileOfficeModernExtensions.contains(ext.substring(1));
}

IconData boardFileIconForPath(String path) {
  final route = boardFileOpenRouteForPath(path);
  if (route == BoardFileOpenRoute.pdf) {
    return Icons.picture_as_pdf_outlined;
  }
  if (route == BoardFileOpenRoute.text) {
    return Icons.description_outlined;
  }
  if (route == BoardFileOpenRoute.image) {
    return Icons.image_outlined;
  }
  if (route == BoardFileOpenRoute.office) {
    final ext = p.extension(path).toLowerCase();
    if (ext.length < 2) return Icons.article_outlined;
    return switch (ext.substring(1)) {
      'xls' || 'xlsx' || 'ods' || 'csv' => Icons.table_chart_outlined,
      'ppt' || 'pptx' || 'odp' => Icons.slideshow_outlined,
      _ => Icons.article_outlined,
    };
  }
  return Icons.insert_drive_file_outlined;
}

String formatBoardFileSize(int bytes) {
  if (bytes <= 0) return '';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}
