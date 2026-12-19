import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'auth.dart';
import 'logo.dart';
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

/// Facebook sign-in is hidden until it really works (needs a Facebook developer app and a privacy policy page).
const _facebookReady = false;

/// First launch: how to start. Everything is optional; a guest gets the whole app and keeps data on the phone.
/// Google, Facebook and email sign-in switch on once the account service is set up (no Apple sign-in: it needs a paid account).
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, this.firstLaunch = true});

  /// First launch asks for a name next; opened from Settings it is just the sign-in options.
  final bool firstLaunch;

  /// The whole first-launch flow: welcome, then "What should we call you?".
  static Future<void> open(BuildContext context) async {
    final nav = Navigator.of(context, rootNavigator: true);
    final prefs = AppScope.of(context).prefs;
    await nav.push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => const WelcomeScreen()));
    if (prefs.welcomed) await nav.push(MaterialPageRoute<void>(builder: (_) => const NameScreen()));
  }

  /// Settings > Account > Signed in with: the same options, without the name step.
  static Future<void> options(BuildContext context) =>
      Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => const WelcomeScreen(firstLaunch: false)));

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final prefs = AppScope.of(context).prefs;

    void asGuest() {
      if (firstLaunch) prefs.setWelcomed('guest');
      Navigator.of(context).pop();
    }

    final auth = AppScope.of(context).auth;
    void finish(SignedIn r) {
      prefs.setWelcomed(r.how);
      if ((r.name ?? '').isNotEmpty && prefs.name.isEmpty) prefs.setName(r.name!);
      if (context.mounted) Navigator.of(context).pop();
    }

    void say(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

    Future<void> viaGoogle() async {
      try {
        final r = await auth.google();
        if (r != null) finish(r);
      } on AuthProblem catch (e) {
        if (context.mounted) say('${e.message} You can continue as a guest.');
      }
    }

    void notYet(String what) =>
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$what sign-in isn\'t switched on yet. Continue as a guest for now; you won\'t lose anything.')));

    Widget option({required Widget mark, required String label, required VoidCallback onTap, bool inverted = false}) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        height: 54,
        child: FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            backgroundColor: inverted ? (dark ? Colors.white : GB.ink) : c.fill,
            foregroundColor: inverted ? (dark ? GB.ink : Colors.white) : c.text,
            shape: const StadiumBorder(),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(width: 22, height: 22, child: Center(child: mark)),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 46, 22, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(alignment: Alignment.centerLeft, child: const LogoTile(size: 72)),
              const SizedBox(height: 22),
              Semantics(
                header: true,
                child: const Text('Your bus,\nlive.', style: TextStyle(fontSize: 40, fontWeight: FontWeight.w400, letterSpacing: -1.4, height: 1.02)),
              ),
              const SizedBox(height: 14),
              Text(
                firstLaunch
                    ? 'Sign in to keep your alerts and trips if you change phone. You can also skip it.'
                    : 'Sign in to keep your alerts and trips if you change phone.',
                style: TextStyle(fontSize: 15, height: 1.35, color: c.muted),
              ),
              const Spacer(),
              option(
                mark: const Text(
                  'G',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Color(0xFF4285F4)),
                ),
                label: 'Continue with Google',
                onTap: viaGoogle,
              ),
              if (_facebookReady)
                option(
                  mark: Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(color: Color(0xFF1877F2), shape: BoxShape.circle),
                    child: const Text(
                      'f',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white, height: 1.1),
                    ),
                  ),
                  label: 'Continue with Facebook',
                  onTap: () => notYet('Facebook'),
                ),
              option(
                mark: const Icon(Symbols.mail, size: 20),
                label: 'Email me a sign-in link',
                onTap: () => showGbSheet(
                  context,
                  title: 'Sign in by email',
                  builder: (_) => _EmailLinkSheet(auth: auth),
                ),
                inverted: true,
              ),
              SizedBox(
                height: 48,
                child: TextButton(
                  onPressed: asGuest,
                  style: TextButton.styleFrom(foregroundColor: c.text),
                  child: Text(
                    firstLaunch ? 'Continue as a guest' : (prefs.signedInWith == 'guest' ? 'Stay as a guest' : 'Close'),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              Text(
                'Guests keep everything on this phone only.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: c.muted),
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    final prefs = AppScope.of(context).prefs;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 46, 22, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: const Text('What should\nwe call you?', style: TextStyle(fontSize: 36, fontWeight: FontWeight.w400, letterSpacing: -1.1, height: 1.05)),
              ),
              const SizedBox(height: 14),
              Text('Shown in the greeting on Home. You can change it later in Settings.', style: TextStyle(fontSize: 15, color: c.muted)),
              const SizedBox(height: 14),
              TextField(
                controller: _controller,
                textCapitalization: TextCapitalization.words,
                autofocus: true,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
                decoration: InputDecoration(
                  hintText: 'Your name',
                  filled: true,
                  fillColor: c.fill,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(color: GB.accent, width: 2),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(color: GB.accent, width: 2),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(color: GB.accent, width: 2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text('Filled in from Google or Facebook when you use them.', style: TextStyle(fontSize: 13, color: c.muted)),
              const Spacer(),
              SizedBox(
                height: 50,
                child: FilledButton(
                  onPressed: () {
                    prefs.setName(_controller.text.trim());
                    Navigator.of(context).pop();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: dark ? Colors.white : GB.ink,
                    foregroundColor: dark ? GB.ink : Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('Continue', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                ),
              ),
              SizedBox(
                height: 44,
                child: TextButton(
                  onPressed: () {
                    prefs.setName('');
                    Navigator.of(context).pop();
                  },
                  child: Text(
                    'Skip, use no name',
                    style: TextStyle(fontSize: 15, color: c.muted, fontWeight: FontWeight.w500),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks for an email address and sends the sign-in link. The rider finishes by opening the link in this browser.
class _EmailLinkSheet extends StatefulWidget {
  const _EmailLinkSheet({required this.auth});
  final AuthService auth;

  @override
  State<_EmailLinkSheet> createState() => _EmailLinkSheetState();
}

class _EmailLinkSheetState extends State<_EmailLinkSheet> {
  final _field = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = _field.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = 'Enter your email address.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.sendEmailLink(email);
      if (mounted) setState(() => _sent = true);
    } on AuthProblem catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    if (_sent) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Check your email', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(
            'We sent a sign-in link to ${_field.text.trim()}. Open it in this same browser to finish. Look in spam if it doesn\'t arrive.',
            style: TextStyle(fontSize: 15, color: c.muted),
          ),
          const SizedBox(height: 16),
          PrimaryButton(label: 'Done', onTap: () => Navigator.of(context).pop()),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('We\'ll email you a link. No password needed.', style: TextStyle(fontSize: 15, color: c.muted)),
        const SizedBox(height: 12),
        TextField(
          controller: _field,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          onSubmitted: (_) => _send(),
          decoration: InputDecoration(
            hintText: 'you@example.com',
            filled: true,
            fillColor: c.fill,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(GB.radius), borderSide: BorderSide.none),
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!, style: const TextStyle(fontSize: 14, color: GB.danger)),
          ),
        const SizedBox(height: 14),
        PrimaryButton(label: _busy ? 'Sending…' : 'Send link', onTap: _busy ? null : _send),
      ],
    );
  }
}
