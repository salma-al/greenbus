import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'geo.dart';
import 'onboarding.dart';
import 'prefs.dart';
import 'ride_home.dart';
import 'theme.dart';
import 'widgets.dart';

/// Settings › My trips: line, each trip's direction, pickups and timing.
class MyTripsScreen extends StatelessWidget {
  const MyTripsScreen({super.key, this.onOpenMap});

  /// Closes this screen and shows the Live map, to move a pickup.
  final VoidCallback? onOpenMap;

  static Future<void> open(BuildContext context, {VoidCallback? onOpenMap}) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => MyTripsScreen(onOpenMap: onOpenMap)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Live(
        builder: (context, prefs, feed) {
          final c = context.gb;
          String dest(String line, String dir) {
            final m = feed.routeFor(line);
            if (m == null) return dir == 'go' ? (line == 'G2' ? 'Koleyet El-Banat' : 'Nasr City') : 'October';
            return m.destination(dir == 'go' ? Direction.go : Direction.back);
          }

          final line = prefs.line;
          return ListView(
            padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 12, 16, 40),
            children: [
              Row(
                children: [SquareButton(icon: Symbols.arrow_back, label: 'Back', onTap: () => Navigator.of(context).maybePop())],
              ),
              const SizedBox(height: 14),
              Semantics(
                header: true,
                child: const Text('My trips', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w500, letterSpacing: -1)),
              ),
              const _Head('Line', icon: Symbols.directions_bus, 'Your bus line. Directions below are filled in from it.'),
              for (final l in const ['G1', 'G2']) ...[
                _LineCard(
                  line: l,
                  title: _routeTitle(feed.routeFor(l), l),
                  detail: _routeDetail(feed.routeFor(l)),
                  selected: l == line,
                  onTap: () => prefs.setLine(l),
                ),
                const SizedBox(height: 8),
              ],
              _Head('Directions', icon: Symbols.swap_horiz, 'Set from $line. Change them if your days are different.'),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(9)),
                child: Column(
                  children: [
                    _DirectionRow(
                      title: 'Morning trip',
                      sub: 'until 12:00',
                      labels: ['To ${dest(line, 'go')}', 'To ${dest(line, 'back')}'],
                      selected: prefs.morningDir,
                      onSelect: prefs.setMorningDir,
                    ),
                    Divider(height: 1, color: Theme.of(context).brightness == Brightness.dark ? GB.inkLine : const Color(0xFFDFE1DB)),
                    _DirectionRow(
                      title: 'Evening trip',
                      sub: 'after 12:00',
                      labels: ['To ${dest(line, 'go')}', 'To ${dest(line, 'back')}'],
                      selected: prefs.eveningDir,
                      onSelect: prefs.setEveningDir,
                    ),
                  ],
                ),
              ),
              const _Head('Stops', icon: Symbols.place, 'A pin on the route where you wait. The bus stops anywhere, so put it where you stand.'),
              if (prefs.pickups.isEmpty) _PickupRow(small: 'No stop set yet', title: 'Press and hold on the map', onChange: onOpenMap),
              for (var i = 0; i < prefs.pickups.length; i++) ...[
                _PickupRow(
                  small: _tripName(prefs, prefs.pickups[i]) + (i == prefs.usualPickup && prefs.pickups.length > 1 ? ' · usual' : ''),
                  title: _capital(prefs.pickups[i].label),
                  onChange: onOpenMap,
                  onTap: () => prefs.setUsualPickup(i),
                  onDelete: () => prefs.removePickup(i),
                ),
                const SizedBox(height: 8),
              ],
              _PickupRow(
                small: 'Work stop (optional)',
                title: prefs.workStop == null ? 'Not set' : _capital(prefs.workStop!.label),
                onChange: onOpenMap,
                onDelete: prefs.workStop == null ? null : () => prefs.setWorkStop(null),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
                child: Text(
                  'Where you get off in the morning. If it is set, Bus details shows when you reach it, and it marks your work area. Leave it empty and that line is hidden.',
                  style: TextStyle(fontSize: 13, height: 1.35, color: context.gb.muted),
                ),
              ),
              const _Head('Ride home', icon: Symbols.home, 'Optional. Suggests a bus home after your work day.'),
              _RideHomeToggle(prefs: prefs),
              const SizedBox(height: 8),
              _AutoLogToggle(prefs: prefs),
              const SizedBox(height: 8),
              _Stepper(
                icon: Symbols.work,
                label: 'Work day',
                sub: 'Counted from when you get to work',
                value: workdayLabel(prefs.workdayMinutes),
                lessTip: 'Shorter work day',
                moreTip: 'Longer work day',
                onLess: () => prefs.setWorkday(prefs.workdayMinutes - 30),
                onMore: () => prefs.setWorkday(prefs.workdayMinutes + 30),
              ),
            ],
          );
        },
      ),
    );
  }
}

