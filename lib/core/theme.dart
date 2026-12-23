import 'package:flutter/material.dart';

/// The store's colours, from `GET /config` (`theme`), set under Appearance > Colours
/// on the website. The defaults are the website's current colours, used until the
/// first answer (after that the last answer is cached, see SettingsProvider).
class StoreTheme {
  final Color primary;
  final Color primaryDark;
  final Color primarySoft;
  final Color accent;
  final Color onAccent;
  final List<Color> header; // one colour or a gradient
  final Color onHeader;
  final List<Color> brand; // one colour or a gradient
  final Color onBrand;

  const StoreTheme({
    required this.primary,
    required this.primaryDark,
    required this.primarySoft,
    required this.accent,
    required this.onAccent,
    required this.header,
    required this.onHeader,
    required this.brand,
    required this.onBrand,
  });

  static const fallback = StoreTheme(
    primary: Color(0xFF5B2A86),
    primaryDark: Color(0xFF4B226E),
    primarySoft: Color(0xFFEFEAF3),
    accent: Color(0xFFFFAF7B),
    onAccent: Color(0xFF1F2937),
    header: [Color(0xFF3A1C71), Color(0xFFD76D77)],
    onHeader: Colors.white,
    brand: [Color(0xFF5B2A86), Color(0xFFD76D77)],
    onBrand: Colors.white,
  );

  static Color? _hex(Object? v) {
    final s = (v ?? '').toString().trim().replaceFirst('#', '');
    if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(s)) return null;
    return Color(int.parse('FF$s', radix: 16));
  }

  static List<Color> _colors(Object? v, List<Color> fb) {
    final list = (v is List ? v : [v]).map(_hex).whereType<Color>().toList();
    return list.isEmpty ? fb : list;
  }

  factory StoreTheme.fromJson(Map<String, dynamic> j) {
    const f = fallback;
    final primary = _hex(j['primary']) ?? f.primary;
    return StoreTheme(
      primary: primary,
      primaryDark: _hex(j['primary_dark']) ?? Color.lerp(primary, Colors.black, 0.18)!,
      primarySoft: _hex(j['primary_soft']) ?? Color.lerp(primary, Colors.white, 0.9)!,
      accent: _hex(j['accent']) ?? f.accent,
      onAccent: _hex(j['on_accent']) ?? f.onAccent,
      header: _colors(j['header'], f.header),
      onHeader: _hex(j['on_header']) ?? f.onHeader,
      brand: _colors(j['brand_gradient'], f.brand),
      onBrand: _hex(j['on_brand_gradient']) ?? f.onBrand,
    );
  }

  static String _str(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  Map<String, dynamic> toJson() => {
        'primary': _str(primary),
        'primary_dark': _str(primaryDark),
        'primary_soft': _str(primarySoft),
        'accent': _str(accent),
        'on_accent': _str(onAccent),
        'header': header.map(_str).toList(),
        'on_header': _str(onHeader),
        'brand_gradient': brand.map(_str).toList(),
        'on_brand_gradient': _str(onBrand),
      };
}

/// Colour sets a customer can pick in Settings; without a pick the app keeps
/// the store's own colours.
class ThemePreset {
  final String id;
  final String name;
  final StoreTheme theme;
  const ThemePreset(this.id, this.name, this.theme);

  static ThemePreset? find(String id) => all.where((p) => p.id == id).firstOrNull;

