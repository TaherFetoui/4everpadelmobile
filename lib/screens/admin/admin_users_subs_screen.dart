import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/portal_shell.dart';
import '../../widgets/token_history_panel.dart';
import '../../widgets/admin_responsive_widgets.dart';

class AdminUsersScreen extends StatefulWidget {
  final AuthState auth;
  const AdminUsersScreen({super.key, required this.auth});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  int _requestId = 0;
  List<dynamic> _users = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  int _page = 0;
  String _tokenSort = "recent", _tokenFilter = "all";
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    if (more && (_loading || _loadingMore || !_hasMore)) return;
    final requestId = ++_requestId;
    final requestedPage = more ? _page + 1 : 1;
    setState(() {
      if (more) {
        _loadingMore = true;
      } else {
        _loading = true;
      }
      _error = null;
    });
    try {
      final q = Uri.encodeComponent(_searchCtrl.text.trim());
      final result = await ApiClient.get(
        'admin.php?action=users&q=$q&page=$requestedPage&limit=40&token_sort=$_tokenSort&token_filter=$_tokenFilter',
        token: widget.auth.token,
      );
      if (!mounted || requestId != _requestId) return;
      setState(() {
        final incoming = List<dynamic>.from(result['users'] ?? []);
        _users = more ? [..._users, ...incoming] : incoming;
        _page = requestedPage;
        _hasMore = result['has_more'] == true;
        _loading = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = e.toString();
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  Future<void> _settleCredit(Map<String, dynamic> user) async {
    final ctrl = TextEditingController(text: '${user['token_credit_due']}');
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Régler le crédit jetons'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Montant encaissé (TND)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (result == null || !mounted) return;
    try {
      await ApiClient.post('admin.php?action=settle_token_credit', {
        'user_id': user['id'],
        'amount': double.tryParse(result.replaceAll(',', '.')) ?? 0,
      }, token: widget.auth.token);
      if (mounted) await _load();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _manageTokens(Map<String, dynamic> user) async {
    final uid = int.tryParse('${user['id']}') ?? 0;
    if (uid <= 0) return;
    final amountCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    String direction = 'add';
    String saleType = 'adjustment';
    final priceCtrl = TextEditingController();
    bool saving = false;
    String? error;
    String? success;
    int currentBalance = int.tryParse('${user['reservation_tokens']}') ?? 0;
    int historyVersion = 0;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, updateDialog) => Dialog(
          backgroundColor: AppColors.dark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(21),
            side: BorderSide(color: AppColors.line),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 780,
              maxHeight: MediaQuery.of(ctx).size.height * .88,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const PadelEyebrow(
                            'Fiche du joueur · Gestion des jetons',
                          ),
                          const SizedBox(height: 9),
                          Text(
                            '${user['full_name']}',
                            style: AppTheme.displayFont(size: 33),
                          ),
                          Text(
                            '${user['phone']} · ${user['email']}',
                            style: AppTheme.bodyFont(
                              size: 12,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.gold.withValues(alpha: .12),
                          border: Border.all(
                            color: AppColors.gold.withValues(alpha: .35),
                          ),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'SOLDE ACTUEL',
                              style: AppTheme.bodyFont(
                                size: 10,
                                color: AppColors.muted,
                              ),
                            ),
                            Text(
                              '$currentBalance JETONS',
                              style: AppTheme.displayFont(
                                size: 27,
                                color: AppColors.gold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.ink,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'GESTION DU SOLDE',
                          style: AppTheme.displayFont(size: 22),
                        ),
                        const SizedBox(height: 10),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(
                              value: 'add',
                              label: Text('Ajouter'),
                              icon: Icon(Icons.add_circle_outline),
                            ),
                            ButtonSegment(
                              value: 'remove',
                              label: Text('Retirer'),
                              icon: Icon(Icons.remove_circle_outline),
                            ),
                            ButtonSegment(
                              value: 'set',
                              label: Text('Définir le solde'),
                              icon: Icon(Icons.edit_outlined),
                            ),
                          ],
                          selected: {direction},
                          onSelectionChanged: saving
                              ? null
                              : (v) => updateDialog(() {
                                  direction = v.first;
                                  saleType = 'adjustment';
                                  error = null;
                                  success = null;
                                }),
                        ),
                        const SizedBox(height: 13),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            SizedBox(
                              width: 150,
                              child: TextField(
                                controller: amountCtrl,
                                keyboardType: TextInputType.number,
                                enabled: !saving,
                                onChanged: (_) => updateDialog(() {}),
                                decoration: InputDecoration(
                                  labelText: direction == 'set'
                                      ? 'Solde final souhaité'
                                      : 'Quantité de jetons',
                                ),
                              ),
                            ),
                            SizedBox(
                              width: MediaQuery.of(ctx).size.width < 480
                                  ? 240
                                  : 380,
                              child: TextField(
                                controller: reasonCtrl,
                                maxLength: 160,
                                decoration: const InputDecoration(
                                  labelText:
                                      'Commentaire / motif (obligatoire)',
                                  hintText: 'Ex. Recharge de 5 jetons au club',
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (direction == 'add') ...[
                          DropdownButtonFormField<String>(
                            initialValue: saleType,
                            decoration: const InputDecoration(
                              labelText: 'Type de crédit de jetons',
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'adjustment',
                                child: Text('Ajustement / offert'),
                              ),
                              DropdownMenuItem(
                                value: 'cash',
                                child: Text('Achat payé en espèces'),
                              ),
                              DropdownMenuItem(
                                value: 'credit',
                                child: Text('Achat à crédit (non réglé)'),
                              ),
                            ],
                            onChanged: saving
                                ? null
                                : (v) => updateDialog(
                                    () => saleType = v ?? 'adjustment',
                                  ),
                          ),
                          if (saleType != 'adjustment')
                            TextField(
                              controller: priceCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Montant total de la vente (TND)',
                              ),
                            ),
                        ],
                        if (int.tryParse(amountCtrl.text.trim()) != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Text(
                              'Solde actuel : $currentBalance → Solde prévu : ${direction == 'set' ? int.parse(amountCtrl.text.trim()) : currentBalance + (direction == 'add' ? 1 : -1) * int.parse(amountCtrl.text.trim())} jetons',
                              style: AppTheme.bodyFont(
                                weight: FontWeight.w700,
                                color: AppColors.gold,
                              ),
                            ),
                          ),
                        if (error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              error!,
                              style: AppTheme.bodyFont(
                                color: AppColors.red,
                                size: 12,
                              ),
                            ),
                          ),
                        if (success != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              success!,
                              style: AppTheme.bodyFont(
                                color: AppColors.gold,
                                size: 12,
                              ),
                            ),
                          ),
                        PadelButton(
                          label: direction == 'set'
                              ? 'Définir le solde'
                              : direction == 'add'
                              ? 'Créditer le compte'
                              : 'Débiter le compte',
                          icon: direction == 'set'
                              ? Icons.edit_outlined
                              : direction == 'add'
                              ? Icons.add
                              : Icons.remove,
                          small: true,
                          danger: direction == 'remove',
                          loading: saving,
                          onPressed: saving
                              ? null
                              : () async {
                                  if (saving) return;
                                  final quantity =
                                      int.tryParse(amountCtrl.text.trim()) ??
                                      -1;
                                  final note = reasonCtrl.text.trim();
                                  if (quantity < (direction == 'set' ? 0 : 1) ||
                                      quantity >
                                          (direction == 'set'
                                              ? 1000000
                                              : 1000) ||
                                      note.length < 3) {
                                    updateDialog(
                                      () => error = direction == 'set'
                                          ? 'Saisissez un solde de 0 à 1000000 et un motif valide.'
                                          : 'Saisissez 1 à 1000 jetons et un motif de 3 caractères minimum.',
                                    );
                                    return;
                                  }
                                  updateDialog(() {
                                    saving = true;
                                    error = null;
                                    success = null;
                                  });
                                  try {
                                    final result = await ApiClient.post(
                                      direction == 'set'
                                          ? 'admin.php?action=set_tokens'
                                          : 'admin.php?action=adjust_tokens',
                                      direction == 'set'
                                          ? {
                                              'user_id': uid,
                                              'tokens': quantity,
                                              'note': note,
                                            }
                                          : {
                                              'user_id': uid,
                                              'amount': direction == 'add'
                                                  ? quantity
                                                  : -quantity,
                                              'note': note,
                                              'sale_type': direction == 'add'
                                                  ? saleType
                                                  : 'adjustment',
                                              'sale_amount':
                                                  double.tryParse(
                                                    priceCtrl.text.replaceAll(
                                                      ',',
                                                      '.',
                                                    ),
                                                  ) ??
                                                  0,
                                            },
                                      token: widget.auth.token,
                                    );
                                    if (!ctx.mounted) return;
                                    updateDialog(() {
                                      saving = false;
                                      currentBalance =
                                          int.tryParse('${result['tokens']}') ??
                                          currentBalance;
                                      historyVersion++;
                                      success =
                                          'Mouvement enregistré. Nouveau solde : $currentBalance jetons.';
                                      reasonCtrl.clear();
                                      amountCtrl.clear();
                                      priceCtrl.clear();
                                    });
                                  } catch (e) {
                                    if (!ctx.mounted) return;
                                    updateDialog(() {
                                      saving = false;
                                      error = e.toString();
                                    });
                                  }
                                },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  TokenHistoryPanel(
                    key: ValueKey('tokens-$uid-$historyVersion'),
                    token: widget.auth.token,
                    userId: uid,
                    compact: true,
                  ),
                  const SizedBox(height: 15),
                  Align(
                    alignment: Alignment.centerRight,
                    child: PadelButton(
                      label: 'Fermer',
                      secondary: true,
                      small: true,
                      onPressed: saving ? null : () => Navigator.pop(ctx),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    amountCtrl.dispose();
    reasonCtrl.dispose();
    priceCtrl.dispose();
    if (mounted) _load();
  }

  Future<void> _openUserDialog([Map<String, dynamic>? user]) async {
    final nameCtrl = TextEditingController(text: '${user?['full_name'] ?? ''}');
    final emailCtrl = TextEditingController(text: '${user?['email'] ?? ''}');
    final phoneCtrl = TextEditingController(text: '${user?['phone'] ?? ''}');
    final passCtrl = TextEditingController();
    String role = 'client';
    bool saving = false;
    String? error;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, updateDialog) => AlertDialog(
          backgroundColor: AppColors.dark,
          title: Text(
            user == null ? 'NOUVEAU CLIENT' : 'MODIFIER LE CLIENT',
            style: AppTheme.displayFont(size: 29),
          ),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 430,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Nom complet'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    decoration: const InputDecoration(labelText: 'Téléphone'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: user == null
                          ? 'Mot de passe'
                          : 'Nouveau mot de passe (optionnel)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: role,
                    dropdownColor: AppColors.dark,
                    decoration: const InputDecoration(labelText: 'Rôle'),
                    items: const [
                      DropdownMenuItem(value: 'client', child: Text('Client')),
                    ],
                    onChanged: (v) => updateDialog(() => role = v ?? 'client'),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        error!,
                        style: AppTheme.bodyFont(
                          color: AppColors.red,
                          size: 12,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx, false),
              child: const Text('Annuler'),
            ),
            PadelButton(
              label: 'Enregistrer',
              loading: saving,
              small: true,
              onPressed: saving
                  ? null
                  : () async {
                      updateDialog(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        await ApiClient.post('admin.php?action=save_user', {
                          if (user != null) 'id': int.parse('${user['id']}'),
                          'full_name': nameCtrl.text.trim(),
                          'email': emailCtrl.text.trim(),
                          'phone': phoneCtrl.text.trim(),
                          'role': role,
                          if (passCtrl.text.isNotEmpty)
                            'password': passCtrl.text,
                        }, token: widget.auth.token);
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        if (ctx.mounted)
                          updateDialog(() {
                            error = e.toString();
                            saving = false;
                          });
                      }
                    },
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    emailCtrl.dispose();
    phoneCtrl.dispose();
    passCtrl.dispose();
    if (saved == true && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final noTokens = _users.where((user) {
      return (int.tryParse('${user['reservation_tokens']}') ?? 0) <= 0;
    }).length;
    final withCredit = _users.where((user) {
      return (double.tryParse('${user['token_credit_due']}') ?? 0) > 0;
    }).length;
    return AdminShell(
      auth: widget.auth,
      activeRoute: '/admin/utilisateurs',
      title: 'Clients & Jetons',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdminPageHeader(
            title: 'Clients & jetons',
            subtitle:
                'Retrouvez un client, consultez son solde ou gérez ses jetons.',
            actions: [
              if (widget.auth.isOwner)
                PadelButton(
                  label: '+ Ajouter un client',
                  icon: Icons.person_add_alt_1_outlined,
                  small: true,
                  onPressed: () => _openUserDialog(),
                ),
            ],
          ),
          const SizedBox(height: 18),
          if (!_loading && _error == null)
            AdminSummaryCards(
              items: [
                AdminSummaryItem(
                  label: 'Clients affichés',
                  value: '${_users.length}',
                  icon: Icons.people_outline,
                ),
                AdminSummaryItem(
                  label: 'Sans jetons',
                  value: '$noTokens',
                  icon: Icons.toll_outlined,
                  color: AppColors.muted,
                ),
                AdminSummaryItem(
                  label: 'Avec crédit à régler',
                  value: '$withCredit',
                  icon: Icons.payments_outlined,
                  color: AppColors.red,
                ),
              ],
            )
          else
            const SizedBox.shrink(),
          const SizedBox(height: 14),
          PadelCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final search = TextField(
                      controller: _searchCtrl,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        labelText: 'Nom, téléphone ou e-mail',
                        hintText: 'Ex. Mohamed, 26 073 118…',
                      ),
                      onChanged: (_) {
                        _debounce?.cancel();
                        _debounce = Timer(
                          const Duration(milliseconds: 380),
                          _load,
                        );
                      },
                      onSubmitted: (_) {
                        _debounce?.cancel();
                        _load();
                      },
                    );
                    final action = PadelButton(
                      label: 'Rechercher',
                      icon: Icons.search_rounded,
                      small: true,
                      onPressed: _load,
                    );
                    if (constraints.maxWidth < 520) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [search, const SizedBox(height: 10), action],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: search),
                        const SizedBox(width: 10),
                        action,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    SizedBox(
                      width: 220,
                      child: DropdownButtonFormField<String>(
                        initialValue: _tokenSort,
                        decoration: const InputDecoration(
                          labelText: 'Trier les clients',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'recent',
                            child: Text('Plus récents'),
                          ),
                          DropdownMenuItem(
                            value: 'desc',
                            child: Text('Jetons décroissants'),
                          ),
                          DropdownMenuItem(
                            value: 'asc',
                            child: Text('Jetons croissants'),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() => _tokenSort = value ?? 'recent');
                          _load();
                        },
                      ),
                    ),
                    SizedBox(
                      width: 220,
                      child: DropdownButtonFormField<String>(
                        initialValue: _tokenFilter,
                        decoration: const InputDecoration(
                          labelText: 'Filtrer les clients',
                        ),
                        items: const [
                          DropdownMenuItem(value: 'all', child: Text('Tous')),
                          DropdownMenuItem(
                            value: 'zero',
                            child: Text('Sans jetons'),
                          ),
                          DropdownMenuItem(
                            value: 'positive',
                            child: Text('Avec jetons'),
                          ),
                          DropdownMenuItem(
                            value: 'credit',
                            child: Text('Avec crédit à régler'),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() => _tokenFilter = value ?? 'all');
                          _load();
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (!_loading && _error == null && _users.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 9,
              runSpacing: 7,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Icon(Icons.people_outline, size: 17, color: AppColors.gold),
                Text(
                  '${_users.length} client(s) affiché(s)',
                  style: AppTheme.bodyFont(size: 12, weight: FontWeight.w800),
                ),
                Text(
                  'Cette page de résultats · ${_hasMore ? 'plus de clients disponibles' : 'fin de la liste'}.',
                  style: AppTheme.bodyFont(size: 11, color: AppColors.muted),
                ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _error!,
                style: AppTheme.bodyFont(color: AppColors.red),
              ),
            ),
          if (_loading)
            Center(
              child: Padding(
                padding: EdgeInsets.all(36),
                child: CircularProgressIndicator(color: AppColors.gold),
              ),
            )
          else if (_users.isEmpty)
            PadelCard(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Aucun client trouvé. Essayez un autre nom ou téléphone.',
                  style: AppTheme.bodyFont(color: AppColors.muted),
                ),
              ),
            )
          else
            AdminResponsiveList<Map<String, dynamic>>(
              items: _users
                  .map((raw) => Map<String, dynamic>.from(raw as Map))
                  .toList(),
              cardBuilder: _clientCard,
              wideBuilder: _clientTable,
            ),
          if (_loadingMore)
            Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.gold),
              ),
            ),
          if (_hasMore && !_loading && !_loadingMore)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Center(
                child: PadelButton(
                  label: 'Charger plus de clients',
                  secondary: true,
                  onPressed: () => _load(more: true),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _label(String text) => Text(
    text,
    style: AppTheme.bodyFont(
      size: 11,
      color: AppColors.muted,
      weight: FontWeight.w700,
    ),
  );
  Widget _clientCard(Map<String, dynamic> user) {
    final uid = int.tryParse('${user['id']}') ?? 0;
    final name = '${user['full_name'] ?? ''}';
    final balance = int.tryParse('${user['reservation_tokens']}') ?? 0;
    final debt = double.tryParse('${user['token_credit_due']}');
    final credit = (debt ?? 0) > 0;
    return PadelCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: AppColors.gold.withValues(alpha: .12),
                child: Text(
                  name.isEmpty ? '?' : name[0].toUpperCase(),
                  style: AppTheme.bodyFont(
                    color: AppColors.gold,
                    weight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.bodyFont(weight: FontWeight.w800),
                    ),
                    Text(
                      '${user['phone'] ?? ''} · ${user['email'] ?? ''}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.bodyFont(
                        size: 11,
                        color: AppColors.muted,
                      ),
                    ),
                    _label(
                      user['role'] == 'admin' ? 'Administrateur' : 'Joueur',
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 18,
            runSpacing: 8,
            children: [
              Text(
                '$balance jetons',
                style: AppTheme.bodyFont(
                  size: 16,
                  color: AppColors.gold,
                  weight: FontWeight.w800,
                ),
              ),
              Text(
                debt == null ? '—' : '${debt.toStringAsFixed(3)} DT à régler',
                style: AppTheme.bodyFont(
                  color: credit ? AppColors.red : AppColors.muted,
                  weight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              PadelButton(
                label: 'Jetons',
                small: true,
                icon: Icons.toll_outlined,
                onPressed: () => _manageTokens(user),
              ),
              if (credit)
                PadelButton(
                  label: 'Régler',
                  small: true,
                  secondary: true,
                  onPressed: () => _settleCredit(user),
                ),
              if (widget.auth.can('reservations'))
                IconButton(
                  tooltip: 'Voir les matchs',
                  icon: Icon(
                    Icons.calendar_month_outlined,
                    color: AppColors.gold,
                  ),
                  onPressed: () =>
                      context.go('/admin/reservations?user_id=$uid'),
                ),
              if (widget.auth.isOwner && user['role'] != 'admin')
                IconButton(
                  tooltip: 'Modifier le client',
                  icon: Icon(Icons.edit_outlined, color: AppColors.muted),
                  onPressed: () => _openUserDialog(user),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _clientTable(List<Map<String, dynamic>> users) {
    return PadelCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Expanded(flex: 4, child: _label('CLIENT')),
                Expanded(flex: 2, child: _label('JETONS')),
                Expanded(flex: 2, child: _label('CRÉDIT À RÉGLER')),
                Expanded(flex: 4, child: _label('ACTIONS')),
              ],
            ),
          ),
          for (final user in users) ...[
            Divider(color: AppColors.line, height: 1),
            _clientRow(user, true),
          ],
        ],
      ),
    );
  }

  Widget _clientRow(Map<String, dynamic> user, bool wide) {
    final uid = int.tryParse('${user['id']}') ?? 0;
    final name = '${user['full_name'] ?? ''}';
    final balance = int.tryParse('${user['reservation_tokens']}') ?? 0;
    final debt = double.tryParse('${user['token_credit_due']}');
    final identity = Row(
      children: [
        CircleAvatar(
          backgroundColor: AppColors.gold.withValues(alpha: .12),
          child: Text(
            name.isEmpty ? '?' : name[0].toUpperCase(),
            style: AppTheme.bodyFont(
              color: AppColors.gold,
              weight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: AppTheme.bodyFont(weight: FontWeight.w800)),
              Text(
                '${user['phone']} · ${user['email']}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.bodyFont(size: 11, color: AppColors.muted),
              ),
              _label(user['role'] == 'admin' ? 'Administrateur' : 'Joueur'),
            ],
          ),
        ),
      ],
    );
    final tokens = Text(
      '$balance jetons',
      style: AppTheme.bodyFont(
        size: 17,
        color: AppColors.gold,
        weight: FontWeight.w800,
      ),
    );
    final credit = Text(
      debt == null ? '—' : '${debt.toStringAsFixed(3)} DT',
      style: AppTheme.bodyFont(
        color: (debt ?? 0) > 0 ? AppColors.red : AppColors.muted,
        weight: FontWeight.w700,
      ),
    );
    final actions = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        PadelButton(
          label: 'Jetons',
          small: true,
          icon: Icons.toll_outlined,
          onPressed: () => _manageTokens(user),
        ),
        if ((debt ?? 0) > 0)
          PadelButton(
            label: 'Régler',
            small: true,
            secondary: true,
            onPressed: () => _settleCredit(user),
          ),
        if (widget.auth.can('reservations'))
          IconButton(
            tooltip: 'Voir les matchs',
            icon: Icon(Icons.calendar_month_outlined, color: AppColors.gold),
            onPressed: () => context.go('/admin/reservations?user_id=$uid'),
          ),
        if (widget.auth.isOwner && user['role'] != 'admin')
          IconButton(
            tooltip: 'Modifier le client',
            icon: Icon(Icons.edit_outlined, color: AppColors.muted),
            onPressed: () => _openUserDialog(user),
          ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: wide
          ? Row(
              children: [
                Expanded(flex: 4, child: identity),
                Expanded(flex: 2, child: tokens),
                Expanded(flex: 2, child: credit),
                Expanded(flex: 4, child: actions),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                identity,
                const SizedBox(height: 12),
                Wrap(spacing: 20, runSpacing: 8, children: [tokens, credit]),
                const SizedBox(height: 10),
                actions,
              ],
            ),
    );
  }
}

class AdminSubscriptionsScreen extends StatefulWidget {
  final AuthState auth;
  const AdminSubscriptionsScreen({super.key, required this.auth});

  @override
  State<AdminSubscriptionsScreen> createState() =>
      _AdminSubscriptionsScreenState();
}

class _AdminSubscriptionsScreenState extends State<AdminSubscriptionsScreen> {
  List<dynamic> _subs = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiClient.get(
        'admin.php?action=subscriptions',
        token: widget.auth.token,
      );
      if (!mounted) return;
      setState(() {
        _subs = res['subscriptions'] ?? [];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  Future<void> _addSubDialog() async {
    final usersRes = await ApiClient.get(
      'admin.php?action=users',
      token: widget.auth.token,
    );
    final users = List<dynamic>.from(usersRes['users'] ?? []);
    if (!mounted || users.isEmpty) return;
    int selectedUid = int.parse('${users.first['id']}');
    final priceCtrl = TextEditingController(text: '300');
    final planCtrl = TextEditingController(text: 'Abonnement Mensuel 10h-16h');

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: AppColors.dark,
          title: Text(
            'NOUVEL ABONNEMENT',
            style: AppTheme.displayFont(size: 26),
          ),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: selectedUid,
                  isExpanded: true,
                  dropdownColor: AppColors.dark,
                  items: users
                      .map(
                        (u) => DropdownMenuItem<int>(
                          value: int.parse('${u['id']}'),
                          child: Text(
                            '${u['full_name']}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setS(() => selectedUid = v ?? selectedUid),
                  decoration: const InputDecoration(labelText: 'Client'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: planCtrl,
                  decoration: const InputDecoration(labelText: 'Formule'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: priceCtrl,
                  decoration: const InputDecoration(labelText: 'Prix (TND)'),
                  keyboardType: TextInputType.number,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler'),
            ),
            PadelButton(
              label: 'Créer (1 mois)',
              small: true,
              onPressed: () async {
                await ApiClient.post('admin.php?action=save_subscription', {
                  'user_id': selectedUid,
                  'plan_name': planCtrl.text.trim(),
                  'price_tnd': double.tryParse(priceCtrl.text) ?? 300,
                }, token: widget.auth.token);
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
            ),
          ],
        ),
      ),
    );
    if (ok == true) await _load();
  }

  Future<void> _cancelSubscription(Map<String, dynamic> subscription) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Annuler cet abonnement ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Retour'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ApiClient.post('admin.php?action=cancel_subscription', {
        'id': int.parse('${subscription['id']}'),
      }, token: widget.auth.token);
      if (mounted) await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Widget _subscriptionCard(Map<String, dynamic> subscription) {
    final active = subscription['status'] == 'active';
    final statusColor = active ? AppColors.green : AppColors.muted;
    return PadelCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${subscription['full_name']}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.bodyFont(weight: FontWeight.w800),
                    ),
                    Text(
                      '${subscription['plan_name']}',
                      style: AppTheme.bodyFont(
                        size: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _subscriptionStatus(active, statusColor),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              Text(
                '${subscription['starts_at']} → ${subscription['ends_at']}',
                style: AppTheme.bodyFont(size: 12),
              ),
              Text(
                '${subscription['price_tnd']} DT · ${subscription['payment_method'] ?? ''}',
                style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
              ),
            ],
          ),
          if (active) ...[
            const SizedBox(height: 10),
            PadelButton(
              label: 'Annuler',
              small: true,
              danger: true,
              onPressed: () => _cancelSubscription(subscription),
            ),
          ],
        ],
      ),
    );
  }

  Widget _subscriptionStatus(bool active, Color color) {
    final label = active ? 'Actif' : 'Inactif / expiré';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: .35)),
      ),
      child: Text(
        label,
        style: AppTheme.bodyFont(
          size: 11,
          color: color,
          weight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _subscriptionTable(List<Map<String, dynamic>> subscriptions) {
    return PadelCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
            child: Row(
              children: [
                Expanded(flex: 3, child: _label('CLIENT · FORMULE')),
                Expanded(flex: 3, child: _label('PÉRIODE · PAIEMENT')),
                Expanded(flex: 2, child: _label('STATUT')),
                const SizedBox(width: 105),
              ],
            ),
          ),
          const Divider(height: 1),
          for (final subscription in subscriptions)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${subscription['full_name']}',
                          style: AppTheme.bodyFont(weight: FontWeight.w700),
                        ),
                        Text(
                          '${subscription['plan_name']}',
                          style: AppTheme.bodyFont(
                            size: 11,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${subscription['starts_at']} → ${subscription['ends_at']}',
                          style: AppTheme.bodyFont(size: 12),
                        ),
                        Text(
                          '${subscription['price_tnd']} DT · ${subscription['payment_method'] ?? ''}',
                          style: AppTheme.bodyFont(
                            size: 11,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: _subscriptionStatus(
                      subscription['status'] == 'active',
                      subscription['status'] == 'active'
                          ? AppColors.green
                          : AppColors.muted,
                    ),
                  ),
                  SizedBox(
                    width: 105,
                    child: subscription['status'] == 'active'
                        ? PadelButton(
                            label: 'Annuler',
                            small: true,
                            danger: true,
                            onPressed: () => _cancelSubscription(subscription),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _label(String text) => Text(
    text,
    style: AppTheme.bodyFont(
      size: 11,
      color: AppColors.muted,
      weight: FontWeight.w700,
    ),
  );

  String _filter = 'all';
  String _query = '';
  Widget build(BuildContext context) {
    Theme.of(context);
    final active = _subs.where((s) => s['status'] == 'active').length;
    final shown = _subs
        .where(
          (s) =>
              (_filter == 'all' || s['status'] == _filter) &&
              ('${s['full_name']} ${s['plan_name']}'.toLowerCase().contains(
                _query.toLowerCase(),
              )),
        )
        .toList();
    return AdminShell(
      auth: widget.auth,
      activeRoute: '/admin/abonnements',
      title: 'Abonnements',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminPageHeader(
            title: 'Abonnements',
            subtitle: 'Suivi des adhésions et des échéances',
            actions: [
              PadelButton(
                label: 'Nouvel abonnement',
                icon: Icons.add,
                small: true,
                onPressed: _addSubDialog,
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (!_loading && _error == null)
            AdminSummaryCards(
              items: [
                AdminSummaryItem(
                  label: 'Abonnements affichés',
                  value: '${_subs.length}',
                  icon: Icons.credit_card_outlined,
                ),
                AdminSummaryItem(
                  label: 'Actifs',
                  value: '$active',
                  icon: Icons.check_circle_outline,
                  color: AppColors.green,
                ),
                AdminSummaryItem(
                  label: 'Inactifs / expirés',
                  value: '${_subs.length - active}',
                  icon: Icons.event_busy_outlined,
                  color: AppColors.muted,
                ),
              ],
            )
          else
            const SizedBox.shrink(),
          const SizedBox(height: 14),
          PadelCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Rechercher un abonnement',
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final item in [
                      ('all', 'Tous'),
                      ('active', 'Actifs'),
                      ('cancelled', 'Inactifs'),
                    ])
                      ChoiceChip(
                        label: Text(item.$2),
                        selected: _filter == item.$1,
                        onSelected: (_) => setState(() => _filter = item.$1),
                        selectedColor: AppColors.gold.withValues(alpha: .18),
                        side: BorderSide(
                          color: _filter == item.$1
                              ? AppColors.gold
                              : AppColors.line,
                        ),
                      ),
                    IconButton(
                      onPressed: _loading ? null : _load,
                      tooltip: 'Actualiser',
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_loading)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: CircularProgressIndicator(color: AppColors.gold),
              ),
            )
          else if (_error != null)
            PadelCard(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Impossible de charger les abonnements : $_error',
                    ),
                  ),
                  TextButton(onPressed: _load, child: const Text('Réessayer')),
                ],
              ),
            )
          else if (shown.isEmpty)
            PadelCard(
              child: Text(
                'Aucun abonnement ne correspond à ces filtres.',
                style: AppTheme.bodyFont(color: AppColors.muted),
              ),
            )
          else
            AdminResponsiveList<Map<String, dynamic>>(
              items: shown
                  .map((raw) => Map<String, dynamic>.from(raw as Map))
                  .toList(),
              cardBuilder: _subscriptionCard,
              wideBuilder: _subscriptionTable,
            ),
        ],
      ),
    );
  }
}
