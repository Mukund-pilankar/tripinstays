import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Brand tokens taken from tripinstays.com (navy #002D62, pale blue background, Lato body, Roboto headings,
/// pill buttons, 18px cards with soft navy shadow).
class Brand {
  static const navy = Color(0xFF002D62);
  static const bg = Color(0xFFF3F7FB);
  static const surface = Colors.white;
  static const onNavy = Color(0xFFF8FBFE);
  static const muted = Color(0xFF5A6573);
  static const line = Color(0xFFD5E0EC);
  static const tint = Color(0xFFDCE8F4);
  static const green = Color(0xFF3D9A1F);
  static const radius = 18.0;
  static const shadow = [
    BoxShadow(color: Color(0x0A002D62), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x0D002D62), blurRadius: 32, offset: Offset(0, 12)),
  ];
}

ThemeData buildTheme() {
  final base = ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: Brand.navy).copyWith(
    primary: Brand.navy, onPrimary: Brand.onNavy, secondary: Brand.green, onSecondary: Colors.white,
    surface: Brand.surface, onSurface: Brand.navy, surfaceContainerHighest: Brand.tint, outline: Brand.line, outlineVariant: Brand.line,
  ));
  final body = GoogleFonts.latoTextTheme(base.textTheme).apply(bodyColor: Brand.navy, displayColor: Brand.navy);
  final heads = GoogleFonts.robotoTextTheme(base.textTheme).apply(bodyColor: Brand.navy, displayColor: Brand.navy);
  final text = body.copyWith(
    displayLarge: heads.displayLarge, displayMedium: heads.displayMedium, displaySmall: heads.displaySmall,
    headlineLarge: heads.headlineLarge?.copyWith(fontWeight: FontWeight.w700),
    headlineMedium: heads.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
    headlineSmall: heads.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
    titleLarge: heads.titleLarge?.copyWith(fontWeight: FontWeight.w600),
    titleMedium: heads.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    bodyLarge: body.bodyLarge?.copyWith(fontSize: 16),
    bodyMedium: body.bodyMedium?.copyWith(fontSize: 15),
    bodySmall: body.bodySmall?.copyWith(color: Brand.muted, fontSize: 13),
  );
  const pill = StadiumBorder();
  const pad = EdgeInsets.symmetric(horizontal: 22, vertical: 14);
  return base.copyWith(
    scaffoldBackgroundColor: Brand.bg,
    textTheme: text,
    appBarTheme: AppBarTheme(backgroundColor: Brand.bg, foregroundColor: Brand.navy, elevation: 0, scrolledUnderElevation: 0, centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(fontSize: 22, fontWeight: FontWeight.w700)),
    cardTheme: CardTheme(color: Brand.surface, elevation: 0, margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Brand.radius), side: const BorderSide(color: Brand.line, width: .8))),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: Brand.navy, foregroundColor: Brand.onNavy, shape: pill, padding: pad,
        textStyle: GoogleFonts.lato(fontWeight: FontWeight.w700, fontSize: 15))),
    elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(backgroundColor: Brand.navy, foregroundColor: Brand.onNavy, shape: pill, padding: pad, elevation: 0)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(foregroundColor: Brand.navy, shape: pill, padding: pad, side: const BorderSide(color: Brand.navy))),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: Brand.green, textStyle: GoogleFonts.lato(fontWeight: FontWeight.w700))),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(backgroundColor: Brand.navy, foregroundColor: Brand.onNavy, shape: StadiumBorder(), elevation: 2),
    inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: Brand.surface, contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Brand.line)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Brand.line)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Brand.navy, width: 1.4)),
        labelStyle: const TextStyle(color: Brand.muted)),
    chipTheme: base.chipTheme.copyWith(backgroundColor: Brand.tint, selectedColor: Brand.navy, labelStyle: GoogleFonts.lato(color: Brand.navy, fontWeight: FontWeight.w600),
        secondaryLabelStyle: GoogleFonts.lato(color: Brand.onNavy), side: BorderSide.none, shape: const StadiumBorder()),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: Brand.surface, indicatorColor: Brand.tint, elevation: 0, height: 66,
        labelTextStyle: WidgetStatePropertyAll(GoogleFonts.lato(fontSize: 12, fontWeight: FontWeight.w700, color: Brand.navy)),
        iconTheme: const WidgetStatePropertyAll(IconThemeData(color: Brand.navy))),
    listTileTheme: ListTileThemeData(tileColor: Brand.surface, shape: const Border(bottom: BorderSide(color: Brand.line, width: .8)), minVerticalPadding: 10, iconColor: Brand.navy, textColor: Brand.navy, contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        titleTextStyle: GoogleFonts.lato(fontSize: 15.5, fontWeight: FontWeight.w600, color: Brand.navy), subtitleTextStyle: GoogleFonts.lato(fontSize: 13.5, color: Brand.muted, height: 1.35)),
    dividerTheme: const DividerThemeData(color: Brand.line, thickness: .8, space: 24),
    switchTheme: SwitchThemeData(trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Brand.navy : Brand.line),
        thumbColor: const WidgetStatePropertyAll(Colors.white), trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent)),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: Brand.navy, linearTrackColor: Brand.tint),
    tabBarTheme: TabBarTheme(labelColor: Brand.navy, unselectedLabelColor: Brand.muted, indicatorColor: Brand.green, labelStyle: GoogleFonts.lato(fontWeight: FontWeight.w700)),
    snackBarTheme: SnackBarThemeData(backgroundColor: Brand.navy, contentTextStyle: GoogleFonts.lato(color: Brand.onNavy), behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    dialogTheme: DialogTheme(backgroundColor: Brand.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Brand.radius))),
  );
}

/// Wordmark in the site's style (navy "TripIn" + green "Stays").
class BrandMark extends StatelessWidget {
  final double size;
  final bool onDark;
  const BrandMark({super.key, this.size = 24, this.onDark = false});
  @override
  Widget build(BuildContext context) => Text.rich(TextSpan(children: [
        TextSpan(text: 'TripIn', style: TextStyle(color: onDark ? Brand.onNavy : Brand.navy)),
        const TextSpan(text: 'Stays', style: TextStyle(color: Brand.green)),
      ]), style: GoogleFonts.roboto(fontSize: size, fontWeight: FontWeight.w800, letterSpacing: -.3));
}

/// White rounded card with the site's soft navy shadow.
class BrandCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  const BrandCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(color: Brand.surface, borderRadius: BorderRadius.circular(Brand.radius),
            border: Border.all(color: Brand.line, width: .8), boxShadow: Brand.shadow),
        child: Material(type: MaterialType.transparency, child: InkWell(borderRadius: BorderRadius.circular(Brand.radius), onTap: onTap,
            child: Padding(padding: padding, child: child))),
      );
}

/// "checkedIn" -> "Checked in", "follow_up" -> "Follow up": for showing enum names to owners.
String humanize(String s) {
  final w = s.replaceAllMapped(RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}').replaceAll('_', ' ').toLowerCase();
  return w.isEmpty ? w : w[0].toUpperCase() + w.substring(1);
}
