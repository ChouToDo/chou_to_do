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

import 'package:chou_to_do_core/utils/embed_url_helper.dart';

void main() {
  group('normalizeEmbedUrl', () {
    test('adds https scheme', () {
      expect(normalizeEmbedUrl('example.com'), 'https://example.com');
    });

    test('accepts explicit https', () {
      expect(
        normalizeEmbedUrl('https://example.com/path'),
        'https://example.com/path',
      );
    });

    test('rejects empty and invalid', () {
      expect(normalizeEmbedUrl(''), isNull);
      expect(normalizeEmbedUrl('ftp://example.com'), isNull);
      expect(normalizeEmbedUrl('https://'), isNull);
    });
  });
}
