import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import 'token_storage.dart';

const adminTokenLedgerRoute = '/admin/historique-jetons';

class AuthState extends ChangeNotifier {
  String? _token;
  Map<String, dynamic>? _user;
  Map<String, dynamic>? _subscription;
  int _rewardPoints = 0;
  bool _initialized = false;
  bool _shouldShowMobileOnboarding = false;
  bool _skipMobileOnboardingThisSession = false;

  static const _onboardingProfileDraftKey = 'mobile_onboarding_profile_draft';

  String? get token => _token;
  Map<String, dynamic>? get user => _user;
  Map<String, dynamic>? get subscription => _subscription;
  bool get isLoggedIn => _user != null && _token != null;
  bool get isOwner => _user?['role'] == 'admin';
  bool can(String permission) =>
      isOwner ||
      (_user?['permissions'] is List &&
          (_user!['permissions'] as List).contains(permission));
  bool get isAdmin =>
      isOwner ||
      (_user?['permissions'] is List &&
          (_user!['permissions'] as List).isNotEmpty);
  bool get canCancelReservations =>
      isOwner || _user?['can_cancel_reservations'] == true;
  static const adminRoutes = {
    '/admin': 'dashboard',
    '/admin/reservations': 'reservations',
    '/admin/reserver': 'reservations',
    '/admin/paiement': 'payments',
    adminTokenLedgerRoute: 'clients',
    '/admin/utilisateurs': 'clients',
    '/admin/abonnements': 'subscriptions',
    '/admin/produits': 'shop',
    '/admin/offres': 'offers',
    '/admin/finances': 'finances',
    '/admin/buvette': 'buvette',
    '/admin/coachs': 'coaches',
    '/admin/actualites': 'news',
    '/admin/tournois': 'tournaments',
    '/admin/reglages': 'settings',
    '/admin/roles': 'roles',
  };
  bool canRoute(String route) => can(adminRoutes[route] ?? 'roles');
  String get staffHome =>
      adminRoutes.keys.firstWhere(canRoute, orElse: () => '/admin/accueil');

  bool get initialized => _initialized;
  bool get shouldShowMobileOnboarding => _shouldShowMobileOnboarding;
  int get tokens => int.tryParse('${_user?['reservation_tokens'] ?? 0}') ?? 0;
  int get rewardPoints => _rewardPoints;

  bool get _supportsMobileOnboarding =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  bool _profileIsComplete(Map<String, dynamic>? profile) =>
      profile != null &&
      const [
        'player_age_range',
        'player_skill_level',
        'player_play_frequency',
      ].every((key) => '${profile[key] ?? ''}'.trim().isNotEmpty);

  Future<void> _refreshMobileOnboardingRequirement() async {
    if (!_supportsMobileOnboarding || _skipMobileOnboardingThisSession) {
      _shouldShowMobileOnboarding = false;
      return;
    }
    if (isLoggedIn) {
      _shouldShowMobileOnboarding = !isAdmin && !_profileIsComplete(_user);
      return;
    }
    Map<String, String>? draft;
    try {
      draft = await pendingMobileOnboardingProfile();
    } catch (_) {
      // An invalid draft should not prevent the player from entering the app.
    }
    _shouldShowMobileOnboarding = !_profileIsComplete(draft);
  }

  Future<void> refreshRewardPoints() async {
    if (!isLoggedIn) {
      _rewardPoints = 0;
      notifyListeners();
      return;
    }
    try {
      final result = await ApiClient.get('rewards.php?action=overview', token: _token);
      _rewardPoints = int.tryParse('${result['balance'] ?? 0}') ?? 0;
      notifyListeners();
    } catch (_) {
      // Keep the last known balance when the network is temporarily unavailable.
    }
  }

  Future<void> init() async {
    _token = await TokenStorage.read();
    if (_token != null) {
      await refreshMe();
      await refreshRewardPoints();
    }
    await _refreshMobileOnboardingRequirement();
    _initialized = true;
    notifyListeners();
  }

  Future<void> skipMobileOnboardingForSession() async {
    _skipMobileOnboardingThisSession = true;
    _shouldShowMobileOnboarding = false;
    notifyListeners();
  }

