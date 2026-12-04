import 'package:flutter/material.dart';

/// One cozy colour set. Every screen reads colours from here (via [AppPalette.of]),
/// so adding a theme is just adding one more entry to [AppPalette.all].
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.id,
    required this.name,
    required this.sprite,
    required this.brightness,
    required this.background,
    required this.paper,
    required this.primary,
    required this.onPrimary,
    required this.secondary,
    required this.ink,
    required this.inkSoft,
    required this.border,
    required this.dot,
    required this.tints,
    required this.success,
    required this.danger,
  });

  final String id;
  final String name;

  /// Pixel-art sprite shown next to the theme name (see lib/ui/pixel_art.dart).
  final String sprite;
  final Brightness brightness;
  final Color background; // page colour (the planner paper)
  final Color paper; // cards
  final Color primary;
  final Color onPrimary;
  final Color secondary;
  final Color ink; // main text
  final Color inkSoft; // secondary text
  final Color border;
  final Color dot; // dotted-grid dots
  /// Soft accent colours for tab labels, stickers and book cards (4 or more).
  final List<Color> tints;
  final Color success;
  final Color danger;

  bool get isDark => brightness == Brightness.dark;
  Color tint(int i) => tints[i % tints.length];

  static AppPalette of(BuildContext context) => Theme.of(context).extension<AppPalette>()!;

  // ---- the themes ----

  /// Default light. Matcha Latte · Botanist · Aquamarine · Pink Diamond · Basil.
  static const matcha = AppPalette(
    id: 'matcha',
    name: 'Matcha Latte',
    sprite: 'teacup',
    brightness: Brightness.light,
    background: Color(0xFFFBF8EF),
    paper: Color(0xFFFFFDF8),
    primary: Color(0xFF538376),
    onPrimary: Colors.white,
    secondary: Color(0xFF89D385),
    ink: Color(0xFF2E3B35),
    inkSoft: Color(0xFF6E7C74),
    border: Color(0xFFE4DDC9),
    dot: Color(0xFFE2DCCB),
    tints: [Color(0xFFD1EFBD), Color(0xFFBFE9F6), Color(0xFFF6DDF0), Color(0xFFFDE3B5), Color(0xFFF1B8D9)],
    success: Color(0xFF5DAE6B),
    danger: Color(0xFFD9644F),
  );

  /// Duck Egg · Hydrangea · Vetiver · Strawberry Shake · Basil.
  static const hydrangea = AppPalette(
    id: 'hydrangea',
    name: 'Hydrangea',
    sprite: 'hydrangea',
    brightness: Brightness.light,
    background: Color(0xFFF2F7F7),
    paper: Color(0xFFFFFFFF),
    primary: Color(0xFF4F7DAF),
    onPrimary: Colors.white,
    secondary: Color(0xFF538376),
    ink: Color(0xFF26363F),
    inkSoft: Color(0xFF627580),
    border: Color(0xFFD3E2E5),
    dot: Color(0xFFD5E3E6),
    tints: [Color(0xFFB8D5DA), Color(0xFFC9DCF5), Color(0xFFDDE7B8), Color(0xFFF6D0E5), Color(0xFF9EC0EB)],
    success: Color(0xFF538376),
    danger: Color(0xFFD0607A),
  );

  /// Mystic Melon · Cantaloupe · Kumquat · Orange Zest · Exocarp.
  static const melon = AppPalette(
    id: 'melon',
    name: 'Cantaloupe',
    sprite: 'melon',
    brightness: Brightness.light,
    background: Color(0xFFFFF9E9),
    paper: Color(0xFFFFFDF6),
    primary: Color(0xFFD9641F),
    onPrimary: Colors.white,
    secondary: Color(0xFF788417),
    ink: Color(0xFF3B371E),
    inkSoft: Color(0xFF7A7350),
    border: Color(0xFFF0E3BD),
    dot: Color(0xFFEDE3C2),
    tints: [Color(0xFFF6F1BC), Color(0xFFFDDDA6), Color(0xFFDDE4A0), Color(0xFFF7C99A), Color(0xFFFDCB7B)],
    success: Color(0xFF788417),
    danger: Color(0xFFC84A2A),
  );

  /// Default dark: deep basil green, soft matcha highlights.
  static const forest = AppPalette(
    id: 'forest',
    name: 'Forest Night',
    sprite: 'tree',
    brightness: Brightness.dark,
    background: Color(0xFF141B18),
    paper: Color(0xFF1D2622),
    primary: Color(0xFF89D385),
    onPrimary: Color(0xFF10261A),
    secondary: Color(0xFF6CD1F0),
    ink: Color(0xFFE6EFE8),
    inkSoft: Color(0xFFA2B3A9),
    border: Color(0xFF2E3B35),
    dot: Color(0xFF26312C),
    tints: [Color(0xFF2B4A3A), Color(0xFF23424C), Color(0xFF4A3A44), Color(0xFF4A4128), Color(0xFF3A4A2B)],
    success: Color(0xFF89D385),
    danger: Color(0xFFF08B7A),
  );

  /// Back in Black · Funkie Friday · Moonscape · Decanting · Mountain Heather.
  static const sakura = AppPalette(
    id: 'sakura',
    name: 'Sakura Night',
    sprite: 'blossom',
    brightness: Brightness.dark,
    background: Color(0xFF16131F),
    paper: Color(0xFF221E29),
    primary: Color(0xFFF0D9E4),
    onPrimary: Color(0xFF2A2230),
    secondary: Color(0xFFC1A0AC),
    ink: Color(0xFFF3E8EE),
    inkSoft: Color(0xFFB9A6B1),
    border: Color(0xFF3A3340),
    dot: Color(0xFF2A2531),
    tints: [Color(0xFF4A3F4B), Color(0xFF5A4350), Color(0xFF3F4A45), Color(0xFF4F4537), Color(0xFF806C79)],
    success: Color(0xFFA8D5A2),
    danger: Color(0xFFF2A0A0),
  );

  static const all = [matcha, hydrangea, melon, forest, sakura];
  static AppPalette byId(String id) => all.firstWhere((p) => p.id == id, orElse: () => matcha);

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) => (other is AppPalette && t > 0.5) ? other : this;
}
