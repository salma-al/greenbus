import 'package:material_ui/material_ui.dart';

import 'geo.dart';
import 'prefs.dart';
import 'ride_home.dart';
import 'theme.dart';
import 'widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Live(builder: (context, prefs, feed) {
      final c = context.gb;
      final model = feed.routeFor(prefs.line);
      String dest(String dir) => model == null ? (dir == 'go' ? 'Nasr City' : 'October') : model.destination(dir == 'go' ? Direction.go : Direction.back);

      return ListView(padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 14, 16, 120), children: [
        Semantics(header: true, child: const Text('Settings', style: TextStyle(fontSize: 40, fontWeight: FontWeight.w500, letterSpacing: -1.4))),
        const _Section('Appearance'),
        _Segments<ThemeMode>(
          values: const [ThemeMode.system, ThemeMode.light, ThemeMode.dark],
          labels: const ['System', 'Light', 'Dark'],
          selected: prefs.themeMode,
          onSelect: prefs.setThemeMode,
        ),
        const _Section('You'),
        TextFormField(
          initialValue: prefs.name,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: 'Your name, for the greeting',
            filled: true,
            fillColor: c.fill,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(GB.radius), borderSide: BorderSide.none),
          ),
          onChanged: prefs.setName,
        ),
        const _Section('Lock Screen'),
        _LockPreview(prefs: prefs),
        const SizedBox(height: 10),
        _Segments<String>(
          values: const ['match', 'light', 'dark'],
          labels: const ['Match app', 'Light', 'Dark'],
          selected: prefs.lockStyle,
          onSelect: prefs.setLockStyle,
        ),
        const SizedBox(height: 6),
        _Toggle(prefs, 'where', 'Where the bus is now', '"at Kasr El Aini"'),
        _Toggle(prefs, 'stopsLeft', 'Landmarks left', 'The bar under the time'),
        _Toggle(prefs, 'updated', 'Last updated', '"Live, 3 s"'),
        _Toggle(prefs, 'speed', 'Speed', '"31 km/h"'),
        _Toggle(prefs, 'autoStart', 'Start when an alert fires', 'Or only when you tap Follow'),
        Text('The Lock Screen bus works in the iPhone app, not the web page.', style: TextStyle(fontSize: 13, color: c.muted)),
        const _Section('My trips'),
        Text('Ride home and alerts use these, so set them to fit your day.', style: TextStyle(fontSize: 14, color: c.muted)),
        const SizedBox(height: 10),
        const _Label('Line'),
        _Segments<String>(values: const ['G1', 'G2'], labels: const ['G1', 'G2'], selected: prefs.line, onSelect: prefs.setLine),
        const _Label('Morning, before noon'),
        _Segments<String>(
          values: const ['go', 'back'],
          labels: ['To ${dest('go')}', 'To ${dest('back')}'],
          selected: prefs.morningDir,
          onSelect: prefs.setMorningDir,
        ),
        const _Label('Evening, after noon'),
        _Segments<String>(
          values: const ['go', 'back'],
          labels: ['To ${dest('go')}', 'To ${dest('back')}'],
          selected: prefs.eveningDir,
          onSelect: prefs.setEveningDir,
        ),
        const SizedBox(height: 12),
        _Stepper(
          label: 'Walk to pickup',
          value: '${prefs.walkMinutes} min',
          lessTip: 'Shorter walk',
          moreTip: 'Longer walk',
          onLess: () => prefs.setWalk(prefs.walkMinutes - 1),
          onMore: () => prefs.setWalk(prefs.walkMinutes + 1),
        ),
        const SizedBox(height: 8),
        _Stepper(
          label: 'Work day',
          value: workdayLabel(prefs.workdayMinutes),
          lessTip: 'Shorter work day',
          moreTip: 'Longer work day',
          onLess: () => prefs.setWorkday(prefs.workdayMinutes - 30),
          onMore: () => prefs.setWorkday(prefs.workdayMinutes + 30),
        ),
        const SizedBox(height: 8),
        if (prefs.pickups.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(GB.radius)),
            child: Text('No pickups yet. On the Live map, press and hold where you wait.', style: TextStyle(color: c.muted)),
          ),
        for (var i = 0; i < prefs.pickups.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: c.fill,
              borderRadius: BorderRadius.circular(GB.radius),
              child: ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(GB.radius)),
                onTap: () => prefs.setUsualPickup(i),
                leading: Icon(i == prefs.usualPickup ? Icons.radio_button_checked : Icons.radio_button_off, color: c.text),
                title: Text('Pickup ${prefs.pickups[i].label}', style: const TextStyle(fontWeight: FontWeight.w500)),
                subtitle: Text('${prefs.line} to ${dest(prefs.pickups[i].direction)}${i == prefs.usualPickup ? ' · usual' : ''}'),
                trailing: IconButton(tooltip: 'Delete pickup', icon: const Icon(Icons.delete_outline), onPressed: () => prefs.removePickup(i)),
              ),
            ),
          ),
        const _Section('How pickups work'),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(GB.radius)),
          child: const PickupGuideSteps(),
        ),
      ]);
    });
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(top: 10, bottom: 6), child: Text(text, style: TextStyle(fontSize: 14, color: context.gb.muted)));
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.label, required this.value, required this.lessTip, required this.moreTip, required this.onLess, required this.onMore});
  final String label;
  final String value;
  final String lessTip;
  final String moreTip;
  final VoidCallback onLess;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(18, 6, 8, 6),
        decoration: BoxDecoration(color: context.gb.fill, borderRadius: BorderRadius.circular(GB.radius)),
        child: Row(children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500))),
          IconButton(tooltip: lessTip, onPressed: onLess, icon: const Icon(Icons.remove_circle_outline)),
          SizedBox(width: 92, child: Text(value, textAlign: TextAlign.center, style: num(17))),
          IconButton(tooltip: moreTip, onPressed: onMore, icon: const Icon(Icons.add_circle_outline)),
        ]),
      );
}

