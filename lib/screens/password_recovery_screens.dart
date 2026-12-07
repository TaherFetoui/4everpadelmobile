import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/services/api_client.dart';
import '../core/theme/app_theme.dart';

// Les liens envoyés par e-mail ouvrent Flutter web, même pour un administrateur.
bool get _windowsDesktop => !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
String get _loginRoute => _windowsDesktop ? '/admin/login' : '/connexion';

class _RecoveryLayout extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget form;

  const _RecoveryLayout({required this.title, required this.subtitle, required this.form});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 470),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: Image.asset('assets/images/logo.png', height: 74, fit: BoxFit.contain)),
                const SizedBox(height: 22),
                PadelCard(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(title, style: AppTheme.displayFont(size: 35), textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      Text(subtitle, style: AppTheme.bodyFont(size: 13, color: AppColors.muted), textAlign: TextAlign.center),
                      const SizedBox(height: 24),
                      form,
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextButton.icon(
                  onPressed: () => context.go(_loginRoute),
                  icon:  Icon(Icons.arrow_back_rounded, size: 18, color: AppColors.gold),
                  label: Text('Retour à la connexion', style: AppTheme.bodyFont(size: 13, color: AppColors.gold)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailCtrl = TextEditingController();
  bool _loading = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    final email = _emailCtrl.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _error = 'Saisissez une adresse e-mail valide.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      await ApiClient.post(
        'auth.php?action=forgot_password',
        {'email': email},
        timeout: const Duration(seconds: 45), // SMTP peut prendre plus de 14 secondes.
      );
      if (!mounted) return;
      setState(() { _sent = true; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return _RecoveryLayout(
      title: 'MOT DE PASSE OUBLIÉ',
      subtitle: 'Entrez l’adresse e-mail associée à votre compte 4EVER PADEL.',
      form: _sent
          ? Column(
              children: [
                 Icon(Icons.mark_email_read_outlined, size: 48, color: AppColors.gold),
                const SizedBox(height: 16),
                Text('Si cette adresse correspond à un compte, vous recevrez un lien valable 30 minutes. Vérifiez aussi vos courriers indésirables.',
                    textAlign: TextAlign.center, style: AppTheme.bodyFont(size: 13, color: AppColors.white)),
                const SizedBox(height: 18),
                TextButton(
                  onPressed: () => setState(() { _sent = false; _error = null; }),
                  child: const Text('Faire une autre demande'),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Adresse e-mail', prefixIcon: Icon(Icons.email_outlined)),
                  onSubmitted: (_) => _submit(),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: AppTheme.bodyFont(size: 12, color: AppColors.red)),
                ],
                const SizedBox(height: 22),
                PadelButton(label: 'Recevoir le lien de réinitialisation', loading: _loading,
                    onPressed: _loading ? null : _submit),
              ],
            ),
    );
  }
}

class ResetPasswordScreen extends StatefulWidget {
  final String token;
  const ResetPasswordScreen({super.key, required this.token});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _loading = false;
  bool _done = false;
  bool _visible = false;
  String? _error;

  @override
  void dispose() {
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    if (widget.token.isEmpty) {
      setState(() => _error = 'Lien manquant. Faites une nouvelle demande de récupération.');
      return;
    }
    if (_passwordCtrl.text.length < 10 || _passwordCtrl.text.length > 72) {
      setState(() => _error = 'Choisissez un mot de passe entre 10 et 72 caractères.');
      return;
    }
    if (_passwordCtrl.text != _confirmCtrl.text) {
      setState(() => _error = 'Les mots de passe ne correspondent pas.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      await ApiClient.post('auth.php?action=reset_password', {
        'token': widget.token,
        'password': _passwordCtrl.text,
      });
      if (!mounted) return;
      _passwordCtrl.clear();
      _confirmCtrl.clear();
      setState(() { _done = true; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return _RecoveryLayout(
      title: 'NOUVEAU MOT DE PASSE',
      subtitle: 'Choisissez un nouveau mot de passe pour sécuriser votre compte.',
      form: _done
          ? Column(
              children: [
                 Icon(Icons.check_circle_outline_rounded, size: 52, color: AppColors.gold),
                const SizedBox(height: 14),
                Text('Votre mot de passe a été modifié. Connectez-vous avec vos nouveaux identifiants.',
                    style: AppTheme.bodyFont(size: 13), textAlign: TextAlign.center),
                const SizedBox(height: 20),
                PadelButton(label: 'Se connecter', onPressed: () => context.go(_loginRoute)),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.token.isEmpty) ...[
                  Text('Ce lien de réinitialisation est incomplet.', style: AppTheme.bodyFont(size: 13, color: AppColors.red)),
                  const SizedBox(height: 14),
                  PadelButton(label: 'Demander un nouveau lien',
                      onPressed: () => context.go('/mot-de-passe-oublie')),
                ] else ...[
                  TextField(
                    controller: _passwordCtrl,
                    obscureText: !_visible,
                    autofillHints: const [AutofillHints.newPassword],
                    decoration: InputDecoration(
                      labelText: 'Nouveau mot de passe (10 caractères min.)',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => _visible = !_visible),
                        icon: Icon(_visible ? Icons.visibility_off : Icons.visibility),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _confirmCtrl,
                    obscureText: !_visible,
                    onSubmitted: (_) => _submit(),
                    decoration: const InputDecoration(
                      labelText: 'Confirmer le nouveau mot de passe',
                      prefixIcon: Icon(Icons.lock_reset_rounded),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: AppTheme.bodyFont(size: 12, color: AppColors.red)),
                  ],
                  const SizedBox(height: 22),
                  PadelButton(label: 'Enregistrer le nouveau mot de passe',
                      loading: _loading, onPressed: _loading ? null : _submit),
                ],
              ],
            ),
    );
  }
}
