import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'geo.dart';
import 'my_trips.dart';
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
  int _draft = 9 * 60; // work day being picked, before it's saved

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

  /// Shown until the rider sets their work day: pick it here, or in My trips.
  Widget _setUp(BuildContext context, Prefs prefs) {
    final c = context.gb;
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
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
          decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(11)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Symbols.work, size: 20),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text('How long is your work day?', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text('We count it from when you get to work.', style: TextStyle(fontSize: 14, color: c.muted)),
              const SizedBox(height: 16),
              Row(
                children: [
                  _RoundButton(icon: Symbols.remove, label: 'Shorter work day', onTap: () => setState(() => _draft = (_draft - 30).clamp(60, 16 * 60))),
                  Expanded(
                    child: Text(workdayLabel(_draft), textAlign: TextAlign.center, style: num(34, height: 1)),
                  ),
                  _RoundButton(icon: Symbols.add, label: 'Longer work day', onTap: () => setState(() => _draft = (_draft + 30).clamp(60, 16 * 60))),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  for (final h in [8, 9, 10]) ...[
                    if (h != 8) const SizedBox(width: 8),
                    Expanded(
                      child: Semantics(
                        selected: _draft == h * 60,
                        button: true,
                        child: Material(
                          color: _draft == h * 60 ? GB.accent : c.page,
                          borderRadius: BorderRadius.circular(GB.pill),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(GB.pill),
                            onTap: () => setState(() => _draft = h * 60),
                            child: SizedBox(
                              height: 40,
                              child: Center(
                                child: Text(
                                  '$h h',
                                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _draft == h * 60 ? GB.ink : c.text),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              PrimaryButton(label: 'Save and show buses', onTap: () => prefs.setWorkday(_draft)),
              const SizedBox(height: 4),
              Center(
                child: TextButton(
                  onPressed: () => MyTripsScreen.open(context),
                  child: Text(
                    'You can change this any time in My trips',
                    style: TextStyle(fontSize: 13, color: c.muted, decoration: TextDecoration.underline),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        CustomPaint(
          painter: DashedBorderPainter(color: Theme.of(context).brightness == Brightness.dark ? GB.inkLine : const Color(0xFFC9CCC4), radius: 11),
          child: SizedBox(
            height: 92,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Symbols.directions_bus, size: 18, color: c.muted),
                  const SizedBox(width: 8),
                  Text('Your buses home will show up here', style: TextStyle(fontSize: 14, color: c.muted)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        const _OptionalNote(),
      ],
    );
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
            if (!prefs.workdaySet) return _setUp(context, prefs);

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
                            'Set your own work day and stops in Settings → My trips. The suggestions follow them.',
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
                            ? 'Add a stop for the way home: on the Live map choose "to $homeDest", then tap Set my stop.'
                            : 'Suggested buses home appear here once a few days of bus times are logged. Until then, open the Live map around ${finish == null ? 'the end of your day' : '≈${clock(finish)}'}.',
                        style: const TextStyle(fontSize: 14, height: 1.4, color: GB.mutedOnInk),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                const _OptionalNote(),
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

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: ExcludeSemantics(
      child: Material(
        color: context.gb.page,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 48, height: 48, child: Icon(icon, size: 22)),
        ),
      ),
    ),
  );
}

/// Shown in both Ride home views: Ride home is optional, and the switch is right here (and also in My trips).
class _OptionalNote extends StatelessWidget {
  const _OptionalNote();

  @override
  Widget build(BuildContext context) {
    final prefs = AppScope.of(context).prefs;
    final c = context.gb;
    return ListenableBuilder(
      listenable: prefs,
      builder: (context, _) => Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
        decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(GB.radiusSmall)),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Suggest a bus home', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  Text('Optional. Turn it off and it disappears from Home.', style: TextStyle(fontSize: 13, color: c.muted)),
                ],
              ),
            ),
            GbToggle(value: prefs.rideHomeOn, label: 'Suggest a bus home', onChanged: prefs.setRideHome),
          ],
        ),
      ),
    );
  }
}
