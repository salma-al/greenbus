import 'package:flutter/semantics.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';

import 'geo.dart';
import 'prefs.dart';
import 'theme.dart';
import 'widgets.dart';

const _dayNames = {1: 'Mon', 2: 'Tue', 3: 'Wed', 4: 'Thu', 5: 'Fri', 6: 'Sat', 7: 'Sun'};

String daysLabel(List<int> days) {
  final set = days.toSet();
  if (set.containsAll([7, 1, 2, 3, 4]) && set.length == 5) return 'Sun to Thu';
  if (set.length == 7) return 'Every day';
  return [
    for (final d in [7, 1, 2, 3, 4, 5, 6])
      if (set.contains(d)) _dayNames[d],
  ].join(', ');
}

/// True while an alert is switched on and inside its days and hours.
bool alertActiveNow(SavedAlert a, DateTime now) {
  final m = now.hour * 60 + now.minute;
  return a.on && a.days.contains(now.weekday) && m >= a.from && m < a.to;
}

/// The switched-on alert that starts soonest: (alert, "7:00", "Sun" / "today" / "tomorrow"),
/// or "Watching" if one is running now. Null when no alert is on.
(SavedAlert, String, String?)? nextAlert(Prefs prefs, DateTime now) {
  (SavedAlert, String, String?)? best;
  var bestIn = 1 << 30;
  final m = now.hour * 60 + now.minute;
  for (final a in prefs.alerts.where((a) => a.on)) {
    if (alertActiveNow(a, now)) return (a, 'Watching', null);
    final start = a.kind == 'at' ? a.value : a.from;
    for (var i = 0; i <= 7; i++) {
      final day = now.add(Duration(days: i)).weekday;
      if (!a.days.contains(day) || (i == 0 && m >= start)) continue;
      final inMin = i * 1440 + start - m;
      if (inMin < bestIn) {
        bestIn = inMin;
        best = (a, hhmm(start), i == 0 ? 'today' : (i == 1 ? 'tomorrow' : _dayNames[day]));
      }
      break;
    }
  }
  return best;
}

/// "Watching" now, or when it next starts: "Next 7:00" today, "Next Sun 7:00" later.
String alertState(SavedAlert a, DateTime now) {
  if (!a.on) return 'Off';
  if (alertActiveNow(a, now)) return 'Watching';
  final m = now.hour * 60 + now.minute;
  if (a.days.contains(now.weekday) && m < a.from) return 'Next ${hhmm(a.kind == 'at' ? a.value : a.from)}';
  for (var i = 1; i <= 7; i++) {
    final day = now.add(Duration(days: i)).weekday;
    if (a.days.contains(day)) return 'Next ${i == 1 ? 'tomorrow' : _dayNames[day]} ${hhmm(a.kind == 'at' ? a.value : a.from)}';
  }
  return 'Off';
}

String _place(SavedAlert a, Prefs prefs) {
  if (a.pickupIndex >= prefs.pickups.length) return 'a removed stop';
  final label = prefs.pickups[a.pickupIndex].label;
  return label.startsWith('near ') ? label.substring(5) : label;
}

/// Short name: "Bus near Tahrir" or "10 min before Tahrir".
String alertTitle(SavedAlert a, Prefs prefs) => switch (a.kind) {
  'zone' => 'Bus near ${_place(a, prefs)}',
  'at' => '${hhmm(a.value)} bus ${_toWhere(a, prefs)}',
  _ => '${a.value} min before ${_place(a, prefs)}',
};

/// "to work" for the morning trip's direction, "home" for the evening one.
String _toWhere(SavedAlert a, Prefs prefs) {
  if (a.pickupIndex >= prefs.pickups.length) return 'near ${_place(a, prefs)}';
  final dir = prefs.pickups[a.pickupIndex].direction;
  if (dir == prefs.morningDir && dir != prefs.eveningDir) return 'to work';
  if (dir == prefs.eveningDir && dir != prefs.morningDir) return 'home';
  return 'near ${_place(a, prefs)}';
}

IconData alertIcon(SavedAlert a) => switch (a.kind) {
  'zone' => Icons.radar,
  'at' => Icons.alarm,
  _ => Icons.schedule,
};

