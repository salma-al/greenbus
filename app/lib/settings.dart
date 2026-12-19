import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'geo.dart';
import 'my_trips.dart';
import 'onboarding.dart';
import 'prefs.dart';
import 'ride_home.dart';
import 'logo.dart';
import 'theme.dart';
import 'widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, this.onOpenTab});
  final ValueChanged<int>? onOpenTab;

  VoidCallback? _openMap(BuildContext context) => onOpenTab == null
      ? null
      : () {
          Navigator.of(context).popUntil((r) => r.isFirst);
          onOpenTab!(1);
        };

  @override
  Widget build(BuildContext context) {
    return Live(
      builder: (context, prefs, feed) {
        final c = context.gb;
        final model = feed.routeFor(prefs.line);
        String dest(String dir) => model == null ? (dir == 'go' ? 'Nasr City' : 'October') : model.destination(dir == 'go' ? Direction.go : Direction.back);

        return ListView(
          padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 14, 16, 120),
          children: [
            Semantics(
              header: true,
              child: const Text('Settings', style: TextStyle(fontSize: 40, fontWeight: FontWeight.w500, letterSpacing: -1.4)),
            ),
            const _Section('Appearance', icon: Symbols.palette),
            _Segments<ThemeMode>(
              values: const [ThemeMode.system, ThemeMode.light, ThemeMode.dark],
              labels: const ['System', 'Light', 'Dark'],
              icons: const [Symbols.desktop_windows, Symbols.light_mode, Symbols.dark_mode],
              selected: prefs.themeMode,
              onSelect: prefs.setThemeMode,
            ),
            const _Section('Account', icon: Symbols.person),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: ProfileAvatar(name: prefs.name, size: 64),
              ),
            ),
            TextFormField(
              initialValue: prefs.name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Your name, for the greeting',
                filled: true,
                fillColor: c.fill,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(GB.radius), borderSide: BorderSide.none),
              ),
              onChanged: prefs.setName,
            ),
            const SizedBox(height: 8),
            _ToggleCard(
              children: [
                InkWell(
                  onTap: () => WelcomeScreen.options(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Signed in with',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: c.text),
                          ),
                        ),
                        Text(switch (prefs.signedInWith) {
                          'google' => 'Google',
                          'facebook' => 'Facebook',
                          'email' => 'Email',
                          _ => 'Guest',
                        }, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.text)),
                        const SizedBox(width: 4),
                        Icon(Symbols.chevron_right, size: 18, color: c.muted),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const _Section('Lock Screen', icon: Symbols.lock),
            _LockPreview(prefs: prefs),
            const SizedBox(height: 10),
            _Segments<String>(
              values: const ['match', 'light', 'dark'],
              labels: const ['Match app', 'Light', 'Dark'],
              selected: prefs.lockStyle,
              onSelect: prefs.setLockStyle,
            ),
            const SizedBox(height: 10),
            _ToggleCard(
              children: [
                _Toggle(prefs, 'where', 'Where the bus is now', '“at Kasr El Aini”'),
                _Toggle(prefs, 'stopsLeft', 'Stops on the way', 'A dotted line from the bus to your stop'),
                _Toggle(prefs, 'updated', 'Live dot', 'A green dot while the position is live', last: true),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Counts down to your morning or evening stop (set in My trips). With no stops set it follows the whole route.',
              style: TextStyle(fontSize: 13, height: 1.35, color: c.muted),
            ),
            const _Section('How alerts reach you', icon: Symbols.notifications_active),
            _ToggleCard(
              children: [
                _ToggleRow(title: 'Lock Screen countdown', subtitle: 'Counts down to your bus', value: prefs.countdownOn, onChanged: prefs.setCountdown),
                _ToggleRow(title: 'Push notification', subtitle: 'One message when an alert fires', value: prefs.pushOn, onChanged: prefs.setPush, last: true),
              ],
            ),
            const SizedBox(height: 8),
            const NoteBox(
              title: 'Phone app only',
              text: 'Pick one, both or none. This works in the iPhone and Android app, not in the web page.',
              icon: Symbols.phone_iphone,
            ),
            const _Section('My trips', icon: Symbols.route),
            Text('Only the line is required (G1 by default). Everything else is optional.', style: TextStyle(fontSize: 14, color: c.muted)),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
              decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(12)),
              child: Column(
                children: [
                  for (final (i, row) in [
                    ('Line', prefs.line, Symbols.directions_bus),
                    ('Morning', 'To ${dest(prefs.morningDir)}', Symbols.wb_sunny),
                    ('Evening', 'To ${dest(prefs.eveningDir)}', Symbols.nights_stay),
                    ('Stops', _stopsSummary(prefs), Symbols.place),
                    ('Work day', workdayLabel(prefs.workdayMinutes), Symbols.schedule),
                  ].indexed)
                    _TripRow(
                      icon: row.$3,
                      label: row.$1,
                      value: row.$2,
                      last: i == 4,
                      onTap: () => MyTripsScreen.open(context, onOpenMap: _openMap(context)),
                    ),
                ],
              ),
            ),
            const _Section('Privacy', icon: Symbols.shield),
            _ToggleCard(
              children: [
                _ToggleRow(
                  title: 'Location',
                  subtitle: 'Finds you on the route and times your bus. Stays on your phone.',
                  value: prefs.locationAllowed,
                  last: true,
                  onChanged: (v) {
                    if (v && !prefs.locationAsked) {
                      LocationScreen.open(context);
                    } else {
                      prefs.setLocation(v);
                    }
                  },
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _TripRow extends StatelessWidget {
  const _TripRow({required this.icon, required this.label, required this.value, required this.last, required this.onTap});
  final IconData icon;
  final String label;
  final String value;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: Theme.of(context).brightness == Brightness.dark ? GB.inkLine : const Color(0xFFDFE1DB))),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: c.muted),
            const SizedBox(width: 10),
            Text(label, style: TextStyle(fontSize: 15, color: c.muted)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Symbols.chevron_right, size: 20, color: c.muted),
          ],
        ),
      ),
    );
  }
}

