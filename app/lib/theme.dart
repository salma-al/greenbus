import 'package:material_ui/material_ui.dart';

/// Green and black design tokens (accent #90E144 chosen by Salma 2026-12-18, replacing lime).
class GB {
  static const ink = Color(0xFF111311); // black blocks, text on light
  static const inkInner = Color(0xFF1F221E); // controls inside black blocks
  static const inkLine = Color(0xFF3A3F37);
  static const accent = Color(0xFF90E144); // the one accent; always with dark text
  static const onAccentMuted = Color(0xFF1F3D0C); // secondary text on the accent
  static const accentTint = Color(0xFFE3F6D0); // soft accent fill on light
  static const greenText = Color(0xFF3E7A14); // green text and dots on light backgrounds
  static const danger = Color(0xFFE5484D); // delete
  static const grey = Color(0xFFEFF0EC); // grey fills on light
  static const muted = Color(0xFF5F645B); // secondary text on light
  static const mutedOnInk = Color(0xFFA3A89C); // secondary text on black
  static const mapLight = Color(0xFFF1F2EF);
  static const coral = Color(0xFFFF6B5E); // lost signal
  static const saffron = Color(0xFFF2A93B); // slow data

  // Corners (Salma, 2026-12-18): containers are sharper, controls are fully round.
  static const radius = 14.0; // containers: cards, tiles, sheets, panels, map cards
  static const radiusSmall = 8.0; // small containers inside containers
  static const pill = 999.0; // controls: buttons, chips, segmented controls, tab bar, live pill
  static const islandRadius = pill;
  static const islandItemRadius = pill;
  static const font = 'Outfit';
  static const fallback = ['GBSymbols']; // Outfit has no ≈ or ±
  static const tabular = [FontFeature.tabularFigures()];
}

/// Colours that flip between light and dark mode.
@immutable
class GBColors extends ThemeExtension<GBColors> {
  const GBColors({
    required this.page,
    required this.text,
    required this.muted,
    required this.fill,
    required this.block,
    required this.blockInner,
    required this.onBlock,
    required this.mutedOnBlock,
  });

  final Color page;
  final Color text;
  final Color muted;
  final Color fill; // grey pills and tiles
  final Color block; // the solid "black" blocks (stay near-black in dark mode, one step up)
  final Color blockInner;
  final Color onBlock;
  final Color mutedOnBlock;

  static const light = GBColors(
    page: Colors.white,
    text: GB.ink,
    muted: GB.muted,
    fill: GB.grey,
    block: GB.ink,
    blockInner: GB.inkInner,
    onBlock: Colors.white,
    mutedOnBlock: GB.mutedOnInk,
  );

  static const dark = GBColors(
    page: Color(0xFF0A0B0A),
    text: Color(0xFFF4F5F1),
    muted: GB.mutedOnInk,
    fill: Color(0xFF1F221E),
    block: Color(0xFF191B18),
    blockInner: Color(0xFF262924),
    onBlock: Colors.white,
    mutedOnBlock: GB.mutedOnInk,
  );

  @override
  GBColors copyWith() => this;

  @override
  GBColors lerp(ThemeExtension<GBColors>? other, double t) => t < 0.5 ? this : (other as GBColors? ?? this);
}

extension GBContext on BuildContext {
  GBColors get gb => Theme.of(this).extension<GBColors>()!;
}

ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.light ? GBColors.light : GBColors.dark;
  final base = ThemeData(
    brightness: brightness,
    fontFamily: GB.font,
    fontFamilyFallback: GB.fallback,
    scaffoldBackgroundColor: c.page,
    colorScheme: ColorScheme.fromSeed(seedColor: GB.accent, brightness: brightness, primary: GB.accent, onPrimary: GB.ink, surface: c.page, onSurface: c.text),
    extensions: [c],
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: c.text, displayColor: c.text),
    // Thin line icons (Material Symbols at weight 300 ≈ 1.5 px stroke at 24 px).
    iconTheme: base.iconTheme.copyWith(weight: 300, fill: 0),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : null),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? GB.accent : null),
    ),
  );
}