/// How flexible an "At a time" alert is: the rider's own window, in minutes either side.
int atFlex(SavedAlert a) => (a.to - a.from) ~/ 2;

/// "Around 7:00 ±10 min". The ± is the window the rider chose, not a data estimate.
String atLabel(SavedAlert a) => 'Around ${hhmm(a.value)} ±${atFlex(a)} min';

/// For an "At a time" alert: among buses heading to the pickup, the one whose arrival is
/// closest to [target] (minutes since midnight) and within ±[flex] minutes. Null if none is.
Eta? pickAtTimeBus(List<Eta> etas, DateTime now, int target, int flex) {
  final nowMin = now.hour * 60 + now.minute;
  Eta? best;
  var bestGap = 1 << 30;
  for (final e in etas) {
    final gap = (nowMin + e.minutes - target).abs();
    if (gap <= flex && gap < bestGap) {
      best = e;
      bestGap = gap;
    }
  }
  return best;
}

/// When to send "leave now" for that bus: its arrival minus the walk to the pickup.
DateTime leaveAt(Eta bus, DateTime now, int walkMinutes) => now.add(Duration(minutes: bus.minutes - walkMinutes));

/// "500 m zone · Sun to Thu" or "Sun to Thu · 7:00 to 8:30".
String alertSchedule(SavedAlert a) => switch (a.kind) {
  'zone' => '${a.value} m zone · ${daysLabel(a.days)}',
  'at' => '${atLabel(a)} · ${daysLabel(a.days)}',
  _ => '${daysLabel(a.days)} · ${hhmm(a.from)} to ${hhmm(a.to)}',
};

/// "500 m zone, Sun to Thu, 7:00 to 8:30" or "Sun to Thu, 7:00 to 8:30".
String alertRowDetail(SavedAlert a) => a.kind == 'at'
    ? '${atLabel(a)}, ${daysLabel(a.days)}'
    : '${a.kind == 'zone' ? '${a.value} m zone, ' : ''}${daysLabel(a.days)}, ${hhmm(a.from)} to ${hhmm(a.to)}';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Live(
      builder: (context, prefs, feed) {
        final c = context.gb;
        final now = DateTime.now();
        // The banner follows the alert that's watching now, or else the first one that's on.
        SavedAlert? lead;
        for (final a in prefs.alerts) {
          if (alertActiveNow(a, now)) {
            lead = a;
            break;
          }
          if (a.on) lead ??= a;
        }
        String? leadWhere;
        if (lead != null && lead.pickupIndex < prefs.pickups.length) {
          final p = prefs.pickups[lead.pickupIndex];
          final m = feed.routeFor(prefs.line);
          final dest = m?.destination(p.direction == 'go' ? Direction.go : Direction.back) ?? (p.direction == 'go' ? 'Nasr City' : 'October');
          leadWhere = '${prefs.line} to $dest ${p.label}';
        }
        return ListView(
          padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 16, 16, 130),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: const Text('Alerts', style: TextStyle(fontSize: 44, fontWeight: FontWeight.w500, height: 1, letterSpacing: -1.5)),
                  ),
                ),
                SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: prefs.pickups.isEmpty ? null : () => showNewAlert(context, prefs),
                    style: FilledButton.styleFrom(
                      backgroundColor: c.fill,
                      foregroundColor: c.text,
                      padding: const EdgeInsets.fromLTRB(16, 0, 20, 0),
                      shape: const StadiumBorder(),
                    ),
                    icon: const Icon(Icons.add, size: 20),
                    label: const Text('New alert', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (lead != null) ...[
              Container(
                height: 72,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(color: GB.accent, borderRadius: BorderRadius.circular(GB.radius)),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 26,
                      backgroundColor: GB.ink,
                      child: Icon(Icons.notifications_active_outlined, color: GB.accent, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            alertActiveNow(lead, now) ? 'Watching now' : alertState(lead, now).replaceFirst('Next ', 'Next: '),
                            style: num(17, color: GB.ink),
                          ),
                          if (leadWhere != null)
                            Text(
                              'Watching $leadWhere',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, color: GB.onAccentMuted),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (prefs.pickups.isEmpty)
              _Note('Alerts are tied to a stop. Set one first: on the Live map, press and hold where you wait.')
            else if (prefs.alerts.isEmpty)
              _Note('No alerts yet. Make one for your morning bus with New alert.')
            else ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: ColoredBox(
                  color: c.fill,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        for (var i = 0; i < prefs.alerts.length; i++)
                          _SwipeToDelete(
                            key: ValueKey('alert-$i-${prefs.alerts[i].hashCode}'),
                            name: alertTitle(prefs.alerts[i], prefs),
                            onDelete: () => prefs.removeAlert(i),
                            background: c.fill,
                            child: _AlertRow(
                              alert: prefs.alerts[i],
                              prefs: prefs,
                              divider: i < prefs.alerts.length - 1,
                              onToggle: (v) => prefs.toggleAlert(i, v),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Swipe an alert left to delete it.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: c.muted),
              ),
            ],
            const SizedBox(height: 14),
            Text(
              'Alerts are saved now and will ring once the iPhone or Android app is installed. A web page can\'t ring reliably in the background.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, height: 1.4, color: c.muted),
            ),
          ],
        );
      },
    );
  }
}

