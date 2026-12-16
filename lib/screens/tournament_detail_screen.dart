import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/services/api_client.dart';
import '../core/theme/app_theme.dart';
import '../widgets/portal_shell.dart';

class TournamentDetailScreen extends StatefulWidget {
  final AuthState auth;
  final int tournamentId;
  const TournamentDetailScreen({
    super.key,
    required this.auth,
    required this.tournamentId,
  });

  @override
  State<TournamentDetailScreen> createState() => _TournamentDetailScreenState();
}

class _TournamentDetailScreenState extends State<TournamentDetailScreen> {
  Map<String, dynamic>? tournament;
  bool loading = true;
  bool submitting = false;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (!mounted) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final response = await ApiClient.get(
        'tournaments.php?action=detail&id=${widget.tournamentId}',
        token: widget.auth.token,
      );
      if (mounted) {
        setState(() {
          tournament = Map<String, dynamic>.from(response['tournament']);
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String dateLabel(dynamic value) {
    final date = DateTime.tryParse('$value');
    if (date == null) return '$value';
    String two(int number) => number.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year} à ${two(date.hour)}:${two(date.minute)}';
  }

  String formatLabel(String value) =>
      value == 'round_robin' ? 'Round robin' : 'Élimination directe';

  String entryLabel(String value) =>
      value == 'pairs' ? 'Inscription par équipe' : 'Inscription individuelle';

  Future<void> register() async {
    final item = tournament;
    if (item == null || submitting) return;
    final route = '/tournois/${widget.tournamentId}';
    if (!widget.auth.isLoggedIn) {
      context.go(
        Uri(
          path: '/connexion',
          queryParameters: {'redirect': route},
        ).toString(),
      );
      return;
    }
    if (item['registration_open'] != true) return;
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _TournamentRegistrationDialog(
        pairRegistration: item['entry_mode'] == 'pairs',
      ),
    );
    if (data == null || !mounted) return;
    setState(() => submitting = true);
    try {
      await ApiClient.post('tournaments.php?action=register', {
        'tournament_id': widget.tournamentId,
        ...data,
      }, token: widget.auth.token);
      await load();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Inscription confirmée.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  Widget fact(IconData icon, String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.gold),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            '$label · $value',
            style: AppTheme.bodyFont(size: 13, color: AppColors.muted),
          ),
        ),
      ],
    ),
  );

  Widget matchCard(Map<String, dynamic> match) {
    final team1 = '${match['team1_name'] ?? 'À déterminer'}';
    final team2 = '${match['team2_name'] ?? 'À déterminer'}';
    final winner = match['winner_name'];
    final isBye = match['status'] == 'bye';
    return PadelCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isBye
                ? 'Exempt · tour ${match['round_number']}'
                : 'Tour ${match['round_number']} · Match ${match['match_number']}',
            style: AppTheme.bodyFont(
              size: 11,
              color: AppColors.gold,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$team1  —  $team2',
            style: AppTheme.bodyFont(size: 15, weight: FontWeight.w700),
          ),
          if (winner != null)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                'Vainqueur : $winner',
                style: AppTheme.bodyFont(
                  size: 12,
                  color: AppColors.green,
                  weight: FontWeight.w700,
                ),
              ),
            ),
          if (match['starts_at'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                '${dateLabel(match['starts_at'])}${match['court_name'] == null ? '' : ' · ${match['court_name']}'}',
                style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
              ),
            ),
        ],
      ),
    );
  }

  Widget buildContent() {
    final item = tournament!;
    final matches = List<Map<String, dynamic>>.from(
      (item['matches'] as List? ?? const []).map(
        (match) => Map<String, dynamic>.from(match),
      ),
    );
    final standings = List<Map<String, dynamic>>.from(
      (item['standings'] as List? ?? const []).map(
        (team) => Map<String, dynamic>.from(team),
      ),
    );
    final fee = double.tryParse('${item['entry_fee_tnd']}') ?? 0;
    final myRegistration = item['my_registration'];
    final hasRegistration = myRegistration is Map;
    final alreadyRegistered =
        hasRegistration && myRegistration['status'] == 'confirmed';
    final canRegister = item['registration_open'] == true && !hasRegistration;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${item['title']}', style: AppTheme.displayFont(size: 34)),
        const SizedBox(height: 8),
        Text(
          '${item['description']}',
          style: AppTheme.bodyFont(size: 14, color: AppColors.muted),
        ),
        const SizedBox(height: 18),
        PadelCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              fact(
                Icons.calendar_month_outlined,
                'Début',
                dateLabel(item['starts_at']),
              ),
              fact(
                Icons.event_available_outlined,
                'Fin',
                dateLabel(item['ends_at']),
              ),
              if ('${item['location']}'.isNotEmpty)
                fact(Icons.place_outlined, 'Lieu', '${item['location']}'),
              fact(
                Icons.groups_outlined,
                'Inscription',
                entryLabel('${item['entry_mode']}'),
              ),
              fact(
                Icons.account_tree_outlined,
                'Format',
                formatLabel('${item['competition_format']}'),
              ),
              fact(
                Icons.payments_outlined,
                'Frais',
                fee == 0
                    ? 'Gratuit'
                    : '${fee.toStringAsFixed(3)} TND par joueur',
              ),
              fact(
                Icons.event_seat_outlined,
                'Places restantes',
                '${item['remaining_capacity']}',
              ),
              if (alreadyRegistered)
                Text(
                  'Votre inscription est confirmée.',
                  style: AppTheme.bodyFont(
                    size: 13,
                    color: AppColors.green,
                    weight: FontWeight.w700,
                  ),
                )
              else if (hasRegistration)
                Text(
                  'Votre inscription a été annulée par l’administration.',
                  style: AppTheme.bodyFont(size: 13, color: AppColors.muted),
                )
              else if (item['registration_open'] != true)
                Text(
                  item['status'] == 'published'
                      ? 'Les inscriptions ne sont pas ouvertes ou le tournoi est complet.'
                      : 'Les inscriptions sont fermées.',
                  style: AppTheme.bodyFont(size: 13, color: AppColors.muted),
                ),
              const SizedBox(height: 12),
              PadelButton(
                label: widget.auth.isLoggedIn
                    ? 'S’inscrire'
                    : 'Se connecter pour s’inscrire',
                loading: submitting,
                onPressed: canRegister || !widget.auth.isLoggedIn
                    ? register
                    : null,
              ),
            ],
          ),
        ),
        if (standings.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('Classement', style: AppTheme.displayFont(size: 25)),
          const SizedBox(height: 10),
          PadelCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var index = 0; index < standings.length; index++)
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.gold.withValues(alpha: 0.18),
                      child: Text('${index + 1}'),
                    ),
                    title: Text('${standings[index]['team_name']}'),
                    trailing: Text('${standings[index]['wins']} victoires'),
                  ),
              ],
            ),
          ),
        ],
        if (matches.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('Matchs & résultats', style: AppTheme.displayFont(size: 25)),
          const SizedBox(height: 10),
          for (final match in matches) ...[
            matchCard(match),
            const SizedBox(height: 10),
          ],
        ] else ...[
          const SizedBox(height: 24),
          const PadelCard(
            child: Text(
              'Le tableau et les matchs seront publiés après les inscriptions.',
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => PortalShell(
    auth: widget.auth,
    activeRoute: '/tournois',
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextButton.icon(
                onPressed: () => context.go('/tournois'),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Tous les tournois'),
              ),
              if (loading) const LinearProgressIndicator(),
              if (error != null)
                PadelCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Impossible de charger ce tournoi : $error'),
                      TextButton(
                        onPressed: load,
                        child: const Text('Réessayer'),
                      ),
                    ],
                  ),
                )
              else if (!loading && tournament == null)
                const PadelCard(child: Text('Tournoi introuvable.'))
              else if (!loading)
                buildContent(),
            ],
          ),
        ),
      ),
    ),
  );
}

