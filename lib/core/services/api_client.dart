import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import 'token_storage.dart';

class AuthState extends ChangeNotifier {
  String? _token;
  Map<String, dynamic>? _user;
  Map<String, dynamic>? _subscription;
  bool _initialized = false;

  String? get token => _token;
  Map<String, dynamic>? get user => _user;
  Map<String, dynamic>? get subscription => _subscription;
  bool get isLoggedIn => _user != null && _token != null;
  bool get isOwner => _user?['role'] == 'admin';
  bool can(String permission) => isOwner || (_user?['permissions'] is List && (_user!['permissions'] as List).contains(permission));
  bool get isAdmin => isOwner || (_user?['permissions'] is List && (_user!['permissions'] as List).isNotEmpty);
  static const adminRoutes = {'/admin':'dashboard','/admin/reservations':'reservations','/admin/reserver':'reservations','/admin/paiement':'payments','/admin/utilisateurs':'clients','/admin/abonnements':'subscriptions','/admin/produits':'shop','/admin/offres':'offers','/admin/finances':'finances','/admin/buvette':'buvette','/admin/coachs':'coaches','/admin/actualites':'news','/admin/reglages':'settings','/admin/roles':'roles'};
  bool canRoute(String route) => can(adminRoutes[route] ?? 'roles');
  String get staffHome => adminRoutes.keys.firstWhere(canRoute, orElse: () => '/admin/accueil');

  bool get initialized => _initialized;
  int get tokens => int.tryParse('${_user?['reservation_tokens'] ?? 0}') ?? 0;

  Future<void> init() async {
    _token = await TokenStorage.read();
    if (_token != null) {
      await refreshMe();
    }
    _initialized = true;
    notifyListeners();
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
    notifyListeners();
  }

  Future<void> setSession(String token, Map<String, dynamic> user) async {
    _token = token;
    _user = Map<String, dynamic>.from(user);
    await TokenStorage.write(token);
    notifyListeners();
  }

  Future<void> logout() async {
    _token = null;
    _user = null;
    _subscription = null;
    await TokenStorage.clear();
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

  static Map<String, String> _headers(String? token, {bool jsonBody = false}) => {
        if (jsonBody) 'Content-Type': 'application/json; charset=utf-8',
        'Accept': 'application/json',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  static Future<Map<String, dynamic>> get(String endpoint, {String? token}) async {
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
      () => _client.post(uri, headers: _headers(token, jsonBody: true), body: jsonEncode(body)),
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
      throw ApiException('Le serveur met trop de temps à répondre. Réessayez.', 408);
    } on http.ClientException {
      throw ApiException('Connexion impossible avec le serveur. Vérifiez le réseau et l’URL de l’API.', 503);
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
      throw ApiException('Format JSON inattendu du serveur (HTTP ${response.statusCode}).', response.statusCode);
    }
    final data = decoded;
    if (response.statusCode >= 400 || data['ok'] == false) {
      throw ApiException(
        (data['error'] ?? data['message'] ?? 'Erreur serveur (HTTP ${response.statusCode})').toString(),
        response.statusCode,
      );
    }
    return data;
  }
}
