import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../../firebase_options.dart';

/// The person closed the Google / Apple sheet: not an error, show nothing.
class SocialSignInCanceled implements Exception {
  const SocialSignInCanceled();
}

/// What the server needs after a Google / Apple sign-in: the Firebase ID
/// token (checked by POST /auth/social) and a name when the provider gave one.
typedef SocialSignIn = ({String idToken, String? name});

/// Sign in with Google (Android and iPhone) or Apple (iPhone only) through
/// Firebase Auth. The app's own session then comes from the server.
class SocialAuth {
  SocialAuth._();

  /// Apple is offered on the iPhone only.
  static bool get appleAvailable => Platform.isIOS;

  static bool _googleReady = false;

  /// The default app (the meetings use a second, named one).
  static bool get _hasDefaultApp =>
      Firebase.apps.any((a) => a.name == defaultFirebaseAppName);

  static Future<void> _firebase() async {
    if (!_hasDefaultApp) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
  }

  static Future<SocialSignIn> google() async {
    await _firebase();
    final g = GoogleSignIn.instance;
    if (!_googleReady) {
      // Android reads the web client id from google-services.json.
      await g.initialize(
        clientId: Platform.isIOS
            ? DefaultFirebaseOptions.ios.iosClientId
            : null,
      );
      _googleReady = true;
    }
    final GoogleSignInAccount account;
    try {
      account = await g.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        throw const SocialSignInCanceled();
      }
      rethrow;
    }
    final googleIdToken = account.authentication.idToken;
    final result = await FirebaseAuth.instance.signInWithCredential(
      GoogleAuthProvider.credential(idToken: googleIdToken),
    );
    return (
      idToken: await _idToken(result),
      name: result.user?.displayName ?? account.displayName,
    );
  }

  static Future<SocialSignIn> apple() async {
    await _firebase();
    final rawNonce = _nonce();
    final AuthorizationCredentialAppleID apple;
    try {
      apple = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: sha256.convert(utf8.encode(rawNonce)).toString(),
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) {
        throw const SocialSignInCanceled();
      }
      rethrow;
    }
    final appleIdToken = apple.identityToken;
    if (appleIdToken == null) throw StateError('Apple gave no identity token');
    final result = await FirebaseAuth.instance.signInWithCredential(
      AppleAuthProvider.credentialWithIDToken(
        appleIdToken,
        rawNonce,
        AppleFullPersonName(
          givenName: apple.givenName,
          familyName: apple.familyName,
        ),
      ),
    );
    // Apple sends the name only the first time; the server keeps it.
    final name = [apple.givenName, apple.familyName]
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .join(' ');
    return (
      idToken: await _idToken(result),
      name: name.isNotEmpty ? name : result.user?.displayName,
    );
  }

  /// Before «مسح الحساب»: an Apple sign-in is revoked (Apple asks apps to
  /// do that; it shows Apple's sheet once more), then the Firebase user is
  /// removed. Best-effort: never stops the account from being deleted.
  static Future<void> forgetAccount() async {
    try {
      await _firebase();
      final auth = FirebaseAuth.instance;
      final user = auth.currentUser;
      if (user == null) return;
      final apple = user.providerData.any((p) => p.providerId == 'apple.com');
      if (apple && Platform.isIOS) {
        try {
          final c = await SignInWithApple.getAppleIDCredential(
            scopes: const [],
          );
          await auth.revokeTokenWithAuthorizationCode(c.authorizationCode);
        } catch (e) {
          debugPrint('Apple revoke failed: $e');
        }
      }
      try {
        await user.delete();
      } catch (e) {
        debugPrint('Firebase user delete failed: $e');
      }
    } catch (_) {}
  }

  /// Leaves Firebase and Google too, so the next sign-in can pick another
  /// account. Errors are ignored (never signed in, offline…).
  static Future<void> signOut() async {
    try {
      if (!_hasDefaultApp) return;
      await FirebaseAuth.instance.signOut();
      if (_googleReady) await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }

  static Future<String> _idToken(UserCredential result) async {
    final token = await result.user?.getIdToken();
    if (token == null) throw StateError('Firebase gave no ID token');
    return token;
  }

  static String _nonce([int length = 32]) {
    const chars =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final r = Random.secure();
    return List.generate(length, (_) => chars[r.nextInt(chars.length)]).join();
  }
}
