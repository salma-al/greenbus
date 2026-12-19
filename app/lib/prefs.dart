import 'dart:convert';

import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stop names are plain ("Tahrir", never "near Tahrir"); older saved labels are cleaned up.
String plainStopName(String label) => label.startsWith('near ') ? label.substring(5) : label;

/// A place where the rider waits. Buses stop anywhere, so this is a pin on the route, not a stop.
class Pickup {
  Pickup({required String label, required this.point, this.direction = 'go'}) : label = plainStopName(label);

  factory Pickup.fromJson(Map<String, dynamic> j) => Pickup(
    label: j['label'] as String,
    point: LatLng((j['lat'] as num).toDouble(), (j['lng'] as num).toDouble()),
    direction: (j['direction'] as String?) ?? 'go',
  );

  final String label; // a plain stop name, e.g. "Tahrir" (still just a pin on the route)
  final LatLng point;

  /// 'go' = towards the route's end (Nasr City for G1), 'back' = towards October.
  final String direction;

  Map<String, dynamic> toJson() => {'label': label, 'lat': point.latitude, 'lng': point.longitude, 'direction': direction};
}

/// A saved alert. Alerts are stored now and will ring once the phone app (not the web page) is installed.
class SavedAlert {
  SavedAlert({
    required this.kind,
    required this.pickupIndex,
    required this.value,
    required this.days,
    required this.from,
    required this.to,
    this.on = true,
    this.dayTimes = const {},
    this.before = 10,
  });

  factory SavedAlert.fromJson(Map<String, dynamic> j) => SavedAlert(
    kind: j['kind'] as String,
    pickupIndex: (j['pickup'] as num).toInt(),
    value: (j['value'] as num).toInt(),
    days: (j['days'] as List).cast<int>(),
    from: (j['from'] as num).toInt(),
    to: (j['to'] as num).toInt(),
    on: j['on'] as bool? ?? true,
    before: (j['before'] as num?)?.toInt() ?? 10,
    dayTimes: {for (final e in ((j['dayTimes'] as Map?) ?? const {}).entries) int.parse(e.key as String): (e.value as num).toInt()},
  );

  // 'zone' = Near stop (value = metres, watches all day on its days).
  // 'at' = Bus time (value = the usual target time; dayTimes = each day's own time; before = notify N min before).
  final String kind;
  int pickupIndex;
  final int value;
  final List<int> days; // DateTime.weekday values
  final int from; // minutes since midnight
  final int to;
  bool on;

  /// "At a time" only: each day's target time at the stop (weekday -> minutes since midnight).
  final Map<int, int> dayTimes;

  /// "Around a time" only: notify this many minutes before the picked bus reaches the stop.
  final int before;

  /// The target time for a weekday ("At a time").
  int timeOn(int weekday) => dayTimes[weekday] ?? value;

  Map<String, dynamic> toJson() => {
    'kind': kind,
    'pickup': pickupIndex,
    'value': value,
    'days': days,
    'from': from,
    'to': to,
    'on': on,
    if (kind == 'at') 'before': before,
    if (dayTimes.isNotEmpty) 'dayTimes': {for (final e in dayTimes.entries) '${e.key}': e.value},
  };
}

/// Everything the rider sets. Nothing about the commute is hard-coded: work day, pickups and line are all here.
class Prefs extends ChangeNotifier {
  Prefs(this._sp) {
    _load();
  }

  static Future<Prefs> open() async => Prefs(await SharedPreferences.getInstance());

  final SharedPreferences _sp;

