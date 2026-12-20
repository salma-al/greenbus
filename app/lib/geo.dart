import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import 'api.dart';

/// Where a point lands on a route line.
class Projection {
  const Projection({required this.along, required this.offset, required this.point, required this.bearing});

  /// Metres from the start of the line.
  final double along;

  /// Metres between the point and the line.
  final double offset;

  /// The snapped point on the line.
  final LatLng point;

  /// Direction of travel of the line there, degrees clockwise from north.
  final double bearing;
}

/// A route polyline with distances, in a flat projection that is accurate enough within Cairo.
class RouteLine {
  RouteLine(this.points) {
    _lat0 = points.isEmpty ? 30.0 : points.first.latitude;
    _kx = 111320 * math.cos(_lat0 * math.pi / 180);
    cumulative = [0];
    for (var i = 1; i < points.length; i++) {
      cumulative.add(cumulative.last + _dist(points[i - 1], points[i]));
    }
  }

  final List<LatLng> points;
  late final List<double> cumulative;
  late final double _lat0;
  late final double _kx;
  static const _ky = 110540.0;

  double get length => cumulative.isEmpty ? 0 : cumulative.last;

  double _dist(LatLng a, LatLng b) {
    final dx = (b.longitude - a.longitude) * _kx;
    final dy = (b.latitude - a.latitude) * _ky;
    return math.sqrt(dx * dx + dy * dy);
  }

  Projection? project(LatLng p) {
    if (points.length < 2) return null;
    Projection? best;
    for (var i = 0; i < points.length - 1; i++) {
      final a = points[i], b = points[i + 1];
      final ax = a.longitude * _kx, ay = a.latitude * _ky;
      final bx = b.longitude * _kx, by = b.latitude * _ky;
      final px = p.longitude * _kx, py = p.latitude * _ky;
      final dx = bx - ax, dy = by - ay;
      final len2 = dx * dx + dy * dy;
      final t = len2 == 0 ? 0.0 : (((px - ax) * dx + (py - ay) * dy) / len2).clamp(0.0, 1.0);
      final sx = ax + t * dx, sy = ay + t * dy;
      final off = math.sqrt((px - sx) * (px - sx) + (py - sy) * (py - sy));
      if (best == null || off < best.offset) {
        best = Projection(
          along: cumulative[i] + t * math.sqrt(len2),
          offset: off,
          point: LatLng(sy / _ky, sx / _kx),
          bearing: (math.atan2(dx, dy) * 180 / math.pi + 360) % 360,
        );
      }
    }
    return best;
  }

  /// The part of the line between two distances.
  List<LatLng> slice(double from, double to) {
    if (points.length < 2 || to <= from) return [];
    final out = <LatLng>[_pointAt(from)];
    for (var i = 0; i < points.length; i++) {
      if (cumulative[i] > from && cumulative[i] < to) out.add(points[i]);
    }
    out.add(_pointAt(to));
    return out;
  }

  LatLng _pointAt(double along) {
    final d = along.clamp(0, length);
    for (var i = 1; i < points.length; i++) {
      if (cumulative[i] >= d) {
        final seg = cumulative[i] - cumulative[i - 1];
        final t = seg == 0 ? 0.0 : (d - cumulative[i - 1]) / seg;
        final a = points[i - 1], b = points[i];
        return LatLng(a.latitude + (b.latitude - a.latitude) * t, a.longitude + (b.longitude - a.longitude) * t);
      }
    }
    return points.last;
  }
}

enum Direction { go, back }

double _angleDiff(double a, double b) {
  final d = ((a - b) % 360 + 360) % 360;
  return d > 180 ? 360 - d : d;
}

/// A bus placed on its route, with its direction worked out.
class PlacedBus {
  PlacedBus(this.bus, this.direction, this.projection);
  final Bus bus;
  final Direction direction;
  final Projection projection;
}

/// An estimate of when a bus reaches a point, in minutes.
class Eta {
  const Eta(this.bus, this.minutes, this.spread, this.metres, {this.waiting = false});
  final PlacedBus bus;
  final int minutes;
  final int spread; // ± minutes
  final double metres;

  /// The bus is resting (usually at the end of the line). Buses wait 15-30 min there, so the time is a best case, never a promise.
  final bool waiting;
}

