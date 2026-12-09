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

import 'dart:async';

import 'package:web/web.dart';

Stream<bool> watchIsOnline({required Duration interval}) {
  late final StreamController<bool> controller;
  Timer? timer;

  void emit() {
    if (!controller.isClosed) {
      controller.add(window.navigator.onLine);
    }
  }

  controller = StreamController<bool>.broadcast(
    onListen: () {
      emit();
      timer = Timer.periodic(interval, (_) => emit());
    },
    onCancel: () {
      timer?.cancel();
      timer = null;
    },
  );

  return controller.stream;
}