  ThemeMode themeMode = ThemeMode.system;
  String name = '';
  String line = 'G1';
  Pickup? homeStop; // optional: where you board in the morning and get off in the evening
  Pickup? workStop; // optional: where you get off in the morning and board in the evening (also marks the work area)
  int workdayMinutes = 9 * 60;
  bool workdaySet = false; // false until the rider picks their work day (Ride home asks for it)
  String morningDir = 'go'; // G1: to Nasr City
  String eveningDir = 'back'; // G1: to October
  DateTime? arrivedAt; // today's arrival at work, if set
  String lockStyle = 'match'; // match | light | dark
  Map<String, bool> lockItems = {'where': true, 'stopsLeft': true, 'updated': true, 'autoStart': true};
  List<SavedAlert> alerts = [];
  int droppedAlerts = 0; // old Minutes before alerts removed when the app updated
  bool seenPickupGuide = false;
  bool rideHomeOn = false; // Ride home is optional; off until the rider sets it up
  String? signedInWith; // null until the welcome screen is answered; 'guest' | 'google' | 'facebook' | 'email'
  bool get welcomed => signedInWith != null;
  bool pushOn = true; // one push when an alert fires (the rider can turn either way of being told on or off)
  bool notifyAsked = false; // the "How do you want to be told?" popup was shown
  bool locationAsked = false; // the first-time Location screen was answered
  bool locationAllowed = false;
  bool autoLogArrival = false; // log arrival at work from the phone's location (needs a work stop and location)

  /// Asks the shell to switch tab (0 Home, 1 Live map, 2 Alerts, 3 Settings), e.g. from a link in a popup.
  final ValueNotifier<int?> tabRequest = ValueNotifier(null);
  void openSettings() => tabRequest.value = 3;

  /// A one-line instruction the Live map shows once when it is opened to set a stop.
  final ValueNotifier<String?> mapHint = ValueNotifier(null);

  /// Bumped to ask the Live map to open the Set a stop screen (Work chip preselected when [setStopWork]).
  final ValueNotifier<int> setStopRequest = ValueNotifier(0);
  bool? setStopWork;
  void openMapToSetStop({bool? work}) {
    setStopWork = work;
    tabRequest.value = 1;
    setStopRequest.value++;
  }

  /// The Lock Screen countdown when an alert fires. Shares its switch with Settings › Lock Screen › Start when an alert fires.
  bool get countdownOn => lockItems['autoStart'] != false;
  void setCountdown(bool v) => setLockItem('autoStart', v);

  /// Delete my data: everything this app stored on the phone (name, stops, alerts, settings).
  Future<void> deleteAllData() async {
    await _sp.clear();
    _load();
    signedInWith = null;
    notifyListeners();
  }

  /// Sign out: back to a guest on this phone (trips and alerts stay).
  void signOut() => setWelcomed('guest');

