import 'package:material_ui/material_ui.dart';

import 'feed.dart';
import 'prefs.dart';
import 'theme.dart';

/// Gives every screen the rider's settings and the live feed.
class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.prefs, required this.feed, required super.child});

  final Prefs prefs;
  final Feed feed;

  static AppScope of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  @override
  bool updateShouldNotify(AppScope old) => old.prefs != prefs || old.feed != feed;
}

/// Rebuilds when settings or live data change.
class Live extends StatelessWidget {
  const Live({super.key, required this.builder});
  final Widget Function(BuildContext context, Prefs prefs, Feed feed) builder;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListenableBuilder(listenable: Listenable.merge([s.prefs, s.feed]), builder: (context, _) => builder(context, s.prefs, s.feed));
  }
}

TextStyle num(double size, {FontWeight weight = FontWeight.w600, Color? color, double? height}) => TextStyle(
  fontFamily: GB.font, // must be set with a fallback list, or the fallback replaces it
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
  letterSpacing: size >= 24 ? -0.02 * size : null,
  fontFeatures: GB.tabular,
  fontFamilyFallback: GB.fallback,
);

/// Spans for [text] where every ≈ is drawn smaller (0.62em, weight 500) and raised
/// 0.14em, as in the design. [style] must carry the font size.
List<InlineSpan> approxSpans(String text, TextStyle style) {
  final size = style.fontSize ?? 14;
  final parts = text.split('≈');
  return [
    for (var i = 0; i < parts.length; i++) ...[
      if (i > 0)
        WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: Transform.translate(
            offset: Offset(0, -0.14 * size),
            child: Padding(
              padding: EdgeInsets.only(right: 0.04 * size),
              child: Text(
                '≈',
                style: style.copyWith(fontSize: 0.62 * size, fontWeight: FontWeight.w500, letterSpacing: 0),
              ),
            ),
          ),
        ),
      if (parts[i].isNotEmpty) TextSpan(text: parts[i], style: style),
    ],
  ];
}

/// A [Text] whose ≈ signs follow the design's small, raised style.
class ApproxText extends StatelessWidget {
  const ApproxText(this.text, {super.key, this.style, this.textAlign, this.maxLines, this.overflow});
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    if (!text.contains('≈')) return Text(text, style: style, textAlign: textAlign, maxLines: maxLines, overflow: overflow);
    final base = DefaultTextStyle.of(context).style.merge(style);
    return Semantics(
      label: text.replaceAll('≈', 'about '),
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(children: approxSpans(text, base)),
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
      ),
    );
  }
}

/// "Live, updated 2 s ago" and friends. Always shown wherever live data is.
class FreshnessPill extends StatefulWidget {
  const FreshnessPill({super.key, this.onDark = false, this.long = true});
  final bool onDark;
  final bool long;

  @override
  State<FreshnessPill> createState() => _FreshnessPillState();
}

class _FreshnessPillState extends State<FreshnessPill> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Live(
      builder: (context, prefs, feed) {
        final f = feed.freshness;
        final age = feed.ageSeconds ?? 0;
        final (Color dot, String text) = switch (f) {
          Freshness.live => (GB.accent, widget.long ? 'Live, updated $age s ago' : 'Live, $age s ago'),
          Freshness.slow => (GB.saffron, 'Slow, data is $age s old'),
          Freshness.noConnection => (GB.coral, 'No connection'),
          Freshness.offHours => (GB.mutedOnInk, 'Off hours, buses start ≈5:00'),
          Freshness.loading => (GB.mutedOnInk, 'Connecting…'),
        };
        final animate = f == Freshness.live && !MediaQuery.of(context).disableAnimations;
        if (animate && !_pulse.isAnimating) _pulse.repeat();
        if (!animate && _pulse.isAnimating) _pulse.stop();
        final bg = widget.onDark ? GB.inkInner : Colors.white;
        final fg = widget.onDark ? Colors.white : GB.ink;
        return Semantics(
          liveRegion: false,
          label: text,
          child: ExcludeSemantics(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(GB.pill)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: _pulse,
                    builder: (context, _) => Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: dot,
                        shape: BoxShape.circle,
                        boxShadow: animate
                            ? [
                                BoxShadow(
                                  color: dot.withValues(alpha: 0.75 * (1 - _pulse.value)),
                                  spreadRadius: 7 * _pulse.value,
                                ),
                              ]
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    text,
                    style: num(13, weight: FontWeight.w500, color: fg),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A 48 px round icon button (Close, Back, Centre on me).
class SquareButton extends StatelessWidget {
  const SquareButton({super.key, required this.icon, required this.label, required this.onTap, this.background, this.color});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? background;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: background ?? context.gb.fill,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 48, height: 48, child: Icon(icon, size: 22, color: color ?? context.gb.text)),
        ),
      ),
    );
  }
}

class CloseSquare extends StatelessWidget {
  const CloseSquare({super.key, this.onDark = false});
  final bool onDark;

  @override
  Widget build(BuildContext context) => SquareButton(
    icon: Icons.close,
    label: 'Close',
    onTap: () => Navigator.of(context).maybePop(),
    background: onDark ? GB.inkInner : null,
    color: onDark ? Colors.white : null,
  );
}

