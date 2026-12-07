import 'package:web/web.dart' as web;

class TokenStorage {
  static const _key = 'forever_padel_token';

  static Future<String?> read() async => web.window.localStorage.getItem(_key);

  static Future<void> write(String token) async {
    web.window.localStorage.setItem(_key, token);
  }

  static Future<void> clear() async {
    web.window.localStorage.removeItem(_key);
  }
}