  void _load() {
    themeMode = ThemeMode.values.firstWhere((m) => m.name == _sp.getString('themeMode'), orElse: () => ThemeMode.system);
    name = _sp.getString('name') ?? '';
    line = _sp.getString('line') ?? 'G1';
    final home = _sp.getString('homeStop');
    homeStop = home == null ? null : Pickup.fromJson(jsonDecode(home) as Map<String, dynamic>);
    final work = _sp.getString('workStop');
    workStop = work == null ? null : Pickup.fromJson(jsonDecode(work) as Map<String, dynamic>);
    workdayMinutes = _sp.getInt('workdayMinutes') ?? 9 * 60;
    workdaySet = _sp.containsKey('workdayMinutes');
    morningDir = _sp.getString('morningDir') ?? 'go';
    eveningDir = _sp.getString('eveningDir') ?? 'back';
    if (home == null && _sp.containsKey('pickups')) {
      // 19 Dec: stops became two optional places. The old morning pin is Home; an old evening pin is Work (unless a Work stop was set).
      final old = _list('pickups').map(Pickup.fromJson).toList();
      homeStop = old.where((p) => p.direction == morningDir).firstOrNull ?? old.firstOrNull;
      workStop ??= old.where((p) => p.direction == eveningDir && p != homeStop).firstOrNull;
      if (homeStop != null) _sp.setString('homeStop', jsonEncode(homeStop!.toJson()));
      if (workStop != null) _sp.setString('workStop', jsonEncode(workStop!.toJson()));
      _sp.remove('pickups');
      _sp.remove('usualPickup');
    }
    rideHomeOn = _sp.getBool('rideHomeOn') ?? false;
    signedInWith =
        _sp.getString('signedInWith') ??
        (_sp.containsKey('name') || _sp.containsKey('pickups') || _sp.containsKey('homeStop') ? 'guest' : null); // existing users skip the welcome
    pushOn = _sp.getBool('pushOn') ?? true;
    notifyAsked = _sp.getBool('notifyAsked') ?? false;
    locationAsked = _sp.getBool('locationAsked') ?? false;
    locationAllowed = _sp.getBool('locationAllowed') ?? false;
    autoLogArrival = _sp.getBool('autoLogArrival') ?? false;
    final arrived = _sp.getString('arrivedAt');
    arrivedAt = arrived == null ? null : DateTime.tryParse(arrived);
    lockStyle = _sp.getString('lockStyle') ?? 'match';
    final items = _sp.getString('lockItems');
    if (items != null) lockItems = {...lockItems, ...(jsonDecode(items) as Map).cast<String, bool>()}..remove('speed'); // speed was removed 19 Dec
    final saved = _list('alerts').map(SavedAlert.fromJson).toList();
    // Alert types changed (19 Dec): the old Minutes before alerts had no fixed bus time, so they
    // are dropped; Near stop alerts lose their hours and watch all day on their days.
    alerts = [
      for (final a in saved)
        if (a.kind == 'at')
          a
        else if (a.kind == 'zone')
          SavedAlert(kind: 'zone', pickupIndex: a.pickupIndex, value: a.value, days: a.days, from: 0, to: 1440, on: a.on),
    ];
    droppedAlerts = saved.where((a) => a.kind == 'time').length;
    if (droppedAlerts > 0 || saved.any((a) => a.kind == 'zone' && (a.from != 0 || a.to != 1440))) _saveAlerts();
    seenPickupGuide = _sp.getBool('seenPickupGuide') ?? false;
  }

