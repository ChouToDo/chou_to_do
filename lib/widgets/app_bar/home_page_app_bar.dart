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
import 'package:chou_to_do_core/utils/custom_text_size.dart';
import 'package:chou_to_do_core/utils/navigation_service.dart';
import 'package:chou_to_do_core/utils/responsive.dart';
import 'package:chou_to_do_core/widgets/app_shell_actions.dart';
import 'package:chou_to_do_core/widgets/offline_status_chip.dart';
import 'package:flutter/material.dart';

class HomePageAppBar extends StatefulWidget implements PreferredSizeWidget {
  const HomePageAppBar({super.key});

  @override
  State<HomePageAppBar> createState() => _HomePageAppBarState();

  @override
  Size get preferredSize {
    final context = NavigationService.navigatorKey.currentContext!;
    final height = MediaQuery.of(context).size.height;
    final isMobile = Responsive.isMobile(context);
    return Size.fromHeight(isMobile ? kToolbarHeight : height * 0.08);
  }
}

class _HomePageAppBarState extends State<HomePageAppBar> {
  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final height = MediaQuery.sizeOf(context).height;
    final isMobile = Responsive.isMobile(context);

    final logoSize = isMobile ? 32.0 : height * .045;
    final avatarSize = isMobile ? 34.0 : height * .04;
    final bellSize = isMobile ? 22.0 : height * .028;
    final hPadding = isMobile ? 16.0 : width * 0.03;
    final shell = AppShellActions.maybeOf(context);
    final unreadCount = shell?.unreadCount ?? 0;
    final accountLabel = (shell?.accountLabel.isNotEmpty == true)
        ? shell!.accountLabel
        : 'A';

    return Container(
      padding: EdgeInsets.symmetric(horizontal: hPadding),
      color: CustomColors.background,
      child: SafeArea(
        child: Row(
          children: [
            //* Logo
            Image.asset(
              "assets/images/logo/logo_512x512.png",
              package: CoreAssets.package,
              width: logoSize,
              height: logoSize,
            ),
            //* -------------------
            SizedBox(width: isMobile ? 8 : width * .01),
            //* App Name
            Text(
              "Chou To Do",
              style: TextStyle(
                color: CustomColors.text,
                fontSize: CustomTextSize.size16(context: context),
                fontWeight: FontWeight.w600,
              ),
            ),
            //* -------------------
            const Spacer(),
            const OfflineStatusChip(),
            if (shell?.onNotificationsTap != null) ...[
              Stack(
                children: [
                  IconButton(
                    onPressed: () {
                      shell!.onNotificationsTap!(context);
                    },
                    icon: Icon(
                      Icons.notifications_outlined,
                      color: CustomColors.text,
                      size: bellSize,
                    ),
                    tooltip: 'Notifications',
                  ),
                  if (unreadCount > 0)
                    Positioned(
                      right: 10,
                      top: 10,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: CustomColors.warning,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
              SizedBox(width: isMobile ? 4 : width * .008),
            ],
            //* User Avatar (product: account; local: settings)
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () {
                  final onAccount = shell?.onAccountTap;
                  if (onAccount != null) {
                    onAccount(context);
                  } else {
                    Navigator.pushNamed(context, '/SettingsView');
                  }
                },
                child: Container(
                  width: avatarSize,
                  height: avatarSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [
                        CustomColors.signature,
                        CustomColors.signature.withValues(alpha: 0.6),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      accountLabel,
                      style: TextStyle(
                        color: CustomColors.background,
                        fontSize: CustomTextSize.size14(context: context),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            //* -------------------
          ],
        ),
      ),
    );
  }
}
