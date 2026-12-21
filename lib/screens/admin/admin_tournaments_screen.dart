import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/portal_shell.dart';

double _dialogWidth(BuildContext context, double preferredWidth) =>
    (MediaQuery.sizeOf(context).width - 80)
        .clamp(0.0, preferredWidth)
        .toDouble();

class AdminTournamentsScreen extends StatefulWidget {
  final AuthState auth;
  const AdminTournamentsScreen({super.key, required this.auth});

  @override
  State<AdminTournamentsScreen> createState() => _AdminTournamentsScreenState();
}

class _AdminTournamentsScreenState extends State<AdminTournamentsScreen> {
  List<Map<String, dynamic>> tournaments = [];
  List<Map<String, dynamic>> activeCourts = [];
  bool loading = true;
  bool busy = false;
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
        'tournaments.php?action=manage',
        token: widget.auth.token,
      );
      final courtResponse = await ApiClient.get(
        'tournaments.php?action=courts',
        token: widget.auth.token,
      );
      if (mounted) {
        setState(() {
          tournaments = List<Map<String, dynamic>>.from(
            (response['tournaments'] as List).map(
              (item) => Map<String, dynamic>.from(item),
            ),
          );
          activeCourts = List<Map<String, dynamic>>.from(
            (courtResponse['courts'] as List).map(
              (court) => Map<String, dynamic>.from(court),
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
    if (date == null) return '$value';
    String two(int number) => number.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year} ${two(date.hour)}:${two(date.minute)}';
  }

  String statusLabel(String status) => switch (status) {
    'draft' => 'Brouillon',
    'published' => 'Inscriptions',
    'registration_closed' => 'Inscriptions fermées',
    'draw_published' => 'Tableau publié',
    'in_progress' => 'En cours',
    'completed' => 'Terminé',
    'cancelled' => 'Annulé',
    _ => status,
  };

  Color statusColor(String status) => switch (status) {
    'published' => AppColors.gold,
    'draw_published' || 'in_progress' => AppColors.red,
    'completed' => AppColors.green,
    'cancelled' => AppColors.muted,
    _ => AppColors.muted,
  };

  Future<void> saveTournament([Map<String, dynamic>? item]) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) =>
          _TournamentEditor(item: item ?? const {}, courts: activeCourts),
    );
    if (result == null || !mounted) return;
    setState(() => busy = true);
    try {
      await ApiClient.post(
        'tournaments.php?action=save',
        result,
        token: widget.auth.token,
      );
      await load();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Brouillon enregistré.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> mutate(
    String action,
    Map<String, dynamic> item, {
    bool confirm = false,
  }) async {
    if (busy) return;
    if (confirm) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 16,
          ),
          title: const Text('Annuler le tournoi ?'),
          content: Text('${item['title']}'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Retour'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Annuler le tournoi'),
            ),
          ],
        ),
      );
      if (yes != true || !mounted) return;
    }
    setState(() => busy = true);
    try {
      await ApiClient.post('tournaments.php?action=$action', {
        'id': item['id'],
      }, token: widget.auth.token);
      await load();
      if (action == 'delete' && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Tournoi supprimé.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> deleteTournament(Map<String, dynamic> item) async {
    if (busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        title: const Text('Supprimer définitivement ce tournoi ?'),
        content: Text(
          '« ${item['title']} » et ses inscriptions, équipes et matchs seront supprimés. Les terrains bloqués seront libérés.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Retour'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer le tournoi'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await mutate('delete', item);
  }

  Future<void> manage(Map<String, dynamic> item) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _TournamentManagementDialog(
        auth: widget.auth,
        tournamentId: int.parse('${item['id']}'),
      ),
    );
    if (mounted) await load();
  }

  Widget tournamentCard(Map<String, dynamic> item) {
    final status = '${item['status']}';
    final pendingCount = int.tryParse('${item['pending_count'] ?? 0}') ?? 0;
    final terminal = ['completed', 'cancelled'].contains(status);
    return PadelCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: statusColor(status).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: statusColor(status).withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  statusLabel(status),
                  style: AppTheme.bodyFont(
                    size: 11,
                    color: statusColor(status),
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              PopupMenuButton<String>(
                tooltip: 'Autres actions',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 180),
                onSelected: (action) {
                  if (action == 'delete') {
                    deleteTournament(item);
                  } else {
                    mutate('cancel', item, confirm: true);
                  }
                },
                itemBuilder: (context) => [
                  if (!terminal)
                    const PopupMenuItem(
                      value: 'cancel',
                      child: ListTile(
                        dense: true,
                        leading: Icon(Icons.event_busy_outlined),
                        title: Text('Annuler le tournoi'),
                      ),
                    ),
                  PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      dense: true,
                      leading: Icon(Icons.delete_outline, color: AppColors.red),
                      title: Text(
                        'Supprimer',
                        style: TextStyle(color: AppColors.red),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${item['title']}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.displayFont(size: 20),
          ),
          if (item['ftt_category'] != null && item['ftt_category'] != 'NONE')
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                'Catégorie FTT ${item['ftt_category']}',
                style: AppTheme.bodyFont(
                  size: 12,
                  color: AppColors.gold,
                  weight: FontWeight.w700,
                ),
              ),
            ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              _tournamentMeta(
                Icons.calendar_month_outlined,
                dateLabel(item['starts_at']),
              ),
              _tournamentMeta(
                Icons.groups_outlined,
                '${item['registered_count']}/${item['capacity']} ${item['entry_mode'] == 'pairs' ? 'équipes' : 'joueurs'}',
              ),
              if (pendingCount > 0)
                _tournamentMeta(
                  Icons.hourglass_top_rounded,
                  '$pendingCount en attente',
                  color: AppColors.gold,
                ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: AppColors.line),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: busy ? null : () => manage(item),
                icon: const Icon(Icons.tune, size: 18),
                label: const Text('Gérer'),
              ),
              if (status == 'draft')
                OutlinedButton(
                  onPressed: busy ? null : () => saveTournament(item),
                  child: const Text('Modifier'),
                ),
              if (status == 'draft')
                FilledButton(
                  onPressed: busy ? null : () => mutate('publish', item),
                  child: const Text('Publier'),
                ),
              if (status == 'published')
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => mutate('close_registration', item),
                  child: const Text('Fermer les inscriptions'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tournamentMeta(IconData icon, String value, {Color? color}) =>
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color ?? AppColors.muted),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.bodyFont(
                  size: 12,
                  color: color ?? AppColors.muted,
                ),
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => AdminShell(
    auth: widget.auth,
    activeRoute: '/admin/tournois',
    title: 'Tournois',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 620;
            final heading = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Gestion des tournois',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.displayFont(size: compact ? 26 : 30),
                ),
                const SizedBox(height: 3),
                Text(
                  'Créez, publiez et suivez les inscriptions.',
                  style: AppTheme.bodyFont(size: 13, color: AppColors.muted),
                ),
              ],
            );
            final createButton = PadelButton(
              label: 'Nouveau tournoi',
              icon: Icons.add,
              small: true,
              loading: busy,
              onPressed: busy ? null : () => saveTournament(),
            );
            if (compact) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [heading, const SizedBox(height: 14), createButton],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: heading),
                const SizedBox(width: 20),
                createButton,
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Text(
                'Liste des tournois',
                style: AppTheme.displayFont(size: 21),
              ),
            ),
            Text(
              '${tournaments.length} au total',
              style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (loading || busy) const LinearProgressIndicator(),
        if (error != null)
          PadelCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Impossible de charger les tournois : $error'),
                TextButton(onPressed: load, child: const Text('Réessayer')),
              ],
            ),
          )
        else if (!loading && tournaments.isEmpty)
          const PadelCard(
            child: Text('Aucun tournoi. Créez un brouillon pour commencer.'),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 1240
                  ? 3
                  : constraints.maxWidth >= 760
                  ? 2
                  : 1;
              final width =
                  (constraints.maxWidth - 14 * (columns - 1)) / columns;
              return Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  for (final item in tournaments)
                    SizedBox(width: width, child: tournamentCard(item)),
                ],
              );
            },
          ),
      ],
    ),
  );
}

class _TournamentEditor extends StatefulWidget {
  final Map<String, dynamic> item;
  final List<Map<String, dynamic>> courts;
  const _TournamentEditor({required this.item, required this.courts});

  @override
  State<_TournamentEditor> createState() => _TournamentEditorState();
}

class _TournamentEditorState extends State<_TournamentEditor> {
  final form = GlobalKey<FormState>();
  late final TextEditingController title;
  late final TextEditingController description;
  late final TextEditingController capacity;
  late final TextEditingController fee;
  late final TextEditingController targetPoints;
  late final TextEditingController mexicanoRoundLimit;
  late final TextEditingController groupCount;
  late final TextEditingController qualifiersPerGroup;
  late final Set<int> selectedCourtIds;
  late String entryMode;
  late String format;
  late String fttCategory;
  late String approvalMode;
  late bool puntoOroEnabled;
  late DateTime startsAt;
  late DateTime endsAt;
  late DateTime opensAt;
  late DateTime closesAt;
  int currentStep = 0;

