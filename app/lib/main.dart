import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'map_screen.dart';

void main() {
  runApp(GreenBusApp(api: HttpGreenBusApi()));
}

class GreenBusApp extends StatelessWidget {
  const GreenBusApp({super.key, required this.api, this.showTiles = true});

  final GreenBusApi api;
  final bool showTiles;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GreenBus',
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4CAF50))),
      home: MapScreen(api: api, showTiles: showTiles),
    );
  }
}