Future<void> showNewAlert(BuildContext context, Prefs prefs) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NewAlertScreen()));

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 15, height: 1.4, color: context.gb.muted),
    ),
  );
}

class _AlertRow extends StatelessWidget {
  const _AlertRow({required this.alert, required this.prefs, required this.divider, required this.onToggle});
  final SavedAlert alert;
  final Prefs prefs;
  final bool divider;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final title = alertTitle(alert, prefs);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          border: divider ? Border(bottom: BorderSide(color: dark ? GB.inkLine : const Color(0xFFDFE1DB))) : null,
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: dark ? c.blockInner : Colors.white, shape: BoxShape.circle),
              child: Icon(alertIcon(alert), size: 20, color: alert.on ? c.text : c.muted),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: alert.on ? c.text : c.muted),
                  ),
                  Text(
                    alertRowDetail(alert),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: num(13, weight: FontWeight.w400, color: c.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            GbToggle(value: alert.on, label: title, onChanged: onToggle, dense: true),
          ],
        ),
      ),
    );
  }
}

/// Swipe left to reveal a red Delete button; a long swipe deletes at once.
class _SwipeToDelete extends StatefulWidget {
  const _SwipeToDelete({super.key, required this.name, required this.onDelete, required this.child, required this.background});
  final String name;
  final Color background;
  final VoidCallback onDelete;
  final Widget child;

  @override
  State<_SwipeToDelete> createState() => _SwipeToDeleteState();
}

