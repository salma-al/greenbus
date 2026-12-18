import 'package:material_ui/material_ui.dart';

import 'geo.dart';
import 'prefs.dart';
import 'theme.dart';
import 'widgets.dart';

/// When the rider finishes work today: arrival + their own work day (from Settings). Null until arrival is set.
DateTime? rideHomeFinish(Prefs prefs) {
  final a = prefs.arrivedToday;
  return a?.add(Duration(minutes: prefs.workdayMinutes));
}

String workdayLabel(int minutes) => minutes % 60 == 0 ? '${minutes ~/ 60} h' : '${minutes ~/ 60} h ${minutes % 60} min';

class RideHomeScreen extends StatefulWidget {
  const RideHomeScreen({super.key});

  @override
  State<RideHomeScreen> createState() => _RideHomeScreenState();
}

class _RideHomeScreenState extends State<RideHomeScreen> {
  bool _showTip = false;

  Future<void> _editArrival(Prefs prefs) async {
    final now = DateTime.now();
    final current = prefs.arrivedToday ?? now;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
      helpText: 'When did you get to work?',
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (picked != null) prefs.setArrivedAt(DateTime(now.year, now.month, now.day, picked.hour, picked.minute));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Live(
          builder: (context, prefs, feed) {
            final c = context.gb;
            final arrived = prefs.arrivedToday;
            final finish = rideHomeFinish(prefs);
            final model = feed.routeFor(prefs.line);
            Pickup? homePickup;
            for (final p in prefs.pickups) {
              if (p.direction == 'back') homePickup ??= p;
            }
            final homeDest = model?.destination(Direction.back) ?? 'home';

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
              children: [
                const Align(alignment: Alignment.centerLeft, child: CloseSquare()),
                const SizedBox(height: 12),
                Semantics(
                  header: true,
                  child: const Text('Ride home', style: TextStyle(fontSize: 40, fontWeight: FontWeight.w500, height: 1, letterSpacing: -1.4)),
                ),
                const SizedBox(height: 6),
                Text('Buses home, timed to the end of your work day.', style: TextStyle(fontSize: 15, color: c.muted)),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(11)),
                  child: Column(
                    children: [
                      _Step(
                        dot: c.text,
                        label: 'You got to work',
                        value: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(arrived == null ? '–' : clock(arrived), style: num(17)),
                            TextButton(
                              onPressed: () => _editArrival(prefs),
                              child: Text(
                                arrived == null ? 'set' : 'edit',
                                style: TextStyle(fontSize: 13, color: c.muted, decoration: TextDecoration.underline),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _Step(
                        dot: c.muted,
                        label: 'Work day',
                        info: InfoButton(label: 'About the work day', onTap: () => setState(() => _showTip = !_showTip)),
                        value: Text('+${workdayLabel(prefs.workdayMinutes)}', style: num(17)),
                      ),
                      if (_showTip)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: GB.ink, borderRadius: BorderRadius.circular(GB.radiusSmall)),
                          child: const Text(
                            'Set your own work day and pickups in Settings → My trips. The suggestions follow them.',
                            style: TextStyle(fontSize: 13, height: 1.4, color: Colors.white),
                          ),
                        ),
                      _Step(
                        dot: GB.accent,
                        label: 'You finish',
                        bold: true,
                        last: true,
                        value: ApproxText(finish == null ? 'set arrival' : '≈${clock(finish)}', style: num(17)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(color: c.block, borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${prefs.line} to $homeDest${homePickup != null ? ', from ${homePickup.label}' : ''}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: Colors.white),
                      ),
                      const SizedBox(height: 8),
                      ApproxText(
                        homePickup == null
                            ? 'Add a pickup for the way home: on the Live map choose "to $homeDest", then press and hold where you wait.'
                            : 'Suggested buses home appear here once a few days of bus times are logged. Until then, open the Live map around ${finish == null ? 'the end of your day' : '≈${clock(finish)}'}.',
                        style: const TextStyle(fontSize: 14, height: 1.4, color: GB.mutedOnInk),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                ApproxText(
                  "There's no timetable, so times are estimates (≈) from live buses and past days.",
                  style: TextStyle(fontSize: 13, height: 1.45, color: c.muted),
                ),
                if (prefs.rideHomeOn) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () {
                        prefs.setRideHome(false);
                        Navigator.of(context).maybePop();
                      },
                      child: Text(
                        'Turn off Ride home',
                        style: TextStyle(color: c.text, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.dot, required this.label, required this.value, this.info, this.bold = false, this.last = false});
  final Color dot;
  final String label;
  final Widget value;
  final Widget? info;
  final bool bold;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 14),
          Text(
            label,
            style: TextStyle(fontSize: 15, fontWeight: bold ? FontWeight.w600 : FontWeight.w400, color: bold ? context.gb.text : context.gb.muted),
          ),
          ?info,
          const Spacer(),
          value,
        ],
      ),
    );
  }
}
