import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'auth.dart';
import 'feed.dart';
import 'prefs.dart';
import 'theme.dart';

/// Gives every screen the rider's settings and the live feed.
class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.prefs, required this.feed, this.auth = const NoAuth(), required super.child});

  final Prefs prefs;
  final Feed feed;
  final AuthService auth;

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
    icon: Symbols.close,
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
    icon: Icon(Symbols.info, size: 20, color: color ?? context.gb.muted),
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
    return showGbSheet(context, title: 'How stops work', builder: (_) => const PickupGuide()).then((_) => prefs.markPickupGuideSeen());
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
    'On the Live map, tap Set my stop and move the map until the pin is where you wait. It snaps to the bus line.',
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

/// Floating black tab bar. The current tab is an accent pill with its name; when you
/// switch, the pill stretches like a drop of liquid toward the new tab and settles
/// there (about 0.35 s, and no motion when Reduce Motion is on).
class GbTabBar extends StatefulWidget {
  const GbTabBar({super.key, required this.index, required this.onSelect});
  final int index;
  final ValueChanged<int> onSelect;

  static const tabs = [(Symbols.home, 'Home'), (Symbols.map, 'Live map'), (Symbols.notifications, 'Alerts'), (Symbols.settings, 'Settings')];

  @override
  State<GbTabBar> createState() => _GbTabBarState();
}

class _GbTabBarState extends State<GbTabBar> with SingleTickerProviderStateMixin {
  static const _item = 60.0, _gap = 6.0, _pad = 6.0;
  static const _label = TextStyle(fontFamily: GB.font, fontSize: 15, fontWeight: FontWeight.w600, color: GB.ink);
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 350), value: 1);
  late int _from = widget.index;

  @override
  void didUpdateWidget(GbTabBar old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      _from = old.index;
      if (MediaQuery.of(context).disableAnimations) {
        _c.value = 1;
      } else {
        _c.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _openWidth(int i, TextScaler scaler) {
    final tp = TextPainter(
      text: TextSpan(text: GbTabBar.tabs[i].$2, style: _label),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    return 18 + 22 + 8 + tp.width + 20;
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return Container(
      padding: const EdgeInsets.all(_pad),
      decoration: BoxDecoration(
        color: GB.ink,
        borderRadius: BorderRadius.circular(GB.islandRadius),
        boxShadow: const [BoxShadow(color: Color(0x4D111311), blurRadius: 30, offset: Offset(0, 10))],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown, // very large text on a narrow phone shrinks the bar instead of clipping it
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            final ease = Curves.easeInOutCubic.transform(t);
            final n = GbTabBar.tabs.length;
            // Item widths: the old tab closes while the new one opens.
            final widths = [
              for (var i = 0; i < n; i++)
                _item +
                    (_openWidth(i, scaler) - _item) *
                        (i == widget.index ? ease : (i == _from && _from != widget.index ? 1 - ease : (i == widget.index ? 1 : 0))),
            ];
            final lefts = <double>[];
            var x = 0.0;
            for (var i = 0; i < n; i++) {
              lefts.add(x);
              x += widths[i] + (i < n - 1 ? _gap : 0);
            }
            final total = x;
            // The blob: its leading edge runs ahead, its trailing edge follows late.
            final fromL = lefts[_from], fromR = lefts[_from] + widths[_from];
            final toL = lefts[widget.index], toR = lefts[widget.index] + widths[widget.index];
            final lead = Curves.easeOutCubic.transform(t);
            final trail = Curves.easeInOutCubic.transform(const Interval(0.3, 1).transform(t));
            final right = widget.index >= _from;
            final l = right ? fromL + (toL - fromL) * trail : fromL + (toL - fromL) * lead;
            final r = right ? fromR + (toR - fromR) * lead : fromR + (toR - fromR) * trail;
            final stretch = (lead - trail).clamp(0.0, 1.0); // 0 at rest, up to ~0.5 mid-move
            return SizedBox(
              width: total,
              height: _item,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _BlobPainter(l, r, stretch, [for (var i = 0; i < n; i++) Rect.fromLTWH(lefts[i], 0, widths[i], _item)])),
                  ),
                  for (var i = 0; i < n; i++)
                    Positioned(
                      left: lefts[i],
                      top: 0,
                      width: widths[i],
                      height: _item,
                      child: _TabItem(
                        icon: GbTabBar.tabs[i].$1,
                        label: GbTabBar.tabs[i].$2,
                        selected: i == widget.index,
                        // the icon turns dark once the blob covers it
                        onBlob: (lefts[i] + 30 > l && lefts[i] + 30 < r),
                        open: widths[i] > _item + 12,
                        labelStyle: _label,
                        onTap: () => widget.onSelect(i),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BlobPainter extends CustomPainter {
  _BlobPainter(this.left, this.right, this.stretch, this.items);
  final double left, right, stretch;
  final List<Rect> items; // the round dark buttons sit under the blob

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final under = Paint()..color = GB.inkInner;
    for (final r in items) {
      canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(h / 2)), under);
    }
    final paint = Paint()..color = GB.accent;
    final w = right - left;
    // Liquid neck: while stretched, the middle pinches in a little.
    final pinch = h * 0.18 * stretch;
    final r = h / 2;
    if (pinch < 0.5 || w < h * 1.6) {
      canvas.drawRRect(RRect.fromLTRBR(left, 0, right, h, Radius.circular(r)), paint);
      return;
    }
    final mid = (left + right) / 2;
    final path = Path()
      ..moveTo(left + r, 0)
      ..quadraticBezierTo(mid, pinch * 2, right - r, 0)
      ..arcToPoint(Offset(right - r, h), radius: Radius.circular(r))
      ..quadraticBezierTo(mid, h - pinch * 2, left + r, h)
      ..arcToPoint(Offset(left + r, 0), radius: Radius.circular(r))
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_BlobPainter old) => true;
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onBlob,
    required this.open,
    required this.labelStyle,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final bool onBlob;
  final bool open;
  final TextStyle labelStyle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: ExcludeSemantics(
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(GB.islandItemRadius),
          child: InkWell(
            borderRadius: BorderRadius.circular(GB.islandItemRadius),
            onTap: onTap,
            child: ClipRect(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 22, color: onBlob ? GB.ink : Colors.white),
                  if (open) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(label, maxLines: 1, overflow: TextOverflow.clip, softWrap: false, style: labelStyle),
                    ),
                  ],
                ],
              ),
            ),
          ),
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

/// iOS-style round toggle, 50 x 30: green track with a white knob when on.
class GbToggle extends StatelessWidget {
  const GbToggle({super.key, required this.value, required this.onChanged, required this.label, this.dense = false, this.onDark = false});
  final bool onDark; // off state on a black block
  final bool value;
  final bool dense; // no extra touch padding above and below
  final ValueChanged<bool> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final offTrack = dark || onDark ? const Color(0xFF3A3F37) : const Color(0xFFD5D8D0);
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
              decoration: BoxDecoration(
                color: value ? Colors.white : (onDark ? const Color(0xFF8A8F84) : Colors.white),
                shape: BoxShape.circle,
                boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 3, offset: Offset(0, 1))],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A dashed rounded-rectangle outline.
class DashedBorderPainter extends CustomPainter {
  DashedBorderPainter({required this.color, required this.radius});
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)).deflate(0.75));
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, (d + 5).clamp(0, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(DashedBorderPainter old) => old.color != color || old.radius != radius;
}

