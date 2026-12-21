import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/services/api_client.dart';
import '../core/theme/app_theme.dart';
import '../widgets/portal_shell.dart';

class TournamentMyMatchesScreen extends StatefulWidget {
  final AuthState auth;

  const TournamentMyMatchesScreen({super.key, required this.auth});

  @override
  State<TournamentMyMatchesScreen> createState() =>
      _TournamentMyMatchesScreenState();
}

class _TournamentMyMatchesScreenState extends State<TournamentMyMatchesScreen> {
  List<Map<String, dynamic>> tournaments = [];
  bool loading = true;
  bool refreshing = false;
  String? error;
  Timer? refreshTimer;

  @override
  void initState() {
    super.initState();
    load();
    refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && !loading) load(quiet: true);
    });
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> load({bool quiet = false}) async {
    if (!mounted || refreshing || !widget.auth.isLoggedIn) return;
    refreshing = true;
    if (!quiet) {
      setState(() {
        loading = true;
        error = null;
      });
    }
    try {
      final response = await ApiClient.get(
        'tournaments.php?action=mine',
        token: widget.auth.token,
      );
      final items = (response['tournaments'] as List? ?? const [])
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      if (mounted) {
        setState(() {
          tournaments = items;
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

  List<Map<String, dynamic>> maps(dynamic value) => (value as List? ?? const [])
      .map((item) => Map<String, dynamic>.from(item))
      .toList();

  String dateTime(dynamic value) {
    final date = DateTime.tryParse('$value');
    if (date == null) return 'Horaire à confirmer';
    String two(int number) => number.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)} à ${two(date.hour)}:${two(date.minute)}';
  }

  String statusLabel(String status) => switch (status) {
    'scheduled' => 'PLANIFIÉ',
    'completed' => 'TERMINÉ',
    'cancelled' => 'ANNULÉ',
    'pending' => 'À PLANIFIER',
    'bye' => 'EXEMPT',
    _ => status.toUpperCase(),
  };

  String score(Map<String, dynamic> match) {
    final sets = match['sets'] as List? ?? const [];
    if (sets.isNotEmpty) {
      return sets.map((set) => '${set[0]}-${set[1]}').join(' · ');
    }
    if (match['team1_score'] != null && match['team2_score'] != null) {
      return '${match['team1_score']}-${match['team2_score']}';
    }
    return '';
  }

  Widget _matchCard(
    Map<String, dynamic> match,
    Map<String, dynamic> tournament,
  ) {
    final partner =
        '${match['partner_name'] ?? tournament['my_partner'] ?? ''}';
    final opponent = '${match['opponent_names'] ?? ''}';
    final court = '${match['court_name'] ?? ''}';
    final matchScore = score(match);
    final status = '${match['status'] ?? ''}';
    final statusColor = status == 'completed'
        ? AppColors.green
        : status == 'cancelled'
        ? AppColors.red
        : AppColors.gold;

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  dateTime(match['starts_at']),
                  style: AppTheme.bodyFont(
                    color: AppColors.white,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                statusLabel(status),
                style: AppTheme.bodyFont(
                  size: 10,
                  color: statusColor,
                  weight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            opponent.isEmpty ? 'Adversaires à confirmer' : 'Contre $opponent',
            style: AppTheme.bodyFont(
              color: AppColors.white,
              size: 15,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${partner.isEmpty ? 'Partenaire à confirmer' : 'Partenaire : $partner'}${court.isEmpty ? '' : ' · $court'}',
            style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
          ),
          if (matchScore.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Score : $matchScore',
              style: AppTheme.bodyFont(
                color: AppColors.gold,
                weight: FontWeight.w800,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _tournamentCard(Map<String, dynamic> tournament) {
    final id = int.tryParse('${tournament['id']}') ?? 0;
    final format = '${tournament['competition_format'] ?? ''}';
    final matches = maps(tournament['my_matches']);
    final standing = tournament['my_standing'] is Map
        ? Map<String, dynamic>.from(tournament['my_standing'])
        : null;
    final registration = tournament['my_registration'] is Map
        ? Map<String, dynamic>.from(tournament['my_registration'])
        : null;
    final partner = '${tournament['my_partner'] ?? ''}';
    final rotating = format == 'americano' || format == 'mexicano';
    final status = '${tournament['status'] ?? ''}';
    final hasLive = [
      'draw_published',
      'in_progress',
      'completed',
    ].contains(status);

    return PadelCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  '${tournament['title'] ?? 'Tournoi'}',
                  style: AppTheme.displayFont(size: 23, color: AppColors.white),
                ),
              ),
              IconButton(
                tooltip: 'Voir le tournoi',
                onPressed: () => context.go('/tournois/$id'),
                icon: Icon(Icons.open_in_new, color: AppColors.gold),
              ),
            ],
          ),
          Text(
            '${dateTime(tournament['starts_at'])}${'${tournament['location'] ?? ''}'.isEmpty ? '' : ' · ${tournament['location']}'}',
            style: AppTheme.bodyFont(color: AppColors.muted, size: 12),
          ),
          if (registration?['status'] == 'pending') ...[
            const SizedBox(height: 8),
            Text(
              'Inscription en attente de validation par l’administration.',
              style: AppTheme.bodyFont(
                color: AppColors.gold,
                size: 12,
                weight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            rotating
                ? 'Partenaires tournants'
                : partner.isEmpty
                ? 'Partenaire à confirmer'
                : 'Partenaire : $partner',
            style: AppTheme.bodyFont(
              color: AppColors.white,
              weight: FontWeight.w600,
            ),
          ),
          if (registration?['status'] == 'confirmed' &&
              registration?['payment_method'] == 'pay_at_club') ...[
            const SizedBox(height: 6),
            Text(
              registration?['payment_status'] == 'paid'
                  ? 'Paiement confirm\u00e9 au club.'
                  : 'Paiement \u00e0 r\u00e9gler au club.',
              style: AppTheme.bodyFont(
                color: registration?['payment_status'] == 'paid'
                    ? AppColors.green
                    : AppColors.muted,
                size: 12,
              ),
            ),
          ],
          if (standing != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: AppColors.gold.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                '${standing['label']} · ${standing['rank']}e · ${standing['points']} pts',
                style: AppTheme.bodyFont(
                  color: AppColors.gold,
                  size: 12,
                  weight: FontWeight.w700,
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          if (matches.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                status == 'published' || status == 'registration_closed'
                    ? 'Le calendrier de vos matchs sera affiché après la publication du tableau.'
                    : 'Aucun match personnel affiché pour le moment.',
                style: AppTheme.bodyFont(color: AppColors.muted, size: 13),
              ),
            )
          else ...[
            for (final match in matches) _matchCard(match, tournament),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (hasLive)
                  OutlinedButton.icon(
                    onPressed: () => context.go('/tournois/$id/live'),
                    icon: const Icon(Icons.live_tv_outlined),
                    label: const Text('Classement en direct'),
                  ),
                PadelButton(
                  label: 'Voir le tournoi',
                  small: true,
                  onPressed: () => context.go('/tournois/$id'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.auth.isLoggedIn) {
      return PortalShell(
        auth: widget.auth,
        activeRoute: '/compte',
        child: Center(
          child: PadelCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Connectez-vous pour consulter vos matchs de tournoi.',
                ),
                const SizedBox(height: 12),
                PadelButton(
                  label: 'Se connecter',
                  onPressed: () =>
                      context.go('/connexion?redirect=/mes-matchs'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return PortalShell(
      auth: widget.auth,
      activeRoute: '/compte',
      child: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1050),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const PadelEyebrow('Espace joueur'),
                              const SizedBox(height: 8),
                              Text(
                                'MES MATCHS',
                                style: AppTheme.displayFont(
                                  size: 34,
                                  color: AppColors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Actualiser',
                          onPressed: refreshing ? null : load,
                          icon: const Icon(Icons.refresh),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Vos horaires, terrains, partenaires et résultats de tournoi.',
                      style: AppTheme.bodyFont(color: AppColors.muted),
                    ),
                    const SizedBox(height: 18),
                    if (loading)
                      const LinearProgressIndicator()
                    else if (error != null)
                      PadelCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Vos matchs sont indisponibles : $error'),
                            TextButton(
                              onPressed: load,
                              child: const Text('Réessayer'),
                            ),
                          ],
                        ),
                      )
                    else if (tournaments.isEmpty)
                      PadelCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Aucune inscription confirmée pour le moment.',
                            ),
                            const SizedBox(height: 12),
                            PadelButton(
                              label: 'Découvrir les tournois',
                              onPressed: () => context.go('/tournois'),
                            ),
                          ],
                        ),
                      )
                    else
                      for (final tournament in tournaments) ...[
                        _tournamentCard(tournament),
                        const SizedBox(height: 14),
                      ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
