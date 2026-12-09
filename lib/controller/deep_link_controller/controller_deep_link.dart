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
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';

class ControllerDeepLink extends ChangeNotifier {
  StreamSubscription? _streamSubscriptionAppLink;
  
  final StreamController<Uri> _linkStreamController = StreamController<Uri>.broadcast();
  Stream<Uri> get onLinkReceived => _linkStreamController.stream;

  Future<void> initAppLinks() async {
    try {
      final AppLinks appLinks = AppLinks();

      _cancelStreamSubscriptionAppLink();
      _streamSubscriptionAppLink = appLinks.uriLinkStream.listen(
        (Uri? url) async {
          if (url != null) {
            debugPrint("Received app link: $url");
            _linkStreamController.add(url);
          }
        },
        onError: (err) => debugPrint("App link stream error: $err"),
      );
    } catch (e) {
      debugPrint("Error initializing app links: $e");
    }
  }

  void _cancelStreamSubscriptionAppLink() {
    if (_streamSubscriptionAppLink != null) {
      _streamSubscriptionAppLink!.cancel();
      _streamSubscriptionAppLink = null;
    }
  }

  @override
  void dispose() {
    _cancelStreamSubscriptionAppLink();
    _linkStreamController.close();
    super.dispose();
  }
}
