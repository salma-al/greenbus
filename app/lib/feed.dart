import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'geo.dart';
import 'speed.dart';

/// How often the app asks our backend while it's open.
/// The backend itself calls the official API at most once per 5 s for everyone.
const livePollInterval = Duration(seconds: 5);

/// Service window used for the "Off hours" label (local time; the riders are in Cairo).
const serviceStartMinutes = 5 * 60;
const serviceEndMinutes = 23 * 60 + 30;

enum Freshness { live, slow, noConnection, offHours, loading }

/// Routes and live buses, shared by every tab. Polls only while the app is in the foreground.
class Feed extends ChangeNotifier with WidgetsBindingObserver {
  Feed(this.api, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final GreenBusApi api;
  final DateTime Function() _clock;

  List<RouteModel> routes = [];
  LiveData? live;
  DateTime? lastSuccess; // when our app last got an answer
  bool routesFailed = false;
  Timer? _timer;
  bool _busy = false;

  DateTime? _startedAt;
  final SpeedTracker _speeds = SpeedTracker();

  void start() {
    _startedAt = _clock();
    WidgetsBinding.instance.addObserver(this);
    _loadRoutes();
    _resume();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _resume();
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _resume() {
    _timer?.cancel();
    refresh();
    _timer = Timer.periodic(livePollInterval, (_) => refresh());
  }

  Future<void> _loadRoutes() async {
    try {
      routes = (await api.routes()).map(RouteModel.new).toList();
      routesFailed = false;
    } catch (_) {
      routesFailed = true;
      Future.delayed(const Duration(seconds: 15), _loadRoutes);
    }
    notifyListeners();
  }

  Future<void> refresh() async {
    if (_busy) return; // never stack requests
    _busy = true;
    try {
      final data = await api.live();
      final now = _clock();
      _speeds.keepOnly({for (final b in data.buses) b.key});
      live = LiveData(fetchedAt: data.fetchedAt, stale: data.stale, buses: [for (final b in data.buses) _speeds.smooth(b, now)]);
      lastSuccess = now;
    } catch (_) {
      // keep the last data; freshness turns to "No connection" after 90 s
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  RouteModel? routeFor(String line) {
    for (final r in routes) {
      if (r.route.line == line) return r;
    }
    return null;
  }

  List<Bus> get buses => live?.buses ?? const [];

  /// Seconds since the official feed last answered (as seen by our backend).
  int? get ageSeconds {
    final l = live;
    if (l == null) return null;
    return _clock().difference(l.fetchedAt).inSeconds.clamp(0, 1 << 30);
  }

  Freshness get freshness {
    final now = _clock();
    final minutes = now.hour * 60 + now.minute;
    final inService = minutes >= serviceStartMinutes && minutes < serviceEndMinutes;
    if (live == null) {
      return now.difference(_startedAt ?? now).inSeconds < 90 ? Freshness.loading : Freshness.noConnection;
    }
    if (!inService && buses.isEmpty) return Freshness.offHours;
    final age = ageSeconds!;
    final appLost = now.difference(lastSuccess!).inSeconds > 90;
    if (appLost || age > 90) return Freshness.noConnection;
    if (age >= 15) return Freshness.slow;
    return Freshness.live;
  }
}
