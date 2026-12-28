import 'package:flutter/material.dart';

enum LayoutSize { compact, medium, expanded }

LayoutSize layoutSizeForWidth(double width) {
  if (width >= 1080) return LayoutSize.expanded;
  if (width >= 680) return LayoutSize.medium;
  return LayoutSize.compact;
}

class AppColors {
  static const Color bg = Color(0xFFF4F7FB);
  static const Color surface = Colors.white;
  static const Color primaryGreen = Color(0xFF58CC02);
  static const Color primaryGreenDark = Color(0xFF46A302);
  static const Color skyBlue = Color(0xFF1CB0F6);
  static const Color skyBlueDark = Color(0xFF1899D6);
  static const Color streakOrange = Color(0xFFFF9600);
  static const Color feverGold = Color(0xFFFFC800);
  static const Color heartRed = Color(0xFFFF4B4B);
  static const Color bossPurple = Color(0xFF9333EA);
  static const Color bossPurpleDark = Color(0xFF6B21A8);
  static const Color inkDark = Color(0xFF1F2937);
  static const Color inkMuted = Color(0xFF64748B);
  static const Color borderSoft = Color(0xFFE2E8F0);
}

ThemeData buildAscpiTheme() {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: AppColors.primaryGreen,
    primary: AppColors.primaryGreen,
    secondary: AppColors.skyBlue,
    tertiary: AppColors.streakOrange,
    surface: AppColors.surface,
    brightness: Brightness.light,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppColors.bg,
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.borderSoft, width: 1.5),
      ),
    ),
    textTheme: const TextTheme(
      headlineMedium: TextStyle(
        fontWeight: FontWeight.w800,
        color: AppColors.inkDark,
        letterSpacing: -0.4,
      ),
      titleLarge: TextStyle(
        fontWeight: FontWeight.w800,
        color: AppColors.inkDark,
      ),
      titleMedium: TextStyle(
        fontWeight: FontWeight.w700,
        color: AppColors.inkDark,
      ),
      bodyMedium: TextStyle(
        color: AppColors.inkDark,
        height: 1.45,
      ),
    ),
  );
}

/// Chunky Duolingo-style tactile 3D button with bottom bezel.
class QuestButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final Color? shadowColor;
  final Color textColor;
  final IconData? icon;
  final bool expanded;
  final EdgeInsetsGeometry padding;

  const QuestButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = AppColors.primaryGreen,
    this.shadowColor,
    this.textColor = Colors.white,
    this.icon,
    this.expanded = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final bg = enabled ? color : const Color(0xFFCBD5E1);
    final bottom = enabled
        ? (shadowColor ??
            HSLColor.fromColor(color)
                .withLightness(
                  (HSLColor.fromColor(color).lightness - 0.14).clamp(0.0, 1.0),
                )
                .toColor())
        : const Color(0xFF94A3B8);

    final content = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: Border(
              bottom: BorderSide(color: bottom, width: 4),
            ),
          ),
          child: Row(
            mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, color: textColor, size: 20),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return expanded ? SizedBox(width: double.infinity, child: content) : content;
  }
}