  Future<void> saveMobileOnboardingDraftAndSkipForSession(
    Map<String, String> playerProfile,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _onboardingProfileDraftKey,
      jsonEncode(playerProfile),
    );
    await skipMobileOnboardingForSession();
  }

  Future<void> updatePlayerProfile(Map<String, String> playerProfile) async {
    if (!isLoggedIn) throw StateError('Authentification requise.');
    final result = await ApiClient.post(
      'auth.php?action=update_player_profile',
      {'player_profile': playerProfile},
      token: _token,
    );
    if (result['user'] is Map) {
      _user = Map<String, dynamic>.from(result['user'] as Map);
    }
    await _refreshMobileOnboardingRequirement();
    notifyListeners();
  }

  Future<Map<String, String>?> pendingMobileOnboardingProfile() async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString(_onboardingProfileDraftKey);
    if (encoded == null) return null;
    final decoded = jsonDecode(encoded);
    if (decoded is! Map<String, dynamic> ||
        decoded.values.any((value) => value is! String)) {
      throw const FormatException('Profil de bienvenue enregistré invalide.');
    }
    return Map<String, String>.from(decoded);
  }

  Future<void> clearPendingMobileOnboardingProfile() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_onboardingProfileDraftKey);
  }

  Future<void> refreshMe() async {
    if (_token == null) return;
    try {
      final res = await ApiClient.get('auth.php?action=me', token: _token);
      if (res['ok'] == true && res['user'] != null) {
        _user = Map<String, dynamic>.from(res['user']);
        _subscription = res['subscription'] != null
            ? Map<String, dynamic>.from(res['subscription'])
            : null;
      } else {
        await logout();
      }
    } catch (_) {
      // Keep cached token on transient network error
    }
    await _refreshMobileOnboardingRequirement();
    notifyListeners();
  }

  Future<void> setSession(String token, Map<String, dynamic> user) async {
    _token = token;
    _user = Map<String, dynamic>.from(user);
    _rewardPoints = 0;
    await TokenStorage.write(token);
    await _refreshMobileOnboardingRequirement();
    notifyListeners();
    await refreshRewardPoints();
  }

  Future<void> logout() async {
    _token = null;
    _user = null;
    _subscription = null;
    _rewardPoints = 0;
    _skipMobileOnboardingThisSession = false;
    await TokenStorage.clear();
    await _refreshMobileOnboardingRequirement();
    notifyListeners();
  }
}

class ApiException implements Exception {
  final String message;
  final int statusCode;
  ApiException(this.message, [this.statusCode = 400]);

  @override
  String toString() => message;
}

/// Shared HTTP client: connection reuse avoids repeated TLS handshakes.
/// In-flight GET deduplication prevents duplicate requests while preserving live data.
class ApiClient {
  static final http.Client _client = http.Client();
  static const Duration _timeout = Duration(seconds: 14);
  static final Map<String, Future<Map<String, dynamic>>> _pendingGets = {};
  static int _mutationEpoch = 0;

  static Map<String, String> _headers(String? token, {bool jsonBody = false}) =>
      {
        if (jsonBody) 'Content-Type': 'application/json; charset=utf-8',
        'Accept': 'application/json',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  static Future<Map<String, dynamic>> get(
    String endpoint, {
    String? token,
  }) async {
    final uri = Uri.parse(ApiConfig.api(endpoint));
    // Token stays only in memory; separate users never share an in-flight result.
    final key = '$_mutationEpoch|$uri|${token ?? ''}';
    final alreadyPending = _pendingGets[key];
    if (alreadyPending != null) return alreadyPending;

    final request = _execute(() => _client.get(uri, headers: _headers(token)));
    _pendingGets[key] = request;
    try {
      return await request;
    } finally {
      if (identical(_pendingGets[key], request)) _pendingGets.remove(key);
    }
  }

  static Future<Map<String, dynamic>> post(
    String endpoint,
    Map<String, dynamic> body, {
    String? token,
    Duration? timeout,
  }) async {
    final uri = Uri.parse(ApiConfig.api(endpoint));
    final result = await _execute(
      () => _client.post(
        uri,
        headers: _headers(token, jsonBody: true),
        body: jsonEncode(body),
      ),
      timeout: timeout,
    );
    // Any successful mutation must not reuse a pending read started before it.
    _mutationEpoch++;
    return result;
  }

  static Future<Map<String, dynamic>> _execute(
    Future<http.Response> Function() send, {
    Duration? timeout,
  }) async {
    try {
      final response = await send().timeout(timeout ?? _timeout);
      return _decode(response);
    } on TimeoutException {
      throw ApiException(
        'Le serveur met trop de temps à répondre. Réessayez.',
        408,
      );
    } on http.ClientException {
      throw ApiException(
        'Connexion impossible avec le serveur. Vérifiez le réseau et l’URL de l’API.',
        503,
      );
    }
  }

  static Map<String, dynamic> _decode(http.Response response) {
    final raw = response.body.trim();
    if (raw.isEmpty) {
      throw ApiException(
        'L’API a renvoyé une réponse vide (HTTP ${response.statusCode}). Vérifiez le chemin /api/v1 et les logs PHP du serveur.',
        response.statusCode,
      );
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      final isHtml = raw.startsWith('<') || raw.toLowerCase().contains('<html');
      throw ApiException(
        isHtml
            ? 'Le serveur renvoie une page HTML au lieu du JSON (HTTP ${response.statusCode}). Vérifiez l’URL de l’API et les erreurs PHP.'
            : 'Réponse JSON invalide du serveur (HTTP ${response.statusCode}). Vérifiez les logs PHP.',
        response.statusCode,
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        'Format JSON inattendu du serveur (HTTP ${response.statusCode}).',
        response.statusCode,
      );
    }
    final data = decoded;
    if (response.statusCode >= 400 || data['ok'] == false) {
      throw ApiException(
        (data['error'] ??
                data['message'] ??
                'Erreur serveur (HTTP ${response.statusCode})')
            .toString(),
        response.statusCode,
      );
    }
    return data;
  }
}
