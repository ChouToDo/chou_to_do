// Copyright (C) 2026 Hanna Fahed and Leon Khalil
//
// This file is part of Chou To Do.
//
// Chou To Do is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, version 3 of the License.

import 'dart:js_interop';
import 'package:web/web.dart' as web;

bool _installed = false;

/// Disables browser horizontal overscroll navigation (Chrome two-finger
/// touchpad back/forward swipe) across html, body, and window wheel events.
void installWebOverscrollGuard() {
  if (_installed) return;
  _installed = true;

  final docEl = web.document.documentElement;
  if (docEl is web.HTMLElement) {
    docEl.style.overscrollBehavior = 'none';
    docEl.style.overscrollBehaviorX = 'none';
    docEl.style.overscrollBehaviorY = 'none';
  }
  final body = web.document.body;
  if (body != null) {
    body.style.overscrollBehavior = 'none';
    body.style.overscrollBehaviorX = 'none';
    body.style.overscrollBehaviorY = 'none';
  }

  web.window.addEventListener(
    'wheel',
    ((web.WheelEvent event) {
      if (event.deltaX.abs() > 0 || event.ctrlKey || event.metaKey) {
        event.preventDefault();
      }
    }).toJS,
    web.AddEventListenerOptions(passive: false),
  );
}
