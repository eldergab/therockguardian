import 'package:flutter/material.dart';

const kNavy = Color(0xFF0B1425);
const kCard = Color(0xFF17263C);
const kLine = Color(0xFF344761);
const kGold = Color(0xFFF2C52D);
const kMuted = Color(0xFFAAB7C8);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: kGold, brightness: Brightness.dark).copyWith(
    primary: kGold,
    onPrimary: const Color(0xFF1A1400),
    surface: kNavy,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: kNavy,
    appBarTheme: const AppBarTheme(backgroundColor: kNavy, elevation: 0, centerTitle: false),
    navigationBarTheme: const NavigationBarThemeData(backgroundColor: Color(0xFF0F1C33), indicatorColor: Color(0x33F2C52D)),
  );
}

/// Cartão padrão do app (fundo azul, borda sutil).
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(16), border: Border.all(color: kLine)),
        child: Material(
          color: Colors.transparent,
          child: InkWell(borderRadius: BorderRadius.circular(16), onTap: onTap, child: Padding(padding: padding, child: child)),
        ),
      );
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  const Pill(this.text, {super.key, this.color = kGold});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: color.withOpacity(0.18), borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
      );
}