String _capital(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String _tripName(Prefs prefs, Pickup p) {
  if (p.direction == prefs.morningDir) return 'Morning trip';
  if (p.direction == prefs.eveningDir) return 'Evening trip';
  return 'Other trips';
}

String _routeTitle(RouteModel? m, String line) {
  if (m == null) return line == 'G2' ? 'Hadayek October ↔ Koleyet El-Banat' : 'October ↔ Nasr City';
  return '${m.destination(Direction.back)} ↔ ${m.destination(Direction.go)}';
}

String _routeDetail(RouteModel? m) {
  if (m == null) return 'Loading the route…';
  final price = m.route.priceEgp;
  return '${m.route.stations.length} stations${price == null ? '' : ' · ${price.round()} EGP'}';
}

class _Head extends StatelessWidget {
  const _Head(this.title, this.sub, {required this.icon});
  final String title;
  final IconData icon;
  final String? sub;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 26, bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Row(
            children: [
              Icon(icon, size: 20),
              const SizedBox(width: 8),
              Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        if (sub != null) Text(sub!, style: TextStyle(fontSize: 14, color: context.gb.muted)),
      ],
    ),
  );
}

class _LineCard extends StatelessWidget {
  const _LineCard({required this.line, required this.title, required this.detail, required this.selected, required this.onTap});
  final String line;
  final String title;
  final String detail;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final fg = selected ? Colors.white : c.text;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      button: true,
      child: Material(
        color: selected ? c.block : c.fill,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Container(
            height: 84,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: selected ? GB.accent : c.page, borderRadius: BorderRadius.circular(16)),
                  child: Text(
                    line,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: selected ? GB.ink : c.text),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        // Outfit has no ↔, so draw it as an icon.
                        TextSpan(
                          children: [
                            for (final (i, part) in title.split(' ↔ ').indexed) ...[
                              if (i > 0)
                                WidgetSpan(
                                  alignment: PlaceholderAlignment.middle,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 5),
                                    child: Icon(Symbols.sync_alt, size: 15, color: fg),
                                  ),
                                ),
                              TextSpan(text: part),
                            ],
                          ],
                        ),
                        semanticsLabel: title.replaceAll('↔', 'to and from'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: fg),
                      ),
                      Text(
                        detail,
                        style: num(13, weight: FontWeight.w400, color: selected ? GB.mutedOnInk : c.muted),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? GB.accent : Colors.transparent,
                    border: selected ? null : Border.all(color: c.muted, width: 2),
                  ),
                  child: selected ? const Icon(Symbols.check, size: 16, color: GB.ink) : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DirectionRow extends StatelessWidget {
  const _DirectionRow({required this.title, required this.sub, required this.labels, required this.selected, required this.onSelect});
  final String title;
  final String sub;
  final List<String> labels;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final dark = Theme.of(context).brightness == Brightness.dark;
    const values = ['go', 'back'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
              Text(sub, style: TextStyle(fontSize: 13, color: c.muted)),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: dark ? c.blockInner : Colors.white, borderRadius: BorderRadius.circular(GB.pill)),
            child: Row(
              children: [
                for (var i = 0; i < 2; i++)
                  Expanded(
                    child: Semantics(
                      selected: values[i] == selected,
                      button: true,
                      label: '$title ${labels[i]}',
                      excludeSemantics: true,
                      child: Material(
                        color: values[i] == selected ? GB.accent : Colors.transparent,
                        borderRadius: BorderRadius.circular(GB.pill),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(GB.pill),
                          onTap: () => onSelect(values[i]),
                          child: SizedBox(
                            height: 40,
                            child: Center(
                              child: Text(
                                labels[i],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: values[i] == selected ? FontWeight.w600 : FontWeight.w500,
                                  color: values[i] == selected ? GB.ink : c.text,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PickupRow extends StatelessWidget {
  const _PickupRow({required this.small, required this.title, this.onChange, this.onTap, this.onDelete});
  final String small;
  final String title;
  final VoidCallback? onChange;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: c.fill,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        onLongPress: onDelete,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: dark ? c.blockInner : Colors.white, shape: BoxShape.circle),
                child: Icon(Symbols.place, size: 20, color: c.text),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(small, style: TextStyle(fontSize: 12, color: c.muted)),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              if (onDelete != null)
                IconButton(
                  tooltip: 'Delete stop',
                  onPressed: onDelete,
                  icon: Icon(Symbols.delete, color: c.muted),
                ),
              if (onChange != null)
                SizedBox(
                  height: 38,
                  child: FilledButton(
                    onPressed: onChange,
                    style: FilledButton.styleFrom(
                      backgroundColor: dark ? GB.accent : GB.ink,
                      foregroundColor: dark ? GB.ink : Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: const StadiumBorder(),
                    ),
                    child: const Text('Change on map', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.icon,
    required this.label,
    required this.sub,
    required this.value,
    required this.lessTip,
    required this.moreTip,
    required this.onLess,
    required this.onMore,
  });
  final IconData icon;
  final String label;
  final String sub;
  final String value;
  final String lessTip;
  final String moreTip;
  final VoidCallback onLess;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget round(IconData icon, String tip, VoidCallback onTap) => Semantics(
      button: true,
      label: tip,
      excludeSemantics: true,
      child: Material(
        color: dark ? c.blockInner : Colors.white,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 44, height: 44, child: Icon(icon, size: 20, color: c.text)),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(9)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 16, color: c.muted),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
                Text(sub, style: TextStyle(fontSize: 13, color: c.muted)),
              ],
            ),
          ),
          round(Symbols.remove, lessTip, onLess),
          SizedBox(
            width: 74,
            child: Text(value, textAlign: TextAlign.center, style: num(16)),
          ),
          round(Symbols.add, moreTip, onMore),
        ],
      ),
    );
  }
}

/// Logs the arrival at work from the phone's location, so nobody has to remember to enter it.
class _AutoLogToggle extends StatelessWidget {
  const _AutoLogToggle({required this.prefs});
  final Prefs prefs;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final needsStop = prefs.workStop == null;
    final needsLocation = !prefs.locationAllowed;
    final sub = needsStop
        ? 'Set a work stop first'
        : needsLocation
        ? 'Needs location'
        : 'Your arrival at work is logged for you';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
          decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(9)),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Log my arrival automatically', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    Text(sub, style: TextStyle(fontSize: 13, color: c.muted)),
                  ],
                ),
              ),
              GbToggle(
                value: prefs.autoLogArrival,
                label: 'Log my arrival automatically',
                onChanged: (v) {
                  if (v && needsStop) return; // the hint says what is missing
                  if (v && needsLocation) {
                    LocationScreen.open(context);
                    return;
                  }
                  prefs.setAutoLogArrival(v);
                },
              ),
            ],
          ),
        ),
        if (prefs.autoLogArrival) ...[
          const SizedBox(height: 8),
          const NoteBox(
            dense: true,
            title: 'How it decides',
            text: 'You are about 3 minutes inside your work area, moving along the route towards work, and a bus has just reached your work stop. Only your first arrival each day counts.',
            icon: Symbols.my_location,
          ),
        ],
      ],
    );
  }
}

/// Ride home is optional: when on, Home shows its tile.
class _RideHomeToggle extends StatelessWidget {
  const _RideHomeToggle({required this.prefs});
  final Prefs prefs;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(9)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Suggest a bus home', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                Text('Shows the best bus home on Home', style: TextStyle(fontSize: 13, color: c.muted)),
              ],
            ),
          ),
          GbToggle(value: prefs.rideHomeOn, label: 'Suggest a bus home', onChanged: prefs.setRideHome),
        ],
      ),
    );
  }
}
