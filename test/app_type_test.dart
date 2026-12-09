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

import 'package:chou_to_do_core/utils/app_type.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('390x844 compact reference: body and title tokens match design dp',
      (tester) async {
    await tester.pumpWidget(
      _harness(
        size: const Size(390, 844),
        builder: (context) {
          final t = AppType.of(context);
          expect(t.size12, closeTo(12, 0.01));
          expect(t.size16, closeTo(16, 0.01));
          expect(t.size24, closeTo(24, 0.01));
          return const SizedBox.shrink();
        },
      ),
    );
  });

  testWidgets('360 compact: body scales slightly below 16 within ui band',
      (tester) async {
    await tester.pumpWidget(
      _harness(
        size: const Size(360, 800),
        builder: (context) {
          final t = AppType.of(context);
          expect(t.uiScale, closeTo(0.94, 0.01));
          expect(t.size16, closeTo(15.04, 0.05));
          expect(t.size16, greaterThan(14));
          expect(t.size16, lessThan(16));
          return const SizedBox.shrink();
        },
      ),
    );
  });

  testWidgets('1200x800 expanded: body flat, title and display bumped',
      (tester) async {
    await tester.pumpWidget(
      _harness(
        size: const Size(1200, 800),
        builder: (context) {
          final t = AppType.of(context);
          expect(t.isExpanded, isTrue);
          expect(t.size16, closeTo(16, 0.01));
          expect(t.size24, closeTo(26.4, 0.05));
          expect(t.size38, closeTo(44.84, 0.05));
          return const SizedBox.shrink();
        },
      ),
    );
  });

  testWidgets('TextScaler.linear(1.2) multiplies resolved size', (tester) async {
    await tester.pumpWidget(
      _harness(
        size: const Size(390, 844),
        textScaler: const TextScaler.linear(1.2),
        builder: (context) {
          expect(AppType.of(context).size16, closeTo(19.2, 0.01));
          return const SizedBox.shrink();
        },
      ),
    );
  });

  testWidgets('TextScaler above max is clamped to 1.35', (tester) async {
    await tester.pumpWidget(
      _harness(
        size: const Size(390, 844),
        textScaler: const TextScaler.linear(2.0),
        builder: (context) {
          expect(AppType.of(context).size16, closeTo(21.6, 0.01));
          return const SizedBox.shrink();
        },
      ),
    );
  });
}

Widget _harness({
  required Size size,
  required Widget Function(BuildContext context) builder,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: textScaler,
      ),
      child: Builder(builder: builder),
    ),
  );
}