class _SwipeToDeleteState extends State<_SwipeToDelete> with SingleTickerProviderStateMixin {
  static const _open = 88.0;
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 220), upperBound: 3);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _end(DragEndDetails d, double width) {
    final v = d.primaryVelocity ?? 0;
    if (_c.value * _open > width * 0.6) {
      widget.onDelete();
    } else if (v < -300 || (_c.value > 0.5 && v <= 300)) {
      _c.animateTo(1, curve: Curves.easeOutCubic);
    } else {
      _c.animateTo(0, curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        return Semantics(
          customSemanticsActions: {CustomSemanticsAction(label: 'Delete ${widget.name}'): widget.onDelete},
          child: GestureDetector(
            onHorizontalDragUpdate: (d) => _c.value = (_c.value - d.delta.dx / _open).clamp(0.0, width / _open),
            onHorizontalDragEnd: (d) => _end(d, width),
            child: Stack(
              children: [
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  width: 84,
                  child: AnimatedBuilder(
                    animation: _c,
                    builder: (context, child) => Opacity(opacity: _c.value.clamp(0.0, 1.0), child: child),
                    child: Material(
                      color: GB.danger,
                      borderRadius: BorderRadius.circular(22),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: widget.onDelete,
                        child: const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.delete_outline, color: Colors.white, size: 20),
                            SizedBox(height: 4),
                            Text(
                              'Delete',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                AnimatedBuilder(
                  animation: _c,
                  builder: (context, child) => Transform.translate(offset: Offset(-_c.value * _open, 0), child: child),
                  child: widget.child,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// New alert, full screen: type tabs, then labelled sections, a note, and Cancel / Save.
class NewAlertScreen extends StatefulWidget {
  const NewAlertScreen({super.key});

  @override
  State<NewAlertScreen> createState() => _NewAlertScreenState();
}

class _NewAlertScreenState extends State<NewAlertScreen> {
  String kind = 'time';
  int? stop;
  int minutes = 10;
  int metres = 500;
  int target = 7 * 60; // "At a time": when the bus should reach the stop
  int flex = 10;
  Set<int> days = {7, 1, 2, 3, 4};
  int from = 7 * 60;
  int to = 8 * 60 + 30;

  static const _titles = {
    'zone': ('Alert when a bus enters the zone', 'Get a ping when a bus comes within a set distance of your stop.'),
    'time': ('Alert before the bus arrives', 'Get a ping a set number of minutes before a bus reaches your stop.'),
    'at': ('Catch a bus around a time', 'We pick the bus closest to your time and tell you when to leave.'),
  };

  Future<void> _pickTime(bool start) async {
    final v = start ? from : to;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: v ~/ 60, minute: v % 60),
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (t != null) setState(() => start ? from = t.hour * 60 + t.minute : to = t.hour * 60 + t.minute);
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final prefs = scope.prefs;
    final c = context.gb;
    final s = (stop ?? prefs.usualPickup).clamp(0, prefs.pickups.isEmpty ? 0 : prefs.pickups.length - 1);
    final pick = prefs.pickups.isEmpty ? null : prefs.pickups[s];
    final model = scope.feed.routeFor(prefs.line);
    final dest = pick == null
        ? ''
        : (model?.destination(pick.direction == 'go' ? Direction.go : Direction.back) ?? (pick.direction == 'go' ? 'Nasr City' : 'October'));
    final (title, summary) = _titles[kind]!;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
                children: [
                  Row(
                    children: [
                      SquareButton(icon: Icons.arrow_back, label: 'Back', onTap: () => Navigator.of(context).maybePop()),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'New alert',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.muted),
                            ),
                            Semantics(
                              header: true,
                              child: Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, height: 1.15)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(summary, style: TextStyle(fontSize: 15, height: 1.4, color: c.muted)),
                  const SizedBox(height: 18),
                  _TypeTabs(value: kind, onChanged: (k) => setState(() => kind = k)),
                  if (kind == 'zone' && model != null && pick != null) ...[const SizedBox(height: 14), _ZoneMap(model: model, stop: pick, metres: metres)],
                  const SizedBox(height: 20),
                  const SectionLabel('Your stop', icon: Icons.place_outlined),
                  _StopRow(
                    name: pick == null ? 'No stop set yet' : _capital(pick.label),
                    detail: pick == null ? 'Press and hold on the Live map where you wait' : '${prefs.line} to $dest',
                    canChange: prefs.pickups.length > 1,
                    onChange: () => setState(() => stop = (s + 1) % prefs.pickups.length),
                  ),
                  const SizedBox(height: 20),
                  if (kind == 'time') ...[
                    const SectionLabel('How early', icon: Icons.timer_outlined),
                    _BigStepper(
                      value: '$minutes',
                      unit: ' min',
                      lessTip: 'One minute less',
                      moreTip: 'One minute more',
                      onLess: () => setState(() => minutes = (minutes - 1).clamp(1, 45)),
                      onMore: () => setState(() => minutes = (minutes + 1).clamp(1, 45)),
                    ),
                    const SizedBox(height: 8),
                    _Choices(values: const [5, 10, 15, 20], label: (v) => '$v', selected: minutes, onSelect: (v) => setState(() => minutes = v)),
                  ] else if (kind == 'zone') ...[
                    const SectionLabel('Zone size', icon: Icons.radar),
                    _Choices(values: const [300, 500, 800], label: (v) => '$v m', selected: metres, onSelect: (v) => setState(() => metres = v)),
                  ] else ...[
                    const SectionLabel('Bus at my stop around', icon: Icons.schedule),
                    _BigStepper(
                      value: hhmm(target),
                      unit: '',
                      lessTip: '5 min earlier',
                      moreTip: '5 min later',
                      onLess: () => setState(() => target = (target - 5) % 1440),
                      onMore: () => setState(() => target = (target + 5) % 1440),
                    ),
                    const SizedBox(height: 20),
                    const SectionLabel('How flexible', icon: Icons.swap_horiz),
                    _Choices(values: const [5, 10, 15], label: (v) => '$v min', selected: flex, onSelect: (v) => setState(() => flex = v)),
                  ],
                  const SizedBox(height: 20),
                  SectionLabel(kind == 'at' ? 'Days' : 'Days and hours', icon: Icons.calendar_today_outlined),
                  _DayPicker(days: days, onToggle: (d) => setState(() => days.contains(d) ? days.remove(d) : days.add(d))),
                  if (kind != 'at') ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Text('Only between', style: TextStyle(fontSize: 14, color: c.muted)),
                        const Spacer(),
                        _TimeChip(text: hhmm(from), onTap: () => _pickTime(true)),
                        const SizedBox(width: 8),
                        _TimeChip(text: hhmm(to), onTap: () => _pickTime(false)),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),
                  if (kind == 'time')
                    const NoteBox(title: 'How the minutes are counted', text: 'We work it out from the bus\'s live speed and the usual traffic at this hour.')
                  else if (kind == 'at')
                    NoteBox(
                      title: 'How it works',
                      text:
                          'Each day we pick the bus expected closest to ${hhmm(target)}, within $flex min either way, and alert you when it\'s time to leave (your walk is ${prefs.walkMinutes} min). If no bus is in that window, we tell you.',
                    )
                  else
                    const NoteBox(title: 'How the zone works', text: 'You get one ping when a bus heading your way enters the circle around your stop.'),
                  const SizedBox(height: 10),
                  Text(
                    'Alerts ring once the iPhone or Android app is installed. A web page can\'t ring reliably in the background.',
                    style: TextStyle(fontSize: 12, height: 1.4, color: c.muted),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 58,
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        style: FilledButton.styleFrom(backgroundColor: c.fill, foregroundColor: c.text, shape: const StadiumBorder()),
                        child: const Text('Cancel', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 58,
                      child: FilledButton(
                        onPressed: days.isEmpty || pick == null
                            ? null
                            : () {
                                final sorted = days.toList()..sort();
                                prefs.addAlert(
                                  kind == 'at'
                                      ? SavedAlert(kind: 'at', pickupIndex: s, value: target, days: sorted, from: target - flex, to: target + flex)
                                      : SavedAlert(kind: kind, pickupIndex: s, value: kind == 'time' ? minutes : metres, days: sorted, from: from, to: to),
                                );
                                Navigator.of(context).pop();
                              },
                        style: FilledButton.styleFrom(
                          backgroundColor: GB.accent,
                          foregroundColor: GB.ink,
                          disabledBackgroundColor: dark ? GB.inkInner : GB.grey,
                          shape: const StadiumBorder(),
                        ),
                        child: const Text('Save', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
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

String _capital(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

class _TypeTabs extends StatelessWidget {
  const _TypeTabs({required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  static const _tabs = [('zone', 'Near stop', Icons.radar), ('time', 'Minutes before', Icons.timer_outlined), ('at', 'At a time', Icons.schedule)];

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(GB.pill)),
      child: Row(
        children: [
          for (final (k, label, icon) in _tabs)
            Expanded(
              child: Semantics(
                selected: k == value,
                button: true,
                label: label,
                excludeSemantics: true,
                child: Material(
                  color: k == value ? GB.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(GB.pill),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(GB.pill),
                    onTap: () => onChanged(k),
                    child: SizedBox(
                      height: 46,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(icon, size: 16, color: k == value ? GB.ink : c.text),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13, fontWeight: k == value ? FontWeight.w600 : FontWeight.w500, color: k == value ? GB.ink : c.text),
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

class _StopRow extends StatelessWidget {
  const _StopRow({required this.name, required this.detail, required this.canChange, required this.onChange});
  final String name;
  final String detail;
  final bool canChange;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
      decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(8)),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: c.block, shape: BoxShape.circle),
            child: const Icon(Icons.place, size: 20, color: GB.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                Text(
                  detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: c.muted),
                ),
              ],
            ),
          ),
          if (canChange)
            SquareButton(
              icon: Icons.swap_vert,
              label: 'Use my other stop',
              background: Theme.of(context).brightness == Brightness.dark ? c.blockInner : Colors.white,
              onTap: onChange,
            ),
        ],
      ),
    );
  }
}

class _BigStepper extends StatelessWidget {
  const _BigStepper({required this.value, required this.unit, required this.lessTip, required this.moreTip, required this.onLess, required this.onMore});
  final String value;
  final String unit;
  final String lessTip;
  final String moreTip;
  final VoidCallback onLess;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget round(String sign, String tip, VoidCallback onTap, bool strong) => Semantics(
      button: true,
      label: tip,
      excludeSemantics: true,
      child: Material(
        color: strong ? GB.ink : (dark ? c.blockInner : Colors.white),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 48, height: 48, child: Icon(sign == '+' ? Icons.add : Icons.remove, color: strong ? GB.accent : c.text)),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(8)),
      child: Row(
        children: [
          round('−', lessTip, onLess, false),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: value, style: num(48, height: 1)),
                  TextSpan(
                    text: unit,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: c.muted),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
            ),
          ),
          round('+', moreTip, onMore, true),
        ],
      ),
    );
  }
}

class _Choices extends StatelessWidget {
  const _Choices({required this.values, required this.label, required this.selected, required this.onSelect});
  final List<int> values;
  final String Function(int) label;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        for (var i = 0; i < values.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              selected: values[i] == selected,
              button: true,
              child: Material(
                color: values[i] == selected ? (dark ? GB.accent : GB.ink) : (dark ? c.blockInner : Colors.white),
                shape: StadiumBorder(side: values[i] == selected ? BorderSide.none : BorderSide(color: dark ? GB.inkLine : const Color(0xFFDADDD5))),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => onSelect(values[i]),
                  child: SizedBox(
                    height: 40,
                    child: Center(
                      child: Text(
                        label(values[i]),
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: values[i] == selected ? (dark ? GB.ink : Colors.white) : c.text),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _DayPicker extends StatelessWidget {
  const _DayPicker({required this.days, required this.onToggle});
  final Set<int> days;
  final ValueChanged<int> onToggle;

  static const _order = [7, 1, 2, 3, 4, 5, 6];
  static const _long = {7: 'Sunday', 1: 'Monday', 2: 'Tuesday', 3: 'Wednesday', 4: 'Thursday', 5: 'Friday', 6: 'Saturday'};

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    return Row(
      children: [
        for (var i = 0; i < 7; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          Expanded(
            child: Semantics(
              selected: days.contains(_order[i]),
              button: true,
              label: _long[_order[i]],
              excludeSemantics: true,
              child: Material(
                color: days.contains(_order[i]) ? c.block : c.fill,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => onToggle(_order[i]),
                  child: SizedBox(
                    height: 44,
                    child: Center(
                      child: Text(
                        _long[_order[i]]![0],
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: days.contains(_order[i]) ? GB.accent : c.text),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _TimeChip extends StatelessWidget {
  const _TimeChip({required this.text, required this.onTap});
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    return Material(
      color: c.fill,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(text, style: num(16, color: c.text)),
        ),
      ),
    );
  }
}

/// Small map of the zone: the circle around the stop, on the route.
class _ZoneMap extends StatelessWidget {
  const _ZoneMap({required this.model, required this.stop, required this.metres});
  final RouteModel model;
  final Pickup stop;
  final int metres;

  @override
  Widget build(BuildContext context) {
    final dir = stop.direction == 'go' ? Direction.go : Direction.back;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(GB.radius),
        child: SizedBox(
          height: 180,
          child: IgnorePointer(
            child: FlutterMap(
              key: ValueKey('zone-$metres-${stop.point.latitude}'),
              options: MapOptions(
                initialCenter: stop.point,
                initialZoom: metres <= 300 ? 14.8 : (metres <= 500 ? 14.2 : 13.6),
                backgroundColor: GB.mapLight,
                interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
              ),
              children: [
                PolylineLayer(
                  polylines: [Polyline(points: model.line(dir).points, strokeWidth: 4, color: GB.ink)],
                ),
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: stop.point,
                      radius: metres.toDouble(),
                      useRadiusInMeter: true,
                      color: GB.accent.withValues(alpha: 0.25),
                      borderColor: GB.greenText,
                      borderStrokeWidth: 2,
                    ),
                  ],
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: stop.point,
                      width: 18,
                      height: 18,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: GB.ink, width: 4),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