  @override
  void initState() {
    super.initState();
    title = TextEditingController(text: '${widget.item['title'] ?? ''}');
    description = TextEditingController(
      text: '${widget.item['description'] ?? ''}',
    );
    capacity = TextEditingController(text: '${widget.item['capacity'] ?? 16}');
    fee = TextEditingController(
      text: '${widget.item['entry_fee_tnd'] ?? '0.000'}',
    );
    targetPoints = TextEditingController(
      text: '${widget.item['target_points'] ?? 24}',
    );
    mexicanoRoundLimit = TextEditingController(
      text: '${widget.item['mexicano_round_limit'] ?? 5}',
    );
    groupCount = TextEditingController(
      text: '${widget.item['group_count'] ?? 2}',
    );
    qualifiersPerGroup = TextEditingController(
      text: '${widget.item['qualifiers_per_group'] ?? 2}',
    );
    entryMode = '${widget.item['entry_mode'] ?? 'pairs'}';
    format = '${widget.item['competition_format'] ?? 'knockout'}';
    if (format == 'pool_to_knockout') entryMode = 'pairs';
    fttCategory = '${widget.item['ftt_category'] ?? 'NONE'}';
    approvalMode = '${widget.item['approval_mode'] ?? 'automatic'}';
    puntoOroEnabled =
        widget.item['punto_oro_enabled'] == true ||
        '${widget.item['punto_oro_enabled'] ?? 0}' == '1';
    if (fttCategory != 'NONE') puntoOroEnabled = true;
    final rawCourtIds = widget.item['court_ids'];
    final savedCourtIds = rawCourtIds is List
        ? rawCourtIds.map((value) => int.tryParse('$value')).whereType<int>()
        : rawCourtIds is String && rawCourtIds.isNotEmpty
        ? rawCourtIds
              .split(',')
              .map((value) => int.tryParse(value.trim()))
              .whereType<int>()
        : const <int>[];
    selectedCourtIds = savedCourtIds.toSet()
      ..retainAll(
        widget.courts.map((court) => int.parse('${court['id']}')).toSet(),
      );
    if (selectedCourtIds.isEmpty) {
      selectedCourtIds.addAll(
        widget.courts.map((court) => int.parse('${court['id']}')),
      );
    }
    final now = DateTime.now();
    startsAt =
        DateTime.tryParse('${widget.item['starts_at'] ?? ''}') ??
        now.add(const Duration(days: 30));
    endsAt =
        DateTime.tryParse('${widget.item['ends_at'] ?? ''}') ??
        startsAt.add(const Duration(days: 1));
    opensAt =
        DateTime.tryParse('${widget.item['registration_opens_at'] ?? ''}') ??
        now;
    closesAt =
        DateTime.tryParse('${widget.item['registration_closes_at'] ?? ''}') ??
        startsAt.subtract(const Duration(days: 1));
  }

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    capacity.dispose();
    fee.dispose();
    targetPoints.dispose();
    mexicanoRoundLimit.dispose();
    groupCount.dispose();
    qualifiersPerGroup.dispose();
    super.dispose();
  }

  String fmt(DateTime value) {
    String two(int number) => number.toString().padLeft(2, '0');
    return '${value.year}-${two(value.month)}-${two(value.day)} ${two(value.hour)}:${two(value.minute)}';
  }

  static const _stepTitles = [
    'Format et catégorie',
    'Règles et frais',
    'Terrains et horaires',
    'Inscriptions',
  ];

  bool validateCurrentStep() {
    if (!(form.currentState?.validate() ?? false)) return false;
    if (currentStep == 2 && selectedCourtIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choisissez au moins un terrain.')),
      );
      return false;
    }
    if (currentStep == 2 && !endsAt.isAfter(startsAt)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('La fin doit suivre le début du tournoi.'),
        ),
      );
      return false;
    }
    if (currentStep == 3 &&
        (!opensAt.isBefore(closesAt) || !closesAt.isBefore(startsAt))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Les inscriptions doivent fermer avant le début du tournoi.',
          ),
        ),
      );
      return false;
    }
    return true;
  }

  void nextStep() {
    if (!validateCurrentStep()) return;
    setState(() => currentStep++);
  }

  Widget fieldSection(String title, String detail) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 8),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTheme.bodyFont(weight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(
            detail,
            style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
          ),
        ],
      ),
    ),
  );

  List<Widget> spacedFields(List<Widget> fields) => [
    for (var index = 0; index < fields.length; index++) ...[
      fields[index],
      if (index < fields.length - 1) const SizedBox(height: 14),
    ],
  ];

  List<Widget> formatFields() => [
    TextFormField(
      controller: title,
      maxLength: 160,
      decoration: const InputDecoration(
        labelText: 'Nom du tournoi',
        counterText: '',
      ),
      validator: (value) => (value ?? '').trim().isEmpty ? 'Nom requis.' : null,
    ),
    TextFormField(
      controller: description,
      maxLength: 10000,
      maxLines: 3,
      decoration: const InputDecoration(
        labelText: 'Description',
        counterText: '',
      ),
      validator: (value) =>
          (value ?? '').trim().isEmpty ? 'Description requise.' : null,
    ),
    DropdownButtonFormField<String>(
      isExpanded: true,
      initialValue: entryMode,
      decoration: const InputDecoration(labelText: 'Mode d’inscription'),
      items: const [
        DropdownMenuItem(value: 'pairs', child: Text('Équipes de deux')),
        DropdownMenuItem(
          value: 'individual',
          child: Text('Joueurs individuels', overflow: TextOverflow.ellipsis),
        ),
      ],
      onChanged:
          fttCategory != 'NONE' ||
              ['americano', 'mexicano', 'pool_to_knockout'].contains(format)
          ? null
          : (value) => setState(() => entryMode = value ?? 'pairs'),
    ),
    DropdownButtonFormField<String>(
      isExpanded: true,
      initialValue: fttCategory,
      decoration: const InputDecoration(labelText: 'Catégorie officielle FTT'),
      items: const [
        DropdownMenuItem(value: 'NONE', child: Text('Tournoi club')),
        DropdownMenuItem(value: 'P25', child: Text('P25')),
        DropdownMenuItem(value: 'P50', child: Text('P50')),
        DropdownMenuItem(value: 'P100', child: Text('P100')),
        DropdownMenuItem(value: 'P250', child: Text('P250')),
        DropdownMenuItem(value: 'P500', child: Text('P500')),
        DropdownMenuItem(value: 'P1000', child: Text('P1000')),
      ],
      onChanged: (value) => setState(() {
        fttCategory = value ?? 'NONE';
        if (fttCategory != 'NONE') {
          entryMode = 'pairs';
          format = 'knockout';
          fee.text = '70.000';
          puntoOroEnabled = true;
        } else {
          puntoOroEnabled = false;
        }
      }),
    ),
    DropdownButtonFormField<String>(
      isExpanded: true,
      initialValue: format,
      decoration: const InputDecoration(labelText: 'Format'),
      items: const [
        DropdownMenuItem(
          value: 'knockout',
          child: Text('Élimination directe', overflow: TextOverflow.ellipsis),
        ),
        DropdownMenuItem(value: 'round_robin', child: Text('Round robin')),
        DropdownMenuItem(
          value: 'pool_to_knockout',
          child: Text(
            'Poules, puis élimination directe',
            overflow: TextOverflow.ellipsis,
          ),
        ),
        DropdownMenuItem(
          value: 'americano',
          child: Text(
            'Americano · partenaires tournants',
            overflow: TextOverflow.ellipsis,
          ),
        ),
        DropdownMenuItem(
          value: 'mexicano',
          child: Text(
            'Mexicano · tours selon le classement',
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
      onChanged: fttCategory != 'NONE'
          ? null
          : (value) => setState(() {
              format = value ?? 'knockout';
              if (['americano', 'mexicano'].contains(format)) {
                entryMode = 'individual';
              } else if (format == 'pool_to_knockout') {
                entryMode = 'pairs';
              }
            }),
    ),
  ];

  List<Widget> rulesFields() => [
    if (format == 'pool_to_knockout') ...[
      TextFormField(
        controller: groupCount,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'Nombre de poules'),
        validator: (value) {
          final count = int.tryParse(value ?? '');
          return count == null || count < 2 || count > 32
              ? 'Saisissez entre 2 et 32 poules.'
              : count * (int.tryParse(qualifiersPerGroup.text) ?? 2) >
                    (int.tryParse(capacity.text) ?? 0)
              ? 'Le nombre de places qualificatives dépasse la capacité.'
              : null;
        },
      ),
      DropdownButtonFormField<int>(
        isExpanded: true,
        initialValue: int.tryParse(qualifiersPerGroup.text) ?? 2,
        decoration: const InputDecoration(labelText: 'Qualifiés par poule'),
        items: const [
          DropdownMenuItem(value: 1, child: Text('1er uniquement')),
          DropdownMenuItem(value: 2, child: Text('1er et 2e')),
        ],
        onChanged: (value) => setState(() {
          qualifiersPerGroup.text = '${value ?? 2}';
        }),
      ),
    ],
    if (['americano', 'mexicano'].contains(format))
      TextFormField(
        controller: targetPoints,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Points à répartir par match',
          helperText:
              'Les scores des deux équipes doivent atteindre cette cible.',
        ),
        validator: (value) {
          final target = int.tryParse(value ?? '');
          return target == null || target < 1 || target > 65535
              ? 'Saisissez une cible entre 1 et 65535.'
              : null;
        },
      ),
    if (format == 'mexicano')
      TextFormField(
        controller: mexicanoRoundLimit,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Nombre de tours',
          helperText: 'Maximum 20 tours.',
        ),
        validator: (value) {
          final count = int.tryParse(value ?? '');
          return count == null || count < 1 || count > 20
              ? 'Saisissez un nombre de 1 à 20.'
              : null;
        },
      ),
    TextFormField(
      controller: fee,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: const InputDecoration(labelText: 'Frais par joueur (TND)'),
      validator: (value) {
        final amount = double.tryParse((value ?? '').replaceAll(',', '.'));
        return amount == null || amount < 0 ? 'Montant invalide.' : null;
      },
    ),
    SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      value: puntoOroEnabled,
      title: const Text('Punto de Oro'),
      subtitle: Text(
        fttCategory == 'NONE'
            ? 'Jouer un point décisif à 40–40.'
            : 'Règle FTT obligatoire pour cette catégorie.',
      ),
      onChanged: fttCategory == 'NONE'
          ? (value) => setState(() => puntoOroEnabled = value)
          : null,
    ),
    if (fttCategory != 'NONE')
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          'Le tournoi FTT exige une licence pour chaque joueur. Les matchs suivent les règles officielles de la catégorie.',
          style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
        ),
      ),
  ];

  List<Widget> scheduleFields() => [
    fieldSection(
      'Terrains réservés',
      'Les terrains choisis seront bloqués pendant le tournoi.',
    ),
    for (final court in widget.courts)
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('${court['name']}'),
        value: selectedCourtIds.contains(int.parse('${court['id']}')),
        onChanged: (selected) => setState(() {
          final courtId = int.parse('${court['id']}');
          if (selected == true) {
            selectedCourtIds.add(courtId);
          } else {
            selectedCourtIds.remove(courtId);
          }
        }),
      ),
    const SizedBox(height: 8),
    dateButton('Début', startsAt, 'starts_at'),
    dateButton('Fin', endsAt, 'ends_at'),
  ];

  List<Widget> registrationFields() => [
    TextFormField(
      controller: capacity,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: entryMode == 'pairs'
            ? 'Nombre maximum d’équipes'
            : 'Nombre maximum de joueurs',
      ),
      validator: (value) {
        final count = int.tryParse(value ?? '');
        final rotating = ['americano', 'mexicano'].contains(format);
        final max = rotating ? 128 : 256;
        final min = rotating ? 4 : 2;
        return count == null || count < min || count > max
            ? 'Valeur de $min à $max requise.'
            : null;
      },
    ),
    dateButton('Ouverture des inscriptions', opensAt, 'registration_opens_at'),
    DropdownButtonFormField<String>(
      isExpanded: true,
      initialValue: approvalMode,
      decoration: const InputDecoration(
        labelText: 'Validation des inscriptions',
        helperText:
            'Les demandes en attente réservent une place jusqu’à la décision.',
      ),
      items: const [
        DropdownMenuItem(value: 'automatic', child: Text('Automatique')),
        DropdownMenuItem(
          value: 'manual',
          child: Text('Validation par l’administration'),
        ),
      ],
      onChanged: (value) => setState(() => approvalMode = value ?? 'automatic'),
    ),
    dateButton('Clôture des inscriptions', closesAt, 'closes_at'),
    const SizedBox(height: 8),
    fieldSection(
      'Licence FTT et paiement',
      '${fttCategory == 'NONE' ? 'Aucune licence FTT obligatoire.' : 'Une licence FTT sera demandée à chaque joueur.'} Le paiement au club reste à valider par le personnel.',
    ),
  ];

  Future<void> chooseDateTime(String field) async {
    final current = switch (field) {
      'starts_at' => startsAt,
      'ends_at' => endsAt,
      'registration_opens_at' => opensAt,
      _ => closesAt,
    };
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (time == null || !mounted) return;
    final value = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    setState(() {
      switch (field) {
        case 'starts_at':
          startsAt = value;
        case 'ends_at':
          endsAt = value;
        case 'registration_opens_at':
          opensAt = value;
        case 'closes_at':
          closesAt = value;
      }
    });
  }

  Widget dateButton(String label, DateTime value, String field) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      onPressed: () => chooseDateTime(field),
      icon: const Icon(Icons.schedule),
      label: Text(
        '$label : ${fmt(value)}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );

  void submit() {
    if (currentStep < _stepTitles.length - 1) {
      nextStep();
      return;
    }
    if (!validateCurrentStep()) return;
    Navigator.pop<Map<String, dynamic>>(context, {
      if (widget.item['id'] != null) 'id': widget.item['id'],
      'title': title.text.trim(),
      'description': description.text.trim(),
      'location': '${widget.item['location'] ?? ''}',
      'capacity': int.parse(capacity.text),
      'entry_fee_tnd': fee.text.trim().replaceAll(',', '.'),
      'entry_mode': entryMode,
      'competition_format': format,
      'ftt_category': fttCategory,
      'approval_mode': approvalMode,
      'punto_oro_enabled': puntoOroEnabled,
      'target_points': int.tryParse(targetPoints.text) ?? 24,
      'mexicano_round_limit': int.tryParse(mexicanoRoundLimit.text) ?? 5,
      'group_count': int.tryParse(groupCount.text) ?? 2,
      'qualifiers_per_group': int.tryParse(qualifiersPerGroup.text) ?? 2,
      'court_ids': selectedCourtIds.toList()..sort(),
      'starts_at': fmt(startsAt),
      'ends_at': fmt(endsAt),
      'registration_opens_at': fmt(opensAt),
      'registration_closes_at': fmt(closesAt),
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
    title: Row(
      children: [
        Expanded(
          child: Text(
            widget.item.isEmpty ? 'Nouveau tournoi' : 'Modifier le brouillon',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${currentStep + 1}/4',
          style: AppTheme.bodyFont(size: 13, color: AppColors.muted),
        ),
      ],
    ),
    content: SizedBox(
      width: _dialogWidth(context, 620),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: (MediaQuery.sizeOf(context).height - 220).clamp(
            120.0,
            620.0,
          ),
        ),
        child: Form(
          key: form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: (currentStep + 1) / 4,
                    minHeight: 5,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _stepTitles[currentStep],
                  style: AppTheme.displayFont(size: 21),
                ),
                const SizedBox(height: 10),
                ...spacedFields(switch (currentStep) {
                  0 => formatFields(),
                  1 => rulesFields(),
                  2 => scheduleFields(),
                  _ => registrationFields(),
                }),
              ],
            ),
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      if (currentStep > 0)
        TextButton(
          onPressed: () => setState(() => currentStep--),
          child: const Text('Retour'),
        ),
      if (currentStep < _stepTitles.length - 1)
        FilledButton(onPressed: nextStep, child: const Text('Continuer'))
      else
        PadelButton(
          label: widget.item.isEmpty ? 'Creer le tournoi' : 'Enregistrer',
          small: true,
          onPressed: submit,
        ),
    ],
  );
}

