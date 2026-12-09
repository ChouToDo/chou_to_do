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

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:chou_to_do_core/utils/platform/save_bytes.dart';

class ControllerDownload extends ChangeNotifier {
  bool _isDownloading = false;
  double _progress = 0.0;

  bool get isDownloading => _isDownloading;
  double get progress => _progress;

  void _setDownloading(bool value) {
    _isDownloading = value;
    notifyListeners();
  }

  void _setProgress(double value) {
    _progress = value;
    notifyListeners();
  }

  /// Downloads a file from [url] and saves it.
  ///
  /// Returns the saved path. On the web, the browser downloads the file and
  /// this returns [customFileName] or the name taken from [url].
  /// If [isTemporary] is true, desktop and mobile store it in the temporary
  /// directory. Otherwise they store it in the documents directory.
  Future<String?> downloadFile({
    required String url,
    String? customFileName,
    bool isTemporary = true,
  }) async {
    _setDownloading(true);
    _setProgress(0.0);

    try {
      if (!await canSaveFile()) {
        debugPrint("Storage permission denied");
        return null;
      }

      final response = await http.get(Uri.parse(url));
      if (response.statusCode != 200) {
        debugPrint("Failed to download file: HTTP ${response.statusCode}");
        return null;
      }

      final fileName = customFileName ?? path.basename(url);
      final savedPath = await saveDownloadedBytes(
        fileName: fileName,
        bytes: response.bodyBytes,
        isTemporary: isTemporary,
      );
      if (savedPath != null) {
        _setProgress(1.0);
      }
      return savedPath;
    } catch (e) {
      debugPrint("Error downloading file: $e");
      return null;
    } finally {
      _setDownloading(false);
    }
  }
}
