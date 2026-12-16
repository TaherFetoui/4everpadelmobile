import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/services/api_client.dart';

/// Independent from the selected planning date: live club-wide operational snapshot.
class DashboardOverview extends StatefulWidget {
  final AuthState auth;
  const DashboardOverview({super.key, required this.auth});
  @override
  State<DashboardOverview> createState() => _DashboardOverviewState();
}

class _DashboardOverviewState extends State<DashboardOverview> {
  Map<String, dynamic>? stats;
  String? date;
  List<String> manualActivity = const [];
  bool busy = false, failed = false;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    refresh();
    timer = Timer.periodic(const Duration(seconds: 45), (_) => refresh());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    if (busy || !mounted) return;
    setState(() => busy = true);
    try {
      final result = await ApiClient.get(
        'dashboard_overview.php',
        token: widget.auth.token,
      );
      if (!mounted) return;
      setState(() {
        stats = Map<String, dynamic>.from(result['stats'] as Map);
        date = result['date']?.toString();
        final activity = result['manual_activity'];
        manualActivity = activity is List
            ? activity.map((item) => item.toString()).toList()
            : const [];
        failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String value(String key, {bool money = false}) {
    final n = num.tryParse('${stats?[key]}');
    if (n == null) return '—';
    return money
        ? '${NumberFormat('#,##0.000', 'fr_FR').format(n)} DT'
        : NumberFormat.decimalPattern('fr_FR').format(n);
  }

  Widget metric(
    String label,
    String key, {
    bool money = false,
    bool alert = false,
  }) {
    final theme = Theme.of(context);
    final n = num.tryParse('${stats?[key]}') ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: Text(label, style: theme.textTheme.bodySmall)),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              value(key, money: money),
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: alert && n > 0 ? theme.colorScheme.error : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget section(
    String title,
    IconData icon,
    String route,
    List<Widget> children,
  ) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor.withValues(alpha: .35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: theme.colorScheme.primary),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (widget.auth.canRoute(route))
                IconButton(
                  onPressed: () => context.go(route),
                  tooltip: 'Ouvrir $title',
                  icon: const Icon(Icons.arrow_forward, size: 17),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const Divider(height: 8),
          ...children,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final parsed = DateTime.tryParse(date ?? '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Vue d’ensemble',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            IconButton(
              onPressed: busy ? null : refresh,
              tooltip: 'Actualiser les indicateurs',
              icon: const Icon(Icons.refresh, size: 19),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        Text(
          parsed == null
              ? 'Activité du club'
              : 'Club · ${DateFormat('dd/MM/yyyy').format(parsed)}',
          style: theme.textTheme.bodySmall,
        ),
        if (busy) const LinearProgressIndicator(minHeight: 2),
        if (failed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              stats == null
                  ? 'Indicateurs indisponibles. Réessayez.'
                  : 'Actualisation impossible · dernières données affichées.',
              style: TextStyle(fontSize: 12, color: theme.colorScheme.error),
            ),
          ),
        if (stats != null && stats!.values.any((v) => v == null))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              '— : donnée indisponible',
              style: theme.textTheme.bodySmall,
            ),
          ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, box) {
            final sections = [
              section(
                'Jetons & clients',
                Icons.toll_outlined,
                '/admin/utilisateurs',
                [
                  metric('Jetons en circulation', 'tokens_balance'),
                  metric('Clients avec jetons', 'clients_with_tokens'),
                  metric('Jetons crédités aujourd’hui', 'tokens_added_today'),
                  metric(
                    'Paiements en jetons aujourd’hui',
                    'tokens_paid_today',
                  ),
                ],
              ),
              if (widget.auth.can('clients'))
                section(
                  'Mes mouvements de jetons aujourd’hui',
                  Icons.history,
                  adminTokenLedgerRoute,
                  [
                    metric('Jetons ajoutés', 'manual_added_today'),
                    metric('Jetons retirés', 'manual_removed_today'),
                    const Divider(height: 12),
                    if (stats?['manual_added_today'] == null ||
                        stats?['manual_removed_today'] == null)
                      Text(
                        'Historique indisponible. Actualisez ou vérifiez la configuration du serveur.',
                        style: theme.textTheme.bodySmall,
                      )
                    else if (manualActivity.isEmpty)
                      Text(
                        'Aucun mouvement aujourd’hui.',
                        style: theme.textTheme.bodySmall,
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 320),
                        child: ListView.separated(
                          primary: false,
                          shrinkWrap: true,
                          itemCount: manualActivity.length,
                          separatorBuilder: (_, __) =>
                              const Divider(height: 12),
                          itemBuilder: (context, index) {
                            final entry = manualActivity[index];
                            final parts = entry.split('  |  ');
                            if (parts.length < 3)
                              return Text(
                                entry,
                                style: theme.textTheme.bodySmall,
                              );
                            final removed = parts[1].startsWith('-');
                            final accountAndNote = parts.skip(2).join('  |  ');
                            final detail = accountAndNote.split(' — ');
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  detail.first,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 3,
                                  children: [
                                    Text(
                                      parts[1],
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: removed
                                            ? theme.colorScheme.error
                                            : Colors.green.shade600,
                                      ),
                                    ),
                                    Text(
                                      parts[0],
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                                if (detail.length > 1)
                                  Text(
                                    detail.skip(1).join(' — '),
                                    style: theme.textTheme.bodySmall,
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                  ],
                ),
              section(
                'Encaissements & crédits',
                Icons.account_balance_wallet_outlined,
                '/admin/finances',
                [
                  metric(
                    'Matchs encaissés aujourd’hui',
                    'match_cash_today',
                    money: true,
                  ),
                  metric(
                    'Matchs à régler (total)',
                    'match_pending',
                    money: true,
                    alert: true,
                  ),
                  metric(
                    'Crédits jetons (total)',
                    'token_credit_due',
                    money: true,
                    alert: true,
                  ),
                  metric('Clients débiteurs (jetons)', 'clients_owing_tokens'),
                ],
              ),
              section('Buvette', Icons.local_cafe_outlined, '/admin/buvette', [
                metric('Encaissé aujourd’hui', 'buvette_today', money: true),
                metric(
                  'Consommations à régler',
                  'buvette_pending',
                  money: true,
                  alert: true,
                ),
                metric(
                  'Produits en stock faible (≤ 5)',
                  'low_stock',
                  alert: true,
                ),
              ]),
              section(
                'Abonnements',
                Icons.people_outline,
                '/admin/abonnements',
                [
                  metric('Clients actifs', 'active_clients'),
                  metric('Abonnements actifs', 'active_subscriptions'),
                ],
              ),
            ];
            final cols = box.maxWidth >= 680 ? 2 : 1;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in sections)
                  SizedBox(
                    width: (box.maxWidth - 8 * (cols - 1)) / cols,
                    child: s,
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 5),
        Text(
          'Indicateurs du jour et soldes globaux, indépendants de la date du planning. Actualisation automatique.',
          style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
        ),
      ],
    );
  }
}
