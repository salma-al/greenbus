import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import 'api.dart';

/// Turns each bus's recent positions into a rolling AVERAGE speed, so a brief stop never flashes
/// "0 km/h" and then "30 km/h". A bus that hasn't moved for a few minutes is "resting".
/// The official feed's own speed (not confirmed to exist) is ignored on purpose.
class SpeedTracker {
  SpeedTracker({this.window = const Duration(minutes: 2), this.minSpan = const Duration(seconds: 30), this.restAfter = const Duration(seconds: 100)});

  /// How far back the average looks.
  final Duration window;

  /// Below this much history there is no average yet (the app shows nothing).
  final Duration minSpan;

  /// A bus is resting once it has had at least this much history and moved almost nowhere.
  final Duration restAfter;

  final Map<String, List<(DateTime, LatLng)>> _tracks = {};
  static const _jitterMetres = 8.0; // GPS wobble smaller than this is not movement
  static const _restKmh = 1.0;

  /// Records [b] at [now] and returns it carrying the rolling average speed (null until known) and
  /// whether it is resting.
  Bus smooth(Bus b, DateTime now) {
    final track = _tracks.putIfAbsent(b.key, () => []);
    if (track.isEmpty || track.last.$1.isBefore(now)) track.add((now, b.point));
    track.removeWhere((e) => now.difference(e.$1) > window);
    final span = track.last.$1.difference(track.first.$1);
    if (span < minSpan) return b.copyWith(speedKmh: null, resting: false);
    var metres = 0.0;
    for (var i = 1; i < track.length; i++) {
      final d = _metres(track[i - 1].$2, track[i].$2);
      if (d >= _jitterMetres) metres += d;
    }
    final kmh = metres / span.inMilliseconds * 3600;
    if (kmh < _restKmh) {
      return span >= restAfter ? b.copyWith(speedKmh: null, resting: true) : b.copyWith(speedKmh: null, resting: false);
    }
    return b.copyWith(speedKmh: kmh, resting: false);
  }

  /// Forgets buses that are no longer on the feed.
  void keepOnly(Set<String> keys) => _tracks.removeWhere((k, _) => !keys.contains(k));

  static double _metres(LatLng a, LatLng b) {
    final dx = (b.longitude - a.longitude) * 111320 * math.cos(a.latitude * math.pi / 180);
    final dy = (b.latitude - a.latitude) * 110540;
    return math.sqrt(dx * dx + dy * dy);
  }
}
