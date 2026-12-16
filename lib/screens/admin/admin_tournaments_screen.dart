import 'package:flutter/material.dart';

import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/portal_shell.dart';

class AdminTournamentsScreen extends StatefulWidget {
  final AuthState auth;
  const AdminTournamentsScreen({super.key, required this.auth});

  @override
  State<AdminTournamentsScreen> createState() => _AdminTournamentsScreenState();
}

class _AdminTournamentsScreenState extends State<AdminTournamentsScreen> {
  List<Map<String, dynamic>> tournaments = [];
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

  Future<void> saveTournament([Map<String, dynamic>? item]) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _TournamentEditor(item: item ?? const {}),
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
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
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
    return PadelCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            statusLabel(status),
            style: AppTheme.bodyFont(
              size: 11,
              color: AppColors.gold,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text('${item['title']}', style: AppTheme.displayFont(size: 21)),
          const SizedBox(height: 8),
          Text(
            dateLabel(item['starts_at']),
            style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
          ),
          Text(
            '${item['registered_count']}/${item['capacity']} ${item['entry_mode'] == 'pairs' ? 'équipes' : 'joueurs'}',
            style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton(
                onPressed: busy ? null : () => manage(item),
                child: const Text('Gérer'),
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
              if (!['completed', 'cancelled'].contains(status))
                TextButton(
                  onPressed: busy
                      ? null
                      : () => mutate('cancel', item, confirm: true),
                  child: const Text('Annuler le tournoi'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AdminShell(
    auth: widget.auth,
    activeRoute: '/admin/tournois',
    title: 'Tournois',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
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
                Text(
                  'Gestion des tournois',
                  style: AppTheme.displayFont(size: 30),
                ),
                Text(
                  'Créez, publiez et suivez les inscriptions.',
                  style: AppTheme.bodyFont(size: 13, color: AppColors.muted),
                ),
              ],
            ),
            PadelButton(
              label: 'Nouveau tournoi',
              icon: Icons.add,
              small: true,
              loading: busy,
              onPressed: busy ? null : () => saveTournament(),
            ),
          ],
        ),
        const SizedBox(height: 16),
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
              final columns = constraints.maxWidth >= 1000
                  ? 3
                  : constraints.maxWidth >= 650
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
  const _TournamentEditor({required this.item});

  @override
  State<_TournamentEditor> createState() => _TournamentEditorState();
}

class _TournamentEditorState extends State<_TournamentEditor> {
  final form = GlobalKey<FormState>();
  late final TextEditingController title;
  late final TextEditingController description;
  late final TextEditingController location;
  late final TextEditingController capacity;
  late final TextEditingController fee;
  late String entryMode;
  late String format;
  late DateTime startsAt;
  late DateTime endsAt;
  late DateTime opensAt;
  late DateTime closesAt;

  @override
  void initState() {
    super.initState();
    title = TextEditingController(text: '${widget.item['title'] ?? ''}');
    description = TextEditingController(
      text: '${widget.item['description'] ?? ''}',
    );
    location = TextEditingController(text: '${widget.item['location'] ?? ''}');
    capacity = TextEditingController(text: '${widget.item['capacity'] ?? 16}');
    fee = TextEditingController(
      text: '${widget.item['entry_fee_tnd'] ?? '0.000'}',
    );
    entryMode = '${widget.item['entry_mode'] ?? 'pairs'}';
    format = '${widget.item['competition_format'] ?? 'knockout'}';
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
    location.dispose();
    capacity.dispose();
    fee.dispose();
    super.dispose();
  }

  String fmt(DateTime value) {
    String two(int number) => number.toString().padLeft(2, '0');
    return '${value.year}-${two(value.month)}-${two(value.day)} ${two(value.hour)}:${two(value.minute)}';
  }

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
      label: Text('$label : ${fmt(value)}'),
    ),
  );

