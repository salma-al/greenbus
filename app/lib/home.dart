import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import 'alerts.dart';
import 'feed.dart';
import 'geo.dart';
import 'live_map.dart';
import 'my_trips.dart';
import 'prefs.dart';
import 'ride_home.dart';
import 'theme.dart';
import 'widgets.dart';

String greeting(DateTime now) {
  final h = now.hour;
  if (h >= 5 && h < 12) return 'Good morning';
  if (h >= 12 && h < 17) return 'Good afternoon';
  return 'Good evening';
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onOpenTab});
  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context) {
    return Live(
      builder: (context, prefs, feed) {
        final c = context.gb;
        final model = feed.routeFor(prefs.line);
        final now = DateTime.now();
        // An alert that's running now decides which pickup we follow; otherwise the current trip does.
        final active = prefs.alerts.where((a) => alertActiveNow(a, now) && a.pickupIndex < prefs.pickups.length).firstOrNull;
        final pickup = active != null ? prefs.pickups[active.pickupIndex] : prefs.pickup;
        final direction = active != null ? dirOf(pickup) : dirNamed(prefs.tripDirection(now));
        final etas = (model != null && pickup != null) ? model.etasTo(pickup.point, direction, feed.buses) : <Eta>[];
        final finish = rideHomeFinish(prefs);

        void openTrips() => MyTripsScreen.open(
          context,
          onOpenMap: () {
            Navigator.of(context).popUntil((r) => r.isFirst);
            onOpenTab(1);
          },
        );
        final onAlerts = prefs.alerts.where((a) => a.on).toList();

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 14, 16, 14),
              sliver: SliverList.list(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            prefs.name.isEmpty ? greeting(DateTime.now()) : '${greeting(DateTime.now())},\n${prefs.name}',
                            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w400, height: 1.05, letterSpacing: -1),
                          ),
                        ),
                      ),
                      SquareButton(icon: Icons.notifications_none, label: 'Alerts', onTap: () => onOpenTab(2)),
                      const SizedBox(width: 8),
                      Semantics(
                        button: true,
                        label: 'Settings',
                        child: GestureDetector(
                          onTap: () => onOpenTab(3),
                          child: CircleAvatar(
                            radius: 24,
                            backgroundColor: GB.accent,
                            child: prefs.name.isEmpty
                                ? const Icon(Icons.person_outline, color: GB.ink)
                                : Text(
                                    prefs.name.characters.first.toUpperCase(),
                                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: GB.ink),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _LinePill(
                    line: prefs.line,
                    destination: model?.destination(direction) ?? (direction == Direction.go ? 'Nasr City' : 'October'),
                    pickup: pickup?.label,
                    onTap: openTrips,
                  ),
                  const SizedBox(height: 12),
                  _MiniMap(model: model, feed: feed, pickup: pickup?.point, direction: direction, onOpen: () => onOpenTab(1)),
                  const SizedBox(height: 12),
                  _NextBusCard(
                    etas: etas,
                    model: model,
                    pickupSet: pickup != null,
                    direction: direction,
                    freshness: feed.freshness,
                    walkMinutes: prefs.walkMinutes,
                    onTap: () => onOpenTab(1),
                  ),
                ],
              ),
            ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: NotchedSheet(
                color: c.fill,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 130),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Semantics(
                                header: true,
                                child: const Text('Today', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                              ),
                            ),
                            OutlinePill(label: 'All alerts', onTap: () => onOpenTab(2)),
                          ],
                        ),
                      ),
                      if (prefs.rideHomeOn)
                        _TodayCard(
                          icon: Icons.home_outlined,
                          title: 'Ride home',
                          sub: 'Best bus after work',
                          trailing: ApproxText(finish == null ? 'Set' : '≈${clock(finish)}', style: num(19)),
                          trailingSub: '${workdayLabel(prefs.workdayMinutes)} day',
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RideHomeScreen())),
                        )
                      else
                        _EmptyCard(
                          icon: Icons.home_outlined,
                          title: 'Ride home',
                          sub: 'Optional. Get the best bus home after your work day.',
                          action: 'Set up',
                          onTap: () {
                            prefs.setRideHome(true);
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RideHomeScreen()));
                          },
                        ),
                      for (final a in onAlerts.take(3)) ...[
                        const SizedBox(height: 10),
                        _TodayCard(
                          icon: a.kind == 'zone' ? Icons.radar : Icons.schedule,
                          title: alertTitle(a, prefs),
                          sub: 'Alert, ${a.kind == 'zone' ? '${a.value} m zone' : daysLabel(a.days)}',
                          trailing: alertActiveNow(a, now)
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).brightness == Brightness.dark ? GB.accent : GB.greenText,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text('Watching', style: num(14, color: c.text)),
                                  ],
                                )
                              : Text(a.on ? hhmm(a.from) : 'Off', style: num(19)),
                          trailingSub: alertActiveNow(a, now) ? 'until ${hhmm(a.to)}' : nextWhen(a, now),
                          onTap: () => onOpenTab(2),
                        ),
                      ],
                      if (onAlerts.isEmpty) ...[
                        const SizedBox(height: 10),
                        _EmptyCard(
                          icon: Icons.notifications_none,
                          title: prefs.alerts.isEmpty ? 'No alerts yet' : 'No alerts on',
                          sub: prefs.alerts.isEmpty ? 'Get told when your bus is close.' : 'Turn one on in Alerts.',
                          action: prefs.alerts.isEmpty ? 'Add' : 'Open',
                          onTap: () {
                            onOpenTab(2);
                            if (prefs.alerts.isEmpty && prefs.pickups.isNotEmpty) showNewAlert(context, prefs);
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// "next", "tomorrow" or a weekday name: when a switched-on alert starts again.
String nextWhen(SavedAlert a, DateTime now) {
  final s = alertState(a, now);
  if (s.startsWith('Next tomorrow')) return 'tomorrow';
  final parts = s.split(' ');
  if (parts.length == 3) return parts[1]; // "Next Sun 7:00"
  return 'next';
}

/// The line and trip under the greeting. Opens My trips to change them.
class _LinePill extends StatelessWidget {
  const _LinePill({required this.line, required this.destination, required this.pickup, required this.onTap});
  final String line;
  final String destination;
  final String? pickup;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final setUp = pickup != null;
    return Semantics(
      button: true,
      label: setUp ? 'Your trip: $line to $destination from $pickup. Change in My trips' : 'Pick your line and pickup',
      excludeSemantics: true,
      child: Material(
        color: c.fill,
        borderRadius: BorderRadius.circular(GB.pill),
        child: InkWell(
          borderRadius: BorderRadius.circular(GB.pill),
          onTap: onTap,
          child: SizedBox(
            height: 52,
            child: Row(
              children: [
                const SizedBox(width: 8),
                Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: setUp ? c.block : GB.accent, borderRadius: BorderRadius.circular(GB.pill)),
                  child: Text(
                    line,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: setUp ? GB.accent : GB.ink),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: setUp
                      ? Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: 'To $destination',
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              TextSpan(
                                text: ' · from $pickup',
                                style: TextStyle(color: c.muted),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Pick your line and pickup',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                            ),
                            Text(
                              'So times count to where you wait',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13, color: c.muted),
                            ),
                          ],
                        ),
                ),
                if (setUp) Text('Change', style: TextStyle(fontSize: 13, color: c.muted)),
                Icon(Icons.chevron_right, size: 18, color: c.muted),
                const SizedBox(width: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.icon, required this.title, required this.sub, required this.trailing, required this.trailingSub, required this.onTap});
  final IconData icon;
  final String title;
  final String sub;
  final Widget trailing;
  final String trailingSub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: dark ? c.blockInner : Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: SizedBox(
          height: 76,
          child: Row(
            children: [
              const SizedBox(width: 12),
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(color: dark ? const Color(0xFF333731) : GB.grey, shape: BoxShape.circle),
                child: Icon(icon, size: 22, color: c.text),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: c.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  trailing,
                  Text(trailingSub, style: TextStyle(fontSize: 12, color: c.muted)),
                ],
              ),
              const SizedBox(width: 16),
            ],
          ),
        ),
      ),
    );
  }
}

