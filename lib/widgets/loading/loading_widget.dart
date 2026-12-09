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

import 'package:chou_to_do_core/utils/core_assets.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:flutter/material.dart';
import 'package:chou_to_do_core/utils/custom_text_size.dart';

class LoadingWidget extends StatelessWidget {
  final String? text;
  final Color? color;

  const LoadingWidget({super.key, this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    final double height = MediaQuery.of(context).size.height;
    return text != null
        ? Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              SizedBox(
                width: height * 0.1,
                height: height * 0.1,
                child: Center(
                  child: Image.asset(
                    "assets/logo/logo_spin.gif",
                    package: CoreAssets.package,
                    color: color,
                  ),
                ),
              ),
              SizedBox(height: height * 0.02),
              Text(
                text ?? '',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.blue,
                  fontSize: CustomTextSize.size22(context: context),
                  fontFamily: "SFPro",
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          )
        : Center(child: CircularProgressIndicator(color: color ?? CustomColors.red));
  }
}

