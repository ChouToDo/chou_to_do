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
import 'package:rate_my_app/rate_my_app.dart';
import 'package:chou_to_do_core/utils/store_ids.dart';

class ControllerRateApp extends ChangeNotifier {
  RateMyApp rateMyApp = RateMyApp(
    preferencesPrefix: 'rateApp_',
    minDays: 3,
    minLaunches: 5,
    remindDays: 2,
    remindLaunches: 5,
    googlePlayIdentifier: StoreIds.googlePlayIdentifier,
    appStoreIdentifier: StoreIds.appStoreIdentifier,
  );

  Future<void> initRateApp({required BuildContext context}) async {
    await rateMyApp.init().then((_) async {
      if (rateMyApp.shouldOpenDialog) {
        await showRateDialog(context: context);
      }
    });
  }

  Future<void> showRateDialog({required BuildContext context}) async {
    await rateMyApp.showStarRateDialog(
      context,
      title: 'Rate this app',
      message: 'If you enjoy using this app, please take a moment to rate it. It really helps us!',
      actionsBuilder: (context, stars) {
        return [
          TextButton(
            child: const Text('OK'),
            onPressed: () async {
              if (stars != null && stars >= 4) {
                // If rating is high, trigger actual store redirect
                await rateMyApp.launchStore();
              }
              await rateMyApp.callEvent(RateMyAppEventType.rateButtonPressed);
              if (context.mounted) {
                Navigator.pop<RateMyAppDialogButton>(
                    context, RateMyAppDialogButton.rate);
              }
            },
          ),
        ];
      },
      dialogStyle: const DialogStyle(
        titleAlign: TextAlign.center,
        messageAlign: TextAlign.center,
        messagePadding: EdgeInsets.only(bottom: 20),
      ),
      starRatingOptions: const StarRatingOptions(
        initialRating: 5,
      ),
      onDismissed: () =>
          rateMyApp.callEvent(RateMyAppEventType.laterButtonPressed),
    );
  }
}

