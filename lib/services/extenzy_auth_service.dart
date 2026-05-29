import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:web/web.dart' as web;

// TODO(extenzy): after registering the app via:
//   curl -X POST https://extenzyhq.com/api/apps/dev/apps \
//     -H "X-Dev-Key: $EXTENZY_DEV_KEY" \
//     -H "Content-Type: application/json" \
//     -d '{
//       "slug": "task-flow",
//       "name": "TaskFlow",
//       "platform": ["macos","web"],
//       "customRedirectSchemes": ["taskflow://","http://localhost:51932/"]
//     }'
// replace this slug with the exact one Extenzy returns.
const String kExtenzyAppSlug = 'task-flow';

const String _kExtenzyAuthBase = 'https://extenzyhq.com';
const String _kAuthEndpoint = '$_kExtenzyAuthBase/apps/auth';
const String _kExchangeEndpoint = '$_kExtenzyAuthBase/api/apps/auth/exchange';
const String _kMeEndpoint = '$_kExtenzyAuthBase/api/apps/me';

const _kAccessTokenKey = 'extenzy.access_token';
const _kRefreshTokenKey = 'extenzy.refresh_token';
const _kAccessExpiresKey = 'extenzy.access_expires_at';
const _kUserJsonKey = 'extenzy.user_json';
const _kVerifierKey = 'extenzy.pending_verifier';
const _kStateKey = 'extenzy.pending_state';

class ExtenzyUser {
  final String id;
  final String? email;
  final String? name;
  final String tier;
  final Map<String, dynamic> raw;

  const ExtenzyUser({
    required this.id,
    required this.email,
    required this.name,
    required this.tier,
    required this.raw,
  });

  factory ExtenzyUser.fromJson(Map<String, dynamic> json) {
    return ExtenzyUser(
      id: (json['id'] ?? json['user_id'] ?? '').toString(),
      email: json['email'] as String?,
      name: (json['name'] ?? json['display_name']) as String?,
      tier: (json['tier'] as String?) ?? 'free',
      raw: json,
    );
  }

  Map<String, dynamic> toJson() => raw;
}

class ExtenzyAuthException implements Exception {
  final String message;
  const ExtenzyAuthException(this.message);
  @override
  String toString() => 'ExtenzyAuthException: $message';
}

class ExtenzyAuthService extends ChangeNotifier {
  ExtenzyAuthService._();
  static final ExtenzyAuthService instance = ExtenzyAuthService._();

  ExtenzyUser? _user;
  String? _accessToken;
  String? _refreshToken;
  DateTime? _accessExpiresAt;
  bool _initialized = false;

  ExtenzyUser? get user => _user;
  bool get isAuthenticated => _user != null && _accessToken != null;
  bool get isInitialized => _initialized;

  /// Loads any previously stored session and, if the page was just redirected
  /// back from Extenzy with `?code=...&state=...`, completes the PKCE exchange.
  Future<void> initialize() async {
    if (_initialized) return;
    final prefs = await SharedPreferences.getInstance();
    _accessToken = prefs.getString(_kAccessTokenKey);
    _refreshToken = prefs.getString(_kRefreshTokenKey);
    final expIso = prefs.getString(_kAccessExpiresKey);
    if (expIso != null) {
      _accessExpiresAt = DateTime.tryParse(expIso);
    }
    final userJson = prefs.getString(_kUserJsonKey);
    if (userJson != null) {
      try {
        _user = ExtenzyUser.fromJson(
          jsonDecode(userJson) as Map<String, dynamic>,
        );
      } catch (e) {
        debugPrint('ExtenzyAuth: failed to decode stored user: $e');
      }
    }

    if (kIsWeb) {
      await _maybeCompleteWebRedirect(prefs);
    }

    _initialized = true;
    notifyListeners();
  }

  Future<void> _maybeCompleteWebRedirect(SharedPreferences prefs) async {
    final qp = Uri.base.queryParameters;
    final code = qp['code'];
    final state = qp['state'];
    if (code == null || state == null) return;

    final pendingState = prefs.getString(_kStateKey);
    final pendingVerifier = prefs.getString(_kVerifierKey);
    await prefs.remove(_kStateKey);
    await prefs.remove(_kVerifierKey);
    _stripAuthQueryFromUrl();

    if (pendingState == null || pendingVerifier == null) {
      debugPrint('ExtenzyAuth: redirect arrived without pending PKCE state');
      return;
    }
    if (pendingState != state) {
      debugPrint('ExtenzyAuth: state mismatch — possible CSRF attempt');
      return;
    }
    try {
      await _exchangeCode(code: code, verifier: pendingVerifier);
      await _fetchAndStoreUser();
    } catch (e) {
      debugPrint('ExtenzyAuth: token exchange failed: $e');
    }
  }

