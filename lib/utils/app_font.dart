import 'package:flutter/material.dart';

/// Хелпер для текстов в едином стиле приложения.
/// Семейство берётся из pubspec.yaml (локальный шрифт пользователя).
const String kAppFontFamily = 'AA Logotyper Stensil';

TextStyle appFont({
  double? fontSize,
  FontWeight? fontWeight,
  Color? color,
  double letterSpacing = 0,
  double height = 1.25,
}) {
  return TextStyle(
    fontFamily: kAppFontFamily,
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    letterSpacing: letterSpacing,
    height: height,
  );
}