  List<Map<String, dynamic>> _list(String key) {
    final raw = _sp.getString(key);
    if (raw == null) return [];
    return (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
  }

  /// Before noon you ride the morning direction, after it the evening one.
  String tripDirection([DateTime? at]) => (at ?? now()).hour < 12 ? morningDir : eveningDir;

  /// The clock the trip logic uses (tests set it).
  DateTime Function() now = DateTime.now;

  /// The stops you board at, in order: Home in the morning (on the morning direction), Work in the evening
  /// (on the evening direction). The road side comes from the trip, so a stop is one pin.
  List<Pickup> get pickups => [
    if (homeStop != null) Pickup(label: homeStop!.label, point: homeStop!.point, direction: morningDir),
    if (workStop != null) Pickup(label: workStop!.label, point: workStop!.point, direction: eveningDir),
  ];

  /// Index into [pickups] of the stop for the trip you're on now (Home before noon, Work after), or null.
  int? get tripStopIndex {
    final morning = now().hour < 12;
    if (morning) return homeStop == null ? null : 0;
    return workStop == null ? null : (homeStop == null ? 0 : 1);
  }

  /// The stop you board at for the trip you're on now, if you've set it.
  Pickup? get pickup => tripStopIndex == null ? null : pickups[tripStopIndex!];

  /// The Work stop as the place you get off in the morning (on the morning direction).
  Pickup? get workGetOff => workStop == null ? null : Pickup(label: workStop!.label, point: workStop!.point, direction: morningDir);

  /// Today's arrival at work; an arrival from another day doesn't count.
  DateTime? get arrivedToday {
    final a = arrivedAt;
    final now = DateTime.now();
    return a != null && a.year == now.year && a.month == now.month && a.day == now.day ? a : null;
  }

  void setThemeMode(ThemeMode m) => _set(() => themeMode = m, () => _sp.setString('themeMode', m.name));
  void setName(String v) => _set(() => name = v.trim(), () => _sp.setString('name', name));

  /// Picking a line fills in the usual directions (morning towards the route's end, evening back); both stay editable.
  void setLine(String v) => _set(
    () {
      line = v;
      morningDir = 'go';
      eveningDir = 'back';
    },
    () async {
      await _sp.setString('line', v);
      await _sp.setString('morningDir', 'go');
      await _sp.setString('eveningDir', 'back');
    },
  );
  void setMorningDir(String v) => _set(() => morningDir = v, () => _sp.setString('morningDir', v));
  void setEveningDir(String v) => _set(() => eveningDir = v, () => _sp.setString('eveningDir', v));
  void setWorkday(int minutes) => _set(() {
    workdayMinutes = minutes.clamp(60, 16 * 60);
    workdaySet = true;
  }, () => _sp.setInt('workdayMinutes', workdayMinutes));
  void setArrivedAt(DateTime t) => _set(() => arrivedAt = t, () => _sp.setString('arrivedAt', t.toIso8601String()));
  void setLockStyle(String v) => _set(() => lockStyle = v, () => _sp.setString('lockStyle', v));
  void setLockItem(String k, bool v) => _set(() => lockItems[k] = v, () => _sp.setString('lockItems', jsonEncode(lockItems)));
  void setRideHome(bool on) => _set(() => rideHomeOn = on, () => _sp.setBool('rideHomeOn', on));
  void setWelcomed(String how) => _set(() => signedInWith = how, () => _sp.setString('signedInWith', how));
  void setPush(bool v) => _set(() => pushOn = v, () => _sp.setBool('pushOn', v));
  void markNotifyAsked() {
    notifyAsked = true;
    _sp.setBool('notifyAsked', true);
  }

  void setLocation(bool allow) => _set(
    () {
      locationAsked = true;
      locationAllowed = allow;
      if (!allow) autoLogArrival = false;
    },
    () async {
      await _sp.setBool('locationAsked', true);
      await _sp.setBool('locationAllowed', allow);
      if (!allow) await _sp.setBool('autoLogArrival', false);
    },
  );
  void setAutoLogArrival(bool v) => _set(() => autoLogArrival = v, () => _sp.setBool('autoLogArrival', v));
  void markPickupGuideSeen() => _set(() => seenPickupGuide = true, () => _sp.setBool('seenPickupGuide', true));

  void setHomeStop(Pickup? p) => _set(() {
    if ((homeStop == null) != (p == null)) _reindexAlerts(0, p == null);
    homeStop = p;
  }, () => _saveStop('homeStop', p));

  void setWorkStop(Pickup? p) => _set(() {
    final slot = homeStop == null ? 0 : 1;
    if ((workStop == null) != (p == null)) _reindexAlerts(slot, p == null);
    workStop = p;
  }, () => _saveStop('workStop', p));

  /// Alerts point at a stop by its place in [pickups]. When a stop appears or disappears, keep them on the right stop.
  void _reindexAlerts(int slot, bool removed) {
    if (removed) {
      alerts.removeWhere((a) => a.pickupIndex == slot);
      for (final a in alerts) {
        if (a.pickupIndex > slot) a.pickupIndex--;
      }
    } else {
      for (final a in alerts) {
        if (a.pickupIndex >= slot) a.pickupIndex++;
      }
    }
    _saveAlerts();
  }

  Future<void> _saveStop(String key, Pickup? p) async {
    if (p == null) {
      await _sp.remove(key);
    } else {
      await _sp.setString(key, jsonEncode(p.toJson()));
    }
  }

  void addAlert(SavedAlert a) => _set(() => alerts.add(a), _saveAlerts);
  void toggleAlert(int i, bool on) => _set(() => alerts[i].on = on, _saveAlerts);
  void removeAlert(int i) => _set(() => alerts.removeAt(i), _saveAlerts);

  Future<void> _saveAlerts() => _sp.setString('alerts', jsonEncode(alerts.map((a) => a.toJson()).toList()));

  void _set(void Function() change, Future<void> Function() save) {
    change();
    notifyListeners();
    save();
  }
}
