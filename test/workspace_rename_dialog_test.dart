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
import 'package:flutter_test/flutter_test.dart';
import 'package:chou_to_do_core/widgets/workspace_rename_dialog.dart';

void main() {
  testWidgets('saving a workspace name does not use a disposed controller', (
    tester,
  ) async {
    WorkspaceEditResult? result;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return TextButton(
              onPressed: () async {
                result = await showWorkspaceRenameDialog(
                  context,
                  currentTitle: 'Old name',
                  currentDescription: 'Blurb',
                );
              },
              child: const Text('Rename'),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();

    expect(find.text('Edit workspace'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'New name');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(result?.title, 'New name');
    expect(result?.description, 'Blurb');
    expect(find.text('Edit workspace'), findsNothing);
  });

  testWidgets('empty title stays on the dialog', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return TextButton(
              onPressed: () {
                showWorkspaceRenameDialog(
                  context,
                  currentTitle: 'Keep me',
                );
              },
              child: const Text('Rename'),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '   ');
    await tester.tap(find.text('Save'));
    await tester.pump();

    expect(find.text('Edit workspace'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
