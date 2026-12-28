import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

final adminLight = ValueNotifier<bool>(true);
Future<void> loadAdminTheme() async { final p = await SharedPreferences.getInstance(); adminLight.value = p.getBool('admin_light') ?? true; }
Future<void> toggleAdminTheme() async { adminLight.value = !adminLight.value; final p = await SharedPreferences.getInstance(); await p.setBool('admin_light', adminLight.value); }


class AppColors {
  static Color get onAccent => adminLight.value ? Colors.white : const Color(0xFF020B1E);
  static Color adaptive(Color dark, Color light) => adminLight.value ? light : dark;
  static Color get ink => adminLight.value ? const Color(0xFFF5F5F7) : const Color(0xFF020B1E);
  static Color get dark => adminLight.value ? const Color(0xFFFFFFFF) : const Color(0xFF071B3D);
  static Color get surface2 => adminLight.value ? const Color(0xFFFFFFFF) : const Color(0xFF0B2B5B);
  static Color get cardDark => adminLight.value ? const Color(0xFFF9FAFC) : const Color(0xFF061735);
  static Color get headerBg => adminLight.value ? const Color(0xFFFFFFFF) : const Color(0xEE010818);
  static Color get line => adminLight.value ? const Color(0xFFDFE4EB) : const Color(0xFF234B7D);
  static Color get inputBg => adminLight.value ? const Color(0xFFF7F8FA) : const Color(0xFF04132C);
  static Color get inputBorder => adminLight.value ? const Color(0xFFCBD5E1) : const Color(0xFF376397);
  static Color get gold => adminLight.value ? const Color(0xFF075DBD) : const Color(0xFFF1BD05);
  static Color get goldHover => adminLight.value ? const Color(0xFF004B9F) : const Color(0xFFFFDB45);
  static Color get white => adminLight.value ? const Color(0xFF172033) : const Color(0xFFF4F7FB);
  static Color get muted => adminLight.value ? const Color(0xFF526176) : const Color(0xFFB7C8DC);
  static Color get red => adminLight.value ? const Color(0xFFB42335) : const Color(0xFFFF9B9B);
  static Color get dangerBg => adminLight.value ? const Color(0xFFFDEBED) : const Color(0xFF5B2B35);
  static Color get dangerBorder => adminLight.value ? const Color(0xFFEAB6BE) : const Color(0xFF8A4652);
  static Color get green => adminLight.value ? const Color(0xFF18784A) : const Color(0xFF22C55E);
  static Color get greenDark => adminLight.value ? const Color(0xFF14653D) : const Color(0xFF15803D);
  static Color get courtGreen1 => adminLight.value ? const Color(0xFFDCEEE2) : const Color(0xFF253F35);
  static Color get courtGreen2 => adminLight.value ? const Color(0xFFB8D8C6) : const Color(0xFF142C25);
}