  void submit() {
    if (!form.currentState!.validate()) return;
    Navigator.pop<Map<String, dynamic>>(context, {
      if (widget.item['id'] != null) 'id': widget.item['id'],
      'title': title.text.trim(),
      'description': description.text.trim(),
      'location': location.text.trim(),
      'capacity': int.parse(capacity.text),
      'entry_fee_tnd': fee.text.trim().replaceAll(',', '.'),
      'entry_mode': entryMode,
      'competition_format': format,
      'starts_at': fmt(startsAt),
      'ends_at': fmt(endsAt),
      'registration_opens_at': fmt(opensAt),
      'registration_closes_at': fmt(closesAt),
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.item.isEmpty ? 'Nouveau tournoi' : 'Modifier le brouillon',
    ),
    content: SizedBox(
      width: 620,
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: title,
                maxLength: 160,
                decoration: const InputDecoration(labelText: 'Nom du tournoi'),
                validator: (value) =>
                    (value ?? '').trim().isEmpty ? 'Nom requis.' : null,
              ),
              TextFormField(
                controller: description,
                maxLength: 10000,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Description'),
                validator: (value) => (value ?? '').trim().isEmpty
                    ? 'Description requise.'
                    : null,
              ),
              TextFormField(
                controller: location,
                maxLength: 190,
                decoration: const InputDecoration(labelText: 'Lieu'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: entryMode,
                decoration: const InputDecoration(
                  labelText: 'Mode d’inscription',
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'pairs',
                    child: Text('Équipes de deux'),
                  ),
                  DropdownMenuItem(
                    value: 'individual',
                    child: Text(
                      'Joueurs individuels, équipes formées par admin',
                    ),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => entryMode = value ?? 'pairs'),
              ),
              DropdownButtonFormField<String>(
                initialValue: format,
                decoration: const InputDecoration(labelText: 'Format'),
                items: const [
                  DropdownMenuItem(
                    value: 'knockout',
                    child: Text('Élimination directe'),
                  ),
                  DropdownMenuItem(
                    value: 'round_robin',
                    child: Text('Round robin'),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => format = value ?? 'knockout'),
              ),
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
                  return count == null || count < 2 || count > 256
                      ? 'Valeur de 2 à 256 requise.'
                      : null;
                },
              ),
              TextFormField(
                controller: fee,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Frais par joueur (TND)',
                ),
                validator: (value) {
                  final amount = double.tryParse(
                    (value ?? '').replaceAll(',', '.'),
                  );
                  return amount == null || amount < 0
                      ? 'Montant invalide.'
                      : null;
                },
              ),
              const SizedBox(height: 12),
              dateButton('Début', startsAt, 'starts_at'),
              dateButton('Fin', endsAt, 'ends_at'),
              dateButton(
                'Ouverture des inscriptions',
                opensAt,
                'registration_opens_at',
              ),
              dateButton('Clôture des inscriptions', closesAt, 'closes_at'),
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
      PadelButton(label: 'Enregistrer', small: true, onPressed: submit),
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
  String? error;
  int? firstPlayerId;
  int? secondPlayerId;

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
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => loading = false);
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
    final choices = <String, String>{
      '${match['team1_id']}': '${match['team1_name']}',
      '${match['team2_id']}': '${match['team2_name']}',
    };
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Choisir le vainqueur'),
        content: DropdownButtonFormField<String>(
          initialValue: choices.keys.first,
          items: choices.entries
              .map(
                (entry) => DropdownMenuItem(
                  value: entry.key,
                  child: Text(entry.value),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value != null) Navigator.pop(context, value);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
    if (selected != null && mounted) {
      await post('tournament_matches.php?action=winner', {
        'tournament_id': widget.tournamentId,
        'match_id': int.parse('${match['id']}'),
        'winner_team_id': int.parse(selected),
      });
    }
  }

  String dateLabel(dynamic value) {
    final date = DateTime.tryParse('$value');
    if (date == null) return '$value';
    String two(int number) => number.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year} ${two(date.hour)}:${two(date.minute)}';
  }

