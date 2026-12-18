import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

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
  if (a.days.contains(now.weekday) && m < a.from) return 'Next ${hhmm(a.from)}';
  for (var i = 1; i <= 7; i++) {
    final day = now.add(Duration(days: i)).weekday;
    if (a.days.contains(day)) return 'Next ${i == 1 ? 'tomorrow' : _dayNames[day]} ${hhmm(a.from)}';
  }
  return 'Off';
}

String _place(SavedAlert a, Prefs prefs) {
  if (a.pickupIndex >= prefs.pickups.length) return 'a removed pickup';
  final label = prefs.pickups[a.pickupIndex].label;
  return label.startsWith('near ') ? label.substring(5) : label;
}

/// Short name: "Bus near Tahrir" or "10 min before Tahrir".
String alertTitle(SavedAlert a, Prefs prefs) => a.kind == 'zone' ? 'Bus near ${_place(a, prefs)}' : '${a.value} min before ${_place(a, prefs)}';

/// "500 m zone · Sun to Thu" or "Sun to Thu · 7:00 to 8:30".
String alertSchedule(SavedAlert a) => a.kind == 'zone' ? '${a.value} m zone · ${daysLabel(a.days)}' : '${daysLabel(a.days)} · ${hhmm(a.from)} to ${hhmm(a.to)}';