  /// Kicks off the PKCE flow. On web this is a full-page redirect; on desktop
  /// it would open the system browser (TODO: hook flutter_web_auth_2 there).
  Future<void> signIn() async {
    final verifier = _generateCodeVerifier();
    final challenge = _codeChallenge(verifier);
    final state = _generateState();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kVerifierKey, verifier);
    await prefs.setString(_kStateKey, state);

    final redirect = _redirectUri();
    final authUri = Uri.parse(_kAuthEndpoint).replace(queryParameters: {
      'app': kExtenzyAppSlug,
      'state': state,
      'code_challenge': challenge,
      'redirect': redirect,
    });

    if (kIsWeb) {
      // Same-tab redirect so the browser navigates to Extenzy and back.
      web.window.location.assign(authUri.toString());
      return;
    }
    // Desktop/mobile fallback: opens system browser; the callback handling for
    // the taskflow:// scheme isn't wired here yet.
    final ok = await launchUrl(authUri, mode: LaunchMode.externalApplication);
    if (!ok) {
      throw const ExtenzyAuthException('Could not open the system browser.');
    }
  }

  Future<void> signOut() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kAccessTokenKey);
    await prefs.remove(_kRefreshTokenKey);
    await prefs.remove(_kAccessExpiresKey);
    await prefs.remove(_kUserJsonKey);
    _user = null;
    _accessToken = null;
    _refreshToken = null;
    _accessExpiresAt = null;
    notifyListeners();
  }

  Future<void> _exchangeCode({
    required String code,
    required String verifier,
  }) async {
    final res = await http.post(
      Uri.parse(_kExchangeEndpoint),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'code': code,
        'code_verifier': verifier,
        'app': kExtenzyAppSlug,
      }),
    );
    if (res.statusCode != 200) {
      throw ExtenzyAuthException(
        'exchange failed (${res.statusCode}): ${res.body}',
      );
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final access = data['access_token'] as String?;
    final refresh = data['refresh_token'] as String?;
    final expiresIn = (data['expires_in'] as num?)?.toInt() ?? 3600;
    if (access == null) {
      throw const ExtenzyAuthException('exchange response missing access_token');
    }
    _accessToken = access;
    _refreshToken = refresh;
    _accessExpiresAt = DateTime.now().add(Duration(seconds: expiresIn));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kAccessTokenKey, access);
    if (refresh != null) await prefs.setString(_kRefreshTokenKey, refresh);
    await prefs.setString(
      _kAccessExpiresKey,
      _accessExpiresAt!.toIso8601String(),
    );
  }

  Future<void> _fetchAndStoreUser() async {
    final token = _accessToken;
    if (token == null) return;
    final res = await http.get(
      Uri.parse(_kMeEndpoint),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode != 200) {
      throw ExtenzyAuthException(
        '/me failed (${res.statusCode}): ${res.body}',
      );
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final user = ExtenzyUser.fromJson(data);
    _user = user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kUserJsonKey, jsonEncode(data));
    notifyListeners();
  }

  String _redirectUri() {
    if (kIsWeb) {
      final origin = Uri.base.replace(path: '/', query: '', fragment: '');
      return origin.toString();
    }
    return 'taskflow://auth/callback';
  }

  String _generateCodeVerifier() {
    final rand = Random.secure();
    final bytes = List<int>.generate(64, (_) => rand.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  String _codeChallenge(String verifier) {
    final digest = sha256.convert(utf8.encode(verifier));
    return base64UrlEncode(digest.bytes).replaceAll('=', '');
  }

  String _generateState() {
    final rand = Random.secure();
    final bytes = List<int>.generate(16, (_) => rand.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  void _stripAuthQueryFromUrl() {
    if (!kIsWeb) return;
    try {
      web.window.history.replaceState(null, '', '/');
    } catch (e) {
      debugPrint('ExtenzyAuth: could not clean URL: $e');
    }
  }
}