class _Section extends StatelessWidget {
  const _Section(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 26, bottom: 10),
        child: Semantics(header: true, child: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600))),
      );
}

class _Segments<T> extends StatelessWidget {
  const _Segments({required this.values, required this.labels, required this.selected, required this.onSelect});
  final List<T> values;
  final List<String> labels;
  final T selected;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(GB.pill)),
      child: Row(children: [
        for (var i = 0; i < values.length; i++)
          Expanded(
            child: Semantics(
              selected: values[i] == selected,
              button: true,
              child: Material(
                color: values[i] == selected ? GB.ink : Colors.transparent,
                borderRadius: BorderRadius.circular(GB.pill),
                child: InkWell(
                  borderRadius: BorderRadius.circular(GB.pill),
                  onTap: () => onSelect(values[i]),
                  child: SizedBox(
                    height: 44,
                    child: Center(
                      child: Text(labels[i],
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: values[i] == selected ? GB.lime : c.text)),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle(this.prefs, this.keyName, this.title, this.subtitle);
  final Prefs prefs;
  final String keyName;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(title, style: const TextStyle(fontSize: 16)),
        subtitle: Text(subtitle, style: TextStyle(color: context.gb.muted)),
        value: prefs.lockItems[keyName] ?? false,
        activeTrackColor: GB.lime,
        onChanged: (v) => prefs.setLockItem(keyName, v),
      );
}

class _LockPreview extends StatelessWidget {
  const _LockPreview({required this.prefs});
  final Prefs prefs;

  @override
  Widget build(BuildContext context) {
    final appDark = Theme.of(context).brightness == Brightness.dark;
    final dark = prefs.lockStyle == 'dark' || (prefs.lockStyle == 'match' && appDark);
    final bg = dark ? GB.ink : Colors.white;
    final fg = dark ? Colors.white : GB.ink;
    final muted = dark ? GB.mutedOnInk : GB.muted;
    final items = prefs.lockItems;
    return Semantics(
      label: 'Lock Screen preview',
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(GB.radius), border: Border.all(color: context.gb.fill, width: 2)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('${prefs.line} to Nasr City', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: fg))),
            if (items['updated'] == true) Text('Live, 3 s', style: num(13, weight: FontWeight.w500, color: muted)),
          ]),
          const SizedBox(height: 6),
          Text.rich(TextSpan(children: [
            TextSpan(text: '≈4 min', style: num(28, color: dark ? GB.lime : fg)),
            if (items['where'] == true) TextSpan(text: '  at Kasr El Aini', style: TextStyle(fontSize: 15, color: muted)),
            if (items['speed'] == true) TextSpan(text: ' · 31 km/h', style: num(15, weight: FontWeight.w400, color: muted)),
          ])),
          if (items['stopsLeft'] == true) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(GB.pill),
              child: LinearProgressIndicator(value: 0.7, minHeight: 6, color: GB.lime, backgroundColor: dark ? GB.inkInner : GB.grey),
            ),
          ],
        ]),
      ),
    );
  }
}
