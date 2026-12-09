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

import 'package:chou_to_do_core/_pubdev/internet_connection_checker/internet_connection_checker.dart';

Stream<bool> watchIsOnline({required Duration interval}) {
  return InternetConnectionChecker.createInstance(
    checkInterval: interval,
    addresses: <AddressCheckOptions>[
      AddressCheckOptions(hostname: 'google.com', port: 80),
      AddressCheckOptions(hostname: 'cloudflare.com', port: 80),
      AddressCheckOptions(hostname: 'opendns.com', port: 80),
      AddressCheckOptions(hostname: 'wikipedia.org', port: 80),
    ],
  ).onStatusChange.map(
    (status) => status == InternetConnectionStatus.connected,
  );
}
