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

class CustomButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final double? width;
  final double? height;
  final Color? backgroundColor;
  final Color? shadowColor;
  final BoxBorder? border;

  const CustomButton({
    super.key,
    required this.child,
    this.onPressed,
    this.width,
    this.height,
    this.backgroundColor,
    this.shadowColor,
    this.border,
  });

  @override
  State<CustomButton> createState() => _CustomButtonState();
}

class _CustomButtonState extends State<CustomButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    double screenHeight = MediaQuery.of(context).size.height;
    final bgColor = widget.backgroundColor ?? CustomColors.red;
    final shadowColor = widget.shadowColor ?? CustomColors.red.withValues(alpha: .15);

    return Container(
      width: widget.width ?? double.infinity,
      height: widget.height ?? screenHeight * .065,
      margin: EdgeInsets.symmetric(vertical: screenHeight * 0.012),
      decoration: BoxDecoration(
        color: widget.onPressed == null
            ? bgColor.withValues(alpha: 0.4)
            : (_isPressed ? bgColor.withValues(alpha: 0.8) : bgColor),
        borderRadius: BorderRadius.circular(10),
        border: widget.border,
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            spreadRadius: 5,
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: MaterialButton(
        onPressed: widget.onPressed,
        onHighlightChanged: (bool highlighted) {
          setState(() {
            _isPressed = highlighted;
          });
        },
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        padding: EdgeInsets.zero,
        child: widget.child,
      ),
    );
  }
}

