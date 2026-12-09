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

import 'package:flutter_test/flutter_test.dart';

import 'package:chou_to_do_core/controller/file_controller/board_file_kind.dart';
import 'package:chou_to_do_core/controller/file_controller/file_asset_service.dart';

void main() {
  test('boardFileOpenRouteForPath classifies extensions', () {
    expect(
      boardFileOpenRouteForPath('/a/b/doc.pdf'),
      BoardFileOpenRoute.pdf,
    );
    expect(
      boardFileOpenRouteForPath('/notes.txt'),
      BoardFileOpenRoute.text,
    );
    expect(
      boardFileOpenRouteForPath('/photo.jpg'),
      BoardFileOpenRoute.image,
    );
    expect(
      boardFileOpenRouteForPath('/sheet.xlsx'),
      BoardFileOpenRoute.office,
    );
    expect(
      boardFileOpenRouteForPath('/legacy.doc'),
      BoardFileOpenRoute.office,
    );
    expect(
      boardFileOpenRouteForPath('/unknown.xyz'),
      BoardFileOpenRoute.fallback,
    );
  });

  test('boardItemStorageFileName matches item files', () {
    const id = '5c18b209-5942-4aab-94ab-abc';
    expect(boardItemStorageFileName('$id.docx', id), isTrue);
    expect(boardItemStorageFileName(id, id), isTrue);
    expect(boardItemStorageFileName('other.docx', id), isFalse);
  });
}
