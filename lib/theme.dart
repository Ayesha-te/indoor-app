import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Colours and type for the whole app. Dark, floodlit-stadium look.
class C {
  // Scorebook palette: cream paper, cricket green ink, ball red.
  static const bg = Color(0xFFF3EFE6);
  static const bg2 = Color(0xFFF3EFE6);
  static const surface = Color(0xFFFFFDF8);
  static const surface2 = Color(0xFFE9E3D6);
  static const line = Color(0xFFD6CEBD);
  static const text = Color(0xFF15231B);
  static const muted = Color(0xFF5F675F);
  static const faint = Color(0xFF9A9E94);
  static const primary = Color(0xFF0E5A38); // cricket green
  static const primaryDeep = Color(0xFF09402A);
  static const gold = Color(0xFFB7791F); // boundaries
  static const six = Color(0xFF6B3FA0); // sixes
  static const red = Color(0xFFC21E2F); // wickets, ball red
  static const sky = Color(0xFF1F5E9E); // extras / info
  static const grass1 = Color(0xFF0E3B27);
  static const grass2 = Color(0xFF145234);
}

class T {
  static TextStyle display(double size, {Color color = C.text, FontWeight w = FontWeight.w700}) => GoogleFonts.oswald(
    fontSize: size,
    fontWeight: w,
    color: color,
    height: 1.05,
    letterSpacing: 0,
  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
  static TextStyle body(double size, {Color color = C.text, FontWeight w = FontWeight.w500}) =>
      GoogleFonts.barlow(fontSize: size + 0.5, fontWeight: w, color: color, height: 1.3);
  static TextStyle label({Color color = C.muted}) => GoogleFonts.barlow(fontSize: 13, fontWeight: FontWeight.w600, color: color);
}

ThemeData buildTheme() {
  final base = ThemeData(brightness: Brightness.light, useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: C.bg,
    colorScheme: const ColorScheme.light(
      primary: C.primary,
      onPrimary: Color(0xFFFFFDF8),
      secondary: C.gold,
      surface: C.surface,
      onSurface: C.text,
      error: C.red,
    ),
    textTheme: base.textTheme.apply(fontFamily: GoogleFonts.barlow().fontFamily, bodyColor: C.text, displayColor: C.text),
    appBarTheme: AppBarTheme(backgroundColor: Colors.transparent, elevation: 0, scrolledUnderElevation: 0, centerTitle: false, titleTextStyle: T.display(20)),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.surface2,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      labelStyle: T.body(14, color: C.muted),
      hintStyle: T.body(14, color: C.faint),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: const BorderSide(color: C.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: const BorderSide(color: C.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: const BorderSide(color: C.primary, width: 1.5),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: C.surface2,
      contentTextStyle: T.body(14),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
    ),
    dividerColor: C.line,
    dividerTheme: const DividerThemeData(color: C.line, thickness: 1, space: 1),
  );
}

/// Full-screen backdrop: deep gradient with a soft floodlight glow.
class Backdrop extends StatelessWidget {
  const Backdrop({super.key, required this.child, this.glow = C.primary});
  final Widget child;
  final Color glow;
  @override
  Widget build(BuildContext context) {
    return ColoredBox(color: C.bg, child: child);
  }
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.color, this.border, this.radius = 4});
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final Color? border;
  final double radius;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? C.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border ?? C.line),
      ),
      child: child,
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, this.onTap, this.icon, this.busy = false, this.color = C.primary, this.height = 54});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool busy;
  final Color color;
  final double height;
  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !busy;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: enabled ? 1 : 0.5,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          color: color,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(4),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            borderRadius: BorderRadius.circular(4),
            onTap: enabled ? onTap : null,
            child: Center(
              child: busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Color(0xFFFFFDF8)))
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icon != null) ...[Icon(icon, size: 20, color: const Color(0xFFFFFDF8)), const SizedBox(width: 8)],
                        Text(label.toUpperCase(), style: T.display(17, color: const Color(0xFFFFFDF8), w: FontWeight.w600).copyWith(letterSpacing: 1)),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class GhostButton extends StatelessWidget {
  const GhostButton({super.key, required this.label, this.onTap, this.icon, this.color = C.text, this.dense = false});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color color;
  final bool dense;
  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.45 : 1,
      child: Material(
        color: C.surface2,
        borderRadius: BorderRadius.circular(4),
        child: InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: dense ? 12 : 16, vertical: dense ? 10 : 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: C.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[Icon(icon, size: 18, color: color), const SizedBox(width: 8)],
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: T.body(dense ? 13 : 14, color: color, w: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.color = C.primary, this.icon, this.solid = false});
  final String text;
  final Color color;
  final IconData? icon;
  final bool solid;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: solid ? color : color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 13, color: solid ? C.bg : color), const SizedBox(width: 5)],
          Text(text, style: T.body(12, color: solid ? C.bg : color, w: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// Small pulsing "LIVE" badge.
class LiveDot extends StatefulWidget {
  const LiveDot({super.key, this.label = 'LIVE'});
  final String label;
  @override
  State<LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<LiveDot> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: C.red.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: Tween(begin: 0.35, end: 1.0).animate(c),
            child: Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(color: C.red, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: 6),
          Text(widget.label, style: T.label(color: C.red).copyWith(fontSize: 10.5)),
        ],
      ),
    );
  }
}

void toast(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(error ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded, color: error ? C.red : C.primary, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(msg)),
          ],
        ),
      ),
    );
}

/// Frosted glass blur for overlays.
class Frost extends StatelessWidget {
  const Frost({super.key, required this.child, this.radius = 20});
  final Widget child;
  final double radius;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14), child: child),
  );
}
