import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'api.dart';
import 'theme.dart';

/// One search result, e.g. "Tahrir" in "Dokki, Giza".
class Place {
  const Place({required this.name, required this.area, required this.point});
  final String name;
  final String area;
  final LatLng point;
}

/// Place search through our own backend (which asks OpenStreetMap's free Nominatim, caches
/// answers and sends a proper User-Agent). Tests replace [search] and [locate].
class Places {
  static Future<List<Place>> Function(String query) search = _search;
  static Future<LatLng?> Function() locate = _locate;

  static DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);

  static Future<List<Place>> _search(String query) async {
    // Nominatim allows one request a second: wait if the last one was too recent.
    final wait = const Duration(seconds: 1) - DateTime.now().difference(_last);
    if (!wait.isNegative) await Future<void>.delayed(wait);
    _last = DateTime.now();
    final uri = Uri.parse('$apiBase/v1/search').replace(queryParameters: {'q': query});
    final res = await http.get(uri).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) throw Exception('search ${res.statusCode}');
    final list = (jsonDecode(res.body) as Map<String, dynamic>)['places'] as List;
    return [
      for (final p in list)
        Place(
          name: (p as Map<String, dynamic>)['name'] as String,
          area: p['area'] as String? ?? '',
          point: LatLng((p['lat'] as num).toDouble(), (p['lng'] as num).toDouble()),
        ),
    ];
  }

  /// The phone's position, once, or null when it is off or refused. Never stored or sent.
  static Future<LatLng?> _locate() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return null;
      final p = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(timeLimit: Duration(seconds: 10)));
      return LatLng(p.latitude, p.longitude);
    } catch (_) {
      return null;
    }
  }
}

/// A "Search a place" box with its results list underneath. Runs when the rider presses enter.
class PlaceSearch extends StatefulWidget {
  const PlaceSearch({super.key, required this.onPick, this.leading, this.trailing});
  final ValueChanged<Place> onPick;
  final Widget? leading;
  final Widget? trailing;

  @override
  State<PlaceSearch> createState() => _PlaceSearchState();
}

class _PlaceSearchState extends State<PlaceSearch> {
  final _field = TextEditingController();
  List<Place> _results = const [];
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _run(String q) async {
    if (q.trim().length < 2) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final found = await Places.search(q.trim());
      if (!mounted) return;
      setState(() {
        _results = found;
        _message = found.isEmpty ? 'No places found. Try another name.' : null;
      });
    } catch (_) {
      if (mounted) setState(() => _message = 'Search isn\'t available right now.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (widget.leading != null) ...[widget.leading!, const SizedBox(width: 8)],
            Expanded(
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: c.page,
                  borderRadius: BorderRadius.circular(GB.pill),
                  boxShadow: const [BoxShadow(color: Color(0x26111311), blurRadius: 12)],
                ),
                child: Row(
                  children: [
                    Icon(Symbols.search, size: 20, color: c.muted),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _field,
                        textInputAction: TextInputAction.search,
                        onSubmitted: _run,
                        style: const TextStyle(fontSize: 16),
                        decoration: InputDecoration(
                          hintText: 'Search a place',
                          hintStyle: TextStyle(color: c.muted),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          isCollapsed: true,
                        ),
                      ),
                    ),
                    if (_busy)
                      const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    else if (_results.isNotEmpty || _message != null)
                      GestureDetector(
                        onTap: () => setState(() {
                          _results = const [];
                          _message = null;
                          _field.clear();
                        }),
                        child: Semantics(
                          label: 'Clear search',
                          button: true,
                          child: Icon(Symbols.close, size: 20, color: c.muted),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (widget.trailing != null) ...[const SizedBox(width: 8), widget.trailing!],
          ],
        ),
        if (_results.isNotEmpty || _message != null)
          Container(
            margin: const EdgeInsets.only(top: 8),
            decoration: BoxDecoration(
              color: c.page,
              borderRadius: BorderRadius.circular(GB.radius),
              boxShadow: const [BoxShadow(color: Color(0x33111311), blurRadius: 16)],
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  if (_message != null)
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(_message!, style: TextStyle(color: c.muted, fontSize: 14)),
                    ),
                  for (final r in _results)
                    ListTile(
                      dense: true,
                      leading: const Icon(Symbols.location_on, size: 20),
                      title: Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: r.area.isEmpty ? null : Text(r.area, maxLines: 1, overflow: TextOverflow.ellipsis),
                      onTap: () {
                        setState(() => _results = const []);
                        widget.onPick(r);
                      },
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
