import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/services/api_client.dart';
import '../core/theme/app_theme.dart';

/// Historique réel en base MySQL. Sans userId, l'API identifie le client
/// exclusivement à partir du jeton d'authentification.
class TokenHistoryPanel extends StatefulWidget {
  final String? token;
  final int? userId;
  final bool compact;
  const TokenHistoryPanel({super.key, required this.token, this.userId, this.compact = false});

  @override
  State<TokenHistoryPanel> createState() => _TokenHistoryPanelState();
}

class _TokenHistoryPanelState extends State<TokenHistoryPanel> {
  List<dynamic> _items = [];
  bool _loading = false;
  bool _hasMore = false;
  int _page = 0;
  int _generation = 0;
  int _balance = 0;
  String _filter = 'all';
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetch(reset: true);
  }

  @override
  void didUpdateWidget(covariant TokenHistoryPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId || oldWidget.token != widget.token) {
      _fetch(reset: true);
    }
  }

  Future<void> _fetch({required bool reset}) async {
    if (_loading && !reset) return;
    final generation = reset ? ++_generation : _generation;
    final targetPage = reset ? 1 : _page + 1;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _items = [];
        _page = 0;
      }
    });
    try {
      final endpoint = widget.userId == null
          ? 'auth.php?action=token_history&page=$targetPage&limit=10&filter=$_filter'
          : 'admin.php?action=token_history&user_id=${widget.userId}&page=$targetPage&limit=10&filter=$_filter';
      final result = await ApiClient.get(endpoint, token: widget.token);
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = [..._items, ...List<dynamic>.from(result['transactions'] ?? [])];
        _balance = int.tryParse('${result['balance'] ?? 0}') ?? 0;
        _page = targetPage;
        _hasMore = result['has_more'] == true;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          runSpacing: 12,
          spacing: 14,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('HISTORIQUE DES JETONS', style: AppTheme.displayFont(size: widget.compact ? 25 : 30)),
                const SizedBox(height: 4),
                Text('Ajouts, retraits, réservations et remboursements',
                    style: AppTheme.bodyFont(size: 12, color: AppColors.muted)),
              ],
            ),
            Wrap(
              spacing: 7,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.gold.withValues(alpha: .35)),
                  ),
                  child: Text('$_balance jeton${_balance == 1 ? '' : 's'}',
                      style: AppTheme.bodyFont(color: AppColors.gold, weight: FontWeight.w800)),
                ),
                IconButton(
                  tooltip: 'Actualiser l’historique',
                  onPressed: _loading ? null : () => _fetch(reset: true),
                  icon:  Icon(Icons.refresh_rounded, color: AppColors.muted),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 17),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _choice('Tout', 'all'),
            _choice('Jetons reçus', 'credit'),
            _choice('Jetons utilisés', 'debit'),
          ],
        ),
        const SizedBox(height: 14),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(_error!, style: AppTheme.bodyFont(color: AppColors.red, size: 12)),
              PadelButton(label: 'Réessayer', small: true, secondary: true,
                  onPressed: () => _fetch(reset: _page == 0)),
            ]),
          ),
        if (_items.isEmpty && !_loading && _error == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
               Icon(Icons.receipt_long_outlined, size: 34, color: AppColors.muted),
              const SizedBox(height: 8),
              Text('Aucun mouvement à afficher.', style: AppTheme.bodyFont(color: AppColors.muted)),
            ])),
          ),
        ..._items.map((item) {
          final movement = Map<String, dynamic>.from(item);
          final amount = int.tryParse('${movement['amount'] ?? 0}') ?? 0;
          final isCredit = amount > 0;
          final color = isCredit ? AppColors.adaptive(const Color(0xFF7DE9B1), const Color(0xFF18784A)) : AppColors.red;
          final date = DateTime.tryParse('${movement['created_at'] ?? ''}');
          final when = date == null ? '${movement['created_at'] ?? ''}' : DateFormat('dd/MM/yyyy · HH:mm').format(date);
          final description = '${movement['note'] ?? ''}'.trim();
          final type = '${movement['transaction_type'] ?? ''}';
          final label = type == 'consume' ? 'Réservation payée en jeton'
              : type == 'restore' ? 'Jeton restitué'
              : isCredit ? 'Crédit de jetons' : 'Débit de jetons';
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.ink.withValues(alpha: .72),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.line.withValues(alpha: .7)),
            ),
            child: Row(children: [
              Container(
                width: 39, height: 39,
                decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(11)),
                child: Icon(isCredit ? Icons.south_west_rounded : Icons.north_east_rounded, color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: AppTheme.bodyFont(size: 13, weight: FontWeight.w800)),
                Text(when,
                    style: AppTheme.bodyFont(size: 11, color: AppColors.muted)),
                if (description.isNotEmpty)
                  Text(description, style: AppTheme.bodyFont(size: 11, color: AppColors.muted),
                      maxLines: 2, overflow: TextOverflow.ellipsis),
              ])),
              const SizedBox(width: 8),
              Text('${isCredit ? '+' : ''}$amount', style: AppTheme.displayFont(size: 26, color: color)),
            ]),
          );
        }),
        if (_loading)  Padding(
          padding: EdgeInsets.all(14),
          child: Center(child: CircularProgressIndicator(color: AppColors.gold, strokeWidth: 2)),
        ),
        if (_hasMore && !_loading)
          Align(alignment: Alignment.center, child: PadelButton(
            label: 'Charger plus de mouvements', small: true, secondary: true,
            onPressed: () => _fetch(reset: false),
          )),
      ],
    );
    return widget.compact ? content : PadelCard(child: content);
  }

  Widget _choice(String label, String value) {
    final selected = _filter == value;
    return OutlinedButton(
      onPressed: () {
        if (selected) return;
        _filter = value;
        _fetch(reset: true);
      },
      style: OutlinedButton.styleFrom(
        foregroundColor: selected ? AppColors.onAccent : AppColors.muted,
        backgroundColor: selected ? AppColors.gold : Colors.transparent,
        side: BorderSide(color: selected ? AppColors.gold : AppColors.line),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: Text(label, style: AppTheme.bodyFont(size: 11, weight: FontWeight.w800,
          color: selected ? AppColors.onAccent : AppColors.muted)),
    );
  }
}
