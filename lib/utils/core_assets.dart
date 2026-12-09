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

/// How to load images declared in [chou_to_do_core]'s pubspec.
///
/// When [chou_to_do_core] is the root Flutter app (GPL open-source build), assets
/// are bundled at `assets/...`. When embedded in the product app, use
/// `package: chou_to_do_core`.
abstract final class CoreAssets {
  static const String _packageName = 'chou_to_do_core';

  /// When true, [package] is [_packageName]. Set via [bootstrapLocalApp].
  static bool embedInHostApp = false;

  static String? get package => embedInHostApp ? _packageName : null;
}