  Widget buildRegistrations() {
    final rows = registrations;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Inscriptions · ${rows.where((row) => row['status'] == 'confirmed').length}',
          style: AppTheme.displayFont(size: 22),
        ),
        const SizedBox(height: 8),
        if (rows.isEmpty)
          const Text('Aucune inscription.')
        else
          for (final row in rows)
            Card(
              child: ListTile(
                title: Text('${row['full_name'] ?? row['captain_name']}'),
                subtitle: Text(
                  [
                    if (row['full_name'] != row['captain_name'])
                      'Responsable : ${row['captain_name']}',
                    if ('${row['email'] ?? ''}'.isNotEmpty) '${row['email']}',
                    if ('${row['phone'] ?? ''}'.isNotEmpty) '${row['phone']}',
                    if (row['team_name'] != null)
                      'Équipe : ${row['team_name']}',
                    if (row['status'] == 'cancelled') 'Inscription annulée',
                    if (row['payment_status'] == 'paid') 'Payé',
                    if (row['payment_status'] == 'unpaid') 'À payer',
                    if (row['payment_status'] == 'not_required') 'Gratuit',
                  ].join(' · '),
                ),
                trailing: row['status'] == 'confirmed'
                    ? Wrap(
                        spacing: 2,
                        children: [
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
                            onPressed: busy
                                ? null
                                : () => cancelRegistration(row),
                            icon: const Icon(Icons.person_remove_outlined),
                          ),
                        ],
                      )
                    : null,
              ),
            ),
        if (tournament?['entry_mode'] == 'individual' &&
            tournament?['status'] == 'registration_closed' &&
            matches.isEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'Former une équipe à partir des joueurs individuels',
            style: AppTheme.bodyFont(weight: FontWeight.w700),
          ),
          Row(
            children: [
              Expanded(
                child: playerDropdown(
                  firstPlayerId,
                  (value) => setState(() => firstPlayerId = value),
                  'Premier joueur',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: playerDropdown(
                  secondPlayerId,
                  (value) => setState(() => secondPlayerId = value),
                  'Deuxième joueur',
                ),
              ),
              IconButton(
                tooltip: 'Associer les joueurs',
                onPressed:
                    busy || firstPlayerId == null || secondPlayerId == null
                    ? null
                    : pairSelected,
                icon: const Icon(Icons.group_add_outlined),
              ),
            ],
          ),
        ],
      ],
    );
  }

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

  Widget buildMatches() {
    final status = '${tournament?['status']}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Tableau et matchs', style: AppTheme.displayFont(size: 22)),
        const SizedBox(height: 8),
        if (status == 'registration_closed' && matches.isEmpty)
          PadelButton(
            label: 'Générer le tirage',
            icon: Icons.shuffle,
            small: true,
            loading: busy,
            onPressed: busy ? null : generateDraw,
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
                      'Tour ${match['round_number']} · Match ${match['match_number']} · ${match['status']}',
                      style: AppTheme.bodyFont(
                        size: 12,
                        color: AppColors.gold,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${match['team1_name'] ?? 'À déterminer'} — ${match['team2_name'] ?? 'À déterminer'}',
                    ),
                    if (match['winner_name'] != null)
                      Text('Vainqueur : ${match['winner_name']}'),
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
                            match['team1_id'] != null &&
                            match['team2_id'] != null)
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
                              match['winner_name'] == null
                                  ? 'Saisir le vainqueur'
                                  : 'Corriger le vainqueur',
                            ),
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
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      tournament?['title'] == null
          ? 'Gestion du tournoi'
          : '${tournament!['title']}',
    ),
    content: SizedBox(
      width: 1000,
      height: MediaQuery.of(context).size.height * 0.72,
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
      text: '${widget.match['duration_minutes'] ?? 90}',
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
    title: const Text('Planifier le match'),
    content: SizedBox(
      width: 450,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<int>(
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
            label: Text(fmt(startsAt)),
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
