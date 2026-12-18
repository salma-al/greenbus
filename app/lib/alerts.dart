import 'package:material_ui/material_ui.dart';

import 'prefs.dart';
import 'theme.dart';
import 'widgets.dart';

const _dayNames = {1: 'Mon', 2: 'Tue', 3: 'Wed', 4: 'Thu', 5: 'Fri', 6: 'Sat', 7: 'Sun'};

String daysLabel(List<int> days) {
  final set = days.toSet();
  if (set.containsAll([7, 1, 2, 3, 4]) && set.length == 5) return 'Sun to Thu';
  if (set.length == 7) return 'Every day';
  return [for (final d in [7, 1, 2, 3, 4, 5, 6]) if (set.contains(d)) _dayNames[d]].join(', ');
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
  if (a.days.contains(now.weekday) && m < a.from) return 'Next ${hhmm(a.from)}';
  for (var i = 1; i <= 7; i++) {
    final day = now.add(Duration(days: i)).weekday;
    if (a.days.contains(day)) return 'Next ${i == 1 ? 'tomorrow' : _dayNames[day]} ${hhmm(a.from)}';
  }
  return 'Off';
}

String alertTitle(SavedAlert a, Prefs prefs) {
  final where = a.pickupIndex < prefs.pickups.length ? prefs.pickups[a.pickupIndex].label : 'a removed pickup';
  return a.kind == 'zone' ? 'Bus within ${a.value} m, $where' : '${a.value} min before the bus, $where';
}

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Live(builder: (context, prefs, feed) {
      final c = context.gb;
      return ListView(padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 14, 16, 120), children: [
        Row(children: [
          Expanded(child: Semantics(header: true, child: const Text('Alerts', style: TextStyle(fontSize: 40, fontWeight: FontWeight.w500, letterSpacing: -1.4)))),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: prefs.pickups.isEmpty ? null : () => _newAlert(context, prefs),
              style: FilledButton.styleFrom(backgroundColor: GB.lime, foregroundColor: GB.ink, shape: const StadiumBorder()),
              icon: const Icon(Icons.add),
              label: const Text('New alert', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(GB.radius)),
          child: Text(
            prefs.pickups.isEmpty
                ? 'Alerts are tied to a pickup. Set one first: on the Live map, press and hold where you wait.'
                : 'Alerts are saved now and will ring once the iPhone or Android app is installed. A web page can\'t ring reliably in the background.',
            style: TextStyle(fontSize: 14, height: 1.4, color: c.muted),
          ),
        ),
        const SizedBox(height: 12),
        if (prefs.alerts.isEmpty && prefs.pickups.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text('No alerts yet. Make one for your morning bus.', textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontSize: 15)),
          ),
        for (var i = 0; i < prefs.alerts.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Dismissible(
              key: ValueKey('alert-$i-${prefs.alerts[i].hashCode}'),
              direction: DismissDirection.endToStart,
              onDismissed: (_) => prefs.removeAlert(i),
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                decoration: BoxDecoration(color: GB.coral, borderRadius: BorderRadius.circular(GB.radius)),
                child: const Text('Delete', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              ),
              child: Container(
                padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
                decoration: BoxDecoration(color: i == 0 ? c.block : c.fill, borderRadius: BorderRadius.circular(GB.radius)),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(alertTitle(prefs.alerts[i], prefs),
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: i == 0 ? Colors.white : c.text)),
                      const SizedBox(height: 2),
                      Text('${daysLabel(prefs.alerts[i].days)}, ${hhmm(prefs.alerts[i].from)} to ${hhmm(prefs.alerts[i].to)}',
                          style: num(14, weight: FontWeight.w400, color: i == 0 ? GB.mutedOnInk : c.muted)),
                    ]),
                  ),
                  Switch.adaptive(value: prefs.alerts[i].on, onChanged: (v) => prefs.toggleAlert(i, v)),
                ]),
              ),
            ),
          ),
      ]);
    });
  }

  Future<void> _newAlert(BuildContext context, Prefs prefs) {
    return showGbSheet(context, title: 'New alert', builder: (_) => _NewAlertForm(prefs: prefs));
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
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'time', label: Text('Minutes before')),
          ButtonSegment(value: 'zone', label: Text('Bus gets close')),
        ],
        selected: {kind},
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(selectedBackgroundColor: GB.lime, selectedForegroundColor: GB.ink, shape: const StadiumBorder()),
        onSelectionChanged: (s) => setState(() => kind = s.first),
      ),
      const SizedBox(height: 14),
      Text('Pickup', style: label),
      Wrap(spacing: 8, children: [
        for (var i = 0; i < widget.prefs.pickups.length; i++)
          ChoiceChip(
            label: Text(widget.prefs.pickups[i].label),
            selected: pickup == i,
            shape: const StadiumBorder(),
            selectedColor: GB.lime,
            onSelected: (_) => setState(() => pickup = i),
          ),
      ]),
      const SizedBox(height: 10),
      if (kind == 'time') ...[
        Text('Alert me ≈$minutes min before the bus reaches my pickup', style: label),
        Slider(value: minutes.toDouble(), min: 2, max: 30, divisions: 28, label: '$minutes min', onChanged: (v) => setState(() => minutes = v.round())),
      ] else ...[
        Text('Alert me when the bus is within $metres m of my pickup', style: label),
        Slider(value: metres.toDouble(), min: 200, max: 2000, divisions: 18, label: '$metres m', onChanged: (v) => setState(() => metres = v.round())),
      ],
      Text('Days', style: label),
      Wrap(spacing: 6, children: [
        for (final d in [7, 1, 2, 3, 4, 5, 6])
          FilterChip(
            label: Text(_dayNames[d]!),
            selected: days.contains(d),
            showCheckmark: false,
            shape: const StadiumBorder(),
            selectedColor: GB.lime,
            onSelected: (on) => setState(() => on ? days.add(d) : days.remove(d)),
          ),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        Text('Between', style: label),
        TextButton(onPressed: () => _pickTime(true), child: Text(hhmm(from), style: num(17))),
        Text('and', style: label),
        TextButton(onPressed: () => _pickTime(false), child: Text(hhmm(to), style: num(17))),
      ]),
      const SizedBox(height: 12),
      PrimaryButton(
        label: 'Save alert',
        onTap: days.isEmpty
            ? null
            : () {
                widget.prefs.addAlert(SavedAlert(kind: kind, pickupIndex: pickup, value: kind == 'time' ? minutes : metres, days: days.toList()..sort(), from: from, to: to));
                Navigator.of(context).pop();
              },
      ),
    ]);
  }
}
