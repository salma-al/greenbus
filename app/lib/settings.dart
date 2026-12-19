import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'geo.dart';
import 'my_trips.dart';
import 'prefs.dart';
import 'ride_home.dart';
import 'theme.dart';
import 'timeline.dart';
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
            const _Section('You', icon: Symbols.person),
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
                _Toggle(prefs, 'where', 'Where the bus is now', '“Bus at Kasr El Aini”'),
                _Toggle(prefs, 'stopsLeft', 'Stops left', 'The timeline of the next stops'),
                _Toggle(prefs, 'updated', 'Last updated', '“Live, 3 s”'),
                _Toggle(prefs, 'speed', 'Speed', '“31 km/h”'),
                _Toggle(prefs, 'autoStart', 'Start when an alert fires', 'Or only when you tap Follow', last: true),
              ],
            ),
            const _Section('Notifications', icon: Symbols.notifications),
            _ToggleCard(
              children: [
                _ToggleRow(
                  title: 'Countdown notification',
                  subtitle: 'When an alert fires, a notification counts down to the bus',
                  value: prefs.countdownNotification,
                  onChanged: prefs.setCountdownNotification,
                  last: true,
                ),
              ],
            ),
            const SizedBox(height: 8),
            const NoteBox(
              title: 'Phone app only',
              text: 'The Lock Screen countdown and notifications work in the iPhone and Android app, not in the web page.',
              icon: Symbols.phone_iphone,
            ),
            const _Section('My trips', icon: Symbols.route),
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
                    ('Line', prefs.line, Symbols.directions_bus),
                    ('Morning', 'To ${dest(prefs.morningDir)}', Symbols.wb_sunny),
                    ('Evening', 'To ${dest(prefs.eveningDir)}', Symbols.nights_stay),
                    ('Stops', prefs.pickups.isEmpty ? 'None yet' : prefs.pickups.map((p) => p.label.replaceFirst('near ', '')).join(', '), Symbols.place),
                    ('Work day', workdayLabel(prefs.workdayMinutes), Symbols.work),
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
        child: LockCard(line: prefs.line, items: prefs.lockItems, dark: dark),
      ),
    );
  }
}

/// The Lock Screen countdown card (Live Activity / Live Update). Sample data until the phone app exists.
class LockCard extends StatelessWidget {
  const LockCard({super.key, required this.line, required this.items, required this.dark});
  final String line;
  final Map<String, bool> items;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : GB.ink;
    final muted = dark ? GB.mutedOnInk : GB.muted;
    final where = items['where'] == true;
    final speed = items['speed'] == true;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: dark ? GB.ink.withValues(alpha: 0.9) : Colors.white.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(9)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 22,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(color: dark ? GB.inkInner : GB.ink, borderRadius: BorderRadius.circular(GB.pill)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Transform.rotate(angle: 0.7, child: const Icon(Icons.navigation, size: 11, color: GB.accent)),
                    const SizedBox(width: 4),
                    Text(
                      line,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: GB.accent),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                flex: 3,
                child: Container(
                  height: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(color: GB.accent, borderRadius: BorderRadius.circular(GB.pill)),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Symbols.notifications, size: 12, color: GB.ink),
                      SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          '10 min alert',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: GB.ink),
                        ),
                      ),
                    ],
                  ),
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
                Flexible(
                  flex: 2,
                  child: Text(
                    'Live, 3 s',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              ApproxText('≈4 min', style: num(32, color: fg, height: 1.05)),
              const SizedBox(width: 8),
              Expanded(
                child: ApproxText(
                  'at your stop ≈7:56',
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: num(13, weight: FontWeight.w400, color: muted),
                ),
              ),
            ],
          ),
          if (where || speed) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Symbols.directions_bus, size: 14, color: muted),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    [if (where) 'Bus at Kasr El Aini', if (speed) '31 km/h'].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: muted),
                  ),
                ),
              ],
            ),
          ],
          if (items['stopsLeft'] == true) ...[
            const SizedBox(height: 8),
            Text(
              '3 STOPS LEFT',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: muted, letterSpacing: 0.5),
            ),
            Semantics(
              label: 'Stops ahead',
              container: true,
              child: StopTimeline(
                colors: dark ? TimelineColors.lockDark : TimelineColors.lockLight,
                children: const [
                  StopRow(name: 'Kasr El Aini', trailing: 'now', state: StopState.bus, above: TimelineLine.none, below: TimelineLine.dashed),
                  StopRow(name: 'Garden City', trailing: '≈2 min', state: StopState.next, above: TimelineLine.dashed, below: TimelineLine.dashed),
                  StopRow(name: 'Your stop, near Tahrir', trailing: '≈4 min', state: StopState.pickup, above: TimelineLine.dashed, below: TimelineLine.none),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