class _TournamentManagementDialog extends StatefulWidget {
  final AuthState auth;
  final int tournamentId;
  const _TournamentManagementDialog({
    required this.auth,
    required this.tournamentId,
  });

  @override
  State<_TournamentManagementDialog> createState() =>
      _TournamentManagementDialogState();
}

class _TournamentManagementDialogState
    extends State<_TournamentManagementDialog> {
  Map<String, dynamic>? tournament;
  List<Map<String, dynamic>> matches = [];
  List<Map<String, dynamic>> courts = [];
  bool loading = true;
  bool busy = false;
  bool refreshing = false;
  Timer? refreshTimer;
  String? error;
  int? firstPlayerId;
  int? secondPlayerId;

  @override
  void initState() {
    super.initState();
    load();
    refreshTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (mounted && !loading && !busy) load(quiet: true);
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
      final responses = await Future.wait([
        ApiClient.get(
          'tournaments.php?action=admin_detail&id=${widget.tournamentId}',
          token: widget.auth.token,
        ),
        ApiClient.get(
          'tournament_matches.php?action=manage&tournament_id=${widget.tournamentId}',
          token: widget.auth.token,
        ),
        ApiClient.get(
          'tournaments.php?action=courts',
          token: widget.auth.token,
        ),
      ]);
      if (mounted) {
        setState(() {
          tournament = Map<String, dynamic>.from(responses[0]['tournament']);
          error = null;
          matches = List<Map<String, dynamic>>.from(
            (responses[1]['matches'] as List).map(
              (value) => Map<String, dynamic>.from(value),
            ),
          );
          courts = List<Map<String, dynamic>>.from(
            (responses[2]['courts'] as List).map(
              (value) => Map<String, dynamic>.from(value),
            ),
          );
        });
      }
    } catch (e) {
      if (mounted && !quiet) setState(() => error = '$e');
    } finally {
      refreshing = false;
      if (mounted && !quiet) setState(() => loading = false);
    }
  }

  Future<void> post(String endpoint, Map<String, dynamic> body) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await ApiClient.post(endpoint, body, token: widget.auth.token);
      await load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Mise à jour enregistrée.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  List<Map<String, dynamic>> get registrations =>
      List<Map<String, dynamic>>.from(
        (tournament?['registrations'] as List? ?? const []).map(
          (value) => Map<String, dynamic>.from(value),
        ),
      );

  List<Map<String, dynamic>> get unassignedPlayers => registrations
      .where(
        (row) =>
            row['status'] == 'confirmed' &&
            row['player_id'] != null &&
            row['team_id'] == null,
      )
      .toList();

  bool get puntoOroEnabled =>
      tournament?['punto_oro_enabled'] == true ||
      '${tournament?['punto_oro_enabled'] ?? 0}' == '1';

  Future<void> pairSelected() async {
    if (firstPlayerId == null ||
        secondPlayerId == null ||
        firstPlayerId == secondPlayerId) {
      return;
    }
    await post('tournaments.php?action=pair_players', {
      'id': widget.tournamentId,
      'pairs': [
        {
          'player_ids': [firstPlayerId, secondPlayerId],
        },
      ],
    });
    if (mounted) {
      setState(() {
        firstPlayerId = null;
        secondPlayerId = null;
      });
    }
  }

  Future<void> togglePayment(Map<String, dynamic> row) async {
    if (row['player_id'] == null || row['payment_status'] == 'not_required') {
      return;
    }
    await post('tournaments.php?action=payment', {
      'id': widget.tournamentId,
      'player_id': int.parse('${row['player_id']}'),
      'paid': row['payment_status'] == 'paid' ? 0 : 1,
    });
  }

  Future<void> reviewRegistration(
    Map<String, dynamic> row,
    String decision,
  ) async {
    if (decision == 'reject') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Refuser cette demande ?'),
          content: Text('${row['full_name'] ?? row['captain_name']}'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Retour'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Refuser'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    await post('tournaments.php?action=review_registration', {
      'id': widget.tournamentId,
      'registration_id': int.parse('${row['id']}'),
      'decision': decision,
    });
  }

  Future<void> setFttRanking(Map<String, dynamic> row) async {
    final controller = TextEditingController(
      text: '${row['player_rank_points'] ?? 0}',
    );
    final points = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Classement FTT · ${row['full_name']}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Points individuels',
            helperText: 'Licence : ${row['ftt_license_number'] ?? 'absente'}',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(controller.text.trim());
              if (value != null && value >= 0) Navigator.pop(context, value);
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (points != null && mounted) {
      await post('tournaments.php?action=ranking', {
        'id': widget.tournamentId,
        'player_id': int.parse('${row['player_id']}'),
        'player_rank_points': points,
      });
    }
  }

  Future<void> cancelRegistration(Map<String, dynamic> row) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Annuler cette inscription ?'),
        content: Text('${row['captain_name']}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Retour'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Annuler l’inscription'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      await post('tournaments.php?action=cancel_registration', {
        'id': widget.tournamentId,
        'registration_id': int.parse('${row['id']}'),
      });
    }
  }

  Future<void> generateDraw() async {
    await post('tournament_matches.php?action=generate', {
      'tournament_id': widget.tournamentId,
    });
  }

  Future<void> generateNextMexicanoRound() async {
    await post('tournament_matches.php?action=mexicano_next', {
      'tournament_id': widget.tournamentId,
    });
  }

  Future<void> qualifyPools() async {
    await post('tournament_matches.php?action=qualify', {
      'tournament_id': widget.tournamentId,
    });
  }

  Future<void> autoSchedule() async {
    final rotating = [
      'americano',
      'mexicano',
    ].contains(tournament?['competition_format']);
    final duration = await showDialog<int>(
      context: context,
      builder: (_) => _AutoScheduleDialog(defaultDuration: rotating ? 15 : 75),
    );
    if (duration != null && mounted) {
      await post('tournament_matches.php?action=auto_schedule', {
        'tournament_id': widget.tournamentId,
        'duration_minutes': duration,
      });
    }
  }

  Future<void> scheduleMatch(Map<String, dynamic> match) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _ScheduleMatchDialog(
        match: match,
        courts: courts,
        tournament: tournament!,
      ),
    );
    if (result != null && mounted) {
      await post('tournament_matches.php?action=schedule', {
        'tournament_id': widget.tournamentId,
        'match_id': int.parse('${match['id']}'),
        ...result,
      });
    }
  }

  Future<void> recordWinner(Map<String, dynamic> match) async {
    if (tournament?['ftt_category'] != null &&
        tournament?['ftt_category'] != 'NONE') {
      await recordFttResult(match);
      return;
    }
    if (tournament?['competition_format'] == 'pool_to_knockout') {
      await recordFttResult(match);
      return;
    }
    if (['americano', 'mexicano'].contains(tournament?['competition_format'])) {
      await recordAmericanoScore(match);
      return;
    }
    final choices = <String, String>{
      '${match['team1_id']}': '${match['team1_name']}',
      '${match['team2_id']}': '${match['team2_name']}',
    };
    final team1Score = TextEditingController(
      text: '${match['team1_score'] ?? ''}',
    );
    final team2Score = TextEditingController(
      text: '${match['team2_score'] ?? ''}',
    );
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _MatchResultDialog(
        choices: choices,
        initialWinner: match['winner_team_id']?.toString(),
        team1Score: team1Score,
        team2Score: team2Score,
      ),
    );
    team1Score.dispose();
    team2Score.dispose();
    if (result != null && mounted) {
      await post('tournament_matches.php?action=winner', {
        'tournament_id': widget.tournamentId,
        'match_id': int.parse('${match['id']}'),
        ...result,
      });
    }
  }

  Future<void> recordFttResult(Map<String, dynamic> match) async {
    var initialScore = '';
    final rawScore = match['match_scores'];
    if (rawScore is String && rawScore.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawScore);
        final sets = decoded is Map ? decoded['sets'] : null;
        if (sets is List) {
          initialScore = sets.map((set) => '${set[0]}-${set[1]}').join(', ');
        }
      } catch (_) {}
    }
    final scoreText = await showDialog<String>(
      context: context,
      builder: (_) => _FttScoreDialog(initialScore: initialScore),
    );
    if (scoreText == null || !mounted) return;
    final sets = <List<int>>[];
    for (final part in scoreText.split(',')) {
      final values = part.trim().split(RegExp(r'[-–]'));
      if (values.length != 2) continue;
      final side1 = int.tryParse(values[0].trim());
      final side2 = int.tryParse(values[1].trim());
      if (side1 != null && side2 != null) sets.add([side1, side2]);
    }
    if (sets.length != scoreText.split(',').length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Saisissez les scores au format 6-4, 3-6, 10-8.'),
        ),
      );
      return;
    }
    await post('tournament_matches.php?action=ftt_result', {
      'tournament_id': widget.tournamentId,
      'match_id': int.parse('${match['id']}'),
      'sets': sets,
    });
  }

  Future<void> recordPuntoOroPoint(Map<String, dynamic> match) async {
    final livePoints = livePointsFrom(match['match_scores']) ?? const {};
    await showDialog<void>(
      context: context,
      builder: (_) => _PuntoOroPointDialog(
        auth: widget.auth,
        tournamentId: widget.tournamentId,
        matchId: int.parse('${match['id']}'),
        team1Name: '${match['team1_name'] ?? 'Équipe 1'}',
        team2Name: '${match['team2_name'] ?? 'Équipe 2'}',
        initialLivePoints: livePoints,
        onChanged: () => load(quiet: true),
      ),
    );
    if (mounted) await load(quiet: true);
  }

  Future<void> recordAmericanoScore(Map<String, dynamic> match) async {
    final result = await showDialog<Map<String, int>>(
      context: context,
      builder: (_) => _AmericanoScoreDialog(
        target: int.tryParse('${tournament?['target_points']}') ?? 24,
        initialTeam1Score: int.tryParse('${match['team1_score']}'),
        initialTeam2Score: int.tryParse('${match['team2_score']}'),
        team1Name: '${match['player1_name']} & ${match['player2_name']}',
        team2Name: '${match['player3_name']} & ${match['player4_name']}',
      ),
    );
    if (result != null && mounted) {
      await post('tournament_matches.php?action=score', {
        'tournament_id': widget.tournamentId,
        'match_id': int.parse('${match['id']}'),
        'team1_score': result['team1_score'],
        'team2_score': result['team2_score'],
      });
    }
  }

  String dateLabel(dynamic value) {
    final date = DateTime.tryParse('$value');
    if (date == null) return '$value';
    String two(int number) => number.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year} ${two(date.hour)}:${two(date.minute)}';
  }

  String fttScoreLabel(dynamic raw) {
    if (raw is! String || raw.isEmpty) return '';
    try {
      final decoded = jsonDecode(raw);
      final sets = decoded is Map ? decoded['sets'] : null;
      if (sets is List) {
        return sets.map((set) => '${set[0]}-${set[1]}').join(' · ');
      }
    } catch (_) {}
    return '';
  }

  Map<String, dynamic>? livePointsFrom(dynamic raw) {
    try {
      final decoded = raw is String ? jsonDecode(raw) : raw;
      final livePoints = decoded is Map ? decoded['live_points'] : null;
      if (livePoints is Map) return Map<String, dynamic>.from(livePoints);
    } catch (_) {}
    return null;
  }

  String livePointScoreLabel(dynamic raw) {
    final score = livePointsFrom(raw);
    if (score == null) return '';
    final points1 = int.tryParse('${score['team1_points']}') ?? 0;
    final points2 = int.tryParse('${score['team2_points']}') ?? 0;
    final games1 = int.tryParse('${score['team1_games']}') ?? 0;
    final games2 = int.tryParse('${score['team2_games']}') ?? 0;
    String pointLabel(int value) => switch (value) {
      0 => '0',
      1 => '15',
      2 => '30',
      _ => '40',
    };
    final pointScore = points1 == 3 && points2 == 3
        ? '40–40 · Punto de Oro'
        : '${pointLabel(points1)}–${pointLabel(points2)}';
    return 'Jeu : $pointScore · Jeux : $games1–$games2';
  }

  Widget buildRegistrations() {
    final rows = registrations;
    final pendingCount = rows
        .where((row) => row['status'] == 'pending')
        .map((row) => row['id'])
        .toSet()
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Inscriptions · ${rows.where((row) => row['status'] == 'confirmed').length}',
          style: AppTheme.displayFont(size: 22),
        ),
        const SizedBox(height: 8),
        if (pendingCount > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '$pendingCount demande(s) en attente de validation.',
              style: AppTheme.bodyFont(
                size: 12,
                color: AppColors.gold,
                weight: FontWeight.w700,
              ),
            ),
          ),
        if (rows.isEmpty)
          const Text('Aucune inscription.')
        else
          for (final row in rows) registrationCard(row),
        if (tournament?['entry_mode'] == 'individual' &&
            ![
              'americano',
              'mexicano',
            ].contains(tournament?['competition_format']) &&
            tournament?['status'] == 'registration_closed' &&
            matches.isEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'Former une équipe à partir des joueurs individuels',
            style: AppTheme.bodyFont(weight: FontWeight.w700),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final pairSelectors = [
                playerDropdown(
                  firstPlayerId,
                  (value) => setState(() => firstPlayerId = value),
                  'Premier joueur',
                ),
                playerDropdown(
                  secondPlayerId,
                  (value) => setState(() => secondPlayerId = value),
                  'Deuxième joueur',
                ),
              ];
              final pairButton = FilledButton.icon(
                onPressed:
                    busy || firstPlayerId == null || secondPlayerId == null
                    ? null
                    : pairSelected,
                icon: const Icon(Icons.group_add_outlined),
                label: const Text('Associer'),
              );
              if (constraints.maxWidth < 560) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    pairSelectors[0],
                    const SizedBox(height: 8),
                    pairSelectors[1],
                    const SizedBox(height: 8),
                    Align(alignment: Alignment.centerRight, child: pairButton),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: pairSelectors[0]),
                  const SizedBox(width: 10),
                  Expanded(child: pairSelectors[1]),
                  const SizedBox(width: 10),
                  pairButton,
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  Widget registrationCard(Map<String, dynamic> row) {
    final name = '${row['full_name'] ?? row['captain_name']}';
    final isCaptain = row['full_name'] == row['captain_name'];
    final pendingCaptain =
        row['status'] == 'pending' &&
        int.tryParse('${row['member_order']}') == 1;
    final details = [
      if (!isCaptain) 'Responsable : ${row['captain_name']}',
      if ('${row['email'] ?? ''}'.isNotEmpty) '${row['email']}',
      if ('${row['phone'] ?? ''}'.isNotEmpty) '${row['phone']}',
      if (row['payment_method'] == 'pay_at_club') 'Paiement au club',
      if (row['team_name'] != null)
        'Équipe : ${row['team_name']} · total FTT ${row['combined_points'] ?? 0}',
      if (row['ftt_license_number'] != null)
        'Licence FTT : ${row['ftt_license_number']} · ${row['player_rank_points'] ?? 0} pts',
      if (row['status'] == 'pending') 'En attente de validation',
      if (row['status'] == 'cancelled') 'Inscription annulée',
      if (row['payment_status'] == 'paid') 'Paiement confirmé',
      if (row['payment_status'] == 'unpaid') 'Paiement à régler',
      if (row['payment_status'] == 'not_required') 'Gratuit',
    ];

    Widget? statusBadge;
    if (row['status'] == 'pending') {
      statusBadge = _registrationBadge('À valider', AppColors.gold);
    } else if (row['status'] == 'confirmed') {
      statusBadge = _registrationBadge('Confirmée', AppColors.green);
    } else if (row['status'] == 'cancelled') {
      statusBadge = _registrationBadge('Annulée', AppColors.muted);
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.bodyFont(weight: FontWeight.w700),
                  ),
                ),
                if (statusBadge != null) ...[
                  const SizedBox(width: 8),
                  statusBadge,
                ],
              ],
            ),
            if (details.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                details.join(' · '),
                style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
              ),
            ],
            if (pendingCaptain || row['status'] == 'confirmed') ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    if (pendingCaptain) ...[
                      OutlinedButton.icon(
                        onPressed: busy
                            ? null
                            : () => reviewRegistration(row, 'approve'),
                        icon: const Icon(Icons.check_circle_outline, size: 18),
                        label: const Text('Approuver'),
                      ),
                      TextButton.icon(
                        onPressed: busy
                            ? null
                            : () => reviewRegistration(row, 'reject'),
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AppColors.red,
                        ),
                        label: Text(
                          'Refuser',
                          style: TextStyle(color: AppColors.red),
                        ),
                      ),
                    ] else ...[
                      if (tournament?['ftt_category'] != null &&
                          tournament?['ftt_category'] != 'NONE' &&
                          tournament?['status'] == 'registration_closed')
                        IconButton(
                          tooltip: 'Saisir les points FTT',
                          onPressed: busy ? null : () => setFttRanking(row),
                          icon: const Icon(Icons.leaderboard_outlined),
                        ),
                      if (row['payment_status'] != 'not_required')
                        IconButton(
                          tooltip: row['payment_status'] == 'paid'
                              ? 'Marquer impayé'
                              : 'Marquer payé',
                          onPressed: busy ? null : () => togglePayment(row),
                          icon: Icon(
                            row['payment_status'] == 'paid'
                                ? Icons.check_circle
                                : Icons.payments_outlined,
                          ),
                        ),
                      IconButton(
                        tooltip: 'Annuler l’inscription',
                        onPressed: busy ? null : () => cancelRegistration(row),
                        icon: const Icon(Icons.person_remove_outlined),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _registrationBadge(String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: 0.35)),
    ),
    child: Text(
      label,
      style: AppTheme.bodyFont(size: 10, color: color, weight: FontWeight.w700),
    ),
  );

  Widget playerDropdown(
    int? value,
    ValueChanged<int?> onChanged,
    String label,
  ) => DropdownButtonFormField<int>(
    initialValue:
        unassignedPlayers.any(
          (row) => int.tryParse('${row['player_id']}') == value,
        )
        ? value
        : null,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final row in unassignedPlayers)
        DropdownMenuItem(
          value: int.parse('${row['player_id']}'),
          child: Text('${row['full_name']}', overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: onChanged,
  );

  Widget buildLiveCourtGrid() {
    final rawCourtIds = tournament?['court_ids'];
    final courtIds = rawCourtIds is List
        ? rawCourtIds
              .map((value) => int.tryParse('$value'))
              .whereType<int>()
              .toList()
        : courts.map((court) => int.parse('${court['id']}')).toList();
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Suivi en direct des terrains',
          style: AppTheme.displayFont(size: 20),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 760 ? 2 : 1;
            final cardWidth =
                (constraints.maxWidth - (columns - 1) * 10) / columns;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final courtId in courtIds)
                  Builder(
                    builder: (context) {
                      final namedCourts = courts.where(
                        (court) => int.tryParse('${court['id']}') == courtId,
                      );
                      final courtName = namedCourts.isEmpty
                          ? 'Terrain $courtId'
                          : '${namedCourts.first['name']}';
                      final courtMatches =
                          matches.where((match) {
                            return int.tryParse('${match['court_id'] ?? ''}') ==
                                courtId;
                          }).toList()..sort((a, b) {
                            final first =
                                DateTime.tryParse('${a['starts_at'] ?? ''}') ??
                                DateTime(9999);
                            final second =
                                DateTime.tryParse('${b['starts_at'] ?? ''}') ??
                                DateTime(9999);
                            return first.compareTo(second);
                          });
                      final started = courtMatches.where((match) {
                        final start = DateTime.tryParse(
                          '${match['starts_at'] ?? ''}',
                        );
                        return match['status'] == 'scheduled' &&
                            start != null &&
                            !start.isAfter(now);
                      }).toList();
                      final upcoming = courtMatches.where((match) {
                        final start = DateTime.tryParse(
                          '${match['starts_at'] ?? ''}',
                        );
                        return match['status'] == 'scheduled' &&
                            start != null &&
                            start.isAfter(now);
                      }).toList();
                      final completed = courtMatches
                          .where((match) => match['status'] == 'completed')
                          .toList();
                      final Map<String, dynamic>? match = started.isNotEmpty
                          ? started.last
                          : upcoming.isNotEmpty
                          ? upcoming.first
                          : completed.isNotEmpty
                          ? completed.last
                          : null;
                      final label = started.isNotEmpty
                          ? 'LIVE'
                          : upcoming.isNotEmpty
                          ? 'UP NEXT'
                          : completed.isNotEmpty
                          ? 'COMPLETED'
                          : 'AVAILABLE';
                      final color = switch (label) {
                        'LIVE' => AppColors.red,
                        'COMPLETED' => AppColors.green,
                        'UP NEXT' => AppColors.gold,
                        _ => AppColors.muted,
                      };
                      final rotating = [
                        'americano',
                        'mexicano',
                      ].contains(tournament?['competition_format']);
                      final teamLabel = match == null
                          ? 'Aucun match affecté'
                          : rotating
                          ? '${match['player1_name']} & ${match['player2_name']} — ${match['player3_name']} & ${match['player4_name']}'
                          : '${match['team1_name'] ?? 'À déterminer'} — ${match['team2_name'] ?? 'À déterminer'}';
                      return SizedBox(
                        width: cardWidth,
                        child: Card(
                          shape: RoundedRectangleBorder(
                            side: BorderSide(
                              color: color.withValues(alpha: 0.65),
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        courtName,
                                        style: AppTheme.bodyFont(
                                          weight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      label,
                                      style: AppTheme.bodyFont(
                                        size: 11,
                                        color: color,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(teamLabel),
                                if (match != null &&
                                    match['starts_at'] != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    dateLabel(match['starts_at']),
                                    style: AppTheme.bodyFont(
                                      size: 12,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                                if (match?['team1_score'] != null &&
                                    match?['team2_score'] != null)
                                  Text(
                                    'Score : ${match?['team1_score']} — ${match?['team2_score']}',
                                  ),
                                if (match != null &&
                                    fttScoreLabel(match['match_scores'])
                                        .isNotEmpty)
                                  Text(
                                    'Sets : ${fttScoreLabel(match['match_scores'])}',
                                  ),
                                if (match != null &&
                                    livePointScoreLabel(match['match_scores'])
                                        .isNotEmpty)
                                  Text(
                                    livePointScoreLabel(match['match_scores']),
                                    style: AppTheme.bodyFont(
                                      size: 12,
                                      color: AppColors.gold,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                if (match != null &&
                                    match['status'] == 'scheduled')
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: Wrap(
                                      spacing: 8,
                                      children: [
                                        OutlinedButton.icon(
                                          onPressed: busy
                                              ? null
                                              : () => recordWinner(match),
                                          icon: const Icon(
                                            Icons.sports_score_outlined,
                                          ),
                                          label: const Text('Saisir le score'),
                                        ),
                                        if (puntoOroEnabled && !rotating)
                                          OutlinedButton.icon(
                                            onPressed: busy
                                                ? null
                                                : () => recordPuntoOroPoint(
                                                    match,
                                                  ),
                                            icon: const Icon(
                                              Icons.sports_tennis_outlined,
                                            ),
                                            label: const Text(
                                              'Point en direct',
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget buildMatches() {
    final status = '${tournament?['status']}';
    final latestRound = matches.fold<int>(
      0,
      (round, match) => (int.tryParse('${match['round_number']}') ?? 0) > round
          ? int.parse('${match['round_number']}')
          : round,
    );
    final latestMatches = matches
        .where(
          (match) => int.tryParse('${match['round_number']}') == latestRound,
        )
        .toList();
    final rotating = [
      'americano',
      'mexicano',
    ].contains(tournament?['competition_format']);
    final pendingMatchCount = matches
        .where(
          (match) =>
              match['status'] == 'pending' &&
              (rotating
                  ? match['player1_id'] != null
                  : match['team1_id'] != null && match['team2_id'] != null),
        )
        .length;
    final canGenerateNextMexicano =
        tournament?['competition_format'] == 'mexicano' &&
        latestRound > 0 &&
        latestRound <
            (int.tryParse('${tournament?['mexicano_round_limit']}') ?? 5) &&
        latestMatches.isNotEmpty &&
        latestMatches.every((match) => match['status'] == 'completed');
    final poolMatches = matches.where(
      (match) => match['bracket_type'] == 'group',
    );
    final hasMainMatches = matches.any(
      (match) => match['bracket_type'] == 'main',
    );
    final canQualifyPools =
        tournament?['competition_format'] == 'pool_to_knockout' &&
        poolMatches.isNotEmpty &&
        poolMatches.every((match) => match['status'] == 'completed') &&
        !hasMainMatches;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Tableau et matchs', style: AppTheme.displayFont(size: 22)),
        const SizedBox(height: 8),
        if (matches.isNotEmpty &&
            [
              'draw_published',
              'in_progress',
              'completed',
            ].contains(status)) ...[
          buildLiveCourtGrid(),
          const SizedBox(height: 14),
        ],
        if (status == 'registration_closed' && matches.isEmpty)
          PadelButton(
            label: 'Générer le tirage',
            icon: Icons.shuffle,
            small: true,
            loading: busy,
            onPressed: busy ? null : generateDraw,
          ),
        if (canGenerateNextMexicano)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PadelButton(
              label: 'Générer le tour Mexicano ${latestRound + 1}',
              icon: Icons.shuffle,
              small: true,
              loading: busy,
              onPressed: busy ? null : generateNextMexicanoRound,
            ),
          ),
        if (canQualifyPools)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PadelButton(
              label: 'Créer le tableau des qualifiés',
              icon: Icons.account_tree_outlined,
              small: true,
              loading: busy,
              onPressed: busy ? null : qualifyPools,
            ),
          ),
        if (pendingMatchCount > 0 &&
            ['draw_published', 'in_progress'].contains(status))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PadelButton(
              label: 'Planifier $pendingMatchCount match(s) prêt(s)',
              icon: Icons.calendar_month_outlined,
              small: true,
              loading: busy,
              onPressed: busy ? null : autoSchedule,
            ),
          ),
        if (matches.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Aucun match généré. Fermez les inscriptions et associez tous les joueurs avant le tirage.',
            ),
          )
        else
          for (final match in matches)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${match['bracket_type'] == 'consolation'
                          ? 'Consolante · '
                          : match['bracket_type'] == 'group'
                          ? '${match['group_name']} · '
                          : ''}Tour ${match['round_number']} · Match ${match['match_number']} · ${match['status']}',
                      style: AppTheme.bodyFont(
                        size: 12,
                        color: AppColors.gold,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      [
                            'americano',
                            'mexicano',
                          ].contains(tournament?['competition_format'])
                          ? '${match['player1_name']} & ${match['player2_name']} — ${match['player3_name']} & ${match['player4_name']}'
                          : '${match['team1_name'] ?? 'À déterminer'} — ${match['team2_name'] ?? 'À déterminer'}',
                    ),
                    if (match['winner_name'] != null)
                      Text('Vainqueur : ${match['winner_name']}'),
                    if (match['team1_score'] != null &&
                        match['team2_score'] != null)
                      Text(
                        'Score : ${match['team1_score']} – ${match['team2_score']}',
                        style: AppTheme.bodyFont(
                          size: 14,
                          color: AppColors.white,
                          weight: FontWeight.w700,
                        ),
                      ),
                    if (fttScoreLabel(match['match_scores']).isNotEmpty)
                      Text(
                        'Sets : ${fttScoreLabel(match['match_scores'])}',
                        style: AppTheme.bodyFont(
                          size: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    if (livePointScoreLabel(match['match_scores']).isNotEmpty)
                      Text(
                        livePointScoreLabel(match['match_scores']),
                        style: AppTheme.bodyFont(
                          size: 12,
                          color: AppColors.gold,
                          weight: FontWeight.w700,
                        ),
                      ),
                    if (match['starts_at'] != null)
                      Text(
                        '${dateLabel(match['starts_at'])} · ${match['court_name']} · ${match['duration_minutes']} min',
                        style: AppTheme.bodyFont(
                          size: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        if ([
                              'pending',
                              'scheduled',
                            ].contains(match['status']) &&
                            ([
                                  'americano',
                                  'mexicano',
                                ].contains(tournament?['competition_format'])
                                ? match['player1_id'] != null
                                : match['team1_id'] != null &&
                                      match['team2_id'] != null))
                          OutlinedButton(
                            onPressed: busy ? null : () => scheduleMatch(match),
                            child: Text(
                              match['status'] == 'scheduled'
                                  ? 'Modifier l’horaire'
                                  : 'Planifier',
                            ),
                          ),
                        if ([
                          'scheduled',
                          'completed',
                        ].contains(match['status']))
                          OutlinedButton(
                            onPressed: busy ? null : () => recordWinner(match),
                            child: Text(
                              tournament?['ftt_category'] != null &&
                                      tournament?['ftt_category'] != 'NONE'
                                  ? (match['match_scores'] == null
                                        ? 'Saisir le score FTT'
                                        : 'Corriger le score FTT')
                                  : tournament?['competition_format'] ==
                                        'pool_to_knockout'
                                  ? (match['match_scores'] == null
                                        ? 'Saisir les sets'
                                        : 'Corriger les sets')
                                  : ['americano', 'mexicano'].contains(
                                      tournament?['competition_format'],
                                    )
                                  ? (match['team1_score'] == null
                                        ? 'Saisir le score'
                                        : 'Corriger le score')
                                  : (match['winner_name'] == null
                                        ? 'Saisir le vainqueur'
                                        : 'Corriger le vainqueur'),
                            ),
                          ),
                        if (puntoOroEnabled &&
                            match['status'] == 'scheduled' &&
                            ![
                              'americano',
                              'mexicano',
                            ].contains(tournament?['competition_format']))
                          OutlinedButton.icon(
                            onPressed: busy
                                ? null
                                : () => recordPuntoOroPoint(match),
                            icon: const Icon(Icons.sports_tennis_outlined),
                            label: const Text('Point en direct'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context);
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      title: Text(
        tournament?['title'] == null
            ? 'Gestion du tournoi'
            : '${tournament!['title']}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      content: SizedBox(
        width: _dialogWidth(context, 1100),
        height: (viewport.height - 180).clamp(100.0, 760.0),
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Impossible de charger les données : $error'),
                  TextButton(onPressed: load, child: const Text('Réessayer')),
                ],
              )
            : tournament == null
            ? const Text('Tournoi introuvable.')
            : DefaultTabController(
                length: 3,
                child: Column(
                  children: [
                    const TabBar(
                      isScrollable: true,
                      tabs: [
                        Tab(text: 'Inscriptions'),
                        Tab(text: 'Tableau & matchs'),
                        Tab(text: 'Détails'),
                      ],
                    ),
                    if (busy) const LinearProgressIndicator(),
                    Expanded(
                      child: TabBarView(
                        children: [
                          SingleChildScrollView(
                            padding: const EdgeInsets.all(8),
                            child: buildRegistrations(),
                          ),
                          SingleChildScrollView(
                            padding: const EdgeInsets.all(8),
                            child: buildMatches(),
                          ),
                          SingleChildScrollView(
                            padding: const EdgeInsets.all(8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${tournament!['description']}'),
                                const SizedBox(height: 8),
                                Text('Lieu : ${tournament!['location']}'),
                                if (tournament!['ftt_category'] != null &&
                                    tournament!['ftt_category'] != 'NONE')
                                  Text(
                                    'Catégorie FTT : ${tournament!['ftt_category']}',
                                  ),
                                Text(
                                  'Début : ${dateLabel(tournament!['starts_at'])}',
                                ),
                                Text(
                                  'Fin : ${dateLabel(tournament!['ends_at'])}',
                                ),
                                Text(
                                  'Inscriptions : ${dateLabel(tournament!['registration_opens_at'])} — ${dateLabel(tournament!['registration_closes_at'])}',
                                ),
                                Text('Statut : ${tournament!['status']}'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Fermer'),
        ),
      ],
    );
  }
}

class _ScheduleMatchDialog extends StatefulWidget {
  final Map<String, dynamic> match;
  final List<Map<String, dynamic>> courts;
  final Map<String, dynamic> tournament;
  const _ScheduleMatchDialog({
    required this.match,
    required this.courts,
    required this.tournament,
  });

  @override
  State<_ScheduleMatchDialog> createState() => _ScheduleMatchDialogState();
}

class _ScheduleMatchDialogState extends State<_ScheduleMatchDialog> {
  late int? courtId;
  late DateTime startsAt;
  late final TextEditingController duration;

  @override
  void initState() {
    super.initState();
    courtId =
        int.tryParse('${widget.match['court_id'] ?? ''}') ??
        (widget.courts.isEmpty
            ? null
            : int.parse('${widget.courts.first['id']}'));
    startsAt =
        DateTime.tryParse('${widget.match['starts_at'] ?? ''}') ??
        DateTime.tryParse('${widget.tournament['starts_at']}') ??
        DateTime.now();
    duration = TextEditingController(
      text:
          '${widget.match['duration_minutes'] ?? (['americano', 'mexicano'].contains(widget.tournament['competition_format']) ? 15 : 90)}',
    );
  }

  @override
  void dispose() {
    duration.dispose();
    super.dispose();
  }

  String fmt(DateTime value) {
    String two(int number) => number.toString().padLeft(2, '0');
    return '${value.year}-${two(value.month)}-${two(value.day)} ${two(value.hour)}:${two(value.minute)}';
  }

  Future<void> chooseDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: startsAt,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(startsAt),
    );
    if (time != null && mounted) {
      setState(
        () => startsAt = DateTime(
          date.year,
          date.month,
          date.day,
          time.hour,
          time.minute,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
    title: const Text('Planifier le match'),
    content: SizedBox(
      width: _dialogWidth(context, 450),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<int>(
            isExpanded: true,
            initialValue: courtId,
            decoration: const InputDecoration(labelText: 'Terrain'),
            items: widget.courts
                .map(
                  (court) => DropdownMenuItem(
                    value: int.parse('${court['id']}'),
                    child: Text('${court['name']}'),
                  ),
                )
                .toList(),
            onChanged: (value) => setState(() => courtId = value),
          ),
          TextButton.icon(
            onPressed: chooseDateTime,
            icon: const Icon(Icons.schedule),
            label: Text(
              fmt(startsAt),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextFormField(
            controller: duration,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Durée (minutes, 15–360)',
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: courtId == null || int.tryParse(duration.text) == null
            ? null
            : () => Navigator.pop<Map<String, dynamic>>(context, {
                'court_id': courtId,
                'starts_at': fmt(startsAt),
                'duration_minutes': int.parse(duration.text),
              }),
        child: const Text('Enregistrer'),
      ),
    ],
  );
}

class _MatchResultDialog extends StatefulWidget {
  final Map<String, String> choices;
  final String? initialWinner;
  final TextEditingController team1Score;
  final TextEditingController team2Score;

  const _MatchResultDialog({
    required this.choices,
    required this.initialWinner,
    required this.team1Score,
    required this.team2Score,
  });

  @override
  State<_MatchResultDialog> createState() => _MatchResultDialogState();
}

class _MatchResultDialogState extends State<_MatchResultDialog> {
  late String selected = widget.choices.containsKey(widget.initialWinner)
      ? widget.initialWinner!
      : widget.choices.keys.first;

  @override
  Widget build(BuildContext context) {
    final score1Text = widget.team1Score.text.trim();
    final score2Text = widget.team2Score.text.trim();
    final bothEmpty = score1Text.isEmpty && score2Text.isEmpty;
    final score1 = int.tryParse(score1Text);
    final score2 = int.tryParse(score2Text);
    final scoreValid =
        bothEmpty ||
        (score1 != null &&
            score2 != null &&
            score1 >= 0 &&
            score2 >= 0 &&
            score1 != score2);
    final selectedScoreMatches =
        bothEmpty ||
        (scoreValid &&
            selected ==
                (score1! > score2!
                    ? widget.choices.keys.first
                    : widget.choices.keys.last));

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      title: const Text('Résultat du match'),
      content: SizedBox(
        width: _dialogWidth(context, 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: widget.team1Score,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      label: Text(
                        widget.choices.values.first,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      hintText: 'Score',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: widget.team2Score,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      label: Text(
                        widget.choices.values.last,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      hintText: 'Score',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: selected,
              decoration: const InputDecoration(labelText: 'Vainqueur'),
              items: widget.choices.entries
                  .map(
                    (entry) => DropdownMenuItem(
                      value: entry.key,
                      child: Text(
                        entry.value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() => selected = value!),
            ),
            if (!scoreValid)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Saisissez deux scores entiers différents.'),
              )
            else if (!selectedScoreMatches)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Le vainqueur doit correspondre au score.'),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Fermer'),
        ),
        FilledButton(
          onPressed: !scoreValid || !selectedScoreMatches
              ? null
              : () => Navigator.pop<Map<String, dynamic>>(context, {
                  'winner_team_id': int.parse(selected),
                  if (!bothEmpty) ...{
                    'team1_score': score1,
                    'team2_score': score2,
                  },
                }),
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}

class _AmericanoScoreDialog extends StatefulWidget {
  final int target;
  final int? initialTeam1Score;
  final int? initialTeam2Score;
  final String team1Name;
  final String team2Name;

  const _AmericanoScoreDialog({
    required this.target,
    required this.initialTeam1Score,
    required this.initialTeam2Score,
    required this.team1Name,
    required this.team2Name,
  });

  @override
  State<_AmericanoScoreDialog> createState() => _AmericanoScoreDialogState();
}

class _AmericanoScoreDialogState extends State<_AmericanoScoreDialog> {
  late final TextEditingController score1;
  late final TextEditingController score2;

  @override
  void initState() {
    super.initState();
    score1 = TextEditingController(text: '${widget.initialTeam1Score ?? ''}');
    score2 = TextEditingController(text: '${widget.initialTeam2Score ?? ''}');
  }

  @override
  void dispose() {
    score1.dispose();
    score2.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final points1 = int.tryParse(score1.text);
    final points2 = int.tryParse(score2.text);
    final valid =
        points1 != null &&
        points2 != null &&
        points1 >= 0 &&
        points2 >= 0 &&
        points1 + points2 == widget.target;
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      title: const Text('Score Americano'),
      content: SizedBox(
        width: _dialogWidth(context, 430),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Les deux scores doivent totaliser ${widget.target} points.'),
            const SizedBox(height: 12),
            TextField(
              controller: score1,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                label: Text(
                  widget.team1Name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
            TextField(
              controller: score2,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                label: Text(
                  widget.team2Name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (!valid)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Saisissez deux scores dont la somme est la cible.',
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Fermer'),
        ),
        FilledButton(
          onPressed: valid
              ? () => Navigator.pop<Map<String, int>>(context, {
                  'team1_score': points1,
                  'team2_score': points2,
                })
              : null,
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}

class _AutoScheduleDialog extends StatefulWidget {
  final int defaultDuration;
  const _AutoScheduleDialog({required this.defaultDuration});

  @override
  State<_AutoScheduleDialog> createState() => _AutoScheduleDialogState();
}

class _AutoScheduleDialogState extends State<_AutoScheduleDialog> {
  late int duration = widget.defaultDuration;

  @override
  Widget build(BuildContext context) => AlertDialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
    title: const Text('Planification par vagues'),
    content: SizedBox(
      width: _dialogWidth(context, 380),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Les matchs sont répartis sur les terrains actifs. Les réservations et conflits de joueurs sont vérifiés.',
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            isExpanded: true,
            initialValue: duration,
            decoration: const InputDecoration(labelText: 'Durée par match'),
            items: const [
              DropdownMenuItem(value: 15, child: Text('15 minutes')),
              DropdownMenuItem(value: 45, child: Text('45 minutes')),
              DropdownMenuItem(value: 75, child: Text('75 minutes')),
              DropdownMenuItem(value: 90, child: Text('90 minutes')),
            ],
            onChanged: (value) => setState(() => duration = value ?? duration),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, duration),
        child: const Text('Planifier'),
      ),
    ],
  );
}

class _PuntoOroPointDialog extends StatefulWidget {
  final AuthState auth;
  final int tournamentId;
  final int matchId;
  final String team1Name;
  final String team2Name;
  final Map<String, dynamic> initialLivePoints;
  final Future<void> Function() onChanged;

  const _PuntoOroPointDialog({
    required this.auth,
    required this.tournamentId,
    required this.matchId,
    required this.team1Name,
    required this.team2Name,
    required this.initialLivePoints,
    required this.onChanged,
  });

  @override
  State<_PuntoOroPointDialog> createState() => _PuntoOroPointDialogState();
}

class _PuntoOroPointDialogState extends State<_PuntoOroPointDialog> {
  late Map<String, dynamic> livePoints = Map<String, dynamic>.from(
    widget.initialLivePoints,
  );
  bool busy = false;

  int value(String key) => int.tryParse('${livePoints[key] ?? 0}') ?? 0;

  String pointLabel(int points) => switch (points) {
    0 => '0',
    1 => '15',
    2 => '30',
    _ => '40',
  };

  Future<void> submit({int? side, bool undo = false}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final response = await ApiClient.post(
        'tournament_matches.php?action=punto_oro_point',
        {
          'tournament_id': widget.tournamentId,
          'match_id': widget.matchId,
          'side': side,
          if (undo) 'undo': true,
        },
        token: widget.auth.token,
      );
      final score = response['live_points'];
      if (score is Map && mounted) {
        setState(() => livePoints = Map<String, dynamic>.from(score));
      }
      await widget.onChanged();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget teamScore(String name, int side) {
    final points = value('team${side}_points');
    final games = value('team${side}_games');
    return Expanded(
      child: Column(
        children: [
          Text(
            name,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.bodyFont(weight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            '$games',
            style: AppTheme.displayFont(size: 30, color: AppColors.gold),
          ),
          Text(
            'jeux',
            style: AppTheme.bodyFont(size: 11, color: AppColors.muted),
          ),
          const SizedBox(height: 6),
          Text(pointLabel(points), style: AppTheme.displayFont(size: 26)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final deuce = value('team1_points') == 3 && value('team2_points') == 3;
    final history = livePoints['history'];
    final canUndo = history is List && history.isNotEmpty;
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      title: const Text('Score du jeu · Punto de Oro'),
      content: SizedBox(
        width: _dialogWidth(context, 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Touchez l’équipe qui gagne le point.'),
            const SizedBox(height: 4),
            Text(
              'Ce suivi applique le point décisif à 40–40. Saisissez ensuite le score en sets du match.',
              textAlign: TextAlign.center,
              style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
            ),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                teamScore(widget.team1Name, 1),
                const SizedBox(width: 12),
                teamScore(widget.team2Name, 2),
              ],
            ),
            if (deuce) ...[
              const SizedBox(height: 12),
              Text(
                '40–40 · le prochain point gagne le jeu',
                textAlign: TextAlign.center,
                style: AppTheme.bodyFont(
                  color: AppColors.gold,
                  weight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final firstButton = FilledButton(
                  onPressed: busy ? null : () => submit(side: 1),
                  child: const Text('+ Point · Équipe 1'),
                );
                final secondButton = FilledButton(
                  onPressed: busy ? null : () => submit(side: 2),
                  child: const Text('+ Point · Équipe 2'),
                );
                if (constraints.maxWidth < 420) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      firstButton,
                      const SizedBox(height: 8),
                      secondButton,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: firstButton),
                    const SizedBox(width: 8),
                    Expanded(child: secondButton),
                  ],
                );
              },
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: busy || !canUndo ? null : () => submit(undo: true),
                icon: const Icon(Icons.undo),
                label: const Text('Annuler le dernier point'),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('Fermer'),
        ),
      ],
    );
  }
}

class _FttScoreDialog extends StatefulWidget {
  final String initialScore;
  const _FttScoreDialog({required this.initialScore});

  @override
  State<_FttScoreDialog> createState() => _FttScoreDialogState();
}

class _FttScoreDialogState extends State<_FttScoreDialog> {
  late final TextEditingController score;

  @override
  void initState() {
    super.initState();
    score = TextEditingController(text: widget.initialScore);
  }

  @override
  void dispose() {
    score.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
    title: const Text('Résultat en sets'),
    content: SizedBox(
      width: _dialogWidth(context, 430),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Saisissez deux sets, ou les deux sets suivis du super tie-break à 10 points.',
          ),
          const SizedBox(height: 10),
          TextField(
            controller: score,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Scores',
              hintText: '6-4, 3-6, 10-8',
              helperText: 'Super tie-break décisif à 10 points',
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, score.text.trim()),
        child: const Text('Enregistrer'),
      ),
    ],
  );
}
