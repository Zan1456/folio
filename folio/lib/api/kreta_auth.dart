import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:folio_kreta_api/client/api.dart';

/// Builds the KRÉTA OAuth authorize URL and keeps the PKCE verifier for the
/// token exchange that follows.
///
/// The official app makes a fresh, random PKCE verifier, code challenge and
/// nonce for every login, and so does this. Nothing here carries the app's
/// name, so the request looks like any other client's.
class KretaAuth {
  KretaAuth._();

  static const redirectUri =
      'https://mobil.e-kreta.hu/ellenorzo-student/prod/oauthredirect';

  // URL-encoded with %20, the way the authorize endpoint is called
  static const _scope =
      'openid%20email%20offline_access%20kreta-ellenorzo-webapi.public'
      '%20kreta-eugyintezes-webapi.public%20kreta-fileservice-webapi.public'
      '%20kreta-mobile-global-webapi.public%20kreta-dkt-webapi.public'
      '%20kreta-ier-webapi.public';

  static final Random _random = Random.secure();
  static String _verifier = '';

  /// The PKCE verifier that matches the most recently built authorize URL.
  /// Empty only if [buildAuthUrl] was never called, which the login flow
  /// always does first.
  static String get verifier => _verifier;

  /// A fresh authorize URL. Stores the matching PKCE verifier in [verifier],
  /// so [newLoginAPI]'s token exchange can send it.
  static String buildAuthUrl() {
    _verifier = _randomToken();
    final challenge = base64Url
        .encode(sha256.convert(ascii.encode(_verifier)).bytes)
        .replaceAll('=', '');
    final nonce = _randomToken();
    return 'https://idp.e-kreta.hu/connect/authorize?prompt=login'
        '&nonce=$nonce'
        '&response_type=code'
        '&code_challenge_method=S256'
        '&scope=$_scope'
        '&code_challenge=$challenge'
        '&redirect_uri=$redirectUri'
        '&client_id=${KretaAPI.clientId}'
        '&state=$nonce';
  }

  /// 32 random bytes as base64url without padding (43 chars), the same shape
  /// as the nonce and verifier the official app sends.
  static String _randomToken() {
    final bytes = List<int>.generate(32, (_) => _random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }
}