  static const all = [
    ThemePreset('ocean', 'Ocean', StoreTheme(
      primary: Color(0xFF1456A0), primaryDark: Color(0xFF10477F), primarySoft: Color(0xFFE6EFF8),
      accent: Color(0xFF7FE0F0), onAccent: Color(0xFF1F2937),
      header: [Color(0xFF0B3C78), Color(0xFF1E88C8)], onHeader: Colors.white,
      brand: [Color(0xFF1456A0), Color(0xFF1E88C8)], onBrand: Colors.white,
    )),
    ThemePreset('emerald', 'Emerald', StoreTheme(
      primary: Color(0xFF0F7A5A), primaryDark: Color(0xFF0B6048), primarySoft: Color(0xFFE5F3EE),
      accent: Color(0xFFFFD66B), onAccent: Color(0xFF1F2937),
      header: [Color(0xFF0A4F42), Color(0xFF189A6F)], onHeader: Colors.white,
      brand: [Color(0xFF0F7A5A), Color(0xFF189A6F)], onBrand: Colors.white,
    )),
    ThemePreset('sunset', 'Sunset', StoreTheme(
      primary: Color(0xFFC2410C), primaryDark: Color(0xFF9A3412), primarySoft: Color(0xFFFCEDE5),
      accent: Color(0xFFFFE08A), onAccent: Color(0xFF1F2937),
      header: [Color(0xFFB4300F), Color(0xFFF07C1F)], onHeader: Colors.white,
      brand: [Color(0xFFC2410C), Color(0xFFF07C1F)], onBrand: Colors.white,
    )),
    ThemePreset('rose', 'Rose', StoreTheme(
      primary: Color(0xFFBE185D), primaryDark: Color(0xFF9D174D), primarySoft: Color(0xFFFBE8F0),
      accent: Color(0xFFFFC1A1), onAccent: Color(0xFF1F2937),
      header: [Color(0xFF8E1150), Color(0xFFE4497F)], onHeader: Colors.white,
      brand: [Color(0xFFBE185D), Color(0xFFE4497F)], onBrand: Colors.white,
    )),
    ThemePreset('midnight', 'Midnight', StoreTheme(
      primary: Color(0xFF26344F), primaryDark: Color(0xFF1B263B), primarySoft: Color(0xFFE8EBF1),
      accent: Color(0xFFF4C55C), onAccent: Color(0xFF1F2937),
      header: [Color(0xFF0F172A), Color(0xFF34476B)], onHeader: Colors.white,
      brand: [Color(0xFF1B263B), Color(0xFF34476B)], onBrand: Colors.white,
    )),
  ];
}

/// The header's gradient behind a filled button (greyed out buttons stay grey).
Widget _headerFill(BuildContext context, Set<WidgetState> states, Widget? child) {
  if (states.contains(WidgetState.disabled)) return child ?? const SizedBox.shrink();
  return Ink(decoration: BoxDecoration(gradient: AppColors.headerGradient, borderRadius: BorderRadius.circular(4)), child: child);
}

/// For a filled button with a colour of its own (sale, delete, white on a banner).
Widget plainButton(BuildContext context, Set<WidgetState> states, Widget? child) => child ?? const SizedBox.shrink();

class AppColors {
  // the store's colours: change with AppColors.apply (the website's Appearance > Colours)
  static Color primary = StoreTheme.fallback.primary;
  static Color primaryDark = StoreTheme.fallback.primaryDark;
  static Color primarySoft = StoreTheme.fallback.primarySoft;
  static Color accent = StoreTheme.fallback.accent; // highlights, badges on the brand colour
  static Color onAccent = StoreTheme.fallback.onAccent;
  static StoreTheme store = StoreTheme.fallback;

  static void apply(StoreTheme t) {
    store = t;
    primary = t.primary;
    primaryDark = t.primaryDark;
    primarySoft = t.primarySoft;
    accent = t.accent;
    onAccent = t.onAccent;
  }

  static const sale = Color(0xFFFF6B2C); // sale prices, flash deals
  static const success = Color(0xFF12B76A);
  static const warning = Color(0xFFF79009);
  static const danger = Color(0xFFF04438);
  static const info = Color(0xFF2E90FA);
  static const star = Color(0xFFFF9933); // the website's

  static const lightBg = Color(0xFFF5F6FA);
  static const lightText = Color(0xFF101828);
  static const lightMuted = Color(0xFF667085);
  static const lightBorder = Color(0xFFE6E8EF);