/// A note or guide: a light box with an accent bulb, a bold title and muted text.
/// Use it for explanations, so they read as help and not as data.
class NoteBox extends StatelessWidget {
  const NoteBox({super.key, required this.title, required this.text, this.icon = Symbols.lightbulb, this.link, this.onLink, this.dense = false});
  final String title;
  final String text;
  final IconData icon;

  /// Optional link under the text, e.g. "Turn it off in My trips".
  final String? link;
  final VoidCallback? onLink;

  /// A smaller note (less padding, smaller icon and text).
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      container: true,
      label: 'Note',
      child: Container(
        padding: dense ? const EdgeInsets.fromLTRB(12, 9, 12, 9) : const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF151714) : const Color(0xFFF6F7F2),
          border: Border.all(color: dark ? GB.inkLine : const Color(0xFFE6E8E1)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: dense ? 22 : 28,
              height: dense ? 22 : 28,
              decoration: const BoxDecoration(color: GB.accent, shape: BoxShape.circle),
              child: Icon(icon, size: dense ? 13 : 16, color: GB.ink),
            ),
            SizedBox(width: dense ? 10 : 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.text),
                  ),
                  const SizedBox(height: 2),
                  ApproxText(
                    text,
                    style: TextStyle(fontSize: dense ? 12 : 13, height: 1.4, color: c.muted),
                  ),
                  if (link != null)
                    Semantics(
                      link: true,
                      child: GestureDetector(
                        onTap: onLink,
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 4, bottom: 2),
                          child: Text(
                            link!,
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.text, decoration: TextDecoration.underline),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A small uppercase section label with an icon, e.g. "YOUR STOP".
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, required this.icon});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            Icon(icon, size: 14, color: c.muted),
            const SizedBox(width: 6),
            Text(
              text.toUpperCase(),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.7, color: c.muted),
            ),
          ],
        ),
      ),
    );
  }
}
