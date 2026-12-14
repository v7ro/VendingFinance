import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'dart:ui' as ui;

/// Загружает PNG-ассет и рисует его в нужном размере.
/// Используется, чтобы вставить картинки (кот, стакан, зерно) в интерфейс.
class AssetIcon extends StatelessWidget {
  final String asset;
  final double size;

  const AssetIcon({super.key, required this.asset, this.size = 28});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
    );
  }
}

/// Известные ассеты приложения.
class AppAssets {
  static const cup = 'assets/images/cup.png';
  static const cat = 'assets/images/cat.png';
}
