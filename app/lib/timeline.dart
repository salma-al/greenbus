import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'theme.dart';
import 'widgets.dart';

/// The one stop timeline, shared by the Live map card and the Lock Screen card:
/// the bus (BUS tag), the next stops, then your stop.
enum StopState { passed, bus, more, next, pickup, work }

enum TimelineLine { none, solid, dashed }

/// Colours for a timeline on a given card.
class TimelineColors {
  const TimelineColors({
    required this.bg,
    required this.fg,
    required this.muted,
    required this.solid,
    required this.dash,
    required this.ring,
    required this.light,
    this.targetStop = false,
    this.busHalo = true,
  });

  /// The card's background, used inside hollow dots.
  final Color bg;
  final Color fg;
  final Color muted;

  /// Line behind the bus and passed dots.
  final Color solid;
  final Color dash;

  /// Ring around your stop.
  final Color ring;
  final bool light;

  /// Your stop drawn as a filled target (Lock Screen card) instead of a hollow ring.
  final bool targetStop;

  /// A soft accent glow around the bus dot (Live map), none on the Lock Screen card.
  final bool busHalo;

  /// The light Lock Screen card.
  static const lockLight = TimelineColors(
    bg: Colors.white,
    fg: GB.ink,
    muted: GB.muted,
    solid: GB.ink,
    dash: Color(0xFFB9BDB3),
    ring: GB.ink,
    light: true,
    targetStop: true,
    busHalo: false,
  );

  /// The dark Lock Screen card.
  static const lockDark = TimelineColors(
    bg: GB.ink,
    fg: Colors.white,
    muted: GB.mutedOnInk,
    solid: GB.accent,
    dash: GB.inkLine,
    ring: Colors.white,
    light: false,
    targetStop: true,
    busHalo: false,
  );
}

class _Colors extends InheritedWidget {
  const _Colors({required this.colors, required super.child});
  final TimelineColors colors;

  @override
  bool updateShouldNotify(_Colors old) => old.colors != colors;
}

/// A column of [StopRow]s drawn with [colors].
class StopTimeline extends StatelessWidget {
  const StopTimeline({super.key, required this.colors, required this.children});
  final TimelineColors colors;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => _Colors(
    colors: colors,
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
  );
}

class StopRow extends StatelessWidget {
  const StopRow({super.key, required this.name, required this.trailing, required this.state, required this.above, required this.below});
  final String name;
  final String trailing;
  final StopState state;
  final TimelineLine above;
  final TimelineLine below;

  @override
  Widget build(BuildContext context) {
    final p = context.dependOnInheritedWidgetOfExactType<_Colors>()?.colors ?? TimelineColors.lockLight;
    final dot = switch (state) {
      StopState.passed => Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: p.solid, shape: BoxShape.circle),
      ),
      StopState.bus => Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: GB.accent,
          shape: BoxShape.circle,
          border: p.light ? Border.all(color: GB.ink, width: 2) : null,
          boxShadow: !p.busHalo ? null : [BoxShadow(color: GB.accent.withValues(alpha: p.light ? 0.35 : 0.2), spreadRadius: 4)],
        ),
      ),
      StopState.more => const SizedBox(width: 8, height: 8),
      StopState.next => Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: p.bg,
          shape: BoxShape.circle,
          border: Border.all(color: p.muted, width: 1.5),
        ),
      ),
      StopState.work => Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(color: p.ring, shape: BoxShape.circle),
        child: Icon(Symbols.work, size: 11, color: p.bg),
      ),
      StopState.pickup =>
        p.targetStop
            ? Container(
                width: 15,
                height: 15,
                padding: const EdgeInsets.all(1.5),
                decoration: BoxDecoration(color: p.ring, shape: BoxShape.circle),
                child: Container(
                  decoration: BoxDecoration(
                    color: p.ring,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.bg, width: 2.5),
                  ),
                ),
              )
            : Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: p.bg,
                  shape: BoxShape.circle,
                  border: Border.all(color: p.ring, width: 2.5),
                ),
              ),
    };
    final strong = state == StopState.bus || state == StopState.pickup || state == StopState.work;
    final dim = state == StopState.passed || state == StopState.more;
    return SizedBox(
      height: 30,
      child: Row(
        children: [
          SizedBox(
            width: 16,
            height: 30,
            child: CustomPaint(
              painter: _TimelinePainter(above, below, p.solid, p.dash),
              child: Center(child: dot),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, fontWeight: strong ? FontWeight.w600 : FontWeight.w400, color: dim ? p.muted : p.fg),
                  ),
                ),
                if (state == StopState.bus) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(color: GB.accent, borderRadius: BorderRadius.circular(6)),
                    child: const Text(
                      'BUS',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: GB.ink),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          ApproxText(
            trailing,
            style: num(13, weight: strong ? FontWeight.w600 : FontWeight.w400, color: state == StopState.pickup || state == StopState.work ? p.fg : p.muted),
          ),
        ],
      ),
    );
  }
}

class _TimelinePainter extends CustomPainter {
  _TimelinePainter(this.above, this.below, this.solid, this.dash);
  final TimelineLine above;
  final TimelineLine below;
  final Color solid;
  final Color dash;

  void _segment(Canvas canvas, double x, double y0, double y1, TimelineLine kind) {
    if (kind == TimelineLine.none) return;
    if (kind == TimelineLine.solid) {
      canvas.drawRect(Rect.fromLTRB(x - 1, y0, x + 1, y1), Paint()..color = solid);
      return;
    }
    final paint = Paint()..color = dash;
    for (var y = y0; y < y1; y += 6) {
      canvas.drawRect(Rect.fromLTRB(x - 1, y, x + 1, (y + 3).clamp(y0, y1)), paint);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    _segment(canvas, x, 0, size.height / 2, above);
    _segment(canvas, x, size.height / 2, size.height, below);
  }

  @override
  bool shouldRepaint(_TimelinePainter old) => old.above != above || old.below != below || old.solid != solid || old.dash != dash;
}