/// The small (i) next to a label.
class InfoButton extends StatelessWidget {
  const InfoButton({super.key, required this.label, required this.onTap, this.color});
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: onTap,
    constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
    padding: EdgeInsets.zero,
    icon: Icon(Icons.info_outline, size: 20, color: color ?? context.gb.muted),
  );
}

/// Opens a sheet that closes with its Close button, a swipe down, or Android back.
Future<T?> showGbSheet<T>(BuildContext context, {required String title, required Widget Function(BuildContext) builder}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    backgroundColor: context.gb.page,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(GB.radius))),
    builder: (context) => Padding(
      padding: EdgeInsets.fromLTRB(16, 10, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 5,
              decoration: BoxDecoration(color: context.gb.fill, borderRadius: BorderRadius.circular(3)),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w500, letterSpacing: -0.5)),
              ),
              const CloseSquare(),
            ],
          ),
          const SizedBox(height: 12),
          Flexible(child: SingleChildScrollView(child: builder(context))),
        ],
      ),
    ),
  );
}

/// "How pickups work": the three-step guide, used from Home, the map and Settings.
class PickupGuide extends StatelessWidget {
  const PickupGuide({super.key});

  static Future<void> show(BuildContext context) {
    final prefs = AppScope.of(context).prefs;
    return showGbSheet(context, title: 'How pickups work', builder: (_) => const PickupGuide()).then((_) => prefs.markPickupGuideSeen());
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const PickupGuideSteps(),
      const SizedBox(height: 4),
      PrimaryButton(label: 'Got it', onTap: () => Navigator.of(context).maybePop()),
    ],
  );
}

class PickupGuideSteps extends StatelessWidget {
  const PickupGuideSteps({super.key});

  static const steps = [
    'Buses stop anywhere on the route, so there are no fixed stops.',
    'On the Live map, press and hold where you wait. The pin snaps to the bus line.',
    'Times are counted to that spot. Station names are only landmarks.',
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < steps.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: GB.accent, shape: BoxShape.circle),
                child: Text('${i + 1}', style: num(15, color: GB.ink)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(steps[i], style: const TextStyle(fontSize: 16, height: 1.35)),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, required this.onTap, this.secondary = false});
  final String label;
  final VoidCallback? onTap;
  final bool secondary;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 58,
    child: FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: secondary ? context.gb.fill : GB.accent,
        foregroundColor: secondary ? context.gb.text : GB.ink,
        disabledBackgroundColor: context.gb.fill,
        shape: const StadiumBorder(),
        textStyle: TextStyle(fontFamily: GB.font, fontSize: 17, fontWeight: secondary ? FontWeight.w500 : FontWeight.w600),
      ),
      child: Text(label),
    ),
  );
}

/// Floating black tab bar: the current tab is a lime pill with its name, the others are round.
class GbTabBar extends StatelessWidget {
  const GbTabBar({super.key, required this.index, required this.onSelect});
  final int index;
  final ValueChanged<int> onSelect;

  static const tabs = [
    (Icons.home_outlined, 'Home'),
    (Icons.map_outlined, 'Live map'),
    (Icons.notifications_none, 'Alerts'),
    (Icons.settings_outlined, 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: GB.ink,
        borderRadius: BorderRadius.circular(GB.islandRadius),
        boxShadow: const [BoxShadow(color: Color(0x4D111311), blurRadius: 30, offset: Offset(0, 10))],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown, // very large text on a narrow phone shrinks the bar instead of clipping it
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < tabs.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Semantics(
                selected: i == index,
                button: true,
                label: tabs[i].$2,
                child: ExcludeSemantics(
                  child: Material(
                    color: i == index ? GB.accent : GB.inkInner,
                    borderRadius: BorderRadius.circular(GB.islandItemRadius),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(GB.islandItemRadius),
                      onTap: () => onSelect(i),
                      child: AnimatedSize(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        child: Container(
                          height: 60,
                          constraints: const BoxConstraints(minWidth: 60),
                          padding: EdgeInsets.symmetric(horizontal: i == index ? 18 : 0),
                          alignment: Alignment.center,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(tabs[i].$1, size: 22, color: i == index ? GB.ink : Colors.white),
                              if (i == index) ...[
                                const SizedBox(width: 8),
                                Text(
                                  tabs[i].$2,
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: GB.ink),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Minutes since midnight → "17:47".
String hhmm(int minutes) {
  final m = ((minutes % 1440) + 1440) % 1440;
  return '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}';
}

String clock(DateTime t) => hhmm(t.hour * 60 + t.minute);

/// iOS-style round toggle, 50 x 30: accent track with a dark thumb when on.
class GbToggle extends StatelessWidget {
  const GbToggle({super.key, required this.value, required this.onChanged, required this.label, this.dense = false});
  final bool value;
  final bool dense; // no extra touch padding above and below
  final ValueChanged<bool> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final offTrack = dark ? const Color(0xFF3A3F37) : const Color(0xFFD5D8D0);
    return Semantics(
      toggled: value,
      label: label,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: dense ? 1 : 9), // 48 px touch target unless dense
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            width: 50,
            height: 30,
            padding: const EdgeInsets.all(3),
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            decoration: BoxDecoration(color: value ? GB.accent : offTrack, borderRadius: BorderRadius.circular(GB.pill)),
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(color: value ? GB.ink : Colors.white, shape: BoxShape.circle),
            ),
          ),
        ),
      ),
    );
  }
}