/// A dashed card for something optional that isn't set up yet.
class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.icon, required this.title, required this.sub, required this.action, required this.onTap});
  final IconData icon;
  final String title;
  final String sub;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return CustomPaint(
      painter: DashedBorderPainter(color: dark ? GB.inkLine : const Color(0xFFC4C8BE), radius: 10),
      child: SizedBox(
        height: 76,
        child: Row(
          children: [
            const SizedBox(width: 12),
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(color: dark ? c.blockInner : Colors.white, shape: BoxShape.circle),
              child: Icon(icon, size: 22, color: c.text),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    sub,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, height: 1.3, color: c.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 38,
              child: FilledButton(
                onPressed: onTap,
                style: FilledButton.styleFrom(
                  backgroundColor: dark ? GB.accent : GB.ink,
                  foregroundColor: dark ? GB.ink : Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: const StadiumBorder(),
                ),
                child: Text(action, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(width: 12),
          ],
        ),
      ),
    );
  }
}

class _MiniMap extends StatelessWidget {
  const _MiniMap({required this.model, required this.feed, required this.pickup, required this.direction, required this.onOpen});
  final RouteModel? model;
  final Feed feed;
  final LatLng? pickup;
  final Direction direction;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final m = model;
    return Semantics(
      button: true,
      label: 'Open the live map',
      child: GestureDetector(
        onTap: onOpen,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(GB.radius),
          child: SizedBox(
            height: 220,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(
                    color: GB.ink,
                    child: m == null
                        ? const SizedBox()
                        : IgnorePointer(
                            child: FlutterMap(
                              key: ValueKey('${m.route.id}-${pickup?.latitude}'),
                              options: MapOptions(
                                initialCameraFit: pickup != null
                                    ? CameraFit.coordinates(
                                        coordinates: [
                                          pickup!,
                                          ...m
                                              .line(direction)
                                              .slice((m.line(direction).project(pickup!)?.along ?? 0) - 4000, m.line(direction).project(pickup!)?.along ?? 0),
                                        ],
                                        padding: const EdgeInsets.all(36),
                                      )
                                    : CameraFit.coordinates(coordinates: m.go.points, padding: const EdgeInsets.all(24)),
                                interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                                backgroundColor: GB.ink,
                              ),
                              children: routeLayers(model: m, direction: direction, buses: feed.buses, dark: true, pickup: pickup, labels: false),
                            ),
                          ),
                  ),
                ),
                const Positioned(left: 14, top: 14, child: FreshnessPill(onDark: true, long: false)),
                Positioned(
                  right: 14,
                  bottom: 14,
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(GB.pill)),
                    child: const Text(
                      'Open map',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: GB.ink),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NextBusCard extends StatelessWidget {
  const _NextBusCard({
    required this.etas,
    required this.model,
    required this.pickupSet,
    required this.direction,
    required this.freshness,
    required this.walkMinutes,
    required this.onTap,
  });
  final List<Eta> etas;
  final RouteModel? model;
  final bool pickupSet;
  final Direction direction;
  final Freshness freshness;
  final int walkMinutes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String title;
    final String sub;
    if (!pickupSet) {
      title = 'Set your pickup';
      sub = 'Press and hold on the Live map where you wait';
    } else if (etas.isNotEmpty) {
      final eta = etas.first;
      final leave = eta.minutes - walkMinutes;
      title = 'Next bus in ≈${eta.minutes} min';
      if (leave > 0) {
        sub = 'Leave in $leave min ($walkMinutes min walk)';
      } else if (leave == 0) {
        sub = 'Leave now ($walkMinutes min walk)';
      } else if (etas.length > 1) {
        sub = 'Too close to catch. Next in ≈${etas[1].minutes} min';
      } else {
        sub = 'Hurry, it\'s close · to ${model?.destination(direction) ?? ''}';
      }
    } else if (freshness == Freshness.offHours) {
      title = 'No buses right now';
      sub = 'Buses start running ≈5:00';
    } else {
      title = 'No bus on its way yet';
      sub = 'To ${model?.destination(direction) ?? 'your pickup'}. We\'ll show it the moment one is';
    }
    return Semantics(
      button: true,
      label: '$title. $sub',
      child: ExcludeSemantics(
        child: Material(
          color: GB.accent,
          borderRadius: BorderRadius.circular(GB.radius),
          child: InkWell(
            borderRadius: BorderRadius.circular(GB.radius),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ApproxText(title, style: num(21, color: GB.ink)),
                        ApproxText(sub, style: const TextStyle(fontSize: 14, color: GB.onAccentMuted)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const CircleAvatar(
                    radius: 27,
                    backgroundColor: GB.ink,
                    child: Icon(Icons.arrow_forward, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
