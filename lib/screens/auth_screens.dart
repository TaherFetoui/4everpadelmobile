import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config/api_config.dart';
import '../core/services/api_client.dart';
import '../core/theme/app_theme.dart';
import '../widgets/portal_shell.dart';

String _authDestination(String? destination, bool isAdmin) {
  if (destination == '/') return isAdmin ? '/admin' : '/';
  if (destination == '/tournois' ||
      RegExp(r'^/tournois/\d+$').hasMatch(destination ?? '')) {
    return destination!;
  }
  return isAdmin ? '/admin' : '/reserver';
}

Future<Map<String, dynamic>> _withOnboardingProfile(
  AuthState auth,
  Map<String, dynamic> body,
) async {
  final profile = await auth.pendingMobileOnboardingProfile();
  final request = {...body};
  if (profile != null) {
    request['player_profile'] = profile;
  }
  return request;
}

String _authRoute(String path, String? destination) => Uri(
  path: path,
  queryParameters: destination == null ? null : {'redirect': destination},
).toString();

class LoginScreen extends StatefulWidget {
  final AuthState auth;
  final String? redirectTo;
  const LoginScreen({super.key, required this.auth, this.redirectTo});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _loginCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _loading = false;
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
      final body = await _withOnboardingProfile(widget.auth, {
        'login': _loginCtrl.text.trim(),
        'password': _passCtrl.text,
      });
      final res = await ApiClient.post('auth.php?action=login', body);
      await widget.auth.setSession(
        res['token'],
        Map<String, dynamic>.from(res['user']),
      );
      await widget.auth.clearPendingMobileOnboardingProfile();
      if (!mounted) return;
      context.go(_authDestination(widget.redirectTo, widget.auth.isAdmin));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isWide = MediaQuery.of(context).size.width >= 850;
    final promo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PadelEyebrow('Votre prochain match commence ici'),
        SizedBox(height: isWide ? 16 : 8),
        RichText(
          text: TextSpan(
            style: AppTheme.displayFont(size: isWide ? 74 : 34, height: 0.92),
            children: [
              TextSpan(text: isWide ? 'UN COMPTE.\n' : 'UN COMPTE. '),
              TextSpan(
                text: isWide ? '4 TERRAINS.\n' : '4 TERRAINS. ',
                style: AppTheme.displayFont(
                  size: isWide ? 74 : 34,
                  color: AppColors.gold,
                  height: 0.92,
                ),
              ),
              const TextSpan(text: 'DES MATCHS.'),
            ],
          ),
        ),
        if (isWide) ...[
          const SizedBox(height: 18),
          Text(
            'Connectez-vous pour choisir votre terrain, votre jour et votre heure. Chaque match dure exactement 1 h 30.',
            style: AppTheme.bodyFont(size: 14.5, color: AppColors.muted),
          ),
          const SizedBox(height: 18),
          const PadelTag('4EVER PADEL · SFAX'),
        ],
      ],
    );

    final form = PadelCard(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('CONNEXION JOUEUR', style: AppTheme.displayFont(size: 38)),
          const SizedBox(height: 6),
          Text(
            'Retrouvez vos réservations et préparez votre prochain match.',
            style: AppTheme.bodyFont(size: 13, color: AppColors.muted),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.dangerBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.dangerBorder),
              ),
              child: Text(
                _error!,
                style: AppTheme.bodyFont(size: 13, color: AppColors.red),
              ),
            ),
          ],
          const SizedBox(height: 20),
          TextField(
            controller: _loginCtrl,
            decoration: const InputDecoration(
              labelText: 'E-mail ou nom d’utilisateur',
            ),
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _passCtrl,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Mot de passe'),
            onSubmitted: (_) => _submit(),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => context.go('/mot-de-passe-oublie'),
              child: Text(
                'Mot de passe oublié ?',
                style: AppTheme.bodyFont(size: 12, color: AppColors.gold),
              ),
            ),
          ),
          const SizedBox(height: 10),
          PadelButton(
            label: 'Se connecter ↗',
            loading: _loading,
            onPressed: _submit,
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () =>
                context.go(_authRoute('/inscription', widget.redirectTo)),
            child: Text(
              'Nouveau joueur ? Créer un compte gratuitement',
              style: AppTheme.bodyFont(size: 13, color: AppColors.gold),
            ),
          ),
          TextButton(
            onPressed: () => launchUrl(
              ApiConfig.privacyPolicyUri,
              mode: LaunchMode.externalApplication,
            ),
            child: Text(
              'Politique de confidentialité ↗',
              style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
            ),
          ),
        ],
      ),
    );

    return PortalShell(
      auth: widget.auth,
      activeRoute: '/connexion',
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 20,
              vertical: isWide ? 54 : 18,
            ),
            child: isWide
                ? Row(
                    children: [
                      Expanded(flex: 11, child: promo),
                      const SizedBox(width: 48),
                      Expanded(flex: 9, child: form),
                    ],
                  )
                : Column(
                    children: [
                      promo,
                      const SizedBox(height: 16),
                      form,
                      const SizedBox(height: 24),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class RegisterScreen extends StatefulWidget {
  final AuthState auth;
  final String? redirectTo;
  const RegisterScreen({super.key, required this.auth, this.redirectTo});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<bool> _showConsentDialog() async {
    bool accepted = false;
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppColors.dark,
          title: Text(
            'CONSENTEMENT & DONNÉES COLLECTÉES',
            style: AppTheme.displayFont(size: 22),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pour créer votre compte 4EVER PADEL (géré par Forever Software), nous collectons et traitons les données suivantes :',
                  style: AppTheme.bodyFont(size: 13, color: AppColors.muted),
                ),
                const SizedBox(height: 10),
                Text(
                  '• Nom, adresse e-mail, numéro de téléphone et mot de passe : pour créer et gérer votre compte.\n'
                  '• Jetons et points de fidélité : liés à votre compte.\n'
                  '• Identifiant de notification : pour vous envoyer des notifications (via Google Firebase).\n'
                  '• Caméra : utilisée uniquement pour scanner les QR codes de fidélité.',
                  style: AppTheme.bodyFont(size: 12.5, height: 1.5),
                ),
                const SizedBox(height: 10),
                Text(
                  'Vos données ne sont ni vendues ni utilisées à des fins publicitaires. Vous pouvez supprimer votre compte à tout moment dans l’application ou via contact@4everpadelsfax.com.',
                  style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => launchUrl(
                      ApiConfig.privacyPolicyUri,
                      mode: LaunchMode.externalApplication,
                    ),
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    icon: const Icon(Icons.open_in_new, size: 16),
                    label: Text(
                      'Lire la politique de confidentialité',
                      style: AppTheme.bodyFont(
                        size: 12.5,
                        color: AppColors.gold,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                CheckboxListTile(
                  value: accepted,
                  onChanged: (val) =>
                      setDialogState(() => accepted = val ?? false),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: AppColors.gold,
                  title: Text(
                    'J’accepte la collecte et l’utilisation de mes données conformément à la politique de confidentialité.',
                    style: AppTheme.bodyFont(size: 12.5),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Annuler'),
            ),
            PadelButton(
              label: 'Accepter et créer',
              small: true,
              onPressed: accepted
                  ? () => Navigator.pop(dialogContext, true)
                  : null,
            ),
          ],
        ),
      ),
    );
    return result == true;
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final password = _passCtrl.text;
    if (name.length < 3) {
      setState(() => _error = 'Saisissez votre nom complet (3 caractères min.).');
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _error = 'Saisissez une adresse e-mail valide.');
      return;
    }
    if (phone.isEmpty) {
      setState(() => _error = 'Saisissez votre numéro de téléphone.');
      return;
    }
    if (password.length < 10) {
      setState(
        () => _error = 'Le mot de passe doit contenir au moins 10 caractères.',
      );
      return;
    }
    if (password != _confirmCtrl.text) {
      setState(() => _error = 'Les deux mots de passe sont différents.');
      return;
    }

    final consented = await _showConsentDialog();
    if (!mounted || !consented) return;

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final body = await _withOnboardingProfile(widget.auth, {
        'name': name,
        'email': email,
        'phone': phone,
        'password': password,
      });
      final res = await ApiClient.post('auth.php?action=register', body);
      await widget.auth.setSession(
        res['token'],
        Map<String, dynamic>.from(res['user']),
      );
      await widget.auth.clearPendingMobileOnboardingProfile();
      if (!mounted) return;
      context.go(_authDestination(widget.redirectTo, widget.auth.isAdmin));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isWide = MediaQuery.of(context).size.width >= 850;
    final promo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PadelEyebrow('Rejoignez notre communauté'),
        SizedBox(height: isWide ? 16 : 8),
        RichText(
          text: TextSpan(
            style: AppTheme.displayFont(size: isWide ? 74 : 34, height: 0.92),
            children: [
              TextSpan(text: isWide ? 'READY.\nSET.\n' : 'READY. SET. '),
              TextSpan(
                text: 'PADEL.',
                style: AppTheme.displayFont(
                  size: isWide ? 74 : 34,
                  color: AppColors.gold,
                  height: 0.92,
                ),
              ),
            ],
          ),
        ),
        if (isWide) ...[
          const SizedBox(height: 18),
          Text(
            'Créez votre compte en quelques secondes pour consulter les disponibilités et réserver sur l\'un de nos 4 terrains.',
            style: AppTheme.bodyFont(size: 14.5, color: AppColors.muted),
          ),
        ],
      ],
    );

    final form = PadelCard(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('CRÉER UN COMPTE', style: AppTheme.displayFont(size: 38)),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.dangerBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.dangerBorder),
              ),
              child: Text(
                _error!,
                style: AppTheme.bodyFont(size: 13, color: AppColors.red),
              ),
            ),
          ],
          const SizedBox(height: 18),
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(labelText: 'Nom et prénom'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _emailCtrl,
            decoration: const InputDecoration(labelText: 'E-mail'),
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phoneCtrl,
            decoration: const InputDecoration(
              labelText: 'Téléphone (+216 ...)',
            ),
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _passCtrl,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Mot de passe (10 caractères min.)',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _confirmCtrl,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Confirmer le mot de passe',
            ),
          ),
          const SizedBox(height: 20),
          PadelButton(
            label: 'Créer mon compte ↗',
            loading: _loading,
            onPressed: _submit,
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () =>
                context.go(_authRoute('/connexion', widget.redirectTo)),
            child: Text(
              'Déjà inscrit ? Se connecter',
              style: AppTheme.bodyFont(size: 13, color: AppColors.gold),
            ),
          ),
          TextButton(
            onPressed: () => launchUrl(
              ApiConfig.privacyPolicyUri,
              mode: LaunchMode.externalApplication,
            ),
            child: Text(
              'Politique de confidentialité ↗',
              style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
            ),
          ),
        ],
      ),
    );

    return PortalShell(
      auth: widget.auth,
      activeRoute: '/inscription',
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 20,
              vertical: isWide ? 54 : 18,
            ),
            child: isWide
                ? Row(
                    children: [
                      Expanded(flex: 11, child: promo),
                      const SizedBox(width: 48),
                      Expanded(flex: 9, child: form),
                    ],
                  )
                : Column(
                    children: [
                      promo,
                      const SizedBox(height: 16),
                      form,
                      const SizedBox(height: 24),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
