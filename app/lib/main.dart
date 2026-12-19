import 'package:material_ui/material_ui.dart';

import 'alerts.dart';
import 'api.dart';
import 'auth.dart';
import 'feed.dart';
import 'home.dart';
import 'live_map.dart';
import 'onboarding.dart';
import 'prefs.dart';
import 'settings.dart';
import 'theme.dart';
import 'widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await Prefs.open();
  final feed = Feed(HttpGreenBusApi())..start();
  final auth = await FirebaseAuthService.create();
  runApp(GreenBusApp(prefs: prefs, feed: feed, auth: auth));
}

class GreenBusApp extends StatelessWidget {
  const GreenBusApp({super.key, required this.prefs, required this.feed, this.auth = const NoAuth(), this.showTiles = true});

  final Prefs prefs;
  final Feed feed;
  final AuthService auth;

  /// Off in tests, which have no network for map tiles.
  final bool showTiles;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      prefs: prefs,
      feed: feed,
      auth: auth,
      child: ListenableBuilder(
        listenable: prefs,
        builder: (context, _) => MaterialApp(
          title: 'GreenBus',
          debugShowCheckedModeBanner: false,
          themeMode: prefs.themeMode,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          builder: (context, child) {
            // Browsers report no status-bar inset, which pushed titles to the top edge. Phones keep their own.
            final mq = MediaQuery.of(context);
            final top = mq.padding.top < 54 ? 54.0 : mq.padding.top;
            return MediaQuery(
              data: mq.copyWith(
                padding: mq.padding.copyWith(top: top),
                viewPadding: mq.viewPadding.copyWith(top: top < mq.viewPadding.top ? mq.viewPadding.top : top),
              ),
              child: child!,
            );
          },
          home: Shell(showTiles: showTiles),
        ),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key, this.showTiles = true});
  final bool showTiles;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;
  Prefs? _prefs;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final prefs = AppScope.of(context).prefs;
    if (_prefs == prefs) return;
    _prefs?.tabRequest.removeListener(_onTabRequest);
    _prefs = prefs..tabRequest.addListener(_onTabRequest);
    _finishEmailLink();
    // First launch: welcome (guest by default), then the name, then why we want the phone's location.
    if (!prefs.welcomed || !prefs.locationAsked) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        if (!prefs.welcomed) await WelcomeScreen.open(context);
        if (mounted && !prefs.locationAsked) await LocationScreen.open(context);
      });
    }
  }

  bool _linkChecked = false;

  /// If the page was opened from an emailed sign-in link, finish signing in.
  Future<void> _finishEmailLink() async {
    if (_linkChecked) return;
    _linkChecked = true;
    try {
      final r = await AppScope.of(context).auth.completeEmailLink();
      if (r == null || !mounted) return;
      _prefs!.setWelcomed(r.how);
      if ((r.name ?? '').isNotEmpty && _prefs!.name.isEmpty) _prefs!.setName(r.name!);
      Navigator.of(context).popUntil((route) => route.isFirst);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You\'re signed in.')));
    } on AuthProblem catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  void _onTabRequest() {
    final t = _prefs?.tabRequest.value;
    if (t == null) return;
    _prefs!.tabRequest.value = null;
    Navigator.of(context).popUntil((r) => r.isFirst);
    setState(() => _tab = t);
  }

  @override
  void dispose() {
    _prefs?.tabRequest.removeListener(_onTabRequest);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onOpenTab: (i) => setState(() => _tab = i)),
      LiveMapScreen(showTiles: widget.showTiles),
      const AlertsScreen(),
      SettingsScreen(onOpenTab: (i) => setState(() => _tab = i)),
    ];
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _tab = 0); // Android back goes Home first
      },
      child: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              child: IndexedStack(index: _tab, children: pages),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 26 + MediaQuery.of(context).padding.bottom,
              child: Center(
                child: GbTabBar(index: _tab, onSelect: (i) => setState(() => _tab = i)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
