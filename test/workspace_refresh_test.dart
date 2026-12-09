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
import 'package:chou_to_do_core/controller/workspace_controller/controller_workspaces.dart';
import 'package:chou_to_do_core/model/workspace/workspace_member_summary.dart';
import 'package:chou_to_do_core/repository/in_memory_workspace_repository.dart';

class _ThrowingMembersRepository extends InMemoryWorkspaceRepository {
  _ThrowingMembersRepository() : super(fixedUserId: 'refresh-user');

  @override
  Future<List<WorkspaceMemberSummary>> listMemberSummaries(String workspaceId) {
    throw StateError('cloud members unavailable');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('refresh keeps local workspaces when member lookup throws', () async {
    final repo = _ThrowingMembersRepository();
    await repo.createWorkspace(uid: 'refresh-user', title: 'Kept');
    final controller = ControllerWorkspaces(repository: repo);
    await controller.initialize();
    expect(
      controller.entries.map((entry) => entry.workspace.title),
      contains('Kept'),
    );
  });
}
