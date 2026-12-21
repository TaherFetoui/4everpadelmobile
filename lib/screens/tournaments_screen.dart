import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/services/api_client.dart';
import '../core/theme/app_theme.dart';
import '../widgets/portal_shell.dart';

class TournamentsScreen extends StatefulWidget {
  final AuthState auth;
  const TournamentsScreen({super.key, required this.auth});

  @override
  State<TournamentsScreen> createState() => _TournamentsScreenState();
}

class _TournamentsScreenState extends State<TournamentsScreen> {
  List<Map<String, dynamic>> tournaments = [];
  bool loading = true;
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
      final response = await ApiClient.get('tournaments.php?action=public');
      if (mounted) {
        setState(() {
          tournaments = List<Map<String, dynamic>>.from(
            (response['tournaments'] as List).map(
              (item) => Map<String, dynamic>.from(item),
            ),
          );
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
    if (date == null) return 'Date à confirmer';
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

  String statusLabel(Map<String, dynamic> tournament) {
    final status = '${tournament['status']}';
    if (status == 'published') {
      if (tournament['registration_open'] == true) {
        return 'Inscriptions ouvertes';
      }
      if ((int.tryParse('${tournament['remaining_capacity']}') ?? 0) == 0) {
        return 'Complet';
      }
      final opensAt = DateTime.tryParse(
        '${tournament['registration_opens_at']}',
      );
      if (opensAt != null && DateTime.now().isBefore(opensAt)) {
        return 'Inscriptions bientôt';
      }
      return 'Inscriptions fermées';
    }
    return switch (status) {
      'registration_closed' => 'Inscriptions fermées',
      'draw_published' => 'Tableau publié',
      'in_progress' => 'En cours',
      'completed' => 'Terminé',
      'cancelled' => 'Annulé',
      _ => status,
    };
  }

  Widget tournamentCard(Map<String, dynamic> tournament) {
    final capacity = int.tryParse('${tournament['capacity']}') ?? 0;
    final remaining =
        int.tryParse('${tournament['remaining_capacity']}') ?? capacity;
    final fee = double.tryParse('${tournament['entry_fee_tnd']}') ?? 0;
    final canRegister = tournament['registration_open'] == true;
    return PadelCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.emoji_events_outlined, color: AppColors.gold),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  statusLabel(tournament),
                  style: AppTheme.bodyFont(
                    size: 12,
                    color: canRegister ? AppColors.green : AppColors.muted,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${tournament['title']}',
            style: AppTheme.displayFont(size: 23, color: AppColors.white),
          ),
          const SizedBox(height: 8),
          Text(
            '${tournament['description']}',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.bodyFont(size: 13, color: AppColors.muted),
          ),
          const SizedBox(height: 14),
          _TournamentFact(
            icon: Icons.calendar_month_outlined,
            text: dateLabel(tournament['starts_at']),
          ),
          if ('${tournament['location']}'.isNotEmpty)
            _TournamentFact(
              icon: Icons.place_outlined,
              text: '${tournament['location']}',
            ),
          _TournamentFact(
            icon: Icons.groups_outlined,
            text:
                [
                  'americano',
                  'mexicano',
                ].contains(tournament['competition_format'])
                ? 'Inscription individuelle, partenaires tournants'
                : entryLabel('${tournament['entry_mode']}'),
          ),
          _TournamentFact(
            icon: Icons.account_tree_outlined,
            text: formatLabel('${tournament['competition_format']}'),
          ),
          _TournamentFact(
            icon: Icons.payments_outlined,
            text: fee == 0
                ? 'Gratuit'
                : '${fee.toStringAsFixed(3)} TND / joueur',
          ),
          _TournamentFact(
            icon: Icons.event_seat_outlined,
            text: canRegister
                ? '$remaining place(s) restante(s)'
                : statusLabel(tournament),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                if ([
                  'draw_published',
                  'in_progress',
                  'completed',
                ].contains(tournament['status']))
                  OutlinedButton.icon(
                    onPressed: () =>
                        context.go('/tournois/${tournament['id']}/live'),
                    icon: const Icon(Icons.live_tv_outlined),
                    label: const Text('Direct'),
                  ),
                PadelButton(
                  label: 'Voir le tournoi',
                  small: true,
                  onPressed: () => context.go('/tournois/${tournament['id']}'),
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
    return PortalShell(
      auth: widget.auth,
      activeRoute: '/tournois',
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('Tournois', style: AppTheme.displayFont(size: 34)),
                    if (widget.auth.isLoggedIn)
                      PadelButton(
                        label: 'Mes matchs',
                        small: true,
                        secondary: true,
                        icon: Icons.calendar_month_outlined,
                        onPressed: () => context.go('/mes-matchs'),
                      ),
                    IconButton(
                      tooltip: 'Actualiser',
                      onPressed: loading ? null : load,
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
                Text(
                  'Découvrez les prochains tournois 4EVER PADEL et inscrivez-vous.',
                  style: AppTheme.bodyFont(color: AppColors.muted),
                ),
                const SizedBox(height: 20),
                if (loading) const LinearProgressIndicator(),
                if (error != null)
                  PadelCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Tournois indisponibles : $error'),
                        TextButton(
                          onPressed: load,
                          child: const Text('Réessayer'),
                        ),
                      ],
                    ),
                  )
                else if (!loading && tournaments.isEmpty)
                  const PadelCard(
                    child: Text('Aucun tournoi publié pour le moment.'),
                  )
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth >= 900
                          ? 3
                          : constraints.maxWidth >= 580
                          ? 2
                          : 1;
                      final width =
                          (constraints.maxWidth - 14 * (columns - 1)) / columns;
                      return Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: [
                          for (final tournament in tournaments)
                            SizedBox(
                              width: width,
                              child: tournamentCard(tournament),
                            ),
                        ],
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TournamentFact extends StatelessWidget {
  final IconData icon;
  final String text;
  const _TournamentFact({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Icon(icon, size: 16, color: AppColors.gold),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
          ),
        ),
      ],
    ),
  );
}
