import 'package:flutter/semantics.dart';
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
  if (a.pickupIndex >= prefs.pickups.length) return 'a removed pickup';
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
              _Note('Alerts are tied to a pickup. Set one first: on the Live map, press and hold where you wait.')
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

Future<void> showNewAlert(BuildContext context, Prefs prefs) => showGbSheet(
  context,
  title: 'New alert',
  builder: (_) => _NewAlertForm(prefs: prefs),
);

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

class _NewAlertForm extends StatefulWidget {
  const _NewAlertForm({required this.prefs});
  final Prefs prefs;

  @override
  State<_NewAlertForm> createState() => _NewAlertFormState();
}

class _NewAlertFormState extends State<_NewAlertForm> {
  String kind = 'time';
  int pickup = 0;
  int minutes = 10;
  int metres = 500;
  int target = 7 * 60; // "At a time": when the bus should reach the pickup
  int flex = 10;
  Set<int> days = {7, 1, 2, 3, 4};
  int from = 7 * 60;
  int to = 8 * 60 + 30;

  @override
  void initState() {
    super.initState();
    pickup = widget.prefs.usualPickup.clamp(0, widget.prefs.pickups.length - 1);
  }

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
    final c = context.gb;
    final label = TextStyle(fontSize: 14, color: c.muted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'zone', label: Text('Near pickup')),
            ButtonSegment(value: 'time', label: Text('Minutes before')),
            ButtonSegment(value: 'at', label: Text('At a time')),
          ],
          selected: {kind},
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(selectedBackgroundColor: GB.accent, selectedForegroundColor: GB.ink, shape: const StadiumBorder()),
          onSelectionChanged: (s) => setState(() => kind = s.first),
        ),
        const SizedBox(height: 14),
        Text('Pickup', style: label),
        Wrap(
          spacing: 8,
          children: [
            for (var i = 0; i < widget.prefs.pickups.length; i++)
              ChoiceChip(
                label: Text(widget.prefs.pickups[i].label),
                selected: pickup == i,
                shape: const StadiumBorder(),
                selectedColor: GB.accent,
                onSelected: (_) => setState(() => pickup = i),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (kind == 'time') ...[
          ApproxText('Alert me ≈$minutes min before the bus reaches my pickup', style: label),
          Slider(value: minutes.toDouble(), min: 2, max: 30, divisions: 28, label: '$minutes min', onChanged: (v) => setState(() => minutes = v.round())),
        ] else if (kind == 'at') ...[
          Text('The bus I want at my pickup', style: label),
          const SizedBox(height: 6),
          Row(
            children: [
              IconButton.filledTonal(tooltip: '5 min earlier', onPressed: () => setState(() => target = (target - 5) % 1440), icon: const Icon(Icons.remove)),
              Expanded(
                child: Text(hhmm(target), textAlign: TextAlign.center, style: num(32)),
              ),
              IconButton.filledTonal(tooltip: '5 min later', onPressed: () => setState(() => target = (target + 5) % 1440), icon: const Icon(Icons.add)),
            ],
          ),
          const SizedBox(height: 10),
          Text('How flexible are you?', style: label),
          Wrap(
            spacing: 8,
            children: [
              for (final f in const [5, 10, 15])
                ChoiceChip(
                  label: Text('±$f min'),
                  selected: flex == f,
                  shape: const StadiumBorder(),
                  selectedColor: GB.accent,
                  onSelected: (_) => setState(() => flex = f),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'We pick the bus closest to ${hhmm(target)} and tell you when to leave, counting your walk. If none comes between ${hhmm(target - flex)} and ${hhmm(target + flex)}, we say so.',
            style: label.copyWith(fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 10),
        ] else ...[
          Text('Alert me when the bus is within $metres m of my pickup', style: label),
          Slider(value: metres.toDouble(), min: 200, max: 2000, divisions: 18, label: '$metres m', onChanged: (v) => setState(() => metres = v.round())),
        ],
        Text('Days', style: label),
        Wrap(
          spacing: 6,
          children: [
            for (final d in [7, 1, 2, 3, 4, 5, 6])
              FilterChip(
                label: Text(_dayNames[d]!),
                selected: days.contains(d),
                showCheckmark: false,
                shape: const StadiumBorder(),
                selectedColor: GB.accent,
                onSelected: (on) => setState(() => on ? days.add(d) : days.remove(d)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (kind != 'at')
          Row(
            children: [
              Text('Between', style: label),
              TextButton(
                onPressed: () => _pickTime(true),
                child: Text(hhmm(from), style: num(17, color: context.gb.text)),
              ),
              Text('and', style: label),
              TextButton(
                onPressed: () => _pickTime(false),
                child: Text(hhmm(to), style: num(17, color: context.gb.text)),
              ),
            ],
          ),
        const SizedBox(height: 12),
        PrimaryButton(
          label: 'Save alert',
          onTap: days.isEmpty
              ? null
              : () {
                  widget.prefs.addAlert(
                    kind == 'at'
                        ? SavedAlert(kind: 'at', pickupIndex: pickup, value: target, days: days.toList()..sort(), from: target - flex, to: target + flex)
                        : SavedAlert(
                            kind: kind,
                            pickupIndex: pickup,
                            value: kind == 'time' ? minutes : metres,
                            days: days.toList()..sort(),
                            from: from,
                            to: to,
                          ),
                  );
                  Navigator.of(context).pop();
                },
        ),
      ],
    );
  }
}