class _TournamentRegistrationDialog extends StatefulWidget {
  final bool pairRegistration;
  const _TournamentRegistrationDialog({required this.pairRegistration});

  @override
  State<_TournamentRegistrationDialog> createState() =>
      _TournamentRegistrationDialogState();
}

class _TournamentRegistrationDialogState
    extends State<_TournamentRegistrationDialog> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  final name = TextEditingController();
  final phone = TextEditingController();
  String partnerType = 'account';
  String? error;

  @override
  void dispose() {
    email.dispose();
    name.dispose();
    phone.dispose();
    super.dispose();
  }

  void submit() {
    if (!form.currentState!.validate()) return;
    if (widget.pairRegistration &&
        partnerType == 'guest' &&
        email.text.trim().isEmpty &&
        phone.text.trim().isEmpty) {
      setState(
        () => error = 'Saisissez un e-mail ou un téléphone pour le partenaire.',
      );
      return;
    }
    Navigator.pop<Map<String, dynamic>>(context, {
      if (widget.pairRegistration) 'partner_type': partnerType,
      if (widget.pairRegistration && partnerType == 'account')
        'partner_email': email.text.trim(),
      if (widget.pairRegistration && partnerType == 'guest') ...{
        'partner_name': name.text.trim(),
        'partner_email': email.text.trim(),
        'partner_phone': phone.text.trim(),
      },
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.pairRegistration
          ? 'Inscription par équipe'
          : 'Inscription individuelle',
    ),
    content: SizedBox(
      width: 440,
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.pairRegistration) ...[
              DropdownButtonFormField<String>(
                initialValue: partnerType,
                decoration: const InputDecoration(labelText: 'Partenaire'),
                items: const [
                  DropdownMenuItem(
                    value: 'account',
                    child: Text('Compte existant'),
                  ),
                  DropdownMenuItem(value: 'guest', child: Text('Invité')),
                ],
                onChanged: (value) => setState(() {
                  partnerType = value ?? 'account';
                  error = null;
                }),
              ),
              const SizedBox(height: 12),
              if (partnerType == 'account')
                TextFormField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'E-mail du partenaire',
                  ),
                  validator: (value) {
                    final candidate = (value ?? '').trim();
                    return candidate.contains('@')
                        ? null
                        : 'Adresse e-mail requise.';
                  },
                )
              else ...[
                TextFormField(
                  controller: name,
                  decoration: const InputDecoration(
                    labelText: 'Nom du partenaire',
                  ),
                  validator: (value) =>
                      (value ?? '').trim().isEmpty ? 'Nom requis.' : null,
                ),
                TextFormField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'E-mail (facultatif)',
                  ),
                ),
                TextFormField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Téléphone (facultatif)',
                  ),
                ),
              ],
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(error!, style: TextStyle(color: AppColors.red)),
                ),
            ] else
              const Text(
                'Votre inscription sera confirmée si une place reste disponible.',
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      PadelButton(label: 'Confirmer', small: true, onPressed: submit),
    ],
  );
}
