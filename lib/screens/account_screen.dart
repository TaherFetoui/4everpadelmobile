import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config/api_config.dart';
import '../core/services/api_client.dart';
import '../core/services/booking_cancellation.dart';
import '../core/theme/app_theme.dart';
import '../widgets/portal_shell.dart';
import '../widgets/token_history_panel.dart';

class AccountScreen extends StatefulWidget {
  final AuthState auth;
  const AccountScreen({super.key, required this.auth});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  static Uri get _privacyPolicyUri => ApiConfig.privacyPolicyUri;
  static Uri get _accountDeletionUri => ApiConfig.accountDeletionUri;

  List<dynamic> _bookings = [];
  bool _loading = true;
  bool _deletingAccount = false;
  String? _error;
  String? _flash;

  Future<void> _openAccountPage(Uri uri) async {
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible d’ouvrir cette page.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible d’ouvrir cette page.')),
        );
      }
    }
  }

  Future<void> _confirmAccountDeletion() async {
    final passwordController = TextEditingController();
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: AppColors.dark,
          title: Text(
            'SUPPRIMER LE COMPTE ?',
            style: AppTheme.displayFont(size: 24),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Cette action est définitive. Les réservations et inscriptions à venir seront annulées. Les abonnements actifs seront arrêtés. Les informations nécessaires à la comptabilité peuvent rester anonymisées.',
                style: AppTheme.bodyFont(color: AppColors.muted),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: passwordController,
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                decoration: const InputDecoration(
                  labelText: 'Mot de passe actuel',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Garder mon compte'),
            ),
            PadelButton(
              label: 'Supprimer définitivement',
              danger: true,
              small: true,
              onPressed: () => Navigator.pop(dialogContext, true),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      if (passwordController.text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Saisissez votre mot de passe actuel.')),
        );
        return;
      }

      setState(() => _deletingAccount = true);
      try {
        await ApiClient.post('auth.php?action=delete_account', {
          'password': passwordController.text,
        }, token: widget.auth.token);
        await widget.auth.logout();
        if (!mounted) return;
        context.go('/');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Votre compte a été supprimé.')),
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('$e')));
        }
      } finally {
        if (mounted) setState(() => _deletingAccount = false);
      }
    } finally {
      passwordController.dispose();
    }
  }

  Widget _privacyAndDeletionLinks() => PadelCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('VOS DONNÉES', style: AppTheme.displayFont(size: 22)),
        const SizedBox(height: 6),
        Text(
          'Consultez notre politique de confidentialité ou demandez la suppression de votre compte.',
          style: AppTheme.bodyFont(color: AppColors.muted),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            TextButton.icon(
              onPressed: () => _openAccountPage(_privacyPolicyUri),
              icon: const Icon(Icons.privacy_tip_outlined),
              label: const Text('Confidentialité'),
            ),
            TextButton.icon(
              onPressed: _deletingAccount ? null : _confirmAccountDeletion,
              icon: const Icon(Icons.person_remove_outlined),
              label: Text(
                _deletingAccount ? 'Suppression…' : 'Supprimer mon compte',
              ),
            ),
          ],
        ),
      ],
    ),
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!widget.auth.isLoggedIn) {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiClient.get(
        'bookings.php?action=mine',
        token: widget.auth.token,
      );
      await widget.auth.refreshMe();
      if (!mounted) return;
      setState(() {
        _bookings = res['bookings'] ?? [];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _cancel(int bookingId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.dark,
        title: Text(
          'ANNULER LA RÉSERVATION ?',
          style: AppTheme.displayFont(size: 26),
        ),
        content: Text(
          'Voulez-vous vraiment annuler cette réservation ?',
          style: AppTheme.bodyFont(color: AppColors.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Non'),
          ),
          PadelButton(
            label: 'Oui, annuler',
            danger: true,
            small: true,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      final res = await ApiClient.post('bookings.php?action=cancel', {
        'booking_id': bookingId,
      }, token: widget.auth.token);
      if (!mounted) return;
      setState(() {
        _flash = res['restored_token'] == true
            ? 'Réservation annulée. Votre jeton a été restitué.'
            : 'Réservation annulée.';
      });
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final w = MediaQuery.of(context).size.width;
    if (!widget.auth.isLoggedIn) {
      return PortalShell(
        auth: widget.auth,
        activeRoute: '/compte',
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Center(
            child: PadelCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('ESPACE JOUEUR', style: AppTheme.displayFont(size: 36)),
                  const SizedBox(height: 10),
                  Text(
                    'Connectez-vous pour voir vos réservations et vos jetons.',
                    style: AppTheme.bodyFont(color: AppColors.muted),
                  ),
                  const SizedBox(height: 20),
                  PadelButton(
                    label: 'Se connecter ↗',
                    onPressed: () => context.go('/connexion'),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: () => _openAccountPage(_privacyPolicyUri),
                        child: const Text('Confidentialité'),
                      ),
                      TextButton(
                        onPressed: () => _openAccountPage(_accountDeletionUri),
                        child: const Text('Supprimer mon compte'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final futureCount = _bookings.where((b) {
      if (b['status'] != 'confirmed') return false;
      final dt = DateTime.tryParse('${b['starts_at']}');
      return dt != null && dt.isAfter(DateTime.now());
    }).length;

    return PortalShell(
      auth: widget.auth,
      activeRoute: '/compte',
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!kIsWeb &&
                    (defaultTargetPlatform == TargetPlatform.android ||
                        defaultTargetPlatform == TargetPlatform.iOS))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: FilledButton.icon(
                      onPressed: () => context.push('/rewards'),
                      icon: const Icon(Icons.card_giftcard),
                      label: const Text('4EVER Rewards'),
                    ),
                  ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 20,
                  runSpacing: 16,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const PadelEyebrow('Votre espace joueur'),
                        const SizedBox(height: 12),
                        RichText(
                          text: TextSpan(
                            style: AppTheme.displayFont(
                              size: w >= 700 ? 68 : 44,
                              height: 0.9,
                            ),
                            children: [
                              const TextSpan(text: 'MES '),
                              TextSpan(
                                text: 'MATCHS.',
                                style: AppTheme.displayFont(
                                  size: w >= 700 ? 68 : 44,
                                  color: AppColors.gold,
                                  height: 0.9,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Bienvenue ${widget.auth.user?['full_name'] ?? ''}. Gérez vos prochaines parties en quelques clics.',
                          style: AppTheme.bodyFont(color: AppColors.muted),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        PadelButton(
                          label: 'Mes matchs de tournoi',
                          secondary: true,
                          icon: Icons.emoji_events_outlined,
                          onPressed: () => context.go('/mes-matchs'),
                        ),
                        PadelButton(
                          label: '+ Nouvelle réservation',
                          onPressed: () => context.go('/reserver'),
                        ),
                        PadelButton(
                          label: 'Déconnexion',
                          secondary: true,
                          icon: Icons.logout,
                          onPressed: () async {
                            final confirm = await showDialog<bool>(
                              context: context,
                              builder: (_) => AlertDialog(
                                backgroundColor: AppColors.dark,
                                title: Text(
                                  'DÉCONNEXION',
                                  style: AppTheme.displayFont(size: 24),
                                ),
                                content: Text(
                                  'Voulez-vous vraiment vous déconnecter ?',
                                  style: AppTheme.bodyFont(
                                    color: AppColors.muted,
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, false),
                                    child: const Text('Annuler'),
                                  ),
                                  PadelButton(
                                    label: 'Se déconnecter',
                                    danger: true,
                                    small: true,
                                    onPressed: () =>
                                        Navigator.pop(context, true),
                                  ),
                                ],
                              ),
                            );
                            if (confirm == true) {
                              await widget.auth.logout();
                              if (context.mounted) context.go('/');
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _privacyAndDeletionLinks(),
                const SizedBox(height: 18),
                if (widget.auth.subscription != null) ...[
                  PadelCard(
                    borderColor: AppColors.green,
                    child: Row(
                      children: [
                        Icon(Icons.verified, color: AppColors.green, size: 30),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            'Abonnement actif : ${widget.auth.subscription!['plan_name']} (jusqu\'au ${widget.auth.subscription!['ends_at']})',
                            style: AppTheme.bodyFont(
                              weight: FontWeight.w700,
                              color: AppColors.adaptive(
                                const Color(0xFF9DFF82),
                                const Color(0xFF18784A),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 4,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: w >= 850 ? 4 : 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    mainAxisExtent: 110,
                  ),
                  itemBuilder: (_, i) {
                    final items = [
                      ('Réservations à venir', '$futureCount'),
                      ('Total affichées', '${_bookings.length}'),
                      ('Terrains', '04'),
                      ('Jetons disponibles', '${widget.auth.tokens}'),
                    ];
                    return _statBox(items[i].$1, items[i].$2);
                  },
                ),
                const SizedBox(height: 24),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      _error!,
                      style: AppTheme.bodyFont(color: AppColors.red),
                    ),
                  ),
                if (_flash != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      _flash!,
                      style: AppTheme.bodyFont(color: AppColors.gold),
                    ),
                  ),
                TokenHistoryPanel(token: widget.auth.token),
                const SizedBox(height: 24),
                PadelCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'VOTRE HISTORIQUE DE RÉSERVATIONS',
                        style: AppTheme.displayFont(size: 28),
                      ),
                      const SizedBox(height: 16),
                      if (_loading)
                        Center(
                          child: Padding(
                            padding: EdgeInsets.all(30),
                            child: CircularProgressIndicator(
                              color: AppColors.gold,
                            ),
                          ),
                        )
                      else if (_bookings.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'Aucune réservation pour le moment.',
                            style: AppTheme.bodyFont(color: AppColors.muted),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _bookings.length,
                          separatorBuilder: (_, _) => const Divider(height: 20),
                          itemBuilder: (_, i) {
                            final b = _bookings[i];
                            final id = int.tryParse('${b['id']}') ?? 0;
                            final status = b['status'].toString();
                            final isOwner = '${b['is_owner'] ?? 1}' == '1';
                            final canCancel = canCancelBooking(b);
                            final usedToken =
                                '${b['my_used_token'] ?? b['used_token']}' ==
                                '1';

                            return Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 14,
                              runSpacing: 10,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${b['court_name']}${isOwner ? '' : ' · Match rejoint'}',
                                      style: AppTheme.displayFont(
                                        size: 22,
                                        color: AppColors.gold,
                                      ),
                                    ),
                                    Text(
                                      '${b['starts_at']} → ${b['ends_at']} · ${usedToken ? "Jeton" : "Sur place"}',
                                      style: AppTheme.bodyFont(
                                        size: 13,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: status == 'cancelled'
                                            ? AppColors.dangerBg
                                            : AppColors.adaptive(
                                                const Color(0xFF2F4A26),
                                                const Color(0xFFE7F5EB),
                                              ),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        status == 'cancelled'
                                            ? 'Annulée'
                                            : 'Confirmée',
                                        style: AppTheme.bodyFont(
                                          size: 11,
                                          color: status == 'cancelled'
                                              ? AppColors.red
                                              : AppColors.adaptive(
                                                  const Color(0xFFCFFFAD),
                                                  const Color(0xFF18784A),
                                                ),
                                          weight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    if (canCancel) ...[
                                      const SizedBox(width: 10),
                                      PadelButton(
                                        label: 'Annuler',
                                        danger: true,
                                        small: true,
                                        onPressed: () => _cancel(id),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statBox(String label, String val) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.adaptive(
          const Color(0xFF08224B),
          const Color(0xFFFFFFFF),
        ),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: AppColors.adaptive(
            const Color(0xFF285389),
            const Color(0xFFD6DFEA),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.bodyFont(size: 11.5, color: AppColors.muted),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              val,
              style: AppTheme.displayFont(
                size: 32,
                color: AppColors.gold,
                height: 1.0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
