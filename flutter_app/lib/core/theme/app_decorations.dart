import 'package:flutter/material.dart';
import 'package:sipe_sipe_gestion/core/theme/ui_colors.dart';

class AppDecorations {
  AppDecorations._();

  static const radiusSm = 10.0;
  static const radiusMd = 16.0;
  static const radiusLg = 24.0;

  static BorderRadius get borderRadiusSm => BorderRadius.circular(radiusSm);
  static BorderRadius get borderRadiusMd => BorderRadius.circular(radiusMd);
  static BorderRadius get borderRadiusLg => BorderRadius.circular(radiusLg);

  static BoxDecoration get heroBackground => const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [UiColors.heroStart, UiColors.heroMid, UiColors.heroEnd],
          stops: [0.0, 0.55, 1.0],
        ),
      );

  static BoxDecoration sidebarItem({required bool selected}) => BoxDecoration(
        color: selected ? UiColors.sidebarActive : Colors.transparent,
        borderRadius: borderRadiusSm,
      );
}