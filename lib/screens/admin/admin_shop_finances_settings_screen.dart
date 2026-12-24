import 'dart:convert';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import '../../core/config/api_config.dart';
import 'package:flutter/material.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/portal_shell.dart';
import '../../widgets/admin_responsive_widgets.dart';

class AdminShopScreen extends StatefulWidget {
  final AuthState auth;
  const AdminShopScreen({super.key, required this.auth});

  @override
  State<AdminShopScreen> createState() => _AdminShopScreenState();
}

class _AdminShopScreenState extends State<AdminShopScreen> {
  List<dynamic> _products = [];
  List<dynamic> _categories = [];
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final res = await ApiClient.get('admin.php?action=shop_manage', token: widget.auth.token);
      if (!mounted) return;
      setState(() {
        _products = res['products'] ?? [];
        _categories = res['categories'] ?? [];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _error = e.toString(); });
    }
  }

  Future<void> _categoryDialog([Map<String, dynamic>? category]) async {
    final result = await showDialog<Map<String,dynamic>>(context: context, builder: (_) => _CatalogEditor(
      title: 'Catégorie', initial: category ?? {}, fields: const {'name':'Nom','sort_order':'Ordre'}, numeric: const {'sort_order'}));
    if (result == null || !mounted) return;
    try {
      await ApiClient.post('admin.php?action=save_category', {...result, if (category != null) 'id':category['id']}, token: widget.auth.token);
      if (mounted) await _load();
    } catch(e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'))); }
  }
  Future<void> _deleteCategory(dynamic c) async {
    if (!await _confirmCatalogDelete(context, '${c['name']}') || !mounted) return;
    try {
      await ApiClient.post('admin.php?action=delete_category', {'id':c['id']}, token: widget.auth.token);
      if (mounted) await _load();
    } catch(e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'))); }
  }

  Future<void> _productDialog([Map<String, dynamic>? prod]) async {
    final nameCtrl = TextEditingController(text: prod?['name']?.toString() ?? '');
    final descCtrl = TextEditingController(text: prod?['description']?.toString() ?? '');
    final priceCtrl = TextEditingController(text: prod?['price_tnd']?.toString() ?? '0');
    final stockCtrl = TextEditingController(text: prod?['stock_quantity']?.toString() ?? '10');
    int? catId = prod?['category_id'] != null ? int.tryParse('${prod!['category_id']}') : null;
    Uint8List? imageBytes;
    var removeImage = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: AppColors.dark,
          title: Text(prod == null ? 'Nouveau produit' : 'Modifier le produit', style: AppTheme.bodyFont(size: 21, weight: FontWeight.w700)),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (imageBytes != null)
                  Image.memory(imageBytes!, height: 150, fit: BoxFit.contain)
                else if (!removeImage && '${prod?['image_path'] ?? ''}'.isNotEmpty)
                  Image.network(
                    ApiConfig.assetUrl('${prod?['image_path']}'),
                    height: 150,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
                  ),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton.icon(
                      onPressed: () async {
                        final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
                        if (picked == null) return;
                        if (await picked.length() > 2 * 1024 * 1024) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(content: Text('Image : 2 Mo maximum')),
                            );
                          }
                          return;
                        }
                        final bytes = await picked.readAsBytes();
                        if (ctx.mounted) setS(() { imageBytes = bytes; removeImage = false; });
                      },
                      icon: const Icon(Icons.image_outlined),
                      label: const Text('Choisir une image'),
                    ),
                    TextButton(
                      onPressed: () => setS(() { imageBytes = null; removeImage = true; }),
                      child: const Text('Retirer'),
                    ),
                  ],
                ),
                const Text('JPG, PNG ou WebP · 2 Mo maximum'),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nom')),
                const SizedBox(height: 10),
                TextField(controller: descCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Description')),
                const SizedBox(height: 10),
                TextField(controller: priceCtrl, decoration: const InputDecoration(labelText: 'Prix (TND)'), keyboardType: TextInputType.number),
                const SizedBox(height: 10),
                TextField(controller: stockCtrl, decoration: const InputDecoration(labelText: 'Stock'), keyboardType: TextInputType.number),
                const SizedBox(height: 10),
                DropdownButtonFormField<int?>(
                  initialValue: catId,
                  isExpanded: true,
                  dropdownColor: AppColors.dark,
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('Sans catégorie')),
                    ..._categories.map((c) => DropdownMenuItem<int?>(value: int.parse('${c['id']}'), child: Text('${c['name']}', overflow: TextOverflow.ellipsis))),
                  ],
                  onChanged: (v) => setS(() => catId = v),
                  decoration: const InputDecoration(labelText: 'Catégorie'),
                ),
              ],
            )),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            PadelButton(
              label: 'Enregistrer',
              small: true,
              onPressed: () async {
                await ApiClient.post(
                  'admin.php?action=save_product',
                  {
                    if (prod != null) 'id': int.parse('${prod['id']}'),
                    'name': nameCtrl.text.trim(),
                    'description': descCtrl.text.trim(),
                    'price_tnd': double.tryParse(priceCtrl.text) ?? 0,
                    'stock_quantity': int.tryParse(stockCtrl.text) ?? 0,
                    'category_id': catId,
                    'active': 1,
                    if (imageBytes != null) 'image_base64': base64Encode(imageBytes!),
                    if (removeImage) 'remove_image': true,
                  },
                  token: widget.auth.token,
                );
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
            ),
          ],
        ),
      ),
    );
    if (ok == true) await _load();
  }

  Widget _categoryCard(Map<String, dynamic> category) {
    return PadelCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Icon(Icons.category_outlined, color: AppColors.gold),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${category['name']}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyFont(weight: FontWeight.w700),
                ),
                Text(
                  'Ordre : ${category['sort_order']}',
                  style: AppTheme.bodyFont(
                    size: 11,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Modifier',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _categoryDialog(category),
          ),
          IconButton(
            tooltip: 'Supprimer',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _deleteCategory(category),
          ),
        ],
      ),
    );
  }

  Widget _productCard(Map<String, dynamic> product) {
    final active = '${product['active'] ?? '1'}' == '1';
    final stock = int.tryParse('${product['stock_quantity']}') ?? 0;
    final lowStock = stock <= 5 && active;
    final imagePath = '${product['image_path'] ?? ''}';
    return PadelCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 52,
                  height: 52,
                  child: imagePath.isEmpty
                      ? ColoredBox(
                          color: AppColors.surface2,
                          child: Icon(Icons.sports_tennis, color: AppColors.gold),
                        )
                      : Image.network(
                          ApiConfig.assetUrl(imagePath),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => ColoredBox(
                            color: AppColors.surface2,
                            child: Icon(Icons.broken_image_outlined, color: AppColors.muted),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${product['name']}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyFont(
                    size: 16,
                    weight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${product['price_tnd']} DT',
                style: AppTheme.bodyFont(
                  color: AppColors.gold,
                  weight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${product['category_name'] ?? 'Sans catégorie'} · Stock : $stock',
            style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
          ),
          const SizedBox(height: 6),
          Text(
            lowStock ? 'Stock faible' : active ? 'Actif' : 'Archivé',
            style: AppTheme.bodyFont(
              size: 12,
              color: lowStock
                  ? AppColors.red
                  : active
                  ? AppColors.green
                  : AppColors.muted,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PadelButton(
                label: 'Éditer',
                small: true,
                secondary: true,
                onPressed: () => _productDialog(product),
              ),
              PadelButton(
                label: 'Suppr.',
                small: true,
                danger: true,
                onPressed: () async {
                  await ApiClient.post(
                    'admin.php?action=delete_product',
                    {'id': int.parse('${product['id']}')},
                    token: widget.auth.token,
                  );
                  await _load();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lowStock = _products.where((raw) {
      final product = Map<String, dynamic>.from(raw as Map);
      return '${product['active'] ?? '1'}' == '1' &&
          (int.tryParse('${product['stock_quantity']}') ?? 0) <= 5;
    }).length;
    return AdminShell(
      auth: widget.auth,
      activeRoute: '/admin/produits',
      title: 'Boutique',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminPageHeader(
            title: 'Boutique',
            subtitle: 'Gérez les produits, catégories et stocks.',
            actions: [
              PadelButton(
                label: '+ Catégorie',
                small: true,
                secondary: true,
                onPressed: () => _categoryDialog(),
              ),
              PadelButton(
                label: '+ Produit',
                icon: Icons.add,
                small: true,
                onPressed: () => _productDialog(),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (!_loading && _error == null)
            AdminSummaryCards(
              items: [
                AdminSummaryItem(
                  label: 'Produits',
                  value: '${_products.length}',
                  icon: Icons.inventory_2_outlined,
                ),
                AdminSummaryItem(
                  label: 'Catégories',
                  value: '${_categories.length}',
                  icon: Icons.category_outlined,
                  color: AppColors.muted,
                ),
                AdminSummaryItem(
                  label: 'Stocks faibles',
                  value: '$lowStock',
                  icon: Icons.warning_amber_outlined,
                  color: lowStock > 0 ? AppColors.red : AppColors.green,
                ),
              ],
            ),
          const SizedBox(height: 18),
          Text(
            'Catégories',
            style: AppTheme.bodyFont(size: 18, weight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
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
                  Expanded(child: Text('Impossible de charger la boutique : $_error')),
                  TextButton(onPressed: _load, child: const Text('Réessayer')),
                ],
              ),
            )
          else if (_categories.isEmpty)
            PadelCard(
              child: Text(
                'Aucune catégorie pour le moment.',
                style: AppTheme.bodyFont(color: AppColors.muted),
              ),
            )
          else
            AdminResponsiveCardGrid(
              itemCount: _categories.length,
              minCardWidth: 250,
              itemBuilder: (_, index) => _categoryCard(
                Map<String, dynamic>.from(_categories[index] as Map),
              ),
            ),
          const SizedBox(height: 20),
          Text(
            'Produits',
            style: AppTheme.bodyFont(size: 18, weight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          if (!_loading && _error == null && _products.isEmpty)
            PadelCard(
              child: Text(
                'Aucun produit dans la boutique.',
                style: AppTheme.bodyFont(color: AppColors.muted),
              ),
            )
          else if (!_loading && _error == null)
            AdminResponsiveCardGrid(
              itemCount: _products.length,
              minCardWidth: 260,
              itemBuilder: (_, index) => _productCard(
                Map<String, dynamic>.from(_products[index] as Map),
              ),
            ),
        ],
      ),
    );
  }
}

class AdminFinancesScreen extends StatefulWidget {
  final AuthState auth;
  const AdminFinancesScreen({super.key, required this.auth});

  @override
  State<AdminFinancesScreen> createState() => _AdminFinancesScreenState();
}

class _AdminFinancesScreenState extends State<AdminFinancesScreen> {
  List<dynamic> _tx = [];
  List<dynamic> _sources = [];
  Map<String, dynamic> _summary = {};
  Map<String, dynamic> _kpis = {};
  String _financeFilter = 'all';
  String _financeQuery = '';
  bool _loading = true;
  bool _hasLoaded = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  double _money(dynamic value) => double.tryParse('$value') ?? 0;
  int _intVal(dynamic value) => int.tryParse('$value') ?? 0;
  String _fmtMoney(dynamic value) => '${_money(value).toStringAsFixed(3)} TND';

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiClient.get('admin.php?action=finances', token: widget.auth.token);
      if (!mounted) return;
      setState(() {
        _tx = res['transactions'] ?? [];
        _summary = Map<String, dynamic>.from(res['summary'] ?? {});
        _kpis = Map<String, dynamic>.from(res['kpis'] ?? {});
        _sources = List<dynamic>.from(res['sources'] ?? []);
        _loading = false;
        _hasLoaded = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _addTx() async {
    String type = 'revenu';
    final titleCtrl = TextEditingController();
    final catCtrl = TextEditingController(text: 'Club');
    final amountCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: AppColors.dark,
          title: Text('Nouvelle opération', style: AppTheme.bodyFont(size: 21, weight: FontWeight.w700)),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: type,
                  dropdownColor: AppColors.dark,
                  items: const [
                    DropdownMenuItem(value: 'revenu', child: Text('Revenu (+)')),
                    DropdownMenuItem(value: 'charge', child: Text('Charge (-)')),
                  ],
                  onChanged: (v) => setS(() => type = v ?? 'revenu'),
                  decoration: const InputDecoration(labelText: 'Type'),
                ),
                const SizedBox(height: 10),
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Libellé')),
                const SizedBox(height: 10),
                TextField(controller: catCtrl, decoration: const InputDecoration(labelText: 'Catégorie')),
                const SizedBox(height: 10),
                TextField(controller: amountCtrl, decoration: const InputDecoration(labelText: 'Montant (TND)'), keyboardType: TextInputType.number),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            PadelButton(
              label: 'Ajouter',
              small: true,
              onPressed: () async {
                await ApiClient.post(
                  'admin.php?action=save_finance',
                  {
                    'type': type,
                    'title': titleCtrl.text.trim(),
                    'category': catCtrl.text.trim(),
                    'amount_tnd': double.tryParse(amountCtrl.text) ?? 0,
                  },
                  token: widget.auth.token,
                );
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
            ),
          ],
        ),
      ),
    );
    if (ok == true) await _load();
  }

  String _period = 'month';
  int _visibleCount = 25;
  bool _showSources = false;

  @override
  Widget build(BuildContext context) {
    final all = _period == 'all';
    final revenue = _money(all ? _summary['revenus'] : _kpis['revenus_month']);
    final expenses = _money(all ? _summary['charges'] : _kpis['charges_month']);
    final rows = _filteredTransactions;
    final visibleRows = rows
        .take(_visibleCount)
        .map((raw) => Map<String, dynamic>.from(raw as Map))
        .toList();
    return AdminShell(
      auth: widget.auth,
      activeRoute: '/admin/finances',
      title: 'Finances',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminPageHeader(
            title: 'Finances',
            subtitle: 'Suivi des encaissements et des dépenses du club.',
            actions: [
              PadelButton(
                label: 'Opération',
                icon: Icons.add,
                small: true,
                onPressed: _addTx,
              ),
              IconButton(
                tooltip: 'Actualiser',
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_loading && !_hasLoaded)
            const LinearProgressIndicator()
          else if (_error != null && !_hasLoaded)
            PadelCard(
              child: Row(
                children: [
                  Expanded(
                    child: Text('Impossible de charger les finances : $_error'),
                  ),
                  TextButton(onPressed: _load, child: const Text('Réessayer')),
                ],
              ),
            )
          else ...[
            if (_loading)
              const LinearProgressIndicator()
            else
              const SizedBox.shrink(),
            if (_error != null)
              PadelCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Impossible de charger les finances : $_error',
                      ),
                    ),
                    TextButton(onPressed: _load, child: const Text('Réessayer')),
                  ],
                ),
              )
            else
              const SizedBox.shrink(),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Text(
                  'Vue financière',
                  style: AppTheme.bodyFont(size: 17, weight: FontWeight.w700),
                ),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'month', label: Text('Ce mois')),
                    ButtonSegment(value: 'all', label: Text('Historique')),
                  ],
                  selected: {_period},
                  onSelectionChanged: (value) =>
                      setState(() => _period = value.first),
                ),
              ],
            ),
            const SizedBox(height: 10),
            AdminSummaryCards(
              items: [
                AdminSummaryItem(
                  label: 'Encaissements',
                  value: _fmtMoney(revenue),
                  icon: Icons.south_west,
                  color: AppColors.green,
                ),
                AdminSummaryItem(
                  label: 'Dépenses',
                  value: _fmtMoney(expenses),
                  icon: Icons.north_east,
                  color: AppColors.red,
                ),
                AdminSummaryItem(
                  label: 'Solde net',
                  value: _fmtMoney(revenue - expenses),
                  icon: Icons.account_balance_wallet_outlined,
                  color: revenue >= expenses ? AppColors.gold : AppColors.red,
                ),
                AdminSummaryItem(
                  label: 'Jetons hors caisse',
                  value: _fmtMoney(
                    all ? _summary['jetons'] : _kpis['jetons_month'],
                  ),
                  icon: Icons.toll_outlined,
                  color: AppColors.muted,
                ),
              ],
            ),
            const SizedBox(height: 10),
            PadelCard(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              child: Wrap(
                spacing: 24,
                runSpacing: 12,
                children: [
                  _inline(
                    'Aujourd’hui encaissé',
                    _fmtMoney(_kpis['revenus_today']),
                    AppColors.green,
                  ),
                  _inline(
                    'Réservations à régler (toutes dates)',
                    _fmtMoney(_kpis['pending_amount']),
                    AppColors.red,
                  ),
                  _inline(
                    'Buvette à régler',
                    _fmtMoney(_kpis['buvette_pending']),
                    AppColors.red,
                  ),
                  _inline(
                    'Crédits jetons (toutes dates)',
                    _fmtMoney(_kpis['token_credit_due']),
                    AppColors.red,
                  ),
                  _inline(
                    'Abonnements actifs',
                    '${_intVal(_kpis['active_subscriptions'])}',
                    AppColors.white,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            PadelCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.donut_small_outlined),
                    title: Text(
                      'Répartition des opérations · historique',
                      style: AppTheme.bodyFont(
                        weight: FontWeight.w700,
                        size: 13,
                      ),
                    ),
                    trailing: Icon(
                      _showSources ? Icons.expand_less : Icons.expand_more,
                    ),
                    onTap: () =>
                        setState(() => _showSources = !_showSources),
                  ),
                  if (_showSources && _sources.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      child: Text(
                        'Aucune répartition disponible.',
                        style: AppTheme.bodyFont(
                          size: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  if (_showSources)
                    for (final source in _sources)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 5,
                        ),
                        child: Wrap(
                          spacing: 16,
                          runSpacing: 4,
                          children: [
                            Text(
                              '${source['source_label'] ?? source['source']}',
                              style: AppTheme.bodyFont(
                                weight: FontWeight.w700,
                              ),
                            ),
                            Text('${source['operations']} opérations'),
                            Text(
                              'Revenus : ${_fmtMoney(source['revenus'])}',
                            ),
                            Text(
                              'Charges : ${_fmtMoney(source['charges'])}',
                            ),
                            Text('Jetons : ${_fmtMoney(source['jetons'])}'),
                          ],
                        ),
                      ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            PadelCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      Text(
                        'Journal des opérations',
                        style: AppTheme.bodyFont(
                          size: 18,
                          weight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${rows.length} / ${_tx.length} opérations chargées',
                        style: AppTheme.bodyFont(
                          size: 11,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 270,
                        child: TextField(
                          decoration: const InputDecoration(
                            isDense: true,
                            prefixIcon: Icon(Icons.search),
                            hintText: 'Rechercher une opération',
                          ),
                          onChanged: (value) => setState(() {
                            _financeQuery = value;
                            _visibleCount = 25;
                          }),
                        ),
                      ),
                      for (final filter in [
                        ('all', 'Toutes'),
                        ('revenu', 'Revenus'),
                        ('charge', 'Charges'),
                        ('jeton', 'Jetons'),
                      ])
                        ChoiceChip(
                          label: Text(filter.$2),
                          selected: _financeFilter == filter.$1,
                          onSelected: (_) => setState(() {
                            _financeFilter = filter.$1;
                            _visibleCount = 25;
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Le journal couvre les opérations récentes retournées par le serveur ; le sélecteur de période concerne les KPI.',
                    style: AppTheme.bodyFont(
                      size: 11,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (visibleRows.isEmpty)
              PadelCard(
                child: Text(
                  'Aucune opération trouvée.',
                  style: AppTheme.bodyFont(color: AppColors.muted),
                ),
              )
            else
              AdminResponsiveList<Map<String, dynamic>>(
                items: visibleRows,
                cardBuilder: _transactionCard,
                wideBuilder: _transactionTable,
              ),
            if (rows.length > _visibleCount)
              Center(
                child: TextButton(
                  onPressed: () => setState(() => _visibleCount += 25),
                  child: const Text('Afficher plus'),
                ),
              ),
          ],
        ],
      ),
    );
  }

  List<dynamic> get _filteredTransactions => _tx.where((t) => (_financeFilter=='all'||t['type']==_financeFilter) && '${t['title']} ${t['category']} ${t['payment_method']} ${t['transaction_date']} ${t['notes']}'.toLowerCase().contains(_financeQuery.toLowerCase())).toList();
  Widget _inline(String label,String value,Color color) => Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[Text(label,style:AppTheme.bodyFont(size:11,color:AppColors.muted)),Text(value,style:AppTheme.bodyFont(size:15,weight:FontWeight.w700,color:color))]);

  Widget _transactionCard(Map<String, dynamic> transaction) {
    final type = '${transaction['type']}';
    final token = type == 'jeton';
    final income = type == 'revenu';
    final color = token
        ? AppColors.gold
        : income
        ? AppColors.green
        : AppColors.red;
    final notes = '${transaction['notes'] ?? ''}'.trim();
    return PadelCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              token
                  ? Icons.toll_outlined
                  : income
                  ? Icons.south_west
                  : Icons.north_east,
              size: 18,
              color: color,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${transaction['title']}',
                  style: AppTheme.bodyFont(
                    size: 13,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${transaction['category'] ?? ''} · ${transaction['payment_method'] ?? ''} · ${transaction['transaction_date']}',
                  style: AppTheme.bodyFont(
                    size: 11,
                    color: AppColors.muted,
                  ),
                ),
                if (notes.isNotEmpty)
                  Text(
                    notes,
                    style: AppTheme.bodyFont(
                      size: 11,
                      color: AppColors.muted,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${token ? '' : income ? '+' : '−'}${_fmtMoney(transaction['amount_tnd'])}',
                style: AppTheme.bodyFont(
                  size: 13,
                  weight: FontWeight.w700,
                  color: color,
                ),
              ),
              if (transaction['source'] == 'manual')
                IconButton(
                  tooltip: 'Supprimer',
                  icon: Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: AppColors.muted,
                  ),
                  onPressed: () => _deleteTransaction(transaction),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _transactionTable(List<Map<String, dynamic>> transactions) {
    return PadelCard(
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Opération')),
            DataColumn(label: Text('Catégorie')),
            DataColumn(label: Text('Date')),
            DataColumn(label: Text('Montant')),
            DataColumn(label: Text('')),
          ],
          rows: [
            for (final transaction in transactions)
              DataRow(
                cells: [
                  DataCell(Text('${transaction['title']}')),
                  DataCell(
                    Text(
                      '${transaction['category'] ?? transaction['type']} · ${transaction['payment_method'] ?? ''}',
                    ),
                  ),
                  DataCell(Text('${transaction['transaction_date']}')),
                  DataCell(
                    Text(
                      '${transaction['type'] == 'revenu' ? '+' : transaction['type'] == 'jeton' ? '' : '−'}${_fmtMoney(transaction['amount_tnd'])}',
                      style: AppTheme.bodyFont(
                        weight: FontWeight.w700,
                        color: transaction['type'] == 'jeton'
                            ? AppColors.gold
                            : transaction['type'] == 'revenu'
                            ? AppColors.green
                            : AppColors.red,
                      ),
                    ),
                  ),
                  DataCell(
                    transaction['source'] == 'manual'
                        ? IconButton(
                            tooltip: 'Supprimer',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _deleteTransaction(transaction),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteTransaction(Map<String, dynamic> transaction) async {
    if (!await _confirmCatalogDelete(context, 'cette opération') || !mounted) {
      return;
    }
    try {
      await ApiClient.post(
        'admin.php?action=delete_finance',
        {'id': int.parse('${transaction['id']}')},
        token: widget.auth.token,
      );
      if (mounted) await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }
}

class AdminSettingsScreen extends StatefulWidget {
  final AuthState auth;
  const AdminSettingsScreen({super.key, required this.auth});

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  final _daysCtrl = TextEditingController();
  List<Map<String, dynamic>> _courts = [];
  bool _loading = true;
  String? _msg;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _daysCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.get('admin.php?action=settings', token: widget.auth.token);
      final s = Map<String, dynamic>.from(res['settings'] ?? {});
      if (!mounted) return;
      setState(() {
        _daysCtrl.text = (s['advance_days'] ?? '30').toString();
        _courts = List<Map<String, dynamic>>.from((res['courts'] ?? []).map((e) => Map<String, dynamic>.from(e)));
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    await ApiClient.post(
      'admin.php?action=save_settings',
      {
        'settings': {
          'advance_days': _daysCtrl.text.trim(),
        },
        'courts': _courts,
      },
      token: widget.auth.token,
    );
    if (!mounted) return;
    setState(() => _msg = 'Réglages enregistrés.');
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return AdminShell(
      auth: widget.auth,
      activeRoute: '/admin/reglages',
      title: 'Réglages',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Réglages du club', style: AppTheme.bodyFont(size: 30, weight: FontWeight.w700)),
          const SizedBox(height: 16),
          if (_msg != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_msg!, style: AppTheme.bodyFont(color: AppColors.gold))),
          _CourtScheduleEditor(auth: widget.auth),
          const SizedBox(height: 16),
          if (_loading)
             Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator(color: AppColors.gold)))
          else
            PadelCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(controller: _daysCtrl, decoration: const InputDecoration(labelText: 'Jours à l\'avance')),
                  const Divider(height: 28),
                  Text('Terrains', style: AppTheme.bodyFont(size: 18, weight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  const Text('Tarifs selon l’heure de début : 10h–16h30 : 50 DT · 16h30–18h : 60 DT · 18h–00h : 80 DT. Avant 10h : tarif du terrain.'),
                  const SizedBox(height: 12),
                  ..._courts.map((c) {
                    final isWide = MediaQuery.of(context).size.width >= 600;
                    final nameField = TextFormField(
                      initialValue: c['name'].toString(),
                      decoration: InputDecoration(labelText: '${c['name']}'),
                      onChanged: (v) => c['name'] = v,
                    );
                    final toggle = Switch(
                      value: '${c['active']}' == '1' || c['active'] == true,
                      activeThumbColor: AppColors.gold,
                      onChanged: (v) => setState(() => c['active'] = v ? 1 : 0),
                    );
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: isWide
                          ? Row(children: [Expanded(child: nameField), const SizedBox(width: 10), toggle])
                          : Column(
                              children: [
                                nameField,
                                const SizedBox(height: 8),
                                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [toggle]),
                              ],
                            ),
                    );
                  }),
                  const SizedBox(height: 14),
                  PadelButton(label: 'Enregistrer les réglages', onPressed: _save),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

Future<bool> _confirmCatalogDelete(BuildContext context, String name) async =>
    await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: const Text('Confirmer la suppression'), content: Text('Supprimer $name ?'), actions: [TextButton(onPressed: () => Navigator.pop(ctx,false), child: const Text('Annuler')), TextButton(onPressed: () => Navigator.pop(ctx,true), child: const Text('Supprimer'))])) ?? false;

class _CatalogEditor extends StatefulWidget {
  final String title;
  final Map<String,dynamic> initial;
  final Map<String,String> fields;
  final Set<String> numeric;
  final bool offer;
  const _CatalogEditor({required this.title, required this.initial, required this.fields, required this.numeric, this.offer=false});
  @override
  State<_CatalogEditor> createState()=>_CatalogEditorState();
}
class _CatalogEditorState extends State<_CatalogEditor> {
  final _form = GlobalKey<FormState>();
  late final Map<String,TextEditingController> _controllers;
  late String _kind;
  late bool _active, _featured;
  Uint8List? _image;
  bool _removeImage=false;
  Future<void> _pickImage() async { try { final picked=await ImagePicker().pickImage(source:ImageSource.gallery); if(picked==null)return; if(await picked.length()>2*1024*1024)throw Exception('Image trop volumineuse (2 Mo maximum).'); final bytes=await picked.readAsBytes(); if(mounted)setState((){_image=bytes;_removeImage=false;}); } catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}}
  @override
  void initState(){ super.initState(); _controllers = {for(final k in widget.fields.keys) k:TextEditingController(text: '${widget.initial[k] ?? (widget.numeric.contains(k) ? 0 : '')}')}; _kind = '${widget.initial['kind'] ?? 'pack'}'; _active = '${widget.initial['active'] ?? 1}'=='1'; _featured = '${widget.initial['featured'] ?? 0}'=='1'; }
  @override
  void dispose(){ for(final c in _controllers.values) { c.dispose(); } super.dispose(); }
  @override
  Widget build(BuildContext context) { Theme.of(context); return AlertDialog(backgroundColor: AppColors.dark,title: Text(widget.title),content:SizedBox(width:460,child:SingleChildScrollView(child:Form(key:_form,child:Column(mainAxisSize:MainAxisSize.min,children:[
    if(widget.offer) ...[
      if(_image!=null) Image.memory(_image!,height:140,fit:BoxFit.contain,errorBuilder:(_,__,___)=>const Text('Image invalide')) else if(!_removeImage && '${widget.initial['image_path'] ?? ''}'.isNotEmpty) Image.network(ApiConfig.assetUrl('${widget.initial['image_path']}'),height:140,fit:BoxFit.contain,errorBuilder:(_,__,___)=>const Icon(Icons.broken_image_outlined)),
      Wrap(spacing:8,children:[OutlinedButton.icon(onPressed:_pickImage,icon:const Icon(Icons.image_outlined),label:const Text('Choisir une image')),TextButton(onPressed:()=>setState((){_image=null;_removeImage=true;}),child:const Text('Retirer'))]),const Text('JPG, PNG ou WebP · 2 Mo maximum'),const SizedBox(height:12),
    ],
    if(widget.offer) DropdownButtonFormField<String>(initialValue:_kind,items:const [DropdownMenuItem(value:'pack',child:Text('Pack de jetons')),DropdownMenuItem(value:'subscription',child:Text('Abonnement'))],onChanged:(v)=>setState(()=>_kind=v!),decoration:const InputDecoration(labelText:'Type')),
    for(final f in widget.fields.entries) Padding(padding:const EdgeInsets.only(top:8),child:TextFormField(controller:_controllers[f.key],decoration:InputDecoration(labelText:f.value),keyboardType:widget.numeric.contains(f.key)?const TextInputType.numberWithOptions(decimal:true):TextInputType.text,validator:(v){ final t=v?.trim()??''; if ((f.key=='title'||f.key=='name')&&t.isEmpty) return 'Champ requis'; if(f.key=='sort_order'&&int.tryParse(t)==null) return 'Entier requis'; if(f.key=='price_tnd'){final n=double.tryParse(t.replaceAll(',','.')); if(n==null||!n.isFinite||n<0||n>99999999) return 'Prix invalide';} return null; })),
    if(widget.offer) SwitchListTile(title:const Text('Visible sur le site'),value:_active,onChanged:(v)=>setState(()=>_active=v)),
    if(widget.offer) SwitchListTile(title:const Text('Populaire'),value:_featured,onChanged:(v)=>setState(()=>_featured=v)),
  ])))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Annuler')),PadelButton(label:'Enregistrer',small:true,onPressed:(){if(!_form.currentState!.validate())return; Navigator.pop(context,<String,dynamic>{for(final e in _controllers.entries)e.key:e.key=='sort_order'?int.parse(e.value.text.trim()):e.key=='price_tnd'?double.parse(e.value.text.trim().replaceAll(',','.')):e.value.text.trim(),if(widget.offer)...{'kind':_kind,'active':_active?1:0,'featured':_featured?1:0,if(_image!=null)'image_base64':base64Encode(_image!),if(_removeImage)'remove_image':true}});})]); }
}

class AdminOffersScreen extends StatefulWidget {
  final AuthState auth;
  const AdminOffersScreen({super.key,required this.auth});
  @override
  State<AdminOffersScreen> createState()=>_AdminOffersScreenState();
}
class _AdminOffersScreenState extends State<AdminOffersScreen> {
  List<dynamic> _offers=[];
  bool _loading=true;
  String? _error;
  @override
  void initState(){super.initState();_load();}
  Future<void> _load() async {
    setState((){_loading=true;_error=null;});
    try { final res=await ApiClient.get('admin.php?action=offers',token:widget.auth.token); if(mounted)setState((){_offers=List<dynamic>.from(res['offers']);_loading=false;}); }
    catch(e){if(mounted)setState((){_error='$e';_loading=false;});}
  }
  Future<void> _edit([Map<String,dynamic>? offer]) async {
    final data=await showDialog<Map<String,dynamic>>(context:context,builder:(_)=>_CatalogEditor(title:offer==null?'Nouvelle offre':'Modifier offre',initial:offer??{},offer:true,fields:const {'tag':'Étiquette','title':'Titre','price_tnd':'Prix (TND)','bonus':'Bonus','feature1':'Avantage 1','feature2':'Avantage 2','sort_order':'Ordre'},numeric:const {'price_tnd','sort_order'}));
    if(data==null||!mounted)return;
    await _mutate('save_offer',{...data,if(offer!=null)'id':offer['id']});
  }
  Future<void> _mutate(String action,Map<String,dynamic> data) async {try{await ApiClient.post('admin.php?action=$action',data,token:widget.auth.token,timeout:const Duration(seconds:40));if(mounted)await _load();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}}
  @override
  Widget build(BuildContext context) { final theme=Theme.of(context); return AdminShell(auth:widget.auth,activeRoute:'/admin/offres',title:'Packs & abonnements',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Wrap(spacing:12,runSpacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[Text('Packs & abonnements',style:theme.textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w800)),PadelButton(label:'Nouvelle offre',icon:Icons.add,small:true,onPressed:()=>_edit()),IconButton(onPressed:_load,icon:const Icon(Icons.refresh))]),
    const SizedBox(height:8),Text('Gérez les offres visibles sur le site et leurs visuels.',style:theme.textTheme.bodyMedium),const SizedBox(height:20),
    if(_loading)const LinearProgressIndicator() else if(_error!=null)TextButton(onPressed:_load,child:Text(_error!)) else ...[
      Wrap(spacing:16,runSpacing:8,children:[Text('${_offers.length} offres'),Text('${_offers.where((o)=>"${o['active']}"=="1").length} visibles')]),const SizedBox(height:20),
      for(final kind in ['pack','subscription'])...[
        Text(kind=='pack'?'Packs de jetons':'Abonnements',style:theme.textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w700)),const SizedBox(height:12),
        LayoutBuilder(builder:(context,box){final items=_offers.where((o)=>o['kind']==kind).toList();final n=box.maxWidth>=1100?4:box.maxWidth>=760?3:box.maxWidth>=480?2:1;return items.isEmpty?const Text('Aucune offre.'):Wrap(spacing:14,runSpacing:14,children:[for(final o in items)SizedBox(width:(box.maxWidth-14*(n-1))/n,child:_offerCard(o))]);}),const SizedBox(height:28),
      ]
    ]
  ])); }
  Widget _offerCard(dynamic o){final theme=Theme.of(context);final path='${o['image_path']??''}';final active='${o['active']}'=='1';return Card(clipBehavior:Clip.antiAlias,margin:EdgeInsets.zero,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Container(height:120,width:double.infinity,color:theme.colorScheme.primaryContainer,child:path.isEmpty?Icon(o['kind']=='pack'?Icons.toll_outlined:Icons.card_membership_outlined,size:48,color:theme.colorScheme.onPrimaryContainer):Image.network(ApiConfig.assetUrl(path),fit:BoxFit.cover,errorBuilder:(_,__,___)=>const Icon(Icons.broken_image_outlined))),
    Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Wrap(spacing:8,runSpacing:4,children:[Text(active?'Visible':'Masqué',style:TextStyle(color:active?AppColors.green:theme.colorScheme.onSurfaceVariant)),if('${o['featured']}'=='1')const Text('· Populaire')]),const SizedBox(height:8),
      Text('${o['tag']}',style:theme.textTheme.labelSmall),Text('${o['title']}',style:theme.textTheme.titleMedium?.copyWith(fontWeight:FontWeight.bold)),const SizedBox(height:8),Text('${o['price_tnd']} DT${o['kind']=='subscription'?' / mois':''}',style:theme.textTheme.headlineSmall?.copyWith(color:theme.colorScheme.primary,fontWeight:FontWeight.bold)),const SizedBox(height:8),
      for(final key in ['bonus','feature1','feature2'])if('${o[key]??''}'.isNotEmpty)Padding(padding:const EdgeInsets.only(bottom:4),child:Text('✓ ${o[key]}')),
      const Divider(),Wrap(spacing:8,children:[OutlinedButton.icon(onPressed:()=>_edit(Map<String,dynamic>.from(o)),icon:const Icon(Icons.edit_outlined,size:16),label:const Text('Modifier')),IconButton(tooltip:'Supprimer',icon:const Icon(Icons.delete_outline),onPressed:()async{if(await _confirmCatalogDelete(context,'${o['title']}')&&mounted)await _mutate('delete_offer',{'id':o['id']});})])
    ]))
  ]));}
}

/// Independent daily schedule settings. Saving one court never changes another.
class _CourtScheduleEditor extends StatefulWidget {
  final AuthState auth;
  const _CourtScheduleEditor({required this.auth});
  @override
  State<_CourtScheduleEditor> createState() => _CourtScheduleEditorState();
}
class _CourtScheduleEditorState extends State<_CourtScheduleEditor> {
  List<Map<String,dynamic>> courts=[];
  final Map<int,List<String>> drafts={};
  final Map<int,List<String>> originals={};
  final Map<int,String> messages={};
  final Set<int> saving={};
  bool loading=true;
  String? error;
  @override void initState(){super.initState();load();}
  int minutes(String s)=>int.parse(s.substring(0,2))*60+int.parse(s.substring(3,5));
  String format(int m)=>'${((m%1440)~/60).toString().padLeft(2,'0')}:${(m%60).toString().padLeft(2,'0')}';
  String end(String s)=>format(minutes(s)+90)+(minutes(s)+90>=1440?' (+1 j)':'');
  Future<void> load() async {
    setState((){loading=true;error=null;});
    try {
      final r=await ApiClient.get('schedule.php?action=list',token:widget.auth.token);
      if(!mounted)return;
      final rows=(r['courts'] as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
      setState((){courts=rows;drafts.clear();originals.clear();messages.clear();for(final c in rows){final id=int.parse('${c['id']}');drafts[id]=List<String>.from(c['starts'] as List);originals[id]=List<String>.from(drafts[id]!);}loading=false;});
    } catch(e){if(mounted)setState((){loading=false;error='$e';});}
  }
  String? validate(List<String> starts){
    final ms=starts.map(minutes).toList()..sort();
    if(ms.length>16)return 'Maximum 16 créneaux.';
    for(int i=1;i<ms.length;i++){if(ms[i]-ms[i-1]<90)return 'Deux créneaux se chevauchent.';}
    if(ms.length>1&&1440+ms.first-ms.last<90)return 'Chevauchement avec le lendemain.';
    return null;
  }
  Future<void> edit(int id,[int? index]) async {
    final list=drafts[id]!;
    final initial=index==null?(list.isEmpty?600:(minutes(list.last)+90)%1440):minutes(list[index]);
    final time=await showTimePicker(context:context,initialTime:TimeOfDay(hour:initial~/60,minute:initial%60),builder:(ctx,child)=>MediaQuery(data:MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat:true),child:child!));
    if(time==null||!mounted||saving.contains(id))return;
    final updated=List<String>.from(list);
    final value=format(time.hour*60+time.minute);
    if(index==null){updated.add(value);}else{updated[index]=value;}
    updated.sort();
    setState((){drafts[id]=updated;messages.remove(id);});
  }
  Future<void> save(int id) async {
    final starts=List<String>.from(drafts[id]!);
    final problem=validate(starts);
    if(problem!=null){setState(()=>messages[id]=problem);return;}
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Modifier le planning ?'),content:const Text('Les nouveaux horaires seront disponibles pour toutes les dates. Les réservations existantes restent inchangées et bloquent les créneaux qui se chevauchent.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Confirmer'))]));
    if(confirmed!=true||!mounted||saving.contains(id))return;
    setState((){saving.add(id);messages.remove(id);});
    try{
      final r=await ApiClient.post('schedule.php?action=save',{'court_id':id,'starts':starts,'expected':originals[id]},token:widget.auth.token);
      if(mounted)setState((){drafts[id]=List<String>.from(r['starts'] as List);originals[id]=List<String>.from(drafts[id]!);messages[id]='Horaires enregistrés.';});
    }catch(e){if(mounted)setState(()=>messages[id]='$e');}
    finally{if(mounted)setState(()=>saving.remove(id));}
  }
  @override Widget build(BuildContext context){
    final theme=Theme.of(context);
    return PadelCard(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Wrap(spacing:12,runSpacing:4,crossAxisAlignment:WrapCrossAlignment.center,children:[Text('Horaires des réservations',style:theme.textTheme.titleLarge),IconButton(tooltip:'Actualiser',onPressed:loading||saving.isNotEmpty?null:load,icon:const Icon(Icons.refresh))]),
      const Text('Personnalisez les heures de début pour chaque terrain. Durée fixe : 90 min. Les horaires se répètent chaque jour.'),
      if(loading)const LinearProgressIndicator(),
      if(error!=null)Text(error!,style:TextStyle(color:theme.colorScheme.error)),
      if(!loading&&error==null)for(final c in courts) Builder(builder:(context){
        final id=int.parse('${c['id']}'); final list=drafts[id]!; final busy=saving.contains(id); final problem=validate(list);
        return Padding(padding:const EdgeInsets.only(top:14),child:Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(border:Border.all(color:theme.dividerColor),borderRadius:BorderRadius.circular(12)),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Wrap(spacing:10,runSpacing:4,crossAxisAlignment:WrapCrossAlignment.center,children:[Text('${c['name']}',style:theme.textTheme.titleMedium),Text('${list.length} créneaux'),if(list.isNotEmpty)Text('${list.first} – ${end(list.last)}'),OutlinedButton.icon(onPressed:busy?null:()=>edit(id),icon:const Icon(Icons.add,size:18),label:const Text('Créneau'))]),
          const SizedBox(height:8),
          if(list.isEmpty)const Text('Aucun créneau réservable.'),
          Wrap(spacing:6,runSpacing:6,children:[for(int i=0;i<list.length;i++)InputChip(label:Text('${list[i]} – ${end(list[i])}'),onPressed:busy?null:()=>edit(id,i),onDeleted:busy?null:()=>setState((){list.removeAt(i);messages.remove(id);} ))]),
          if(problem!=null)Padding(padding:const EdgeInsets.only(top:8),child:Text(problem,style:TextStyle(color:theme.colorScheme.error))),
          if(messages[id]!=null)Padding(padding:const EdgeInsets.only(top:8),child:Text(messages[id]!)),
          const SizedBox(height:8),
          Align(alignment:Alignment.centerRight,child:FilledButton.icon(onPressed:busy||problem!=null?null:()=>save(id),icon:Icon(busy?Icons.hourglass_top:Icons.save_outlined,size:18),label:Text(busy?'Enregistrement…':'Enregistrer les horaires'))),
        ])));
      }),
    ]));
  }
}
