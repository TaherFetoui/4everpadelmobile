class ApiConfig {
  /// Override at build time using --dart-define=API_BASE_URL=https://example.com
  static const String _customBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://4everpadelsfax.com',
  );

  static String get baseUrl => _customBaseUrl.replaceFirst(RegExp(r'/+$'), '');

  /// Accept either the site origin or an explicit /api/v1 base directory.
  static String api(String path) {
    final root = baseUrl.endsWith('/api/v1') ? baseUrl : '$baseUrl/api/v1';
    final clean = path.startsWith('/') ? path.substring(1) : path;
    return '$root/$clean';
  }

  static String assetUrl(String relativePath) {
    if (relativePath.startsWith('http://') || relativePath.startsWith('https://')) {
      return relativePath;
    }
    final clean = relativePath.startsWith('/') ? relativePath.substring(1) : relativePath;
    // Static assets belong to the site, never to the API base path.
    final origin = Uri.parse(baseUrl).origin;
    return '$origin/$clean';
  }

  static Uri get privacyPolicyUri => Uri.parse(assetUrl('privacy-policy.html'));

  static Uri get accountDeletionUri => Uri.parse(assetUrl('account-deletion.html'));
}
