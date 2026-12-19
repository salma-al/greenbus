import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'auth.dart';
import 'logo.dart';
import 'onboarding.dart';
import 'prefs.dart';
import 'theme.dart';
import 'widgets.dart';

String signedInLabel(String? how) => switch (how) {
  'google' => 'Google',
  'facebook' => 'Facebook',
  'email' => 'Email',
  _ => 'Guest',
};

/// Settings > Account. A guest sees "Everything stays on this phone" and Create account;
/// a signed-in rider sees how they signed in and Sign out. With no name, the logo is the avatar.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AccountScreen()));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Live(
          builder: (context, prefs, feed) {
            final c = context.gb;
            final guest = prefs.signedInWith == null || prefs.signedInWith == 'guest';
            final named = prefs.name.isNotEmpty;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 34),
              children: [
                Row(
                  children: [
                    SquareButton(
                      icon: Symbols.arrow_back,
                      label: 'Back to Settings',
                      background: c.fill,
                      color: c.text,
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 12),
                    Semantics(
                      header: true,
                      child: const Text('Account', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w500, letterSpacing: -1)),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Center(child: ProfileAvatar(name: prefs.name, size: 84)),
                const SizedBox(height: 10),
                Center(
                  child: Text(named ? prefs.name : (guest ? 'Guest' : 'Signed in'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: 4),
                Center(
                  child: Text(
                    guest ? 'Everything stays on this phone' : 'Signed in with ${signedInLabel(prefs.signedInWith)}',
                    style: TextStyle(fontSize: 14, color: c.muted),
                  ),
                ),
                const SizedBox(height: 18),
                _Card(
                  children: [
                    _Row(
                      icon: Symbols.badge,
                      title: 'Name',
                      sub: guest ? 'Optional, shown in the Home greeting' : 'Shown in the Home greeting',
                      value: named ? prefs.name : (guest ? 'Add' : null),
                      onTap: () => _editName(context, prefs),
                    ),
                    if (!guest)
                      _Row(
                        icon: Symbols.lock,
                        title: 'Signed in with',
                        sub: 'Google, Facebook or an email link',
                        value: signedInLabel(prefs.signedInWith),
                        onTap: () => WelcomeScreen.options(context),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 50,
                  child: FilledButton(
                    onPressed: guest
                        ? () => WelcomeScreen.options(context)
                        : () {
                            AppScope.of(context).auth.signOut();
                            prefs.signOut();
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: guest ? GB.ink : c.fill,
                      foregroundColor: guest ? Colors.white : c.text,
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    child: Text(guest ? 'Create account' : 'Sign out'),
                  ),
                ),
                const SizedBox(height: 14),
                Center(
                  child: TextButton(
                    onPressed: () => _confirmDelete(context, prefs),
                    child: Text(
                      guest ? 'Delete my data' : 'Delete my account and data',
                      style: const TextStyle(color: Color(0xFFB3261E), fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                if (!named) ...[
                  const SizedBox(height: 10),
                  const NoteBox(title: 'No name yet', text: 'With no name set, the logo shows instead of your initial, here and in the Home profile circle.'),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _editName(BuildContext context, Prefs prefs) {
    final field = TextEditingController(text: prefs.name);
    return showGbSheet(
      context,
      title: 'Your name',
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: field,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              hintText: 'Shown in the Home greeting',
              filled: true,
              fillColor: sheet.gb.fill,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(GB.radius), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            label: 'Save',
            onTap: () {
              prefs.setName(field.text);
              Navigator.of(sheet).pop();
            },
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, Prefs prefs) {
    return showGbSheet(
      context,
      title: 'Delete my data?',
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'This removes your name, stops, alerts and settings from this phone. It can\'t be undone.',
            style: TextStyle(fontSize: 15, color: sheet.gb.muted),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'Delete everything',
            onTap: () async {
              Navigator.of(sheet).pop();
              final auth = AppScope.of(context).auth;
              var accountGone = true;
              try {
                accountGone = await auth.deleteAccount();
              } on AuthProblem {
                accountGone = false;
              }
              await auth.signOut();
              await prefs.deleteAllData();
              if (!accountGone && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Your data on this phone is deleted. To delete your sign-in account too, sign in again and repeat Delete my data.'),
                  ),
                );
              }
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
          const SizedBox(height: 8),
          PrimaryButton(label: 'Keep my data', secondary: true, onTap: () => Navigator.of(sheet).pop()),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
    decoration: BoxDecoration(color: context.gb.fill, borderRadius: BorderRadius.circular(GB.radius)),
    child: Column(children: children),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, required this.sub, required this.onTap, this.value});
  final IconData icon;
  final String title;
  final String sub;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: c.page, shape: BoxShape.circle),
              child: Icon(icon, size: 17, color: c.text),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                  Text(
                    sub,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: c.muted),
                  ),
                ],
              ),
            ),
            if (value != null)
              Text(
                value!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.muted),
              ),
            const SizedBox(width: 4),
            Icon(Symbols.chevron_right, size: 18, color: c.muted),
          ],
        ),
      ),
    );
  }
}