/// "Home Tahrir · Work Rabaa", or what is missing.
String _stopsSummary(Prefs prefs) {
  final parts = [if (prefs.homeStop != null) 'Home ${prefs.homeStop!.label}', if (prefs.workStop != null) 'Work ${prefs.workStop!.label}'];
  return parts.isEmpty ? 'Optional' : parts.join(' · ');
}

class _Section extends StatelessWidget {
  const _Section(this.title, {required this.icon});
  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 26, bottom: 10),
    child: Semantics(
      header: true,
      child: Row(
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Segments<T> extends StatelessWidget {
  const _Segments({required this.values, required this.labels, required this.selected, required this.onSelect, this.icons});
  final List<T> values;
  final List<String> labels;
  final List<IconData>? icons;
  final T selected;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(GB.pill)),
      child: Row(
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Semantics(
                selected: values[i] == selected,
                button: true,
                child: Material(
                  color: values[i] == selected ? GB.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(GB.pill),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(GB.pill),
                    onTap: () => onSelect(values[i]),
                    child: SizedBox(
                      height: 44,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (icons != null) ...[Icon(icons![i], size: 18, color: values[i] == selected ? GB.ink : c.text), const SizedBox(width: 7)],
                          Flexible(
                            child: Text(
                              labels[i],
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: values[i] == selected ? FontWeight.w600 : FontWeight.w500,
                                color: values[i] == selected ? GB.ink : c.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A light grey card of toggle rows (light grey in light mode, never a black block).
class _ToggleCard extends StatelessWidget {
  const _ToggleCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
    decoration: BoxDecoration(color: context.gb.fill, borderRadius: BorderRadius.circular(9)),
    child: Column(children: children),
  );
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({required this.title, required this.subtitle, required this.value, required this.onChanged, this.last = false});
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: dark ? GB.inkLine : const Color(0xFFDFE1DB))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                Text(subtitle, style: TextStyle(fontSize: 13, color: context.gb.muted)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          GbToggle(value: value, label: title, dense: true, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle(this.prefs, this.keyName, this.title, this.subtitle, {this.last = false});
  final Prefs prefs;
  final String keyName;
  final String title;
  final String subtitle;
  final bool last;

  @override
  Widget build(BuildContext context) =>
      _ToggleRow(title: title, subtitle: subtitle, value: prefs.lockItems[keyName] ?? false, onChanged: (v) => prefs.setLockItem(keyName, v), last: last);
}

/// The Lock Screen card as it will look, on a stand-in wallpaper. It is the real card:
/// same layout and the same stop timeline as the Live map.
class _LockPreview extends StatelessWidget {
  const _LockPreview({required this.prefs});
  final Prefs prefs;

  @override
  Widget build(BuildContext context) {
    final appDark = Theme.of(context).brightness == Brightness.dark;
    final dark = prefs.lockStyle == 'dark' || (prefs.lockStyle == 'match' && appDark);
    return Semantics(
      label: 'Lock Screen preview',
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(9),
          gradient: const LinearGradient(
            begin: Alignment(-0.15, -1),
            end: Alignment(0.15, 1),
            stops: [0, 0.55, 1],
            colors: [Color(0xFF2F4A3B), Color(0xFF6E8F76), Color(0xFFC3D3B9)],
          ),
        ),
        child: LockCard(line: prefs.line, items: prefs.lockItems, dark: dark, stop: prefs.pickup?.label ?? 'Your stop'),
      ),
    );
  }
}

/// The Lock Screen countdown card (Live Activity / Live Update). Sleek: line pill, the countdown,
/// where the bus is, and one horizontal dotted line to your stop. Sample data until the phone app exists.
class LockCard extends StatelessWidget {
  const LockCard({super.key, required this.line, required this.items, required this.dark, required this.stop, this.alertChip});
  final String line;
  final Map<String, bool> items;
  final bool dark;
  final String stop;

  /// e.g. "10 min alert" when an alert started the countdown.
  final String? alertChip;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : GB.ink;
    final muted = dark ? GB.mutedOnInk : GB.muted;
    final where = items['where'] == true;
    final live = items['updated'] == true;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(color: dark ? GB.ink.withValues(alpha: 0.9) : Colors.white.withValues(alpha: 0.92), borderRadius: BorderRadius.circular(9)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 22,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                decoration: BoxDecoration(color: dark ? GB.accent : GB.ink, borderRadius: BorderRadius.circular(GB.pill)), // lime pill on the dark card
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Transform.rotate(angle: 0.7, child: Icon(Icons.navigation, size: 11, color: dark ? GB.ink : GB.accent)),
                    const SizedBox(width: 4),
                    Text(
                      line,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: dark ? GB.ink : GB.accent),
                    ),
                  ],
                ),
              ),
              if (alertChip != null) ...[
                const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: Container(
                    height: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(color: GB.accent, borderRadius: BorderRadius.circular(GB.pill)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Symbols.notifications, size: 12, color: GB.ink),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            alertChip!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: GB.ink),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 8),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (live) ...[
                      Semantics(
                        label: 'Live',
                        child: Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(color: dark ? GB.accent : GB.greenText, shape: BoxShape.circle),
                        ),
                      ),
                      if (where) const SizedBox(width: 5),
                    ],
                    if (where)
                      Flexible(
                        child: Text(
                          'at Kasr El Aini',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              ApproxText('≈4 min', style: num(32, color: fg, height: 1)),
              const SizedBox(width: 10),
              Expanded(
                child: ApproxText(
                  '$stop ≈7:56',
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: num(13, weight: FontWeight.w400, color: muted),
                ),
              ),
            ],
          ),
          if (items['stopsLeft'] == true) ...[
            const SizedBox(height: 10),
            Semantics(
              label: 'Bus progress towards your stop',
              child: SizedBox(
                height: 16,
                width: double.infinity,
                child: CustomPaint(painter: _LockLine(passed: 2, ahead: 3, dark: dark)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The shared dotted timeline, laid out horizontally: stops as small dots, a solid line up to
/// the bus (accent dot, dark ring), dotted after it, and your stop as a filled target at the end.
class _LockLine extends CustomPainter {
  _LockLine({required this.passed, required this.ahead, required this.dark});
  final int passed;
  final int ahead;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = dark ? Colors.white : GB.ink;
    final solid = dark ? GB.accent : GB.ink;
    final dash = dark ? GB.inkLine : const Color(0xFFB9BDB3);
    final bg = dark ? GB.ink : Colors.white;
    final hollow = dark ? GB.mutedOnInk : const Color(0xFF9A9F94);
    final n = passed + 1 + ahead + 1;
    final y = size.height / 2;
    double x(int i) => 7 + (size.width - 14) * i / (n - 1);
    final dashPaint = Paint()..color = dash;
    for (var px = x(0); px < x(n - 1); px += 6) {
      canvas.drawRect(Rect.fromLTRB(px, y - 1, (px + 3).clamp(px, x(n - 1)), y + 1), dashPaint);
    }
    canvas.drawRect(Rect.fromLTRB(x(0), y - 1, x(passed), y + 1), Paint()..color = solid);
    for (var i = 0; i < n; i++) {
      final c = Offset(x(i), y);
      if (i < passed) {
        canvas.drawCircle(c, 3.5, Paint()..color = solid);
      } else if (i == passed) {
        canvas.drawCircle(c, 7, Paint()..color = dark ? Colors.white : GB.ink);
        canvas.drawCircle(c, 4.5, Paint()..color = GB.accent);
      } else if (i < n - 1) {
        canvas.drawCircle(c, 3.5, Paint()..color = bg);
        canvas.drawCircle(
          c,
          2.75,
          Paint()
            ..color = hollow
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      } else {
        canvas.drawCircle(c, 8.5, Paint()..color = ink);
        canvas.drawCircle(c, 7, Paint()..color = bg);
        canvas.drawCircle(c, 4, Paint()..color = ink);
      }
    }
  }

  @override
  bool shouldRepaint(_LockLine old) => old.passed != passed || old.ahead != ahead || old.dark != dark;
}