  static const darkBg = Color(0xFF0E1016);
  static const darkSurface = Color(0xFF181B24);
  static const darkText = Color(0xFFF2F4F7);
  static const darkMuted = Color(0xFF98A2B3);
  static const darkBorder = Color(0xFF272B37);

  static LinearGradient _gradient(List<Color> c) => LinearGradient(
        colors: c.length == 1 ? [c.first, c.first] : c,
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  /// The website's brand gradient (customer panel hero): splash, landing, account header.
  static LinearGradient get brandGradient => _gradient(store.brand);

  /// The website's header band.
  /// Left to right, as the website draws it.
  static LinearGradient get headerGradient => LinearGradient(
        colors: store.header.length == 1 ? [store.header.first, store.header.first] : store.header,
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      );

  static const saleGradient = LinearGradient(
    colors: [Color(0xFFFF6B2C), Color(0xFFFF3D6E)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final dark = b == Brightness.dark;
    final bg = dark ? AppColors.darkBg : AppColors.lightBg;
    final surface = dark ? AppColors.darkSurface : Colors.white;
    final text = dark ? AppColors.darkText : AppColors.lightText;
    final muted = dark ? AppColors.darkMuted : AppColors.lightMuted;
    final border = dark ? AppColors.darkBorder : AppColors.lightBorder;

    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: b,
    ).copyWith(
      primary: dark ? Color.lerp(AppColors.primary, Colors.white, 0.35)! : AppColors.primary,
      onPrimary: Colors.white,
      secondary: AppColors.accent,
      onSecondary: AppColors.onAccent,
      error: AppColors.danger,
      surface: surface,
      onSurface: text,
      onSurfaceVariant: muted,
      outline: border,
      outlineVariant: border,
      surfaceContainerHighest: dark ? const Color(0xFF222634) : const Color(0xFFF0F1F6),
      surfaceContainerHigh: dark ? const Color(0xFF1E212C) : const Color(0xFFF4F5F9),
      surfaceContainer: dark ? const Color(0xFF1B1E28) : const Color(0xFFF7F8FB),
      surfaceContainerLow: dark ? const Color(0xFF15171F) : const Color(0xFFFAFBFC),
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      splashFactory: InkSparkle.splashFactory,
    );

    final tt = base.textTheme.apply(bodyColor: text, displayColor: text);
    OutlineInputBorder ob(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: c, width: w),
        );

    return base.copyWith(
      textTheme: tt.copyWith(
        titleLarge: tt.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.2),
        titleMedium: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        titleSmall: tt.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        headlineSmall: tt.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.4),
        headlineMedium: tt.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
        bodySmall: tt.bodySmall?.copyWith(color: muted),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: tt.titleLarge?.copyWith(fontSize: 19, fontWeight: FontWeight.w700),
      ),
      // cards: no border, a soft shadow (as on the website)
      cardTheme: CardThemeData(
        color: surface,
        elevation: 1.5,
        shadowColor: Colors.black.withValues(alpha: dark ? 0.5 : 0.12),
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: TextStyle(color: muted),
        border: ob(border),
        enabledBorder: ob(border),
        focusedBorder: ob(scheme.primary, 1.6),
        errorBorder: ob(AppColors.danger),
        focusedErrorBorder: ob(AppColors.danger, 1.6),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          foregroundColor: AppColors.store.onHeader,
          backgroundBuilder: _headerFill,
          minimumSize: const Size(64, 42),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          iconSize: 18,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 42),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          iconSize: 18,
          side: BorderSide(color: border),
          foregroundColor: text,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4))),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4))),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: surface,
        side: BorderSide(color: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        labelStyle: TextStyle(color: text, fontWeight: FontWeight.w500),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primary.withValues(alpha: 0.12),
        indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? scheme.primary : muted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? scheme.primary : muted),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(4)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: muted,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.primary,
        unselectedLabelColor: muted,
        indicatorColor: scheme.primary,
        dividerColor: border,
        labelStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }
}
