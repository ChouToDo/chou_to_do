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
import 'package:flutter/services.dart';
import 'package:chou_to_do_core/controller/app_controllers.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/utils/custom_text_size.dart';
import 'package:chou_to_do_core/widgets/custom_button.dart';

class NoInternetView extends StatefulWidget {
  const NoInternetView({super.key});

  @override
  State<NoInternetView> createState() => _NoInternetViewState();
}

class _NoInternetViewState extends State<NoInternetView> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        // Status Bar (Top)
        statusBarColor: CustomColors.bgWhite,
        statusBarIconBrightness: Brightness.dark,

        // Navigation Bar (Bottom)
        systemNavigationBarColor: CustomColors.bgWhite,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );
  }
  
  @override
  Widget build(BuildContext context) {
    double width = MediaQuery.of(context).size.width;
    double height = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: CustomColors.bgWhite,
      body: SafeArea(
        child: Container(
          width: width,
          height: height,
          color: CustomColors.bgWhite,
          padding: EdgeInsets.symmetric(horizontal: width * .075),
          child: Column(
            children: [
              SizedBox(height: height * .15),
              // image/icon representation
              Container(
                width: height * .2,
                height: height * .2,
                decoration: BoxDecoration(
                  color: CustomColors.bgWhite,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: CustomColors.red.withValues(alpha: .15),
                      spreadRadius: 10,
                      blurRadius: 60,
                      offset: const Offset(0, 0),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.wifi_off_outlined,
                  size: 80,
                  color: CustomColors.red,
                ),
              ),
              SizedBox(height: height * .01),
              Text(
                "No Connection",
                style: TextStyle(
                  fontSize: CustomTextSize.size30(context: context),
                  fontWeight: FontWeight.w900,
                ),
              ),
              SizedBox(height: height * .025),
              Text(
                "It looks like you’re offline. Please check your internet connection.",
                style: TextStyle(
                  fontSize: CustomTextSize.size20(context: context),
                  color: CustomColors.grey,
                ),
                textAlign: TextAlign.center,
              ),
              const Spacer(),
              CustomButton(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.refresh,
                      color: CustomColors.white,
                      size: CustomTextSize.size24(context: context),
                    ),
                    SizedBox(width: width * .01),
                    Text(
                      "Try Again",
                      style: TextStyle(
                        color: CustomColors.white,
                        fontSize: CustomTextSize.size20(context: context),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                onPressed: () {
                  appContainer.read(navigatorController).goToHome(context);
                },
              ),
              SizedBox(height: height * .05),
            ],
          ),
        ),
      ),
    );
  }
}

