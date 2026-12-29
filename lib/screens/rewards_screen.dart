import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../core/config/api_config.dart';
import '../core/services/api_client.dart';
import '../core/theme/app_theme.dart';
import '../widgets/portal_shell.dart';

class RewardsScreen extends StatefulWidget {
  final AuthState auth;
  final bool admin;
  const RewardsScreen({super.key, required this.auth, this.admin = false});
  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  Map<String, dynamic> data = {};
  bool loading = true, busy = false;
  String? error;
  int? _goalRewardId;
  final Map<int, String> _pendingKeys = {};

  List<Map<String, dynamic>> rows(String key) =>
      (data[key] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  int number(dynamic x) => int.tryParse('$x') ?? 0;
  String get endpoint => 'rewards.php?action=';

  @override
  void initState() {
    super.initState();
    if (widget.auth.isLoggedIn) {
      load();
    } else {
      loading = false;
    }
  }

  Future<void> load() async {
    if (!mounted) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await ApiClient.get(
        '$endpoint${widget.admin ? 'manage' : 'overview'}',
        token: widget.auth.token,
      );
      if (mounted) setState(() => data = result);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<Map<String, dynamic>?> mutate(String action, Map<String, dynamic> body) async {
    if (busy) return null;
    setState(() => busy = true);
    try {
      final result = await ApiClient.post('$endpoint$action', body, token: widget.auth.token);
      await load();
      if (!widget.admin) await widget.auth.refreshRewardPoints();
      return result;
    } catch (e) {
      message('$e');
      return null;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> confirm(String text) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Confirmation'),
          content: Text(text),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Confirmer')),
          ],
        ),
      ) ??
      false;

  Future<void> scan() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const _RewardScanner()),
    );
    if (code == null || !mounted) return;
    if (await mutate('claim', {'code': code}) != null) {
      message('+1 point ajouté à votre solde !');
    }
  }

  Future<void> enterCode() async {
    final controller = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Entrer un code Rewards'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Code QR fourni par le club',
            hintText: '4EVER-RW:…',
          ),
          onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (code == null || code.trim().isEmpty || !mounted) return;
    if (await mutate('claim', {'code': code.trim()}) != null) {
      message('+1 point ajouté à votre solde !');
    }
  }

  Future<void> redeem(Map<String, dynamic> r) async {
    if (!await confirm('Échanger ${r['points']} points contre ${r['name']} ?') || !mounted) return;
    final id = number(r['id']);
    final key = _pendingKeys.putIfAbsent(
      id,
      () => List.generate(16, (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0')).join(),
    );
    final res = await mutate('redeem', {'id': id, 'request_key': key});
    if (res != null) {
      _pendingKeys.remove(id);
      message('Bon disponible dans Mes bons.');
      final voucherCode = '${res['voucher'] ?? ''}';
      if (voucherCode.isNotEmpty && mounted) {
        _showVoucherQrSheet({
          'name': r['name'],
          'points': r['points'],
          'voucher': voucherCode,
          'status': 'pending',
        });
      }
    }
  }

  Future<void> generate() async {
    final count = TextEditingController(text: '1'), hours = TextEditingController(text: '24');
    final args = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Générer des QR codes'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: count,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Nombre (1–50)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: hours,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Validité en heures (1–720)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annuler')),
          FilledButton(
            onPressed: () => Navigator.pop(c, {
              'count': int.tryParse(count.text),
              'hours': int.tryParse(hours.text),
            }),
            child: const Text('Générer'),
          ),
        ],
      ),
    );
    count.dispose();
    hours.dispose();
    if (args == null || !mounted) return;
    final res = await mutate('generate', args);
    if (res == null || !mounted) return;
    final codes = (res['codes'] as List).cast<String>();
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('QR codes uniques'),
        content: SizedBox(
          width: 320,
          child: ListView(
            shrinkWrap: true,
            children: [
              const Text('Conservez ces codes maintenant : ils ne sont pas récupérables.'),
              for (final code in codes)
                Column(
                  children: [
                    const SizedBox(height: 12),
                    QrImageView(data: code, size: 200, backgroundColor: Colors.white),
                    TextButton(
                      onPressed: () => Clipboard.setData(ClipboardData(text: code)),
                      child: const Text('Copier le code'),
                    ),
                  ],
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Clipboard.setData(ClipboardData(text: codes.join('\n'))),
            child: const Text('Tout copier'),
          ),
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Fermer')),
        ],
      ),
    );
  }

  Future<void> edit([Map<String, dynamic>? r]) async {
    String kind = '${r?['kind'] ?? 'match'}';
    int? product = r?['product_id'] == null ? null : number(r?['product_id']);
    bool active = r == null || number(r['active']) == 1;
    final name = TextEditingController(text: '${r?['name'] ?? 'Match gratuit'}');
    final points = TextEditingController(text: '${r?['points'] ?? 20}');
    Uint8List? imageBytes;
    bool removeImage = false;
    String linkedImagePath() {
      if (product == null || kind == 'match') return '';
      for (final candidate in rows(kind)) {
        if (number(candidate['id']) == product) {
          return '${candidate['image_path'] ?? ''}';
        }
      }
      return '';
    }
    final args = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => AlertDialog(
          title: Text(r == null ? 'Nouvelle récompense' : 'Modifier'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (imageBytes != null)
                  Image.memory(imageBytes!, height: 150, fit: BoxFit.contain)
                else if (!removeImage &&
                    ('${r?['image_path'] ?? ''}'.isNotEmpty || linkedImagePath().isNotEmpty))
                  Image.network(
                    ApiConfig.assetUrl(
                      '${r?['image_path'] ?? ''}'.isNotEmpty
                          ? '${r?['image_path']}'
                          : linkedImagePath(),
                    ),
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
                          if (c.mounted) {
                            ScaffoldMessenger.of(c).showSnackBar(
                              const SnackBar(content: Text('Image : 2 Mo maximum')),
                            );
                          }
                          return;
                        }
                        final bytes = await picked.readAsBytes();
                        if (c.mounted) update(() { imageBytes = bytes; removeImage = false; });
                      },
                      icon: const Icon(Icons.image_outlined),
                      label: const Text('Choisir une image'),
                    ),
                    TextButton(
                      onPressed: () => update(() { imageBytes = null; removeImage = true; }),
                      child: Text(kind == 'match' ? 'Retirer image' : 'Utiliser image du produit'),
                    ),
                  ],
                ),
                const Text('JPG, PNG ou WebP · 2 Mo maximum'),
                DropdownButtonFormField<String>(
                  initialValue: kind,
                  items: const [
                    DropdownMenuItem(value: 'match', child: Text('Match gratuit')),
                    DropdownMenuItem(value: 'boutique', child: Text('Boutique')),
                    DropdownMenuItem(value: 'buvette', child: Text('Buvette')),
                  ],
                  onChanged: (v) => update(() {
                    kind = v!;
                    product = null;
                  }),
                ),
                const SizedBox(height: 12),
                if (kind == 'match')
                  TextField(controller: name, decoration: const InputDecoration(labelText: 'Nom'))
                else
                  DropdownButtonFormField<int>(
                    key: ValueKey(kind),
                    isExpanded: true,
                    initialValue: rows(kind).any((p) => number(p['id']) == product) ? product : null,
                    items: rows(kind)
                        .map((p) => DropdownMenuItem(
                              value: number(p['id']),
                              child: Text('${p['name']}', overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (v) => update(() => product = v),
                    decoration: const InputDecoration(labelText: 'Produit'),
                  ),
                const SizedBox(height: 12),
                TextField(
                  controller: points,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Points requis'),
                ),
                SwitchListTile(
                  value: active,
                  onChanged: (v) => update(() => active = v),
                  title: const Text('Active'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annuler')),
            FilledButton(
              onPressed: () => Navigator.pop(c, {
                'id': number(r?['id']),
                'kind': kind,
                'product_id': product,
                'name': name.text,
                'points': int.tryParse(points.text),
                'active': active ? 1 : 0,
                if (imageBytes != null) 'image_base64': base64Encode(imageBytes!),
                if (removeImage) 'remove_image': true,
              }),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    points.dispose();
    if (args != null && mounted) await mutate('save', args);
  }

  Future<void> voucherAction(String action, [String? value]) async {
    final controller = TextEditingController(text: value ?? '');
    final code = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(action == 'cancel' ? 'Annuler et rembourser' : 'Valider la remise'),
        content: TextField(controller: controller, decoration: const InputDecoration(labelText: 'Code du bon')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Retour')),
          FilledButton(
            onPressed: () => Navigator.pop(c, controller.text.trim()),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (code != null && mounted && await mutate(action, {'voucher': code}) != null) {
      message('Bon traité.');
    }
  }

  void _pickGoalDialog(List<Map<String, dynamic>> catalog) {
    if (catalog.isEmpty) {
      message('Aucune récompense disponible pour le moment.');
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.dark,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Choisir un objectif', style: AppTheme.displayFont(size: 20)),
              const SizedBox(height: 4),
              Text('Suivez votre progression vers votre prochaine récompense.',
                  style: AppTheme.bodyFont(size: 13, color: AppColors.muted)),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: catalog.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final r = catalog[i];
                    final id = number(r['id']);
                    final selected = id == _goalRewardId;
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        setState(() => _goalRewardId = id);
                        Navigator.pop(c);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: selected ? AppColors.gold.withValues(alpha: 0.12) : AppColors.cardDark,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: selected ? AppColors.gold : AppColors.line),
                        ),
                        child: Row(
                          children: [
                            _rewardImage('${r['display_image_path'] ?? ''}', '${r['kind']}'),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text('${r['name']}',
                                  style: AppTheme.bodyFont(size: 14, weight: FontWeight.w700)),
                            ),
                            Text('${r['points']} pts',
                                style: AppTheme.bodyFont(size: 13, weight: FontWeight.w700, color: AppColors.gold)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showHistorySheet(int balance, List<Map<String, dynamic>> history) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.dark,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.35,
        maxChildSize: 0.9,
        expand: false,
        builder: (_, scrollCtrl) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(99)),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: Text('Historique des points', style: AppTheme.displayFont(size: 20))),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text('$balance pts',
                        style: AppTheme.bodyFont(size: 12, weight: FontWeight.w700, color: AppColors.gold)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: history.isEmpty
                    ? Center(
                        child: Text('Aucune transaction pour le moment.',
                            style: AppTheme.bodyFont(size: 13, color: AppColors.muted)),
                      )
                    : ListView.separated(
                        controller: scrollCtrl,
                        itemCount: history.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final h = history[i];
                          final amt = number(h['amount']);
                          final positive = amt > 0;
                          return PadelCard(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            child: Row(
                              children: [
                                Icon(
                                  positive ? Icons.add_circle_outline : Icons.redeem_outlined,
                                  color: positive ? AppColors.green : AppColors.gold,
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('${h['reason']}',
                                          style: AppTheme.bodyFont(size: 14, weight: FontWeight.w600)),
                                      Text('${h['created_at']}',
                                          style: AppTheme.bodyFont(size: 12, color: AppColors.muted)),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${positive ? '+' : ''}$amt pts',
                                  style: AppTheme.bodyFont(
                                    size: 14,
                                    weight: FontWeight.w700,
                                    color: positive ? AppColors.green : AppColors.gold,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showVoucherQrSheet(Map<String, dynamic> voucher) {
    final balance = number(data['balance']);
    final code = '${voucher['voucher'] ?? ''}';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.ink,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(99)),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.gold,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.onAccent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.account_balance_wallet_outlined, color: AppColors.onAccent, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SOLDE FIDÉLITÉ',
                            style: AppTheme.bodyFont(
                              size: 11,
                              weight: FontWeight.w700,
                              color: AppColors.onAccent.withValues(alpha: 0.85),
                              letterSpacing: 1.0,
                            ),
                          ),
                          Text(
                            '$balance pts',
                            style: AppTheme.displayFont(size: 22, color: AppColors.onAccent, weight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.card_giftcard_rounded, color: AppColors.onAccent.withValues(alpha: 0.8), size: 24),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              PadelCard(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                child: Column(
                  children: [
                    Container(
                      width: 32,
                      height: 3,
                      decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(99)),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'VOTRE BON RÉCOMPENSE',
                      style: AppTheme.bodyFont(size: 13, weight: FontWeight.w800, letterSpacing: 1.1),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Présentez ce code à l\'accueil pour recevoir : ${voucher['name']}',
                      textAlign: TextAlign.center,
                      style: AppTheme.bodyFont(size: 12.5, color: AppColors.muted),
                    ),
                    const SizedBox(height: 18),
                    _CornerQrFrame(
                      accent: AppColors.gold,
                      child: QrImageView(
                        data: code,
                        size: 184,
                        backgroundColor: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SelectableText(
                      code,
                      style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
                    ),
                    const SizedBox(height: 6),
                    TextButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: code));
                        message('Code du bon copié.');
                      },
                      icon: Icon(Icons.copy_rounded, size: 16, color: AppColors.gold),
                      label: Text('Copier le code',
                          style: AppTheme.bodyFont(size: 13, weight: FontWeight.w700, color: AppColors.gold)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _kindIcon(String kind) => switch (kind) {
        'boutique' => Icons.shopping_bag_outlined,
        'buvette' => Icons.local_cafe_outlined,
        _ => Icons.sports_tennis_rounded,
      };

  Widget _rewardImage(String path, String kind, {double size = 48}) => ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: SizedBox(
          width: size,
          height: size,
          child: path.isEmpty
              ? ColoredBox(
                  color: AppColors.surface2,
                  child: Icon(_kindIcon(kind), color: AppColors.gold),
                )
              : Image.network(
                  ApiConfig.assetUrl(path),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => ColoredBox(
                    color: AppColors.surface2,
                    child: Icon(Icons.broken_image_outlined, color: AppColors.muted),
                  ),
                ),
        ),
      );

  String _kindLabel(String kind) => switch (kind) {
        'boutique' => 'Boutique du club',
        'buvette' => 'Buvette du club',
        _ => 'Match gratuit',
      };

  Widget client() {
    final balance = number(data['balance']);
    final catalog = rows('catalog');
    final vouchers = rows('vouchers');
    final history = rows('history');
    final goal = catalog.cast<Map<String, dynamic>?>().firstWhere(
          (r) => number(r?['id']) == _goalRewardId,
          orElse: () => null,
        );
    final goalPts = goal == null ? 0 : number(goal['points']);
    final goalProgress = goalPts > 0 ? (balance / goalPts).clamp(0.0, 1.0) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top 2-column summary row: Goal card + Points card
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _pickGoalDialog(catalog),
                  child: PadelCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.gold.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.flag_rounded, color: AppColors.gold, size: 20),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                goal == null ? 'Définir un objectif' : '${goal['name']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: AppTheme.bodyFont(size: 13.5, weight: FontWeight.w700),
                              ),
                            ),
                            if (goal == null) ...[
                              const SizedBox(width: 4),
                              Icon(Icons.info_outline_rounded, size: 14, color: AppColors.muted),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        if (goal == null)
                          Text(
                            'Gagner des cadeaux',
                            textAlign: TextAlign.center,
                            style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
                          )
                        else ...[
                          Text(
                            '$balance / $goalPts pts',
                            style: AppTheme.bodyFont(size: 12, color: AppColors.gold, weight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: goalProgress,
                              minHeight: 5,
                              backgroundColor: AppColors.line,
                              color: AppColors.gold,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _showHistorySheet(balance, history),
                  child: PadelCard(
                    borderColor: AppColors.gold,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'POINTS',
                          style: AppTheme.bodyFont(
                            size: 11,
                            weight: FontWeight.w800,
                            color: AppColors.muted,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$balance',
                          style: AppTheme.displayFont(size: 36, color: AppColors.gold, weight: FontWeight.w800, height: 1.05),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.gold.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            'DÉTAILS',
                            style: AppTheme.bodyFont(
                              size: 11,
                              weight: FontWeight.w800,
                              color: AppColors.gold,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Middle Banner Card: Scan QR code
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: busy ? null : scan,
          child: PadelCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.qr_code_scanner_rounded, color: AppColors.gold, size: 32),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Scanner un QR code !',
                        style: AppTheme.bodyFont(size: 16, weight: FontWeight.w800, color: AppColors.gold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Scannez le code donné par le club pour gagner +1 point.',
                        style: AppTheme.bodyFont(size: 12.5, color: AppColors.muted, height: 1.35),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.chevron_right_rounded, color: AppColors.muted),
              ],
            ),
          ),
        ),

        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: busy ? null : enterCode,
            icon: const Icon(Icons.keyboard_alt_outlined),
            label: const Text('Entrer un code sans scanner'),
          ),
        ),

        // Active / past vouchers
        if (vouchers.isNotEmpty) ...[
          const SizedBox(height: 22),
          Text('Mes bons', style: AppTheme.displayFont(size: 20, color: AppColors.gold)),
          const SizedBox(height: 10),
          for (final v in vouchers) ...[
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: v['status'] == 'pending' ? () => _showVoucherQrSheet(v) : null,
              child: PadelCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Icon(
                      v['status'] == 'pending'
                          ? Icons.confirmation_number_outlined
                          : v['status'] == 'fulfilled'
                              ? Icons.check_circle_outline_rounded
                              : Icons.cancel_outlined,
                      color: v['status'] == 'fulfilled'
                          ? AppColors.green
                          : v['status'] == 'pending'
                              ? AppColors.gold
                              : AppColors.muted,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${v['name']}', style: AppTheme.bodyFont(size: 14, weight: FontWeight.w700)),
                          Text(
                            '${v['status'] == 'pending' ? 'En attente' : v['status'] == 'fulfilled' ? 'Validé' : 'Annulé'} • ${v['points']} pts',
                            style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                    if (v['status'] == 'pending')
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.gold,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          'Voir QR',
                          style: AppTheme.bodyFont(size: 12, weight: FontWeight.w700, color: AppColors.onAccent),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],

        // Redeem points catalog
        const SizedBox(height: 22),
        Text('Échanger des points', style: AppTheme.displayFont(size: 20, color: AppColors.gold)),
        const SizedBox(height: 10),
        if (catalog.isEmpty)
          PadelCard(
            child: Text(
              'Aucune récompense disponible pour le moment.',
              style: AppTheme.bodyFont(size: 13, color: AppColors.muted),
            ),
          ),
        for (final r in catalog) ...[
          _buildCatalogCard(r, balance),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildCatalogCard(Map<String, dynamic> r, int balance) {
    final pts = number(r['points']);
    final unlocked = balance >= pts;
    final kind = '${r['kind']}';
    final imagePath = '${r['display_image_path'] ?? ''}';

    return PadelCard(
      padding: EdgeInsets.zero,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.horizontal(left: Radius.circular(13)),
            child: SizedBox(
              width: 98,
              height: 98,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (imagePath.isEmpty)
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            AppColors.gold.withValues(alpha: 0.18),
                            AppColors.surface2,
                          ],
                        ),
                      ),
                      child: Icon(_kindIcon(kind), size: 36, color: AppColors.gold),
                    )
                  else
                    Image.network(
                      ApiConfig.assetUrl(imagePath),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: AppColors.surface2,
                        child: Icon(Icons.broken_image_outlined, size: 32, color: AppColors.muted),
                      ),
                    ),
                  if (!unlocked)
                    Container(
                      color: Colors.black.withValues(alpha: 0.38),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white.withValues(alpha: 0.65), width: 1.5),
                          ),
                          child: const Icon(Icons.lock_outline_rounded, color: Colors.white, size: 18),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${r['name']}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.bodyFont(size: 15, weight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _kindLabel(kind),
                    style: AppTheme.bodyFont(size: 12.5, color: AppColors.muted),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.gold.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.star_rounded, size: 15, color: Color(0xFFF59E0B)),
                            const SizedBox(width: 4),
                            Text(
                              '$pts pts',
                              style: AppTheme.bodyFont(size: 12.5, weight: FontWeight.w800, color: AppColors.gold),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      if (unlocked)
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.gold,
                            foregroundColor: AppColors.onAccent,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: busy ? null : () => redeem(r),
                          child: const Text('Échanger'),
                        )
                      else
                        Text(
                          'Manque ${pts - balance} pts',
                          style: AppTheme.bodyFont(size: 11.5, color: AppColors.muted, weight: FontWeight.w600),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget heading(String s) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 8),
        child: Text(s, style: AppTheme.displayFont(size: 18, color: AppColors.gold)),
      );

  Widget tile(String title, String subtitle, {Widget? trailing, Widget? leading, IconData icon = Icons.card_giftcard}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: PadelCard(
          padding: EdgeInsets.zero,
          child: ListTile(
            leading: leading ?? Icon(icon, color: AppColors.gold),
            title: Text(title, style: AppTheme.bodyFont(size: 14, weight: FontWeight.w700)),
            subtitle: Text(subtitle, style: AppTheme.bodyFont(size: 12.5, color: AppColors.muted)),
            trailing: trailing,
          ),
        ),
      );

  Widget admin() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          tile('Points distribués', '${data['distributed'] ?? 0}', icon: Icons.stars),
          const SizedBox(height: 4),
          FilledButton.icon(
            onPressed: busy ? null : generate,
            icon: const Icon(Icons.qr_code),
            label: const Text('Générer des QR codes'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: busy ? null : () => voucherAction('fulfill'),
            child: const Text('Valider un bon'),
          ),
          heading('Catalogue'),
          FilledButton(onPressed: busy ? null : () => edit(), child: const Text('Nouvelle récompense')),
          const SizedBox(height: 8),
          for (final r in rows('catalog'))
            tile(
              '${r['name']}',
              '${r['kind']} • ${r['points']} pts • ${number(r['active']) == 1 ? 'Active' : 'Inactive'}',
              leading: _rewardImage('${r['display_image_path'] ?? ''}', '${r['kind']}'),
              trailing: IconButton(onPressed: busy ? null : () => edit(r), icon: const Icon(Icons.edit)),
            ),
          heading('Bons clients'),
          for (final r in rows('vouchers'))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PadelCard(
                padding: EdgeInsets.zero,
                child: ExpansionTile(
                  title: Text('${r['name']} — ${r['full_name']}'),
                  subtitle: Text('${r['status']} • ${r['points']} pts'),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Column(
                        children: [
                          SelectableText('${r['voucher']}'),
                          if (r['status'] == 'pending')
                            Wrap(
                              spacing: 8,
                              children: [
                                TextButton(
                                  onPressed: busy ? null : () => voucherAction('fulfill', '${r['voucher']}'),
                                  child: const Text('Valider'),
                                ),
                                TextButton(
                                  onPressed: busy ? null : () => voucherAction('cancel', '${r['voucher']}'),
                                  child: const Text('Rembourser'),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          heading('Soldes clients'),
          for (final r in rows('accounts')) tile('${r['full_name']}', '${r['balance']} points', icon: Icons.person),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final content = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: !widget.auth.isLoggedIn
              ? FilledButton(
                  onPressed: () => context.go('/connexion'),
                  child: const Text('Connectez-vous pour accéder aux récompenses'),
                )
              : loading
                  ? const Center(child: CircularProgressIndicator())
                  : error != null
                      ? Column(
                          children: [
                            Text(error!),
                            TextButton(onPressed: load, child: const Text('Réessayer')),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text('4EVER REWARDS', style: AppTheme.displayFont(size: 22)),
                                ),
                                IconButton(onPressed: busy ? null : load, icon: const Icon(Icons.refresh)),
                              ],
                            ),
                            if (busy) const LinearProgressIndicator(),
                            const SizedBox(height: 8),
                            widget.admin ? admin() : client(),
                          ],
                        ),
        ),
      ),
    );
    return widget.admin
        ? AdminShell(auth: widget.auth, activeRoute: '/admin/rewards', title: 'Récompenses', child: content)
        : PortalShell(auth: widget.auth, activeRoute: '/rewards', child: content);
  }
}

class _CornerQrFrame extends StatelessWidget {
  final Widget child;
  final Color accent;
  const _CornerQrFrame({required this.child, required this.accent});

  @override
  Widget build(BuildContext context) {
    const double arm = 24;
    const double stroke = 2.5;
    Widget corner(Alignment align) {
      final top = align == Alignment.topLeft || align == Alignment.topRight;
      final left = align == Alignment.topLeft || align == Alignment.bottomLeft;
      return Positioned(
        top: top ? 0 : null,
        bottom: top ? null : 0,
        left: left ? 0 : null,
        right: left ? null : 0,
        child: Container(
          width: arm,
          height: arm,
          decoration: BoxDecoration(
            border: Border(
              top: top ? BorderSide(color: accent, width: stroke) : BorderSide.none,
              bottom: top ? BorderSide.none : BorderSide(color: accent, width: stroke),
              left: left ? BorderSide(color: accent, width: stroke) : BorderSide.none,
              right: left ? BorderSide.none : BorderSide(color: accent, width: stroke),
            ),
            borderRadius: BorderRadius.only(
              topLeft: top && left ? const Radius.circular(12) : Radius.zero,
              topRight: top && !left ? const Radius.circular(12) : Radius.zero,
              bottomLeft: !top && left ? const Radius.circular(12) : Radius.zero,
              bottomRight: !top && !left ? const Radius.circular(12) : Radius.zero,
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: 212,
      height: 212,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
            child: child,
          ),
          corner(Alignment.topLeft),
          corner(Alignment.topRight),
          corner(Alignment.bottomLeft),
          corner(Alignment.bottomRight),
        ],
      ),
    );
  }
}

class _RewardScanner extends StatefulWidget {
  const _RewardScanner();
  @override
  State<_RewardScanner> createState() => _RewardScannerState();
}

class _RewardScannerState extends State<_RewardScanner> {
  bool found = false;
  final controller = MobileScannerController(formats: [BarcodeFormat.qrCode]);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Scanner votre QR code')),
        body: MobileScanner(
          controller: controller,
          onDetect: (capture) {
            if (found) return;
            for (final b in capture.barcodes) {
              final code = b.rawValue;
              if (code != null && code.startsWith('4EVER-RW:')) {
                found = true;
                Navigator.pop(context, code);
                break;
              }
            }
          },
        ),
      );
}