/// Average bus speed used when the bus doesn't report one, or is stopped (Cairo traffic).
const fallbackSpeedKmh = 18.0;

/// Everything about one route that the screens need: both directions, landmarks, buses.
class RouteModel {
  RouteModel(this.route) : go = RouteLine(route.go), back = RouteLine(route.back);

  final BusRoute route;
  final RouteLine go;
  final RouteLine back;

  RouteLine line(Direction d) => d == Direction.go ? go : back;

  /// "Nasr City", "October", "Koleyet El-Banat".
  String destination(Direction d) => d == Direction.go ? prettyPlace(route.to) : prettyPlace(route.from);

  PlacedBus? place(Bus bus) {
    if (bus.routeId != route.id) return null;
    PlacedBus? best;
    double bestScore = double.infinity;
    for (final d in Direction.values) {
      final p = line(d).project(bus.point);
      if (p == null) continue;
      final heading = bus.heading;
      final score = p.offset + (heading == null ? 0 : _angleDiff(heading, p.bearing) / 180 * 400);
      if (score < bestScore) {
        bestScore = score;
        best = PlacedBus(bus, d, p);
      }
    }
    // Ignore buses far from the line (depot, rest point off-route).
    return best != null && best.projection.offset < 400 ? best : null;
  }

  /// Buses heading towards [pickup] in direction [d], soonest first.
  List<Eta> etasTo(LatLng pickup, Direction d, List<Bus> buses) {
    final target = line(d).project(pickup);
    if (target == null) return [];
    final out = <Eta>[];
    for (final b in buses) {
      final placed = place(b);
      if (placed == null || placed.direction != d) continue;
      final metres = target.along - placed.projection.along;
      if (metres < -30) continue; // already passed
      final speed = (b.speedKmh != null && b.speedKmh! >= 8) ? b.speedKmh! : fallbackSpeedKmh;
      final minutes = (math.max(0, metres) / (speed * 1000 / 60)).round();
      out.add(Eta(placed, minutes, math.max(1, (minutes * 0.25).round()), metres, waiting: b.resting));
    }
    out.sort((a, b) => a.metres.compareTo(b.metres));
    return out;
  }

  /// Landmarks (stations) along direction [d], in travel order, with their distance.
  List<(Station, double)> landmarks(Direction d) {
    final l = line(d);
    final list = <(Station, double)>[];
    for (final s in route.stations) {
      final p = l.project(s.point);
      if (p != null && p.offset < 300) list.add((s, p.along));
    }
    list.sort((a, b) => a.$2.compareTo(b.$2));
    return list;
  }

  /// The station closest to a point, for plain stop names like "Tahrir".
  Station? nearestStation(LatLng p) {
    Station? best;
    var bestD = double.infinity;
    for (final s in route.stations) {
      final d = const Distance().as(LengthUnit.Meter, p, s.point);
      if (d < bestD) {
        bestD = d;
        best = s;
      }
    }
    return best;
  }
}

const _englishStations = {
  'حدايق اكتوبر': 'Hadayek October',
  'حدائق اكتوبر': 'Hadayek October',
  'مول الحسن': 'El Hassan Mall',
  'الجهاز': 'El Gehaz',
  'مدينة زويل': 'Zewail City',
  'بوابات حدائق الاهرام': 'Pyramids Gardens Gates',
  'ميدان الرماية': 'Remaya Sq',
  'شارع فيصل': 'Faisal St',
  'ميدان الجيزه': 'Giza Sq',
  'جامعة القاهرة': 'Cairo University',
  'القصر العينى': 'Kasr El Aini',
  'التحرير': 'Tahrir',
  'رمسيس': 'Ramses',
  'عباسية': 'Abbasia',
  'نادى السكة': 'El Sekka Club',
  'رابعة': 'Rabaa',
  'شارع الطيران': 'El Tayaran St',
  'الحى السابع': '7th District',
  'كلية البنات': 'Koleyet El-Banat',
};

/// English name for a station when we know it, else the official (Arabic) name.
String stationLabel(Station s) => _englishStations[s.name.trim()] ?? s.name;

String prettyPlace(String raw) {
  final t = raw.trim().toLowerCase();
  if (t.contains('naser') || t.contains('nasr')) return 'Nasr City';
  if (t.contains('october') || t.contains('octobar')) return 'October';
  return raw.trim();
}
