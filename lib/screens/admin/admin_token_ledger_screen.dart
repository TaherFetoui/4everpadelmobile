import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/portal_shell.dart';

String tokenTransactionTypeLabel(String value) => switch (value) {
  'purchase' => 'Achat de jetons',
  'consume' => 'Utilisation · réservation',
  'restore' => 'Jetons restitués',
  'adjustment' => 'Ajustement manuel',
  _ => 'Mouvement de jetons',
};

class AdminTokenLedgerScreen extends StatefulWidget {
  final AuthState auth;

  const AdminTokenLedgerScreen({super.key, required this.auth});

  @override
  State<AdminTokenLedgerScreen> createState() => _AdminTokenLedgerScreenState();
}

class _AdminTokenLedgerScreenState extends State<AdminTokenLedgerScreen> {
  final _searchController = TextEditingController();
  final List<dynamic> _transactions = [];
  String _filter = 'all';
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  int _page = 0;
  int _requestGeneration = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = true}) async {
    if (!reset && (_loading || _loadingMore || !_hasMore)) return;
    final generation = reset ? ++_requestGeneration : _requestGeneration;
    final requestedPage = reset ? 1 : _page + 1;
    setState(() {
      _error = null;
      if (reset) {
        _loading = true;
        _loadingMore = false;
        _page = 0;
        _transactions.clear();
      } else {
        _loadingMore = true;
      }
    });

    try {
      final endpoint = Uri(
        path: 'admin.php',
        queryParameters: {
          'action': 'token_ledger',
          'page': '$requestedPage',
          'limit': '20',
          'filter': _filter,
          'q': _searchController.text.trim(),
        },
      ).toString();
      final result = await ApiClient.get(endpoint, token: widget.auth.token);
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        _transactions.addAll(
          List<dynamic>.from(result['transactions'] ?? const []),
        );
        _page = requestedPage;
        _hasMore = result['has_more'] == true;
      });
    } catch (e) {
      if (!mounted || generation != _requestGeneration) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted && generation == _requestGeneration) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  String _dateLabel(dynamic value) {
    final raw = '${value ?? ''}';
    final date = DateTime.tryParse(raw);
    return date == null ? raw : DateFormat('dd/MM/yyyy · HH:mm').format(date);
  }

  Widget _transactionContent(Map<String, dynamic> transaction, bool wide) {
    final amount = int.tryParse('${transaction['amount'] ?? 0}') ?? 0;
    final positive = amount > 0;
    final amountColor = positive ? AppColors.green : AppColors.red;
    final client = '${transaction['full_name'] ?? 'Client inconnu'}';
    final phone = '${transaction['phone'] ?? ''}'.trim();
    final note = '${transaction['note'] ?? ''}'.trim();
    final type = tokenTransactionTypeLabel(
      '${transaction['transaction_type'] ?? ''}',
    );
    final amountText =
        '${positive ? '+' : ''}$amount jeton${amount.abs() == 1 ? '' : 's'}';

    if (wide) {
      return Row(
        children: [
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(client, style: AppTheme.bodyFont(weight: FontWeight.w800)),
                if (phone.isNotEmpty)
                  Text(
                    phone,
                    style: AppTheme.bodyFont(size: 11, color: AppColors.muted),
                  ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              _dateLabel(transaction['created_at']),
              style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
            ),
          ),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  type,
                  style: AppTheme.bodyFont(size: 12, weight: FontWeight.w700),
                ),
                if (note.isNotEmpty)
                  Text(
                    note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.bodyFont(size: 11, color: AppColors.muted),
                  ),
              ],
            ),
          ),
          SizedBox(
            width: 120,
            child: Text(
              amountText,
              textAlign: TextAlign.end,
              style: AppTheme.bodyFont(
                size: 13,
                color: amountColor,
                weight: FontWeight.w800,
              ),
            ),
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: amountColor.withValues(alpha: .13),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(
            positive ? Icons.south_west_rounded : Icons.north_east_rounded,
            color: amountColor,
            size: 20,
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      client,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.bodyFont(weight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    amountText,
                    style: AppTheme.bodyFont(
                      size: 12,
                      color: amountColor,
                      weight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              if (phone.isNotEmpty)
                Text(
                  phone,
                  style: AppTheme.bodyFont(size: 11, color: AppColors.muted),
                ),
              const SizedBox(height: 4),
              Text(
                type,
                style: AppTheme.bodyFont(size: 12, weight: FontWeight.w700),
              ),
              Text(
                _dateLabel(transaction['created_at']),
                style: AppTheme.bodyFont(size: 11, color: AppColors.muted),
              ),
              if (note.isNotEmpty)
                Text(
                  note,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyFont(size: 11, color: AppColors.muted),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _transactionList(bool wide) {
    if (wide) {
      return PadelCard(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  _header('CLIENT', 2),
                  _header('DATE', 2),
                  _header('MOUVEMENT', 3),
                  SizedBox(
                    width: 120,
                    child: Text(
                      'MONTANT',
                      textAlign: TextAlign.end,
                      style: AppTheme.bodyFont(
                        color: AppColors.muted,
                        size: 11,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            for (var i = 0; i < _transactions.length; i++) ...[
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                child: _transactionContent(
                  Map<String, dynamic>.from(_transactions[i] as Map),
                  true,
                ),
              ),
              if (i < _transactions.length - 1) const Divider(height: 1),
            ],
          ],
        ),
      );
    }

    return Column(
      children: [
        for (var i = 0; i < _transactions.length; i++) ...[
          if (i > 0) const SizedBox(height: 9),
          PadelCard(
            padding: const EdgeInsets.all(13),
            child: _transactionContent(
              Map<String, dynamic>.from(_transactions[i] as Map),
              false,
            ),
          ),
        ],
      ],
    );
  }

  Widget _header(String label, int flex) => Expanded(
    flex: flex,
    child: Text(
      label,
      style: AppTheme.bodyFont(
        size: 11,
        color: AppColors.muted,
        weight: FontWeight.w700,
      ),
    ),
  );

  Widget _filterChip(String label, String value) => ChoiceChip(
    label: Text(label),
    selected: _filter == value,
    selectedColor: AppColors.gold.withValues(alpha: .18),
    side: BorderSide(color: _filter == value ? AppColors.gold : AppColors.line),
    onSelected: _filter == value
        ? null
        : (_) {
            setState(() => _filter = value);
            _load();
          },
  );

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 1040;
    return AdminShell(
      auth: widget.auth,
      activeRoute: adminTokenLedgerRoute,
      title: 'Historique des jetons',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isWide)
                    Text(
                      'Historique des jetons',
                      style: AppTheme.bodyFont(
                        size: 24,
                        weight: FontWeight.w800,
                      ),
                    ),
                  Text(
                    '${_transactions.length} mouvement${_transactions.length == 1 ? '' : 's'} chargé${_transactions.length == 1 ? '' : 's'}',
                    style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
                  ),
                ],
              ),
              IconButton(
                tooltip: 'Actualiser l’historique',
                onPressed: _loading ? null : () => _load(),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _load(),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Rechercher un client ou un mouvement',
              suffixIcon: IconButton(
                tooltip: 'Rechercher',
                onPressed: _loading ? null : () => _load(),
                icon: const Icon(Icons.arrow_forward),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _filterChip('Tout', 'all'),
              _filterChip('Jetons reçus', 'credit'),
              _filterChip('Jetons utilisés', 'debit'),
            ],
          ),
          if (_loading && _transactions.isEmpty)
            Padding(
              padding: const EdgeInsets.all(28),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.gold),
              ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: PadelCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _error!,
                        style: AppTheme.bodyFont(
                          color: AppColors.red,
                          size: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PadelButton(
                      label: 'Réessayer',
                      small: true,
                      secondary: true,
                      onPressed: _loading ? null : () => _load(),
                    ),
                  ],
                ),
              ),
            ),
          if (_transactions.isEmpty && !_loading && _error == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  'Aucun mouvement de jetons à afficher.',
                  style: AppTheme.bodyFont(color: AppColors.muted),
                ),
              ),
            ),
          if (_transactions.isNotEmpty)
            LayoutBuilder(
              builder: (context, constraints) =>
                  _transactionList(constraints.maxWidth >= 820),
            ),
          if (_loadingMore)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Center(
                child: CircularProgressIndicator(
                  color: AppColors.gold,
                  strokeWidth: 2,
                ),
              ),
            ),
          if (_hasMore && !_loadingMore)
            Align(
              alignment: Alignment.center,
              child: PadelButton(
                label: 'Charger plus de mouvements',
                small: true,
                secondary: true,
                onPressed: () => _load(reset: false),
              ),
            ),
        ],
      ),
    );
  }
}