enum _Filter { all, on, off }

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  _Filter filter = _Filter.all;

  @override
  Widget build(BuildContext context) {
    return Live(
      builder: (context, prefs, feed) {
        final c = context.gb;
        final dark = Theme.of(context).brightness == Brightness.dark;
        final now = DateTime.now();
        final shown = [
          for (var i = 0; i < prefs.alerts.length; i++)
            if (filter == _Filter.all || (filter == _Filter.on) == prefs.alerts[i].on) i,
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 16, 16, 18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: const Text('Alerts', style: TextStyle(fontSize: 44, fontWeight: FontWeight.w500, height: 1, letterSpacing: -1.5)),
                    ),
                  ),
                  SizedBox(
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: prefs.pickups.isEmpty ? null : () => _newAlert(context, prefs),
                      style: FilledButton.styleFrom(
                        backgroundColor: dark ? GB.accent : GB.ink,
                        foregroundColor: dark ? GB.ink : Colors.white,
                        padding: const EdgeInsets.fromLTRB(14, 0, 18, 0),
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(Icons.add, size: 20),
                      label: const Text('New alert', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: 22, child: CustomPaint(painter: _NotchPainter(c.fill))),
                  Expanded(
                    child: ColoredBox(
                      color: c.fill,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 130),
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                            child: Row(
                              children: [
                                const Expanded(
                                  child: Text('Your alerts', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, letterSpacing: -0.2)),
                                ),
                                _FilterButton(value: filter, onChanged: (f) => setState(() => filter = f)),
                              ],
                            ),
                          ),
                          if (prefs.pickups.isEmpty)
                            _Note('Alerts are tied to a pickup. Set one first: on the Live map, press and hold where you wait.')
                          else if (prefs.alerts.isEmpty)
                            _Note('No alerts yet. Make one for your morning bus with New alert.')
                          else if (shown.isEmpty)
                            _Note(filter == _Filter.on ? 'No alerts are on.' : 'No alerts are off.'),
                          for (final i in shown)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _SwipeToDelete(
                                key: ValueKey('alert-$i-${prefs.alerts[i].hashCode}'),
                                name: alertTitle(prefs.alerts[i], prefs),
                                onDelete: () => prefs.removeAlert(i),
                                child: _AlertCard(alert: prefs.alerts[i], prefs: prefs, now: now, onToggle: (v) => prefs.toggleAlert(i, v)),
                              ),
                            ),
                          if (prefs.alerts.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Swipe an alert left to delete it',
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
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _newAlert(BuildContext context, Prefs prefs) {
    return showGbSheet(
      context,
      title: 'New alert',
      builder: (_) => _NewAlertForm(prefs: prefs),
    );
  }
}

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

/// The top edge of the grey sheet: rounded corners, a small notch in the middle and a green handle.
class _NotchPainter extends CustomPainter {
  _NotchPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, m = w / 2;
    final path = Path()
      ..moveTo(0, 22)
      ..lineTo(0, 20)
      ..quadraticBezierTo(0, 0, 24, 0)
      ..lineTo(m - 35, 0)
      ..cubicTo(m - 19, 0, m - 17, 12, m, 12)
      ..cubicTo(m + 17, 12, m + 19, 0, m + 35, 0)
      ..lineTo(w - 24, 0)
      ..quadraticBezierTo(w, 0, w, 20)
      ..lineTo(w, 22)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(m - 14, 2, 28, 4), const Radius.circular(2)), Paint()..color = GB.greenText);
  }

  @override
  bool shouldRepaint(_NotchPainter old) => old.color != color;
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.value, required this.onChanged});
  final _Filter value;
  final ValueChanged<_Filter> onChanged;

  static const _labels = {_Filter.all: 'All', _Filter.on: 'On', _Filter.off: 'Off'};

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    return PopupMenuButton<_Filter>(
      tooltip: 'Show alerts',
      initialValue: value,
      onSelected: onChanged,
      position: PopupMenuPosition.under,
      itemBuilder: (_) => [for (final f in _Filter.values) PopupMenuItem(value: f, child: Text(_labels[f]!))],
      child: Container(
        height: 38,
        padding: const EdgeInsets.fromLTRB(14, 0, 10, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(GB.pill),
          border: Border.all(color: Theme.of(context).brightness == Brightness.dark ? GB.inkLine : const Color(0xFFB9BDB3), width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _labels[value]!,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.text),
            ),
            Icon(Icons.keyboard_arrow_down, size: 18, color: c.text),
          ],
        ),
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.alert, required this.prefs, required this.now, required this.onToggle});
  final SavedAlert alert;
  final Prefs prefs;
  final DateTime now;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final card = dark ? c.blockInner : Colors.white;
    final iconBg = dark ? const Color(0xFF333731) : (alert.on ? GB.grey : const Color(0xFFF6F7F4));
    final title = alertTitle(alert, prefs);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 14, 14),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(9)),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
            child: Icon(alert.kind == 'zone' ? Icons.radar : Icons.schedule, size: 22, color: alert.on ? c.text : c.muted),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: alert.on ? c.text : c.muted),
                ),
                Text(
                  alertSchedule(alert),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: num(13, weight: FontWeight.w400, color: c.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              GbToggle(value: alert.on, label: title, onChanged: onToggle, dense: true),
              const SizedBox(height: 4),
              ApproxText(
                alertState(alert, now),
                style: num(12, weight: FontWeight.w400, color: c.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Swipe left to reveal a red Delete button; a long swipe deletes at once.
class _SwipeToDelete extends StatefulWidget {
  const _SwipeToDelete({super.key, required this.name, required this.onDelete, required this.child});
  final String name;
  final VoidCallback onDelete;
  final Widget child;

  @override
  State<_SwipeToDelete> createState() => _SwipeToDeleteState();
}

class _SwipeToDeleteState extends State<_SwipeToDelete> with SingleTickerProviderStateMixin {
  static const _open = 92.0;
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
            ButtonSegment(value: 'time', label: Text('Minutes before')),
            ButtonSegment(value: 'zone', label: Text('Bus gets close')),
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
        Row(
          children: [
            Text('Between', style: label),
            TextButton(
              onPressed: () => _pickTime(true),
              child: Text(hhmm(from), style: num(17)),
            ),
            Text('and', style: label),
            TextButton(
              onPressed: () => _pickTime(false),
              child: Text(hhmm(to), style: num(17)),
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
                    SavedAlert(kind: kind, pickupIndex: pickup, value: kind == 'time' ? minutes : metres, days: days.toList()..sort(), from: from, to: to),
                  );
                  Navigator.of(context).pop();
                },
        ),
      ],
    );
  }
}
