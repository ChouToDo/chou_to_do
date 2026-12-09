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
import 'package:chou_to_do_core/utils/custom_colors.dart';

/// Blocks all pointer interaction with [child] while [busy] is true and shows a
/// centered theme-aware progress card with [message].
class BusyBlockingOverlay extends StatelessWidget {
  const BusyBlockingOverlay({
    super.key,
    required this.busy,
    this.message,
    required this.child,
  });

  final bool busy;
  final String? message;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        AbsorbPointer(
          absorbing: busy,
          child: child,
        ),
        if (busy)
          Positioned.fill(
            child: Material(
              type: MaterialType.transparency,
              child: ColoredBox(
                color: CustomColors.background.withValues(alpha: 0.58),
                child: Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 300),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 20,
                    ),
                    decoration: BoxDecoration(
                      color: CustomColors.foreground,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: CustomColors.signature.withValues(alpha: 0.3),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.28),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.8,
                            color: CustomColors.signature,
                          ),
                        ),
                        if (message != null && message!.trim().isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Text(
                            message!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: CustomColors.text,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
