import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  static const ink = Color(0xFF332C22);
  static const muted = Color(0xFF7D7467);
  static const green = Color(0xFF927341);
  static const greenDark = Color(0xFF72572C);
  static const mint = Color(0xFFF3EBDD);
  static const canvas = Color(0xFFFCF9F3);
  static const line = Color(0xFFECE2D2);
  static const orange = Color(0xFFC3914D);
}

abstract final class AppTheme {
  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.green,
      primary: AppColors.green,
      surface: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      fontFamily: 'Roboto',
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: AppColors.ink,
        elevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
      ),
      dividerColor: AppColors.line,
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xE6FCF9F3),
        indicatorColor: AppColors.mint,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? AppColors.greenDark
                : AppColors.muted,
          ),
        ),
      ),
    );
  }
}
