import 'package:flutter/material.dart';

enum MushafVisualTheme {
  parchment, // ورق المصحف الكريمي الدافئ (الأفضل للذاكرة البصرية)
  rawdah,    // أخضر الروضة الهادئ (هوية صاحب القرآن)
  crispLight,// أبيض نقي عالي التباين
  nightDark, // ليلي مريح للعين
}

class MushafPalette {
  final Color pageBg;
  final Color cardBg;
  final Color frameBorder;
  final Color goldAccent;
  final Color primaryText;
  final Color secondaryText;
  final Color emerald;
  final Color anchorHighlight;
  final Color repeatedWordHighlight;
  final Color mistakeBg;
  final Color hiddenBoxBg;
  final List<Color> chunkTintColors;
  final bool isDark;

  const MushafPalette({
    required this.pageBg,
    required this.cardBg,
    required this.frameBorder,
    required this.goldAccent,
    required this.primaryText,
    required this.secondaryText,
    required this.emerald,
    required this.anchorHighlight,
    required this.repeatedWordHighlight,
    required this.mistakeBg,
    required this.hiddenBoxBg,
    required this.chunkTintColors,
    required this.isDark,
  });

  static MushafPalette fromTheme(MushafVisualTheme theme) {
    switch (theme) {
      case MushafVisualTheme.parchment:
        return const MushafPalette(
          pageBg: Color(0xFFFAF4E4),
          cardBg: Color(0xFFFFFBF0),
          frameBorder: Color(0xFFC9A659),
          goldAccent: Color(0xFFB38728),
          primaryText: Color(0xFF1F1A12),
          secondaryText: Color(0xFF6B5D47),
          emerald: Color(0xFF0A5C44),
          anchorHighlight: Color(0x3310B981),
          repeatedWordHighlight: Color(0x40D97706),
          mistakeBg: Color(0x38DC2626),
          hiddenBoxBg: Color(0xFFE7DEC7),
          chunkTintColors: [
            Color(0xFF0F766E),
            Color(0xFFB45309),
            Color(0xFF1D4ED8),
            Color(0xFF7E22CE),
          ],
          isDark: false,
        );
      case MushafVisualTheme.rawdah:
        return const MushafPalette(
          pageBg: Color(0xFFEDF6F1),
          cardBg: Color(0xFFF7FBF9),
          frameBorder: Color(0xFF2B7A5B),
          goldAccent: Color(0xFFB88924),
          primaryText: Color(0xFF0F261D),
          secondaryText: Color(0xFF476B5D),
          emerald: Color(0xFF065F46),
          anchorHighlight: Color(0x33059669),
          repeatedWordHighlight: Color(0x40CA8A04),
          mistakeBg: Color(0x38DC2626),
          hiddenBoxBg: Color(0xFFD1E7DC),
          chunkTintColors: [
            Color(0xFF047857),
            Color(0xFFD97706),
            Color(0xFF0284C7),
            Color(0xFF9333EA),
          ],
          isDark: false,
        );
      case MushafVisualTheme.crispLight:
        return const MushafPalette(
          pageBg: Color(0xFFFFFFFF),
          cardBg: Color(0xFFF8FAFC),
          frameBorder: Color(0xFF0F766E),
          goldAccent: Color(0xFFA16207),
          primaryText: Color(0xFF0F172A),
          secondaryText: Color(0xFF475569),
          emerald: Color(0xFF065F46),
          anchorHighlight: Color(0x2E0D9488),
          repeatedWordHighlight: Color(0x3BD97706),
          mistakeBg: Color(0x38EF4444),
          hiddenBoxBg: Color(0xFFE2E8F0),
          chunkTintColors: [
            Color(0xFF0D9488),
            Color(0xFFC2410C),
            Color(0xFF2563EB),
            Color(0xFF7C3AED),
          ],
          isDark: false,
        );
      case MushafVisualTheme.nightDark:
        return const MushafPalette(
          pageBg: Color(0xFF0F1916),
          cardBg: Color(0xFF162420),
          frameBorder: Color(0xFF8C6E2E),
          goldAccent: Color(0xFFE0B44C),
          primaryText: Color(0xFFF2EDE0),
          secondaryText: Color(0xFFA3B8AE),
          emerald: Color(0xFF34D399),
          anchorHighlight: Color(0x3834D399),
          repeatedWordHighlight: Color(0x45F59E0B),
          mistakeBg: Color(0x50EF4444),
          hiddenBoxBg: Color(0xFF223630),
          chunkTintColors: [
            Color(0xFF34D399),
            Color(0xFFFBBF24),
            Color(0xFF60A5FA),
            Color(0xFFC084FC),
          ],
          isDark: true,
        );
    }
  }

  static String themeLabel(MushafVisualTheme t) {
    switch (t) {
      case MushafVisualTheme.parchment:
        return 'ورق المصحف الكريمي';
      case MushafVisualTheme.rawdah:
        return 'أخضر الروضة';
      case MushafVisualTheme.crispLight:
        return 'أبيض نقي';
      case MushafVisualTheme.nightDark:
        return 'الوضع الليلي';
    }
  }
}

class AppTheme {
  static const Color primaryEmerald = Color(0xFF065F46);
  static const Color deepEmerald = Color(0xFF023E2E);
  static const Color warmGold = Color(0xFFC89B3C);
  static const Color creamSurface = Color(0xFFF8F5EC);

  static ThemeData buildTheme({bool dark = false}) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryEmerald,
      primary: dark ? const Color(0xFF34D399) : primaryEmerald,
      secondary: warmGold,
      surface: dark ? const Color(0xFF111C19) : creamSurface,
      brightness: dark ? Brightness.dark : Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      fontFamily: 'Cairo',
      scaffoldBackgroundColor: dark ? const Color(0xFF0B1412) : creamSurface,
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? const Color(0xFF0F1D19) : deepEmerald,
        foregroundColor: Colors.white,
        centerTitle: true,
        elevation: 0,
        titleTextStyle: const TextStyle(
          fontFamily: 'Cairo',
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
      cardTheme: CardThemeData(
        color: dark ? const Color(0xFF162521) : Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: dark
                ? const Color(0xFF274038)
                : const Color(0xFFE7DFCE),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: dark ? const Color(0xFF101D1A) : Colors.white,
        indicatorColor: dark
            ? const Color(0xFF1D4D3D)
            : const Color(0xFFD1FAE5),
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontFamily: 'Cairo', fontSize: 11.5, fontWeight: FontWeight.w600),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: dark ? const Color(0xFF10B981) : primaryEmerald,
          foregroundColor: dark ? const Color(0xFF042218) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        labelStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 12.5),
      ),
    );
  }
}
