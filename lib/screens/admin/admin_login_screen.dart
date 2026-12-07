import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';

class AdminLoginScreen extends StatefulWidget {
  final AuthState auth;
  const AdminLoginScreen({super.key, required this.auth});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _loginCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _loading = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _loginCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiClient.post('auth.php?action=login', {
        'login': _loginCtrl.text.trim(),
        'password': _passCtrl.text,
      });

      final userData = Map<String, dynamic>.from(res['user'] ?? {});
      if (userData['role'] != 'admin' && !(userData['permissions'] is List && (userData['permissions'] as List).isNotEmpty)) {
        throw Exception("Accès refusé : ce compte n'a pas les droits administrateur.");
      }

      await widget.auth.setSession(res['token'], userData);
      if (!mounted) return;
      context.go('/admin');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 40),
              decoration: BoxDecoration(
                color: AppColors.cardDark,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.35), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.6),
                    blurRadius: 30,
                    offset: const Offset(0, 14),
                  ),
                  BoxShadow(
                    color: AppColors.gold.withValues(alpha: 0.08),
                    blurRadius: 40,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient:  LinearGradient(
                          colors: [AppColors.gold, AppColors.adaptive(const Color(0xFFD69E00), const Color(0xFF004B9F))],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.gold.withValues(alpha: 0.35),
                            blurRadius: 20,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child:  Icon(
                        Icons.admin_panel_settings_rounded,
                        size: 38,
                        color: AppColors.onAccent,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    '4EVER PADEL',
                    textAlign: TextAlign.center,
                    style: AppTheme.displayFont(
                      size: 32,
                      letterSpacing: 2,
                      color: AppColors.gold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'PORTAIL D\'ADMINISTRATION',
                    textAlign: TextAlign.center,
                    style: AppTheme.displayFont(
                      size: 20,
                      letterSpacing: 1.5,
                      color: AppColors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Application réservée exclusivement à l\'équipe de gestion et direction du club.',
                    textAlign: TextAlign.center,
                    style: AppTheme.bodyFont(size: 13, color: AppColors.muted),
                  ),
                  const SizedBox(height: 28),
                  if (_error != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.dangerBg,
                        border: Border.all(color: AppColors.dangerBorder),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                           Icon(Icons.error_outline, color: AppColors.red, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _error!,
                              style: AppTheme.bodyFont(size: 12.5, color: AppColors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                  Text(
                    'IDENTIFIANT ADMINISTRATEUR',
                    style: AppTheme.bodyFont(size: 11, weight: FontWeight.w700, color: AppColors.muted),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _loginCtrl,
                    style: AppTheme.bodyFont(color: AppColors.white),
                    decoration: InputDecoration(
                      hintText: 'admin ou email@domaine.com',
                      prefixIcon:  Icon(Icons.person_rounded, color: AppColors.gold, size: 20),
                      filled: true,
                      fillColor: AppColors.ink,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: AppColors.white.withValues(alpha: 0.15)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide:  BorderSide(color: AppColors.gold, width: 1.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'MOT DE PASSE',
                    style: AppTheme.bodyFont(size: 11, weight: FontWeight.w700, color: AppColors.muted),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _passCtrl,
                    obscureText: _obscure,
                    style: AppTheme.bodyFont(color: AppColors.white),
                    onSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      hintText: '••••••••••••',
                      prefixIcon:  Icon(Icons.lock_rounded, color: AppColors.gold, size: 20),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscure ? Icons.visibility_off : Icons.visibility,
                          color: AppColors.muted,
                          size: 20,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                      filled: true,
                      fillColor: AppColors.ink,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: AppColors.white.withValues(alpha: 0.15)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide:  BorderSide(color: AppColors.gold, width: 1.5),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => context.go('/mot-de-passe-oublie'),
                      child: Text('Mot de passe oublié ?', style: AppTheme.bodyFont(size: 12, color: AppColors.gold)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _loading ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.gold,
                        foregroundColor: AppColors.onAccent,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        elevation: 4,
                      ),
                      child: _loading
                          ?  SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.onAccent),
                            )
                          : Text(
                              'ACCÉDER AU PANEL DE GESTION',
                              style: AppTheme.displayFont(
                                size: 16,
                                letterSpacing: 1.2,
                                color: AppColors.onAccent,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                       Icon(Icons.security, size: 14, color: AppColors.muted),
                      const SizedBox(width: 6),
                      Text(
                        'Connexion sécurisée SSL / HMAC Token',
                        style: AppTheme.bodyFont(size: 11.5, color: AppColors.muted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
