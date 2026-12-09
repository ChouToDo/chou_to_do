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
// import 'package:flutter/material.dart';
// import 'package:flutter_native_splash/flutter_native_splash.dart';
// import 'package:intl/date_symbol_data_local.dart';
// import 'package:provider/provider.dart';
//
// class InitAppHelper {
//   static final InitAppHelper _singleton = InitAppHelper._internal();
//
//   factory InitAppHelper() => _singleton;
//
//   InitAppHelper._internal();
//
//   Future<void> _init({required BuildContext context}) async {
//     FlutterNativeSplash.remove();
//
//     List<Future> futures = [];
//
//     AppLifecycleHelper().checkAppLifeCycle();
//
//     AppConstant().careerList.sort((a, b) => removeDiacritics(a.careerName!)
//         .toLowerCase()
//         .compareTo(removeDiacritics(b.careerName!).toLowerCase()));
//
//     // Provider.of<ProviderAccount>(context, listen: false).fisrtViewProgressValue =0;
//
//     if (context.mounted) {
//       Provider.of<ProviderTheme>(context, listen: false)
//           .setSystemUIOverlayStyleFirstView();
//       await initializeDateFormatting('fr', null);
//     }
//
//     if (context.mounted) {
//       await Provider.of<ProviderNetwork>(context, listen: false)
//           .initConnectivity();
//     }
//
//     if (context.mounted) {
//       futures.add(
//           Provider.of<ProviderAccount>(context, listen: false).initSignIn());
//     }
//
//     bool isLoggedIn =
//         Provider.of<ProviderAccount>(context, listen: false).isProfileSignedIn;
//
//     await Future.delayed(const Duration(seconds: 2));
//     if (context.mounted) {
//       if (isLoggedIn) {
//         futures.addAll([
//           Provider.of<ProviderConfig>(context, listen: false).initConfig(),
//           Provider.of<ProviderResearch>(context, listen: false).loadOffers(),
//           Provider.of<ProviderNotifications>(context, listen: false)
//               .initNotifications(context: context),
//           Provider.of<ProviderRateApp>(context, listen: false)
//               .initRateApp(context: context),
//         ]);
//
//         await Future.wait(futures);
//       }
//     }
//   }
//
//   Future<void> initApp() async {
//     BuildContext context = NavigationService.navigatorKey.currentContext!;
//
//     await _init(context: context);
//
//     if (!(await Services().checkInternetConnection())) {
//       Provider.of<ProviderNavigator>(context, listen: false)
//           .goToNoInternetView(context: context);
//     } else if (Provider.of<ProviderAccount>(context, listen: false)
//         .isProfileSignedIn) {
//       Provider.of<ProviderNavigator>(context, listen: false)
//           .goToResearch(context: context, force: true);
//     } else {
//       Provider.of<ProviderNavigator>(context, listen: false)
//           .goToSignInView(context: context);
//     }
//   }
// }
