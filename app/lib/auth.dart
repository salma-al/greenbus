import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';

/// Who signed in: only how, and the display name if the provider gave one. The email is never stored.
class SignedIn {
  const SignedIn({required this.how, this.name});
  final String how; // 'google' | 'email'
  final String? name;
}

/// Why a sign-in did not complete, in words for the rider.
class AuthProblem implements Exception {
  const AuthProblem(this.message);
  final String message;
}

/// Sign-in. The app talks to this, never to Firebase directly, so tests and phones without Firebase use [NoAuth].
abstract class AuthService {
  /// Opens Google's sign-in. Returns null if the rider closed it.
  Future<SignedIn?> google();

  /// Sends a sign-in link to [email]. The rider finishes by opening it in this same browser.
  Future<void> sendEmailLink(String email);

  /// Called at start: if the page was opened from a sign-in link, finishes signing in.
  Future<SignedIn?> completeEmailLink();

  Future<void> signOut();

  /// Deletes the sign-in account itself (not only this phone's data). Returns false if it needs a fresh sign-in first.
  Future<bool> deleteAccount();
}

/// Sign-in is not available (tests, or a build without Firebase).
class NoAuth implements AuthService {
  const NoAuth();
  @override
  Future<SignedIn?> google() async => throw const AuthProblem('Sign-in isn\'t switched on in this version yet.');
  @override
  Future<void> sendEmailLink(String email) async => throw const AuthProblem('Sign-in isn\'t switched on in this version yet.');
  @override
  Future<SignedIn?> completeEmailLink() async => null;
  @override
  Future<void> signOut() async {}
  @override
  Future<bool> deleteAccount() async => true;
}

/// Firebase Authentication (web). Google needs "Google" enabled under Authentication > Sign-in method;
/// email links need "Email link" enabled, and this site's address under Authorized domains.
class FirebaseAuthService implements AuthService {
  FirebaseAuthService._();

  static Future<AuthService> create() async {
    if (!kIsWeb) return const NoAuth(); // phones get their own Firebase config with the native app
    try {
      await Firebase.initializeApp(options: firebaseWebOptions);
      return FirebaseAuthService._();
    } catch (_) {
      return const NoAuth();
    }
  }

  final _auth = FirebaseAuth.instance;
  static const _pendingKey = 'pendingEmailLinkAddress';

  String _explain(FirebaseAuthException e) => switch (e.code) {
    'operation-not-allowed' => 'That sign-in method isn\'t switched on yet.',
    'unauthorized-domain' || 'auth/unauthorized-domain' => 'This address isn\'t allowed for sign-in yet.',
    'invalid-email' => 'That email address doesn\'t look right.',
    'network-request-failed' => 'No connection. Try again.',
    'popup-blocked' => 'Your browser blocked the sign-in window. Allow pop-ups for this site and try again.',
    _ => 'Sign-in didn\'t work (${e.code}).',
  };

  @override
  Future<SignedIn?> google() async {
    try {
      final cred = await _auth.signInWithPopup(GoogleAuthProvider());
      return SignedIn(how: 'google', name: cred.user?.displayName);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'popup-closed-by-user' || e.code == 'cancelled-popup-request') return null;
      throw AuthProblem(_explain(e));
    }
  }

  @override
  Future<void> sendEmailLink(String email) async {
    try {
      await _auth.sendSignInLinkToEmail(
        email: email.trim(),
        actionCodeSettings: ActionCodeSettings(url: Uri.base.origin, handleCodeInApp: true),
      );
      final sp = await SharedPreferences.getInstance();
      await sp.setString(_pendingKey, email.trim()); // only to finish the sign-in; removed afterwards
    } on FirebaseAuthException catch (e) {
      throw AuthProblem(_explain(e));
    }
  }

  @override
  Future<SignedIn?> completeEmailLink() async {
    final link = Uri.base.toString();
    if (!_auth.isSignInWithEmailLink(link)) return null;
    final sp = await SharedPreferences.getInstance();
    final email = sp.getString(_pendingKey);
    if (email == null) throw const AuthProblem('Open the sign-in link in the same browser where you asked for it.');
    try {
      final cred = await _auth.signInWithEmailLink(email: email, emailLink: link);
      await sp.remove(_pendingKey);
      return SignedIn(how: 'email', name: cred.user?.displayName);
    } on FirebaseAuthException catch (e) {
      throw AuthProblem(e.code == 'invalid-action-code' ? 'That sign-in link was already used or has expired. Ask for a new one.' : _explain(e));
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<bool> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) return true;
    try {
      await user.delete();
      return true;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') return false;
      throw AuthProblem(_explain(e));
    }
  }
}
