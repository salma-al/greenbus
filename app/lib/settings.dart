import 'package:material_ui/material_ui.dart';

import 'geo.dart';
import 'my_trips.dart';
import 'prefs.dart';
import 'ride_home.dart';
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
            const _Section('Appearance', icon: Icons.palette_outlined),
            _Segments<ThemeMode>(
              values: const [ThemeMode.system, ThemeMode.light, ThemeMode.dark],
              labels: const ['System', 'Light', 'Dark'],
              icons: const [Icons.desktop_windows_outlined, Icons.light_mode_outlined, Icons.dark_mode_outlined],
              selected: prefs.themeMode,
              onSelect: prefs.setThemeMode,
            ),
            const _Section('You', icon: Icons.person_outline),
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
            const _Section('Lock Screen', icon: Icons.lock_outline),
            _LockPreview(prefs: prefs),
            const SizedBox(height: 10),
            _Segments<String>(
              values: const ['match', 'light', 'dark'],
              labels: const ['Match app', 'Light', 'Dark'],
              selected: prefs.lockStyle,
              onSelect: prefs.setLockStyle,
            ),
            const SizedBox(height: 6),
            _Toggle(prefs, 'where', 'Where the bus is now', '"near Kasr El Aini"'),
            _Toggle(prefs, 'stopsLeft', 'Progress', 'The line under the time'),
            _Toggle(prefs, 'updated', 'Last updated', '"Live, 3 s"'),
            _Toggle(prefs, 'speed', 'Speed', '"31 km/h"'),
            _Toggle(prefs, 'autoStart', 'Start when an alert fires', 'Or only when you tap Follow'),
            const SizedBox(height: 8),
            const NoteBox(
              title: 'Phone app only',
              text: 'The Lock Screen bus works in the iPhone and Android app, not in the web page.',
              icon: Icons.phone_iphone,
            ),
            const _Section('My trips', icon: Icons.route_outlined),
            Text(
              'Home, Ride home and alerts use these. Pick a line and each trip\'s direction is set for you; change any of them.',
              style: TextStyle(fontSize: 14, color: c.muted),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
              decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(12)),
              child: Column(
                children: [
                  for (final (i, row) in [
                    ('Line', prefs.line, Icons.directions_bus_outlined),
                    ('Morning', 'To ${dest(prefs.morningDir)}', Icons.wb_sunny_outlined),
                    ('Evening', 'To ${dest(prefs.eveningDir)}', Icons.nights_stay_outlined),
                    (
                      'Stops',
                      prefs.pickups.isEmpty ? 'None yet' : prefs.pickups.map((p) => p.label.replaceFirst('near ', '')).join(', '),
                      Icons.place_outlined,
                    ),
                    ('Walk to stop', '${prefs.walkMinutes} min', Icons.directions_walk),
                    ('Work day', workdayLabel(prefs.workdayMinutes), Icons.work_outline),
                  ].indexed)
                    _TripRow(
                      icon: row.$3,
                      label: row.$1,
                      value: row.$2,
                      last: i == 5,
                      onTap: () => MyTripsScreen.open(context, onOpenMap: _openMap(context)),
                    ),
                ],
              ),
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
            Icon(Icons.chevron_right, size: 20, color: c.muted),
          ],
        ),
      ),
    );
  }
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
          Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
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

class _Toggle extends StatelessWidget {
  const _Toggle(this.prefs, this.keyName, this.title, this.subtitle);
  final Prefs prefs;
  final String keyName;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 16)),
              Text(subtitle, style: TextStyle(fontSize: 14, color: context.gb.muted)),
            ],
          ),
        ),
        GbToggle(value: prefs.lockItems[keyName] ?? false, label: title, onChanged: (v) => prefs.setLockItem(keyName, v)),
      ],
    ),
  );
}

class _LockPreview extends StatelessWidget {
  const _LockPreview({required this.prefs});
  final Prefs prefs;

  @override
  Widget build(BuildContext context) {
    final appDark = Theme.of(context).brightness == Brightness.dark;
    final dark = prefs.lockStyle == 'dark' || (prefs.lockStyle == 'match' && appDark);
    final card = dark ? GB.ink.withValues(alpha: 0.86) : Colors.white.withValues(alpha: 0.9);
    final fg = dark ? Colors.white : GB.ink;
    final muted = dark ? GB.mutedOnInk : GB.muted;
    final items = prefs.lockItems;
    final extra = [if (items['where'] == true) 'near Kasr El Aini', if (items['speed'] == true) '31 km/h'].join(' · ');
    return Semantics(
      label: 'Lock Screen preview',
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 22, 14, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          // a stand-in wallpaper, so the card is shown the way it sits on a phone
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2F4A3B), Color(0xFF6E8F76), Color(0xFFC3D3B9)],
          ),
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(20)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    height: 22,
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    decoration: BoxDecoration(color: GB.ink, borderRadius: BorderRadius.circular(GB.pill)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          prefs.line,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                        const SizedBox(width: 3),
                        const Icon(Icons.arrow_forward, size: 12, color: GB.accent),
                      ],
                    ),
                  ),
                  const Spacer(),
                  if (items['updated'] == true) ...[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(color: dark ? GB.accent : GB.greenText, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    Text('Live', style: TextStyle(fontSize: 12, color: muted)),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text.rich(TextSpan(children: approxSpans('≈4 min', num(30, color: fg)))),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'to Tahrir',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14, color: muted),
                    ),
                  ),
                ],
              ),
              if (extra.isNotEmpty)
                Text(
                  extra,
                  style: num(12, weight: FontWeight.w400, color: muted),
                ),
              if (items['stopsLeft'] == true) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 12,
                  child: CustomPaint(size: Size.infinite, painter: _LockProgress(0.7, fg, dark ? GB.inkLine : const Color(0xFFD5D8D0))),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One thin line: done part in the text colour, the bus as an accent dot, the pickup hollow at the end.
class _LockProgress extends CustomPainter {
  _LockProgress(this.progress, this.done, this.rest);
  final double progress;
  final Color done;
  final Color rest;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final end = size.width - 6;
    final at = 6 + (end - 6) * progress;
    final line = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(6, y), Offset(end, y), line..color = rest);
    canvas.drawLine(Offset(6, y), Offset(at, y), line..color = done);
    canvas.drawCircle(
      Offset(end, y),
      4.5,
      Paint()
        ..color = rest.withValues(alpha: 1)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      Offset(end, y),
      4.5,
      Paint()
        ..color = done
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawCircle(Offset(at, y), 6, Paint()..color = GB.accent);
    canvas.drawCircle(
      Offset(at, y),
      6,
      Paint()
        ..color = GB.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_LockProgress old) => old.progress != progress || old.done != done || old.rest != rest;
}
