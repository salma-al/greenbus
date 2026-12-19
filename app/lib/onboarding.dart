import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'theme.dart';
import 'widgets.dart';

/// Shown once, after the first alert is saved: how do you want to be told? Neither is forced;
/// both can be changed later in Settings › How alerts reach you.
Future<void> showNotifyChoice(BuildContext context) {
  final scope = AppScope.of(context);
  scope.prefs.markNotifyAsked();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => _NotifyChoice(scope: scope),
  );
}

class _NotifyChoice extends StatelessWidget {
  const _NotifyChoice({required this.scope});
  final AppScope scope;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final prefs = scope.prefs;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: ListenableBuilder(
          listenable: prefs,
          builder: (context, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: const Text('How do you want to be told?', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, letterSpacing: -0.6)),
              ),
              const SizedBox(height: 4),
              Text('Your alert is saved. Pick one, both or none.', style: TextStyle(fontSize: 15, color: c.muted)),
              const SizedBox(height: 14),
              _ChoiceCard(
                icon: Symbols.lock_clock,
                title: 'Lock Screen countdown',
                subtitle: 'Counts down to your bus',
                value: prefs.countdownOn,
                onChanged: prefs.setCountdown,
              ),
              const SizedBox(height: 8),
              _ChoiceCard(
                icon: Symbols.notifications,
                title: 'Push notification',
                subtitle: 'One message when an alert fires',
                value: prefs.pushOn,
                onChanged: prefs.setPush,
              ),
              const SizedBox(height: 12),
              Wrap(
                children: [
                  Text('Change this any time in ', style: TextStyle(fontSize: 13, color: c.muted)),
                  Semantics(
                    link: true,
                    child: GestureDetector(
                      onTap: () {
                        Navigator.of(context).pop();
                        prefs.openSettings();
                      },
                      child: Text(
                        'Settings › How alerts reach you',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.text, decoration: TextDecoration.underline),
                      ),
                    ),
                  ),
                  Text('.', style: TextStyle(fontSize: 13, color: c.muted)),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(backgroundColor: GB.accent, foregroundColor: GB.ink, shape: const StadiumBorder()),
                  child: const Text('Done', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({required this.icon, required this.title, required this.subtitle, required this.value, required this.onChanged});
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(GB.radius)),
      child: Row(
        children: [
          Icon(icon, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                Text(subtitle, style: TextStyle(fontSize: 13, color: c.muted)),
              ],
            ),
          ),
          GbToggle(value: value, label: title, dense: true, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// First-time screen: why the app uses your location. Not now / Allow; both stay in Settings › Privacy.
class LocationScreen extends StatelessWidget {
  const LocationScreen({super.key});

  /// Shows it as a full-screen page and resolves when the rider chose.
  static Future<void> open(BuildContext context) =>
      Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => const LocationScreen()));

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final prefs = AppScope.of(context).prefs;
    void choose(bool allow) {
      prefs.setLocation(allow);
      Navigator.of(context).pop();
    }

    Widget why(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(color: GB.accent, shape: BoxShape.circle),
            child: Icon(icon, size: 22, color: GB.ink),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, height: 1.3)),
          ),
        ],
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: const Text('Why we use your location', style: TextStyle(fontSize: 36, fontWeight: FontWeight.w500, letterSpacing: -1.2, height: 1.05)),
              ),
              const SizedBox(height: 24),
              why(Symbols.my_location, 'Finds you on the route'),
              why(Symbols.schedule, 'Times your bus to your stop'),
              why(Symbols.work, 'Logs when you arrive at work, if you turn that on'),
              const SizedBox(height: 6),
              const NoteBox(title: 'Private', text: 'Your location stays on your phone. It is never sent to our servers.', icon: Symbols.lock),
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 58,
                      child: FilledButton(
                        onPressed: () => choose(false),
                        style: FilledButton.styleFrom(backgroundColor: c.fill, foregroundColor: c.text, shape: const StadiumBorder()),
                        child: const Text('Not now', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 58,
                      child: FilledButton(
                        onPressed: () => choose(true),
                        style: FilledButton.styleFrom(backgroundColor: GB.accent, foregroundColor: GB.ink, shape: const StadiumBorder()),
                        child: const Text('Allow', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sheet for changing one day's time: an hours wheel and a minutes wheel in 5-minute steps.
/// Returns minutes since midnight, or null on Cancel.
Future<int?> showTimeWheel(BuildContext context, {required int initial, String title = 'Bus at my stop around'}) {
  return showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _TimeWheel(initial: initial, title: title),
  );
}

class _TimeWheel extends StatefulWidget {
  const _TimeWheel({required this.initial, required this.title});
  final int initial;
  final String title;

  @override
  State<_TimeWheel> createState() => _TimeWheelState();
}

class _TimeWheelState extends State<_TimeWheel> {
  late int hour = widget.initial ~/ 60 % 24;
  late int step = (widget.initial % 60 / 5).round() % 12; // minutes in 5-minute steps
  late final FixedExtentScrollController _hours = FixedExtentScrollController(initialItem: hour);
  late final FixedExtentScrollController _mins = FixedExtentScrollController(initialItem: step);

  @override
  void dispose() {
    _hours.dispose();
    _mins.dispose();
    super.dispose();
  }

  Widget _wheel(FixedExtentScrollController controller, int count, String Function(int) label, ValueChanged<int> onChanged, String semantic) {
    return Expanded(
      child: Semantics(
        label: semantic,
        child: ListWheelScrollView.useDelegate(
          controller: controller,
          itemExtent: 46,
          diameterRatio: 1.6,
          perspective: 0.003,
          physics: const FixedExtentScrollPhysics(),
          onSelectedItemChanged: (i) => setState(() => onChanged(i % count)),
          childDelegate: ListWheelChildLoopingListDelegate(
            children: [for (var i = 0; i < count; i++) Center(child: Text(label(i), style: num(30)))],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final minutes = hour * 60 + step * 5;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(widget.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 190,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    height: 46,
                    decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(GB.radius)),
                  ),
                  Row(
                    children: [
                      _wheel(_hours, 24, (i) => '$i', (i) => hour = i, 'Hours'),
                      Text(':', style: num(30)),
                      _wheel(_mins, 12, (i) => (i * 5).toString().padLeft(2, '0'), (i) => step = i, 'Minutes'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 54,
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: FilledButton.styleFrom(backgroundColor: c.fill, foregroundColor: c.text, shape: const StadiumBorder()),
                      child: const Text('Cancel', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 54,
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(minutes),
                      style: FilledButton.styleFrom(backgroundColor: GB.accent, foregroundColor: GB.ink, shape: const StadiumBorder()),
                      child: Text('Set ${hhmm(minutes)}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// First launch: how to start. Everything is optional; a guest gets the whole app and keeps data on the phone.
/// Google, Facebook and email sign-in switch on once the account service is set up (no Apple sign-in: it needs a paid account).
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  /// The whole first-launch flow: welcome, then "What should we call you?".
  static Future<void> open(BuildContext context) async {
    final nav = Navigator.of(context, rootNavigator: true);
    final prefs = AppScope.of(context).prefs;
    await nav.push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => const WelcomeScreen()));
    if (prefs.welcomed) await nav.push(MaterialPageRoute<void>(builder: (_) => const NameScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final prefs = AppScope.of(context).prefs;

    void asGuest() {
      prefs.setWelcomed('guest');
      Navigator.of(context).pop();
    }

    void notYet(String what) =>
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$what sign-in isn\'t switched on yet. Continue as a guest for now; you won\'t lose anything.')));

    Widget option(IconData icon, String label, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        height: 56,
        child: OutlinedButton.icon(
          onPressed: onTap,
          icon: Icon(icon, size: 22),
          label: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
          style: OutlinedButton.styleFrom(
            foregroundColor: c.text,
            side: BorderSide(color: c.muted.withValues(alpha: 0.4)),
            shape: const StadiumBorder(),
          ),
        ),
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: const Text('Your bus, live', style: TextStyle(fontSize: 44, fontWeight: FontWeight.w500, letterSpacing: -1.6, height: 1.0)),
              ),
              const SizedBox(height: 10),
              Text('See where your Green Bus is and get told before it reaches you.', style: TextStyle(fontSize: 17, height: 1.35, color: c.muted)),
              const Spacer(),
              option(Symbols.account_circle, 'Continue with Google', () => notYet('Google')),
              option(Symbols.thumb_up, 'Continue with Facebook', () => notYet('Facebook')),
              option(Symbols.mail, 'Continue with email', () => notYet('Email')),
              const SizedBox(height: 4),
              SizedBox(
                height: 58,
                child: FilledButton(
                  onPressed: asGuest,
                  style: FilledButton.styleFrom(backgroundColor: GB.accent, foregroundColor: GB.ink, shape: const StadiumBorder()),
                  child: const Text('Continue as a guest', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'As a guest you get the whole app. Your settings stay on this phone.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: c.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "What should we call you?" It feeds the Home greeting, and can be skipped.
class NameScreen extends StatefulWidget {
  const NameScreen({super.key});

  @override
  State<NameScreen> createState() => _NameScreenState();
}

class _NameScreenState extends State<NameScreen> {
  late final TextEditingController _controller = TextEditingController(text: AppScope.of(context).prefs.name);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final prefs = AppScope.of(context).prefs;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: const Text('What should we call you?', style: TextStyle(fontSize: 36, fontWeight: FontWeight.w500, letterSpacing: -1.2, height: 1.05)),
              ),
              const SizedBox(height: 8),
              Text('Used in your greeting on Home. You can change it any time in Settings.', style: TextStyle(fontSize: 15, color: c.muted)),
              const SizedBox(height: 24),
              TextField(
                controller: _controller,
                textCapitalization: TextCapitalization.words,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Your name',
                  filled: true,
                  fillColor: c.fill,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(GB.radius), borderSide: BorderSide.none),
                ),
              ),
              const Spacer(),
              SizedBox(
                height: 58,
                child: FilledButton(
                  onPressed: () {
                    prefs.setName(_controller.text.trim());
                    Navigator.of(context).pop();
                  },
                  style: FilledButton.styleFrom(backgroundColor: GB.accent, foregroundColor: GB.ink, shape: const StadiumBorder()),
                  child: const Text('Continue', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                ),
              ),
              TextButton(
                onPressed: () {
                  prefs.setName('');
                  Navigator.of(context).pop();
                },
                child: Text(
                  'Skip, use no name',
                  style: TextStyle(fontSize: 15, color: c.text, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
