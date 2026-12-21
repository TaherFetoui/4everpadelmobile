import 'dart:async';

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
  bool refreshing = false;
  bool registrationDialogOpen = false;
  String? error;
  Timer? refreshTimer;

  @override
  void initState() {
    super.initState();
    load();
    refreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && !loading && !submitting && !registrationDialogOpen) {
        load(quiet: true);
      }
    });
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> load({bool quiet = false}) async {
    if (!mounted || refreshing) return;
    refreshing = true;
    if (!quiet) {
      setState(() {
        loading = true;
        error = null;
      });
    }
    try {
      final response = await ApiClient.get(
        'tournaments.php?action=detail&id=${widget.tournamentId}',
        token: widget.auth.token,
      );
      if (mounted) {
        setState(() {
          tournament = Map<String, dynamic>.from(response['tournament']);
          error = null;
        });
      }
    } catch (e) {
      if (mounted && !quiet) setState(() => error = '$e');
    } finally {
      refreshing = false;
      if (mounted && !quiet) setState(() => loading = false);
    }
  }

  String dateLabel(dynamic value) {
    final date = DateTime.tryParse('$value');
    if (date == null) return '$value';
    String two(int number) => number.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year} à ${two(date.hour)}:${two(date.minute)}';
  }

  String formatLabel(String value) => switch (value) {
    'round_robin' => 'Round robin',
    'pool_to_knockout' => 'Poules puis élimination directe',
    'americano' => 'Americano · partenaires tournants',
    'mexicano' => 'Mexicano · tours selon le classement',
    _ => 'Élimination directe',
  };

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
    registrationDialogOpen = true;
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _TournamentRegistrationDialog(
        pairRegistration: item['entry_mode'] == 'pairs',
        requiresApproval: item['approval_mode'] == 'manual',
        requireFttLicense:
            item['ftt_category'] != null && item['ftt_category'] != 'NONE',
        auth: widget.auth,
        tournamentId: widget.tournamentId,
        entryFeeTnd: double.tryParse('${item['entry_fee_tnd']}') ?? 0,
      ),
    );
    registrationDialogOpen = false;
    if (data == null || !mounted) return;
    setState(() => submitting = true);
    try {
      final registration = await ApiClient.post(
        'tournaments.php?action=register',
        {
          'tournament_id': widget.tournamentId,
          if ((double.tryParse('${item['entry_fee_tnd']}') ?? 0) > 0)
            'payment_method': 'pay_at_club',
          ...data,
        },
        token: widget.auth.token,
      );
      await load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              registration['status'] == 'pending'
                  ? 'Demande envoyée. Elle sera visible après validation par l’administration.'
                  : (double.tryParse('${item['entry_fee_tnd']}') ?? 0) > 0
                  ? 'Inscription confirm\u00e9e. Paiement \u00e0 r\u00e9gler au club.'
                  : 'Inscription confirm\u00e9e.',
            ),
          ),
        );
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
    final sets = List<List<dynamic>>.from(
      (match['sets'] as List? ?? const []).map(
        (set) => List<dynamic>.from(set),
      ),
    );
    final liveScore = match['live_score'] is Map
        ? Map<String, dynamic>.from(match['live_score'] as Map)
        : null;
    final livePoint1 = int.tryParse('${liveScore?['team1_points'] ?? 0}') ?? 0;
    final livePoint2 = int.tryParse('${liveScore?['team2_points'] ?? 0}') ?? 0;
    final liveGames1 = int.tryParse('${liveScore?['team1_games'] ?? 0}') ?? 0;
    final liveGames2 = int.tryParse('${liveScore?['team2_games'] ?? 0}') ?? 0;
    String pointLabel(int points) => switch (points) {
      0 => '0',
      1 => '15',
      2 => '30',
      _ => '40',
    };
    return PadelCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            match['bracket_type'] == 'group'
                ? '${match['group_name'] ?? 'Poule'} · tour ${match['round_number']} · match ${match['match_number']}'
                : match['bracket_type'] == 'consolation'
                ? (isBye
                      ? 'Consolante · exempt'
                      : 'Consolante · tour ${match['round_number']} · match ${match['match_number']}')
                : (isBye
                      ? 'Exempt · tour ${match['round_number']}'
                      : 'Tour ${match['round_number']} · Match ${match['match_number']}'),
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
          if (match['team1_score'] != null && match['team2_score'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                'Score : ${match['team1_score']} – ${match['team2_score']}',
                style: AppTheme.bodyFont(
                  size: 14,
                  color: AppColors.white,
                  weight: FontWeight.w700,
                ),
              ),
            ),
          if (sets.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Sets : ${sets.map((set) => '${set[0]}-${set[1]}').join(' · ')}',
                style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
              ),
            ),
          if (liveScore != null)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                'Point en direct : ${livePoint1 == 3 && livePoint2 == 3 ? '40–40 · Punto de Oro' : '${pointLabel(livePoint1)}–${pointLabel(livePoint2)}'} · jeux $liveGames1–$liveGames2',
                style: AppTheme.bodyFont(
                  size: 12,
                  color: AppColors.gold,
                  weight: FontWeight.w700,
                ),
              ),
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
    final groups = List<Map<String, dynamic>>.from(
      (item['groups'] as List? ?? const []).map(
        (group) => Map<String, dynamic>.from(group),
      ),
    );
    final fee = double.tryParse('${item['entry_fee_tnd']}') ?? 0;
    final puntoOroEnabled =
        item['punto_oro_enabled'] == true ||
        '${item['punto_oro_enabled'] ?? 0}' == '1';
    final myRegistration = item['my_registration'];
    final hasRegistration = myRegistration is Map;
    final alreadyRegistered =
        hasRegistration && myRegistration['status'] == 'confirmed';
    final pendingRegistration =
        hasRegistration && myRegistration['status'] == 'pending';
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
                ['americano', 'mexicano'].contains(item['competition_format'])
                    ? 'Individuelle, partenaires tournants'
                    : entryLabel('${item['entry_mode']}'),
              ),
              fact(
                Icons.account_tree_outlined,
                'Format',
                formatLabel('${item['competition_format']}'),
              ),
              if (item['ftt_category'] != null &&
                  item['ftt_category'] != 'NONE')
                fact(
                  Icons.verified_outlined,
                  'Catégorie FTT',
                  '${item['ftt_category']}',
                ),
              if (item['ftt_category'] != null &&
                  item['ftt_category'] != 'NONE')
                fact(
                  Icons.sports_score_outlined,
                  'Règles de match',
                  'Punto de Oro · 2 sets · super tie-break à 10 points',
                ),
              if (item['ftt_category'] == null ||
                  item['ftt_category'] == 'NONE')
                fact(
                  Icons.sports_score_outlined,
                  'Point décisif',
                  puntoOroEnabled ? 'Punto de Oro' : 'Avantage classique',
                ),
              if (item['competition_format'] == 'pool_to_knockout')
                fact(
                  Icons.sports_score_outlined,
                  'Règles des matchs de poule',
                  '2 sets · super tie-break à 10 points en cas d’égalité',
                ),
              if ([
                'americano',
                'mexicano',
              ].contains(item['competition_format']))
                fact(
                  Icons.sports_score_outlined,
                  'Points par match',
                  '${item['target_points']}',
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
              if (pendingRegistration)
                Text(
                  'Votre demande est en attente de validation par l’administration.',
                  style: AppTheme.bodyFont(
                    size: 13,
                    color: AppColors.gold,
                    weight: FontWeight.w700,
                  ),
                )
              else if (alreadyRegistered) ...[
                Text(
                  'Votre inscription est confirm\u00e9e.',
                  style: AppTheme.bodyFont(
                    size: 13,
                    color: AppColors.green,
                    weight: FontWeight.w700,
                  ),
                ),
                if (myRegistration['payment_method'] == 'pay_at_club')
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      myRegistration['payment_status'] == 'paid'
                          ? 'Paiement confirm\u00e9 au club.'
                          : 'Paiement \u00e0 r\u00e9gler au club : ${fee.toStringAsFixed(3)} TND par joueur.',
                      style: AppTheme.bodyFont(
                        size: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
              ] else if (hasRegistration)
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
                    title: Text(
                      '${['americano', 'mexicano'].contains(item['competition_format']) ? standings[index]['player_name'] : standings[index]['team_name']}',
                    ),
                    subtitle: Text(
                      [
                            'americano',
                            'mexicano',
                          ].contains(item['competition_format'])
                          ? '${standings[index]['matches_played']} matchs joués'
                          : '${standings[index]['wins']} victoires · ${standings[index]['losses']} défaites · différence ${standings[index]['score_difference']}',
                    ),
                    trailing: Text(
                      '${['americano', 'mexicano'].contains(item['competition_format']) ? standings[index]['points'] : standings[index]['match_points']} pts',
                      style: AppTheme.bodyFont(
                        color: AppColors.gold,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (groups.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('Classement des poules', style: AppTheme.displayFont(size: 25)),
          const SizedBox(height: 10),
          for (final group in groups) ...[
            Text(
              '${group['name']}',
              style: AppTheme.bodyFont(size: 16, weight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            PadelCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final row in List<Map<String, dynamic>>.from(
                    (group['standings'] as List? ?? const []).map(
                      (team) => Map<String, dynamic>.from(team),
                    ),
                  ))
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.gold.withValues(alpha: 0.18),
                        child: Text('${row['rank']}'),
                      ),
                      title: Text('${row['team_name']}'),
                      subtitle: Text(
                        '${row['wins']} victoires · ${row['losses']} défaites · sets ${row['set_difference']} · jeux ${row['game_difference']}',
                      ),
                      trailing: Text(
                        '${row['match_points']} pts',
                        style: AppTheme.bodyFont(
                          color: AppColors.gold,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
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
  final bool requiresApproval;
  final bool requireFttLicense;
  final AuthState auth;
  final int tournamentId;
  final double entryFeeTnd;
  const _TournamentRegistrationDialog({
    required this.pairRegistration,
    required this.requiresApproval,
    required this.requireFttLicense,
    required this.auth,
    required this.tournamentId,
    required this.entryFeeTnd,
  });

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
  final partnerSearch = TextEditingController();
  final playerLicense = TextEditingController();
  final partnerLicense = TextEditingController();
  List<Map<String, dynamic>> partnerResults = [];
  int? selectedPartnerId;
  String? selectedPartnerName;
  bool searchingPartners = false;
  String partnerType = 'account';
  String? error;

  @override
  void dispose() {
    email.dispose();
    name.dispose();
    phone.dispose();
    partnerSearch.dispose();
    playerLicense.dispose();
    partnerLicense.dispose();
    super.dispose();
  }

  Future<void> searchPartners() async {
    final query = partnerSearch.text.trim();
    if (query.length < 2) {
      setState(() => error = 'Saisissez au moins deux caractères.');
      return;
    }
    setState(() {
      searchingPartners = true;
      error = null;
    });
    try {
      final response = await ApiClient.get(
        'tournaments.php?action=partner_search&tournament_id=${widget.tournamentId}&q=${Uri.encodeQueryComponent(query)}',
        token: widget.auth.token,
      );
      if (!mounted) return;
      setState(() {
        partnerResults = (response['players'] as List? ?? const [])
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      });
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => searchingPartners = false);
    }
  }

  void submit() {
    if (!form.currentState!.validate()) return;
    if (widget.pairRegistration &&
        partnerType == 'account' &&
        selectedPartnerId == null) {
      setState(() => error = 'Choisissez un partenaire dans les résultats.');
      return;
    }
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
      if (widget.requireFttLicense) ...{
        'player_license_number': playerLicense.text.trim(),
        'partner_license_number': partnerLicense.text.trim(),
      },
      if (widget.pairRegistration && partnerType == 'account')
        'partner_user_id': selectedPartnerId,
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
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.entryFeeTnd > 0)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.gold.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    'Paiement au club : ${widget.entryFeeTnd.toStringAsFixed(3)} TND par joueur. A regler au club; le personnel confirmera le paiement.',
                    style: AppTheme.bodyFont(color: AppColors.white, size: 12),
                  ),
                ),
              if (widget.requireFttLicense)
                TextFormField(
                  controller: playerLicense,
                  decoration: const InputDecoration(
                    labelText: 'Votre numéro de licence FTT',
                  ),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? 'Licence FTT requise.'
                      : null,
                ),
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
                if (partnerType == 'account') ...[
                  TextField(
                    controller: partnerSearch,
                    decoration: const InputDecoration(
                      labelText: 'Rechercher par nom, telephone, e-mail ou licence FTT',
                      hintText: 'Deux caracteres minimum',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (_) => setState(() {
                      selectedPartnerId = null;
                      selectedPartnerName = null;
                      partnerResults = [];
                      error = null;
                    }),
                    onSubmitted: (_) => searchPartners(),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: searchingPartners ? null : searchPartners,
                      icon: searchingPartners
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.search),
                      label: Text(
                        searchingPartners ? 'Recherche...' : 'Rechercher',
                      ),
                    ),
                  ),
                  if (selectedPartnerName != null)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.person, color: AppColors.green),
                      title: Text(selectedPartnerName!),
                      subtitle: const Text('Partenaire selectionne'),
                      trailing: IconButton(
                        tooltip: 'Modifier le choix',
                        onPressed: () => setState(() {
                          selectedPartnerId = null;
                          selectedPartnerName = null;
                        }),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                  if (partnerResults.isNotEmpty)
                    SizedBox(
                      height: 190,
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: partnerResults.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final candidate = partnerResults[index];
                          final candidateId = int.tryParse(
                            '${candidate['id']}',
                          );
                          final isSelected = candidateId == selectedPartnerId;
                          final phoneHint = '${candidate['phone_hint'] ?? ''}';
                          final licenseMatch =
                              candidate['license_match'] == true;
                          return ListTile(
                            dense: true,
                            selected: isSelected,
                            leading: const Icon(Icons.person_outline),
                            title: Text(
                              '${candidate['full_name'] ?? 'Joueur'}',
                            ),
                            subtitle: Text(
                              [
                                if (phoneHint.isNotEmpty)
                                  'Telephone finissant par $phoneHint',
                                if (licenseMatch) 'Licence FTT trouvee',
                              ].join(' / '),
                            ),
                            trailing: isSelected
                                ? Icon(
                                    Icons.check_circle,
                                    color: AppColors.green,
                                  )
                                : null,
                            onTap: candidateId == null
                                ? null
                                : () => setState(() {
                                    selectedPartnerId = candidateId;
                                    selectedPartnerName =
                                        '${candidate['full_name'] ?? 'Joueur'}';
                                    error = null;
                                  }),
                          );
                        },
                      ),
                    ),
                  if (partnerSearch.text.trim().length >= 2 &&
                      partnerResults.isEmpty &&
                      !searchingPartners &&
                      selectedPartnerName == null)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('Aucun joueur trouve.'),
                    ),
                ] else ...[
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
                if (widget.requireFttLicense)
                  TextFormField(
                    controller: partnerLicense,
                    decoration: const InputDecoration(
                      labelText: 'Licence FTT du partenaire',
                    ),
                    validator: (value) => (value ?? '').trim().isEmpty
                        ? 'Licence FTT du partenaire requise.'
                        : null,
                  ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(error!, style: TextStyle(color: AppColors.red)),
                  ),
              ] else
                Text(
                  widget.requiresApproval
                      ? 'Votre demande sera transmise à l’administration et une place sera réservée pendant son examen.'
                      : 'Votre inscription sera confirmée si une place reste disponible.',
                ),
            ],
          ),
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
