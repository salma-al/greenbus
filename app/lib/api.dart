import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Address of our Cloudflare Worker.
/// Override when building: flutter run --dart-define=API_BASE=http://localhost:8787
const _apiBaseOverride = String.fromEnvironment('API_BASE');
const _deployedApiBase = 'https://greenbus.salma-al.workers.dev';

String get apiBase {
  if (_apiBaseOverride.isNotEmpty) return _apiBaseOverride;
  // On the web the app is served by the Worker itself, so call the address it was opened from.
  if (kIsWeb && Uri.base.scheme.startsWith('http')) return Uri.base.origin;
  return _deployedApiBase;
}

class Station {
  Station({required this.id, required this.order, required this.name, required this.direction, required this.point});

  factory Station.fromJson(Map<String, dynamic> j) => Station(
    id: j['id'] as String,
    order: (j['order'] as num).toInt(),
    name: j['name'] as String,
    direction: j['direction'] as String,
    point: LatLng((j['lat'] as num).toDouble(), (j['lng'] as num).toDouble()),
  );

  final String id;
  final int order;
  final String name;
  final String direction;
  final LatLng point;
}

class BusRoute {
  BusRoute({
    required this.id,
    required this.line,
    required this.color,
    required this.from,
    required this.to,
    required this.go,
    required this.back,
    required this.stations,
    this.priceEgp,
  });

  factory BusRoute.fromJson(Map<String, dynamic> j) {
    List<LatLng> line(Object? pts) => (pts as List).map((p) => LatLng(((p as List)[0] as num).toDouble(), (p[1] as num).toDouble())).toList();
    return BusRoute(
      id: j['id'] as String,
      line: j['line'] as String,
      color: j['color'] as String,
      priceEgp: (j['priceEgp'] as num?)?.toDouble(),
      from: j['from'] as String,
      to: j['to'] as String,
      go: line(j['go']),
      back: line(j['back']),
      stations: (j['stations'] as List).map((s) => Station.fromJson(s as Map<String, dynamic>)).toList(),
    );
  }

  final String id;
  final String line;
  final String color;
  final double? priceEgp;
  final String from;
  final String to;
  final List<LatLng> go;
  final List<LatLng> back;
  final List<Station> stations;
}

class Bus {
  Bus({
    required this.key,
    required this.routeId,
    required this.line,
    required this.point,
    this.heading,
    this.speedKmh,
    this.reportedAt,
    this.resting = false,
    this.busNum,
  });

  factory Bus.fromJson(Map<String, dynamic> j) => Bus(
    key: j['key'] as String,
    routeId: j['routeId'] as String,
    line: j['line'] as String,
    point: LatLng((j['lat'] as num).toDouble(), (j['lng'] as num).toDouble()),
    heading: (j['heading'] as num?)?.toDouble(),
    speedKmh: (j['speedKmh'] as num?)?.toDouble(),
    reportedAt: j['reportedAt'] as String?,
    busNum: j['busNum']?.toString(),
  );

  final String key;
  final String routeId;
  final String line;
  final LatLng point;

  /// Degrees clockwise from north, if the official API provides it.
  final double? heading;
  final double? speedKmh;
  final String? reportedAt;

  /// The number painted on the bus ("62"), when the API gives it.
  final String? busNum;

  /// True when the bus has hardly moved for a few minutes (a long rest, not a brief stop).
  final bool resting;

  /// A copy with a new speed (null clears it) and resting flag.
  Bus copyWith({required double? speedKmh, required bool resting}) =>
      Bus(key: key, routeId: routeId, line: line, point: point, heading: heading, speedKmh: speedKmh, reportedAt: reportedAt, resting: resting, busNum: busNum);
}

class LiveData {
  LiveData({required this.fetchedAt, required this.stale, required this.buses});

  factory LiveData.fromJson(Map<String, dynamic> j) => LiveData(
    fetchedAt: DateTime.parse(j['fetchedAt'] as String),
    stale: j['stale'] as bool,
    buses: (j['buses'] as List).map((b) => Bus.fromJson(b as Map<String, dynamic>)).toList(),
  );

  /// When our backend last got an answer from the official API.
  final DateTime fetchedAt;

  /// True when the official API is failing and this is older data.
  final bool stale;
  final List<Bus> buses;
}

/// What the map screen needs; a fake can stand in for it in tests.
abstract class GreenBusApi {
  Future<List<BusRoute>> routes();
  Future<LiveData> live();
}

class HttpGreenBusApi implements GreenBusApi {
  HttpGreenBusApi({String? base, http.Client? client}) : _base = Uri.parse(base ?? apiBase), _client = client ?? http.Client();

  final Uri _base;
  final http.Client _client;

  Future<Map<String, dynamic>> _get(String path) async {
    final res = await _client.get(_base.resolve(path)).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode} for $path');
    return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }

  @override
  Future<List<BusRoute>> routes() async {
    final j = await _get('/v1/routes');
    return (j['routes'] as List).map((r) => BusRoute.fromJson(r as Map<String, dynamic>)).toList();
  }

  @override
  Future<LiveData> live() async => LiveData.fromJson(await _get('/v1/live'));
}