class AppTheme {
  static TextStyle displayFont({
    double size = 32,
    Color? color,
    FontWeight weight = FontWeight.w700,
    double height = 1.15,
    double letterSpacing = -0.5,
  }) {
    return GoogleFonts.getFont(
      'DM Sans',
      fontSize: size,
      color: color ?? AppColors.white,
      fontWeight: weight,
      height: adminLight.value && height < 1 ? 1.15 : height,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle bodyFont({
    double size = 14,
    Color? color,
    FontWeight weight = FontWeight.w500,
    double height = 1.6,
    double letterSpacing = 0,
  }) {
    return GoogleFonts.dmSans(
      fontSize: size,
      color: color ?? AppColors.white,
      fontWeight: weight,
      height: adminLight.value && height < 1 ? 1.15 : height,
      letterSpacing: letterSpacing,
    );
  }

  static ThemeData get theme {
    return ThemeData(
      brightness: adminLight.value ? Brightness.light : Brightness.dark,
      scaffoldBackgroundColor: AppColors.ink,
      primaryColor: AppColors.gold,
      colorScheme: ColorScheme(
        brightness: adminLight.value ? Brightness.light : Brightness.dark,
        primary: AppColors.gold,
        onPrimary: AppColors.onAccent,
        secondary: AppColors.surface2,
        onSecondary: AppColors.white,
        surface: AppColors.dark,
        onSurface: AppColors.white,
        error: AppColors.red,
        onError: adminLight.value ? Colors.white : AppColors.ink,
      ),
      textTheme: (adminLight.value ? ThemeData.light() : ThemeData.dark()).textTheme.apply(
        fontFamily: GoogleFonts.dmSans().fontFamily,
        bodyColor: AppColors.white,
        displayColor: AppColors.white,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.inputBg,
        hintStyle: bodyFont(size: 13, color: AppColors.muted.withValues(alpha: 0.6)),
        labelStyle: bodyFont(size: 12, color: AppColors.muted, weight: FontWeight.w700),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide:  BorderSide(color: AppColors.inputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide:  BorderSide(color: AppColors.gold, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide:  BorderSide(color: AppColors.red),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide:  BorderSide(color: AppColors.red, width: 1.5),
        ),
      ),
      dividerColor: AppColors.line,
      cardColor: AppColors.dark,
      canvasColor: AppColors.dark,
      dialogTheme: DialogThemeData(backgroundColor: AppColors.dark, surfaceTintColor: Colors.transparent),
      appBarTheme: AppBarTheme(backgroundColor: AppColors.headerBg, foregroundColor: AppColors.white, surfaceTintColor: Colors.transparent),
      snackBarTheme: SnackBarThemeData(backgroundColor: AppColors.white, contentTextStyle: bodyFont(color: AppColors.ink)),
      iconTheme: IconThemeData(color: AppColors.muted),
      floatingActionButtonTheme: FloatingActionButtonThemeData(backgroundColor: AppColors.gold, foregroundColor: AppColors.onAccent),
    );
  }
}

class PadelCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;

  const PadelCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: Ink(
        padding: padding,
        decoration: BoxDecoration(
          gradient:  LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.surface2, AppColors.cardDark],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor ?? AppColors.line),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: adminLight.value ? 0.025 : 0.12),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: child,
      ),
    );
  }
}

class PadelButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool secondary;
  final bool danger;
  final bool small;
  final bool loading;
  final IconData? icon;

  const PadelButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.secondary = false,
    this.danger = false,
    this.small = false,
    this.loading = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final bg = danger
        ? AppColors.dangerBg
        : secondary
            ? Colors.transparent
            : AppColors.gold;
    final fg = (danger || secondary) ? (danger ? AppColors.red : AppColors.white) : AppColors.onAccent;
    final border = danger
        ? AppColors.dangerBorder
        : secondary
            ? AppColors.inputBorder
            : AppColors.gold;

    return ElevatedButton(
      onPressed: loading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: fg,
        disabledBackgroundColor: bg.withValues(alpha: 0.45),
        disabledForegroundColor: fg.withValues(alpha: 0.6),
        elevation: 0,
        padding: EdgeInsets.symmetric(
          horizontal: small ? 14 : 22,
          vertical: small ? 10 : 15,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
          side: BorderSide(color: border),
        ),
      ),
      child: loading
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: fg),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: small ? 15 : 18),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.bodyFont(
                      size: small ? 12 : 13,
                      color: fg,
                      weight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class PadelEyebrow extends StatelessWidget {
  final String text;
  const PadelEyebrow(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 24, height: 2, color: AppColors.gold),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            text.toUpperCase(),
            style: AppTheme.bodyFont(
              size: 11,
              color: AppColors.gold,
              weight: FontWeight.w800,
              letterSpacing: 2.5,
            ),
          ),
        ),
      ],
    );
  }
}

class PadelTag extends StatelessWidget {
  final String text;
  const PadelTag(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.55)),
        color: AppColors.ink.withValues(alpha: 0.6),
      ),
      child: Text(
        text.toUpperCase(),
        style: AppTheme.bodyFont(
          size: 11,
          color: AppColors.gold,
          weight: FontWeight.w800,
          letterSpacing: 1,
        ),
      ),
    );
  }
}
