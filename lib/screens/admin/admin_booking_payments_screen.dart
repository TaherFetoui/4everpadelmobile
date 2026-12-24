import 'reservation_types.dart';
import 'slot_schedule_edit.dart';
import 'admin_buvette_screen.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/portal_shell.dart';

enum BookingPaymentFilter { all, unpaid, partial, paid }

BookingPaymentFilter bookingPaymentStatus(Map<String, dynamic> booking) {
  final paid = int.tryParse('${booking['paid_players']}') ?? 0;
  final total = payerCount(booking);
  if (paid <= 0) return BookingPaymentFilter.unpaid;
  if (paid >= total) return BookingPaymentFilter.paid;
  return BookingPaymentFilter.partial;
}

Future<String?> showPaymentMethodDialog(
  BuildContext context, {
  required bool allowToken,
}) => showDialog<String>(
  context: context,
  builder: (context) => AlertDialog(
    title: const Text('Enregistrer le paiement'),
    content: const Text(
      'Le paiement de la réservation sera enregistré. Les consommations restent séparées.',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      if (allowToken)
        OutlinedButton.icon(
          onPressed: () => Navigator.pop(context, 'token'),
          icon: const Icon(Icons.toll_outlined),
          label: const Text('Jeton'),
        ),
      FilledButton.icon(
        onPressed: () => Navigator.pop(context, 'cash'),
        icon: const Icon(Icons.payments_outlined),
        label: const Text('Espèces'),
      ),
    ],
  ),
);

class ResponsivePaymentBookingList extends StatelessWidget {
  final List<Map<String, dynamic>> bookings;
  final Widget Function(Map<String, dynamic>) compactBuilder;
  final Widget Function(List<Map<String, dynamic>>) wideBuilder;

  const ResponsivePaymentBookingList({
    super.key,
    required this.bookings,
    required this.compactBuilder,
    required this.wideBuilder,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth >= 820) return wideBuilder(bookings);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < bookings.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            compactBuilder(bookings[i]),
          ],
        ],
      );
    },
  );
}

/// All admin creation entry points use the same modal, never a page route.
Future<bool?> showAdminBookingDialog(
  BuildContext context, {
  required AuthState auth,
  DateTime? date,
  int? courtId,
  String? startTime,
}) => showDialog<bool>(
  context: context,
  barrierDismissible: false,
  builder: (_) => AdminBookingScreen(
    auth: auth,
    initialDate: date,
    initialCourtId: courtId,
    initialStartTime: startTime,
  ),
);

class AdminBookingScreen extends StatefulWidget {
  final AuthState auth;
  final DateTime? initialDate;
  final int? initialCourtId;
  final String? initialStartTime;
  const AdminBookingScreen({
    super.key,
    required this.auth,
    this.initialDate,
    this.initialCourtId,
    this.initialStartTime,
  });

  @override
  State<AdminBookingScreen> createState() => _AdminBookingScreenState();
}

class _AdminBookingScreenState extends State<AdminBookingScreen> {
  final _searchCtrl = TextEditingController();
  final _noteCtrl = TextEditingController(
    text: '[Réservation créée par l’administration]',
  );
  List<dynamic> _users = [];
  Map<String, dynamic>? _selectedUser;
  bool _isGuest = false;
  DateTime _date = DateTime.now();
  List<dynamic> _courts = [];
  int? _courtId;
  String? _startTime;
  String _type = 'match';
  bool _typeChosen = false;
  final _titleCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  String _customEnd = '19:30';
  bool get _special => _type != 'match';
  bool _useToken = false;
  bool _complimentary = false;
  bool _loading = true;
  int _loadVersion = 0;
  bool _submitting = false;
  bool _editingSchedule = false;
  String? _msg;

  @override
  void initState() {
    super.initState();
    if (widget.initialDate != null) _date = widget.initialDate!;
    _courtId = widget.initialCourtId;
    _startTime = widget.initialStartTime;
    if (_startTime != null) _customEnd = _end(_startTime!);
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _noteCtrl.dispose();
    _titleCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  String get _dateStr => DateFormat('yyyy-MM-dd').format(_date);

  Future<void> _load() async {
    final version = ++_loadVersion;
    setState(() => _loading = true);
    try {
      final avail = await ApiClient.get(
        'bookings.php?action=availability&date=$_dateStr',
        token: widget.auth.token,
      );
      final users = await ApiClient.get(
        'admin.php?action=users&q=${Uri.encodeComponent(_searchCtrl.text.trim())}',
        token: widget.auth.token,
      );
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _courts = avail['courts'] ?? [];
        _users = users['users'] ?? [];
        // Une sélection en provenance du planning doit toujours être revérifiée.
        if (_typeChosen &&
            !_special &&
            _courtId != null &&
            _startTime != null) {
          final matchingCourts = _courts.where(
            (c) => int.tryParse('${c['id']}') == _courtId,
          );
          final available = matchingCourts.any(
            (c) => (c['slots'] as List? ?? []).any(
              (s) => s['start'] == _startTime && s['available'] == true,
            ),
          );
          if (!available) {
            _courtId = null;
            _startTime = null;
          }
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _msg = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _create() async {
    if (_submitting ||
        _editingSchedule ||
        (!_isGuest && _selectedUser == null) ||
        _courtId == null ||
        _startTime == null)
      return;
    setState(() {
      _submitting = true;
      _msg = null;
    });
    try {
      await ApiClient.post('admin.php?action=create_booking', {
        'user_id': _isGuest ? 0 : int.parse('${_selectedUser!['id']}'),
        'court_id': _courtId,
        'day': _dateStr,
        'start_time': _startTime,
        'note': _noteCtrl.text.trim(),
        'use_token': !_complimentary && !_isGuest && !_special && _useToken,
        'complimentary': _complimentary,
        'reservation_type': _type,
        'end_time': _customEnd,
        'title': _titleCtrl.text.trim(),
        'price_tnd': _complimentary && _special
            ? (double.tryParse(_priceCtrl.text.replaceAll(',', '.')) ?? 0.0)
            : double.tryParse(_priceCtrl.text.replaceAll(',', '.')),
      }, token: widget.auth.token);
      if (!mounted) return;
      setState(() {
        _msg = 'Réservation créée avec succès !';
        _submitting = false;
        _courtId = null;
        _startTime = null;
      });
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _msg = e.toString();
        _submitting = false;
      });
    }
  }

  int get _tokens =>
      int.tryParse('${_selectedUser?['reservation_tokens']}') ?? 0;
  String _end(String start) {
    final parts = start.split(':');
    final minutes =
        (int.parse(parts[0]) * 60 + int.parse(parts[1]) + 90) % 1440;
    return '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
  }

  Widget _panel(String title, IconData icon, Widget child) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(
        color: Theme.of(context).dividerColor.withValues(alpha: .35),
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    ),
  );
  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final d = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(today) ? today : _date,
      firstDate: _date.isBefore(today) ? _date : today,
      lastDate: today.add(const Duration(days: 30)),
    );
    if (d != null && mounted) {
      setState(() {
        _date = d;
        _courtId = null;
        _startTime = null;
      });
      await _load();
    }
  }

  Widget _clientPanel() => _panel(
    '1. Sélection du client',
    Icons.person_search_outlined,
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton.icon(
          onPressed: _submitting
              ? null
              : () => setState(() {
                  _isGuest = true;
                  _selectedUser = null;
                  _useToken = false;
                }),
          icon: Icon(_isGuest ? Icons.check_circle : Icons.person_add_alt_1),
          label: const Text('Invité'),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Nom, téléphone ou email',
                ),
                onSubmitted: (_) => _load(),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Rechercher',
              onPressed: _loading || _submitting ? null : _load,
              icon: const Icon(Icons.search),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_isGuest)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const CircleAvatar(child: Icon(Icons.person_outline)),
            title: const Text('Invité'),
            subtitle: const Text('Sans compte client'),
            trailing: IconButton(
              tooltip: 'Changer de client',
              onPressed: _submitting
                  ? null
                  : () => setState(() {
                      _isGuest = false;
                      _useToken = false;
                    }),
              icon: const Icon(Icons.close),
            ),
          )
        else if (_selectedUser != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(child: Icon(Icons.person_outline)),
            title: Text('${_selectedUser!['full_name']}'),
            subtitle: Text('${_selectedUser!['phone']} · $_tokens jetons'),
            trailing: IconButton(
              tooltip: 'Changer de client',
              onPressed: _submitting
                  ? null
                  : () => setState(() {
                      _selectedUser = null;
                      _useToken = false;
                    }),
              icon: const Icon(Icons.close),
            ),
          )
        else if (_loading)
          const LinearProgressIndicator()
        else if (_users.isEmpty)
          const Text('Aucun client trouvé.')
        else
          SizedBox(
            height: 220,
            child: ListView.separated(
              itemCount: _users.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final u = _users[i];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    child: Icon(Icons.person_outline),
                  ),
                  title: Text(
                    '${u['full_name']}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${u['phone']} · ${u['reservation_tokens']} jetons',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _submitting
                      ? null
                      : () => setState(() {
                          _isGuest = false;
                          _selectedUser = Map<String, dynamic>.from(u);
                          _useToken = false;
                        }),
                );
              },
            ),
          ),
      ],
    ),
  );
  Future<void> _pickCustomTime(bool start) async {
    final raw = (start ? _startTime : _customEnd) ?? '18:00';
    final parts = raw.split(':');
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.parse(parts[0]),
        minute: int.parse(parts[1]),
      ),
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (t == null || !mounted) return;
    final value =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    setState(() {
      if (start) {
        _startTime = value;
        _customEnd = _end(value);
      } else {
        _customEnd = value;
      }
    });
  }

  void _chooseType(String value) {
    setState(() {
      _type = value;
      _typeChosen = true;
      _useToken = false;
      if (_startTime != null) _customEnd = _end(_startTime!);
    });
    if (!_special) _load();
  }

  Widget _typeChoices() {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, b) {
        final n = b.maxWidth >= 500 ? 2 : 1;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final e in reservationLabels.entries)
              SizedBox(
                width: (b.maxWidth - 10 * (n - 1)) / n,
                child: OutlinedButton(
                  onPressed: () => _chooseType(e.key),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.all(14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color:
                              reservationColors[e.key] ??
                              theme.colorScheme.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          e.value,
                          style: TextStyle(
                            color: theme.colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Icon(Icons.chevron_right, size: 16),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _typePanel() => _panel(
    'Type de réservation',
    Icons.category_outlined,
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              Icons.circle,
              size: 14,
              color:
                  reservationColors[_type] ??
                  Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                reservationLabels[_type]!,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(
              onPressed: _submitting
                  ? null
                  : () => setState(() => _typeChosen = false),
              child: const Text('Modifier'),
            ),
          ],
        ),
        if (_special) ...[
          const SizedBox(height: 8),
          TextField(
            controller: _titleCtrl,
            maxLength: 120,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Titre / organisateur',
            ),
          ),
          TextField(
            controller: _priceCtrl,
            onChanged: (_) => setState(() {}),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Tarif global (DT)'),
          ),
        ],
      ],
    ),
  );
  Widget _selectedSlotPanel() => _panel(
    'Date et créneau',
    Icons.calendar_month_outlined,
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Terrain $_courtId · ${DateFormat('dd/MM/yyyy').format(_date)}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        if (_special)
          _customSlots()
        else
          Text('$_startTime – ${_end(_startTime!)} · 90 min'),
        TextButton.icon(
          onPressed: _submitting
              ? null
              : () => setState(() {
                  _courtId = null;
                  _startTime = null;
                }),
          icon: const Icon(Icons.edit_calendar_outlined),
          label: const Text('Changer le créneau'),
        ),
      ],
    ),
  );
  Widget _customSlots() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      DropdownButton<int>(
        isExpanded: true,
        value: _courtId,
        hint: const Text('Terrain'),
        items: [
          for (final c in _courts)
            DropdownMenuItem(
              value: int.parse('${c['id']}'),
              child: Text('${c['name']}'),
            ),
        ],
        onChanged: _submitting ? null : (v) => setState(() => _courtId = v),
      ),
      Wrap(
        spacing: 8,
        children: [
          OutlinedButton(
            onPressed: _submitting ? null : () => _pickCustomTime(true),
            child: Text('Début : ${_startTime ?? 'Choisir'}'),
          ),
          OutlinedButton(
            onPressed: _submitting ? null : () => _pickCustomTime(false),
            child: Text('Fin : $_customEnd'),
          ),
        ],
      ),
      const Text(
        'Les chevauchements et horaires du terrain sont vérifiés à la confirmation. Une fin avant le début correspond au lendemain.',
      ),
    ],
  );
  Widget _slotsPanel() => _panel(
    '2. Date et créneau',
    Icons.calendar_month_outlined,
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: _submitting ? null : _pickDate,
              icon: const Icon(Icons.calendar_today_outlined),
              label: Text(DateFormat('dd/MM/yyyy').format(_date)),
            ),
            Text(_special ? 'Durée personnalisée' : '90 min par match'),
            IconButton(
              tooltip: 'Actualiser',
              onPressed: _loading || _submitting ? null : _load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_loading)
          const LinearProgressIndicator()
        else if (_special)
          _customSlots()
        else
          LayoutBuilder(
            builder: (context, b) {
              final n = b.maxWidth >= 760
                  ? 4
                  : b.maxWidth >= 380
                  ? 2
                  : 1;
              final colors = [
                Colors.blue,
                Colors.teal,
                Colors.orange,
                Colors.purple,
              ];
              return Wrap(
                spacing: 10,
                runSpacing: 12,
                children: [
                  for (final c in _courts)
                    SizedBox(
                      width: (b.maxWidth - 10 * (n - 1)) / n,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.circle,
                                size: 10,
                                color:
                                    colors[(int.parse('${c['id']}') - 1)
                                        .clamp(0, 3)
                                        .toInt()],
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${c['name']}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          for (final slot in (c['slots'] as List? ?? []))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: _slot(c, slot),
                            ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    ),
  );
  double? get _matchPrice {
    for (final c in _courts) {
      if (int.tryParse('${c['id']}') != _courtId) continue;
      for (final s in (c['slots'] as List? ?? [])) {
        if (s['start'] == _startTime)
          return double.tryParse('${s['price_tnd']}');
      }
    }
    return null;
  }

  Future<void> _editSlot(dynamic court, String start) async {
    if (_editingSchedule || _loading || _submitting) return;
    setState(() => _editingSchedule = true);
    try {
      final changed = await editCalendarSlot(
        context,
        token: widget.auth.token,
        courtId: int.parse('${court['id']}'),
        start: start,
        courtName: '${court['name']}',
      );
      if (changed && mounted) {
        setState(() {
          _courtId = null;
          _startTime = null;
        });
        await _load();
      }
    } finally {
      if (mounted) setState(() => _editingSchedule = false);
    }
  }

  Widget _slot(dynamic court, dynamic slot) {
    final theme = Theme.of(context);
    final cid = int.parse('${court['id']}');
    final start = '${slot['start']}';
    final price = double.tryParse('${slot['price_tnd']}');
    final available = slot['available'] == true && price != null;
    final selected = _courtId == cid && _startTime == start;
    final color = selected
        ? theme.colorScheme.onPrimary
        : available
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    return Material(
      color: selected
          ? theme.colorScheme.primary
          : Color.alphaBlend(
              theme.colorScheme.primary.withValues(
                alpha: available ? .07 : .025,
              ),
              theme.colorScheme.surface,
            ),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: available && !_submitting && !_editingSchedule
            ? () => setState(() {
                _courtId = cid;
                _startTime = start;
              })
            : null,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$start – ${_end(start)}',
                      style: TextStyle(
                        color: color,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Modifier ce créneau uniquement',
                    onPressed: _editingSchedule || _submitting
                        ? null
                        : () => _editSlot(court, start),
                    icon: Icon(Icons.edit_outlined, color: color, size: 15),
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 28,
                    ),
                  ),
                ],
              ),
              if (price != null)
                Text(
                  '${price.toStringAsFixed(0)} DT',
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    selected
                        ? Icons.check_circle_outline
                        : available
                        ? Icons.add_circle_outline
                        : Icons.lock_outline,
                    color: color,
                    size: 14,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      selected
                          ? 'Sélectionné'
                          : available
                          ? 'Disponible'
                          : 'Indisponible',
                      style: TextStyle(color: color, fontSize: 11),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryPanel() => _panel(
    '3. Confirmation',
    Icons.fact_check_outlined,
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _isGuest
              ? 'Invité'
              : _selectedUser == null
              ? 'Client à sélectionner'
              : '${_selectedUser!['full_name']}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          _startTime == null
              ? 'Créneau à sélectionner'
              : 'Terrain $_courtId · ${DateFormat('dd/MM/yyyy').format(_date)} · $_startTime – ${_special ? _customEnd : _end(_startTime!)}',
        ),
        const Divider(height: 24),
        if (!_complimentary && !_special && _matchPrice != null) ...[
          Text('Tarif du match : ${_matchPrice!.toStringAsFixed(3)} DT'),
          Text('Part par joueur : ${(_matchPrice! / 4).toStringAsFixed(3)} DT'),
          if (_useToken)
            Text(
              '1 jeton pour J1 · Reste du match : ${(_matchPrice! * 3 / 4).toStringAsFixed(3)} DT',
            ),
          const SizedBox(height: 8),
        ],
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Réservation gratuite'),
          subtitle: const Text(
            'Aucun joueur ne paie la réservation. La buvette reste payante.',
          ),
          value: _complimentary,
          onChanged: _submitting
              ? null
              : (v) => setState(() {
                  _complimentary = v;
                  if (v) _useToken = false;
                }),
        ),
        if (_complimentary)
          const Text('Montant à régler : 0,000 DT')
        else if (_special)
          Text('Tarif global : ${_priceCtrl.text} DT')
        else
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Utiliser 1 jeton'),
            subtitle: Text(
              _isGuest
                  ? 'Non disponible pour un invité'
                  : _selectedUser == null
                  ? 'Sélectionnez un client'
                  : '$_tokens jetons disponibles',
            ),
            value: _useToken,
            onChanged: !_isGuest && _tokens > 0 && !_submitting
                ? (v) => setState(() => _useToken = v)
                : null,
          ),
        const SizedBox(height: 10),
        TextField(
          controller: _noteCtrl,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Note de réservation'),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: PadelButton(
            label: 'Confirmer la réservation',
            icon: Icons.check,
            loading: _submitting,
            onPressed:
                !_editingSchedule &&
                    !_loading &&
                    (_isGuest || _selectedUser != null) &&
                    _courtId != null &&
                    _startTime != null &&
                    (_special
                        ? (_titleCtrl.text.trim().isNotEmpty &&
                              (_complimentary &&
                                      _priceCtrl.text.trim().isEmpty ||
                                  (double.tryParse(
                                            _priceCtrl.text.replaceAll(
                                              ',',
                                              '.',
                                            ),
                                          ) ??
                                          -1) >=
                                      0) &&
                              _startTime != _customEnd)
                        : _matchPrice != null)
                ? _create
                : null,
          ),
        ),
      ],
    ),
  );
  Widget _form() {
    final theme = Theme.of(context);
    final slotPanel = _courtId != null && _startTime != null && !_loading
        ? _selectedSlotPanel()
        : _slotsPanel();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_msg != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _msg!,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          )
        else
          const SizedBox.shrink(),
        if (!_typeChosen) ...[
          if (_courtId != null && _startTime != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Terrain $_courtId · ${DateFormat('dd/MM/yyyy').format(_date)} · $_startTime – ${_end(_startTime!)}',
                style: theme.textTheme.titleSmall,
              ),
            ),
          Text(
            'Quel type de réservation ?',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Choisissez une activité pour afficher les informations nécessaires.',
          ),
          const SizedBox(height: 18),
          _typeChoices(),
        ] else ...[
          _typePanel(),
          const SizedBox(height: 12),
          slotPanel,
          const SizedBox(height: 12),
          _clientPanel(),
          const SizedBox(height: 12),
          _summaryPanel(),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_submitting,
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                child: Row(
                  children: [
                    Icon(
                      Icons.event_available_outlined,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Nouvelle réservation',
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Fermer',
                      onPressed: _submitting
                          ? null
                          : () => Navigator.of(context).pop(false),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: _form(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AdminPaymentsScreen extends StatefulWidget {
  final AuthState auth;
  final int? initialBookingId;
  const AdminPaymentsScreen({
    super.key,
    required this.auth,
    this.initialBookingId,
  });

  @override
  State<AdminPaymentsScreen> createState() => _AdminPaymentsScreenState();
}

class _AdminPaymentsScreenState extends State<AdminPaymentsScreen> {
  final _searchController = TextEditingController();
  List<dynamic> _bookings = [];
  Map<String, dynamic>? _activeBooking;
  List<dynamic> _players = [];
  bool _loading = true;
  bool _hasLoaded = false;
  BookingPaymentFilter _filter = BookingPaymentFilter.all;

  @override
  void initState() {
    super.initState();
    _load(widget.initialBookingId);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get _visibleBookings {
    final query = _searchController.text.trim().toLowerCase();
    return _bookings
        .whereType<Map>()
        .map((raw) {
          return Map<String, dynamic>.from(raw);
        })
        .where((booking) {
          final matchesFilter =
              _filter == BookingPaymentFilter.all ||
              bookingPaymentStatus(booking) == _filter;
          if (!matchesFilter) return false;
          if (query.isEmpty) return true;
          final text = [
            booking['client_name'],
            booking['reservation_title'],
            booking['court_name'],
            booking['starts_at'],
          ].join(' ').toLowerCase();
          return text.contains(query);
        })
        .toList();
  }

  Future<void> _load([int? bookingId]) async {
    setState(() => _loading = true);
    try {
      final q = bookingId != null
          ? 'admin.php?action=payments&booking_id=$bookingId'
          : 'admin.php?action=payments';
      final res = await ApiClient.get(q, token: widget.auth.token);
      if (!mounted) return;
      setState(() {
        if (bookingId != null) {
          _activeBooking = Map<String, dynamic>.from(res['booking']);
          _players = res['players'] ?? [];
        } else {
          _activeBooking = null;
          _bookings = res['bookings'] ?? [];
        }
        _loading = false;
        _hasLoaded = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _hasLoaded = true;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  bool _saving = false;

  Future<void> _savePlayer(
    Map<String, dynamic> p,
    String mode, {
    int? userId,
    String? name,
  }) async {
    if (_saving || _activeBooking == null) return;
    final bookingId = int.parse('${_activeBooking!['id']}');
    setState(() => _saving = true);
    try {
      await ApiClient.post('admin.php?action=update_payment', {
        'player_id': int.parse('${p['id']}'),
        'payment_method': mode,
        'player_user_id': userId ?? int.tryParse('${p['player_user_id']}') ?? 0,
        'player_name': name ?? (p['player_name'] ?? '').toString(),
      }, token: widget.auth.token);
      if (mounted) await _load(bookingId);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _markPaid(Map<String, dynamic> player) async {
    if (_saving || _activeBooking == null) return;
    final playerUserId = int.tryParse('${player['player_user_id']}') ?? 0;
    final bookingUserId = int.tryParse('${_activeBooking!['user_id']}') ?? 0;
    final isOwner = '${player['player_slot']}' == '1';
    final allowToken =
        _activeBooking!['reservation_type'] == 'match' &&
        (playerUserId > 0 || (isOwner && bookingUserId > 0));
    final method = await showPaymentMethodDialog(
      context,
      allowToken: allowToken,
    );
    if (method != null && mounted) await _savePlayer(player, method);
  }

  Future<void> _pickClient(Map<String, dynamic> p) async {
    final excluded = _players
        .where((x) => '${x['id']}' != '${p['id']}')
        .map((x) => '${x['player_user_id']}')
        .toSet();
    final selected = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) =>
          _PaymentClientPicker(auth: widget.auth, excluded: excluded),
    );
    if (selected != null && mounted) {
      await _savePlayer(
        p,
        'unpaid',
        userId: int.parse('${selected['id']}'),
        name: '${selected['full_name']}',
      );
    }
  }

  Future<void> _guest(Map<String, dynamic> p) async {
    String name = (p['player_name'] ?? '').toString();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nom du joueur invité'),
        content: TextFormField(
          initialValue: name,
          maxLength: 120,
          onChanged: (v) => name = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, name.trim()),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    if (result != null && mounted)
      await _savePlayer(p, 'unpaid', userId: 0, name: result);
  }

  bool get _canFreeAll =>
      !_saving &&
      _activeBooking?['status'] == 'confirmed' &&
      _players.isNotEmpty &&
      _players.any((p) => '${p['paid']}' != '1') &&
      _players.every(
        (p) => '${p['paid']}' != '1' || p['payment_method'] == 'free',
      );

  Future<void> _markFree(Map<String, dynamic> p, {bool all = false}) async {
    if (_saving || _activeBooking?['status'] != 'confirmed') return;
    if (all && !_canFreeAll) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          all
              ? 'Rendre la réservation gratuite ?'
              : 'Rendre ce joueur gratuit ?',
        ),
        content: Text(
          all
              ? 'Aucun joueur ne paiera la réservation. Les consommations restent payantes.'
              : 'La part de ce joueur sera offerte, sans déduire de jeton. Les consommations restent payantes.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) await _savePlayer(p, all ? 'free_all' : 'free');
  }

  Future<void> _reverse(Map<String, dynamic> p, bool token) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Annuler ce paiement ?'),
        content: Text(
          p['payment_method'] == 'free'
              ? 'La part du joueur redeviendra à régler.'
              : token
              ? 'Le jeton sera rendu au client.'
              : 'Confirmez que le règlement en espèces a été annulé ou remboursé.',
        ),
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
    if (yes == true && mounted) await _savePlayer(p, 'unpaid');
  }

  String _bookingDate(Map<String, dynamic> booking) {
    final raw = '${booking['starts_at'] ?? ''}';
    final date = DateTime.tryParse(raw);
    return date == null ? raw : DateFormat('dd/MM/yyyy · HH:mm').format(date);
  }

  String _bookingName(Map<String, dynamic> booking) {
    final title = '${booking['reservation_title'] ?? ''}'.trim();
    return title.isNotEmpty ? title : '${booking['client_name'] ?? 'Invité'}';
  }

  Color _statusColor(BookingPaymentFilter status) => switch (status) {
    BookingPaymentFilter.paid => AppColors.green,
    BookingPaymentFilter.partial => AppColors.gold,
    BookingPaymentFilter.unpaid => AppColors.muted,
    BookingPaymentFilter.all => AppColors.muted,
  };

  String _statusLabel(BookingPaymentFilter status) => switch (status) {
    BookingPaymentFilter.paid => 'Tout payé',
    BookingPaymentFilter.partial => 'Partiellement payé',
    BookingPaymentFilter.unpaid => 'À régler',
    BookingPaymentFilter.all => 'Tous',
  };

  Widget _statusBadge(BookingPaymentFilter status, {bool compact = false}) {
    final color = _statusColor(status);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .13),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: .45)),
      ),
      child: Text(
        _statusLabel(status),
        style: AppTheme.bodyFont(
          size: compact ? 11 : 12,
          color: color,
          weight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _bookingProgress(Map<String, dynamic> booking) {
    final paid = int.tryParse('${booking['paid_players']}') ?? 0;
    final total = payerCount(booking);
    final status = bookingPaymentStatus(booking);
    final progress = total == 0 ? 0.0 : (paid / total).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _statusBadge(status, compact: true),
        const SizedBox(height: 7),
        LinearProgressIndicator(
          value: progress,
          minHeight: 5,
          borderRadius: BorderRadius.circular(5),
          backgroundColor: AppColors.line,
          color: _statusColor(status),
        ),
        const SizedBox(height: 4),
        Text(
          '$paid / $total joueurs réglés',
          style: AppTheme.bodyFont(size: 11, color: AppColors.muted),
        ),
      ],
    );
  }

  Widget _bookingCard(Map<String, dynamic> booking) {
    final paid = int.tryParse('${booking['paid_players']}') ?? 0;
    final total = payerCount(booking);
    final id = int.parse('${booking['id']}');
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
                      _bookingName(booking),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.bodyFont(weight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${booking['client_name'] ?? 'Invité'} · ${booking['court_name'] ?? ''}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.bodyFont(
                        size: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _statusBadge(bookingPaymentStatus(booking), compact: true),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.schedule_outlined, size: 16, color: AppColors.muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _bookingDate(booking),
                  style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
                ),
              ),
              Text(
                '$paid/$total payés',
                style: AppTheme.bodyFont(size: 12, weight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: PadelButton(
              label: 'Voir les paiements',
              icon: Icons.receipt_long_outlined,
              small: true,
              onPressed: () => _load(id),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bookingTable(List<Map<String, dynamic>> bookings) {
    Widget heading(String text, int flex) => Expanded(
      flex: flex,
      child: Text(
        text,
        style: AppTheme.bodyFont(
          size: 11,
          color: AppColors.muted,
          weight: FontWeight.w700,
        ),
      ),
    );

    return PadelCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(
              children: [
                heading('RÉSERVATION', 3),
                heading('TERRAIN · DATE', 2),
                heading('ÉTAT DES PAIEMENTS', 2),
                const SizedBox(width: 126),
              ],
            ),
          ),
          const Divider(height: 1),
          for (final booking in bookings)
            InkWell(
              onTap: () => _load(int.parse('${booking['id']}')),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 13,
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _bookingName(booking),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.bodyFont(weight: FontWeight.w700),
                          ),
                          Text(
                            '${booking['client_name'] ?? 'Invité'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${booking['court_name'] ?? ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.bodyFont(size: 12),
                          ),
                          Text(
                            _bookingDate(booking),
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
                      child: Padding(
                        padding: const EdgeInsets.only(right: 14),
                        child: _bookingProgress(booking),
                      ),
                    ),
                    SizedBox(
                      width: 126,
                      child: PadelButton(
                        label: 'Paiements',
                        icon: Icons.chevron_right,
                        small: true,
                        onPressed: () => _load(int.parse('${booking['id']}')),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _bookingOverview() {
    final bookings = _visibleBookings;
    final unpaid = _bookings.whereType<Map>().where((raw) {
      return bookingPaymentStatus(Map<String, dynamic>.from(raw)) ==
          BookingPaymentFilter.unpaid;
    }).length;
    final partial = _bookings.whereType<Map>().where((raw) {
      return bookingPaymentStatus(Map<String, dynamic>.from(raw)) ==
          BookingPaymentFilter.partial;
    }).length;
    final paid = _bookings.whereType<Map>().where((raw) {
      return bookingPaymentStatus(Map<String, dynamic>.from(raw)) ==
          BookingPaymentFilter.paid;
    }).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Suivi des règlements',
          style: AppTheme.bodyFont(size: 19, weight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _summaryTile('À régler', unpaid, AppColors.muted),
            _summaryTile('Partiels', partial, AppColors.gold),
            _summaryTile('Tout payé', paid, AppColors.green),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: 'Rechercher un client, un terrain ou une date',
            suffixIcon: _searchController.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Effacer la recherche',
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close),
                  ),
          ),
        ),
        if (_loading)
          LinearProgressIndicator(color: AppColors.gold),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in [
              (BookingPaymentFilter.all, 'Tous', _bookings.length),
              (BookingPaymentFilter.unpaid, 'À régler', unpaid),
              (BookingPaymentFilter.partial, 'Partiels', partial),
              (BookingPaymentFilter.paid, 'Payés', paid),
            ])
              ChoiceChip(
                label: Text('${entry.$2} (${entry.$3})'),
                selected: _filter == entry.$1,
                onSelected: (_) => setState(() => _filter = entry.$1),
                selectedColor: AppColors.gold.withValues(alpha: .18),
                side: BorderSide(
                  color: _filter == entry.$1 ? AppColors.gold : AppColors.line,
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (bookings.isEmpty)
          PadelCard(
            child: Text(
              _bookings.isEmpty
                  ? 'Aucune réservation à afficher.'
                  : 'Aucune réservation ne correspond à ces filtres.',
              style: AppTheme.bodyFont(color: AppColors.muted),
            ),
          )
        else
          ResponsivePaymentBookingList(
            bookings: bookings,
            compactBuilder: _bookingCard,
            wideBuilder: _bookingTable,
          ),
      ],
    );
  }

  Widget _summaryTile(String label, int value, Color color) => Container(
    constraints: const BoxConstraints(minWidth: 105),
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .10),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color.withValues(alpha: .35)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$value',
          style: AppTheme.bodyFont(
            size: 18,
            color: color,
            weight: FontWeight.w800,
          ),
        ),
        Text(label, style: AppTheme.bodyFont(size: 11, color: AppColors.muted)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      auth: widget.auth,
      activeRoute: '/admin/paiement',
      title: 'Paiements',
      child: LayoutBuilder(
        builder: (context, constraints) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Paiements joueurs',
                    style: AppTheme.bodyFont(
                      size: constraints.maxWidth >= 700 ? 30 : 24,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_activeBooking != null)
                  TextButton.icon(
                    onPressed: _saving ? null : () => _load(null),
                    icon: const Icon(Icons.arrow_back),
                    label: Text(
                      constraints.maxWidth >= 560
                          ? 'Toutes les réservations'
                          : 'Retour',
                    ),
                  )
                else if (!_loading)
                  IconButton(
                    tooltip: 'Actualiser',
                    onPressed: () => _load(null),
                    icon: const Icon(Icons.refresh),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            if (_loading && !_hasLoaded)
              Center(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: CircularProgressIndicator(color: AppColors.gold),
                ),
              )
            else if (_activeBooking != null)
              PadelCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${reservationLabel(_activeBooking!)} · ${_activeBooking!['court_name']}',
                      style: AppTheme.bodyFont(
                        size: 20,
                        weight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${_activeBooking!['client_name']} · ${_activeBooking!['starts_at']}',
                      style: AppTheme.bodyFont(color: AppColors.muted),
                    ),
                    const SizedBox(height: 18),
                    _bookingProgress({
                      'paid_players': _players
                          .where((p) => '${p['paid']}' == '1')
                          .length,
                      'players_count': _players.length,
                    }),
                    const SizedBox(height: 18),
                    if (_players.isNotEmpty &&
                        _players.every(
                          (p) =>
                              '${p['paid']}' == '1' &&
                              p['payment_method'] == 'free',
                        ))
                      const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: Text('Réservation gratuite · 0 DT à régler'),
                      )
                    else if (_canFreeAll)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: PadelButton(
                            label: 'Réservation gratuite',
                            secondary: true,
                            onPressed: () => _markFree(
                              Map<String, dynamic>.from(_players.first),
                              all: true,
                            ),
                          ),
                        ),
                      ),
                    ..._players.map((raw) {
                      final p = Map<String, dynamic>.from(raw);
                      final paid = '${p['paid']}' == '1';
                      final owner = '${p['player_slot']}' == '1';
                      final prepaid =
                          owner && '${_activeBooking!['used_token']}' == '1';
                      final token = p['payment_method'] == 'token';
                      final free = paid && p['payment_method'] == 'free';
                      final confirmed =
                          _activeBooking!['status'] == 'confirmed';
                      final disabled = _saving || !confirmed;
                      final name = (p['player_name'] ?? '').toString();
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.cardDark,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: paid ? AppColors.green : AppColors.line,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 17,
                                  backgroundColor: AppColors.gold.withValues(
                                    alpha: .12,
                                  ),
                                  child: Text(
                                    'J${p['player_slot']}',
                                    style: AppTheme.bodyFont(
                                      size: 13,
                                      weight: FontWeight.w700,
                                      color: AppColors.gold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        name.isEmpty
                                            ? 'Joueur non renseigné'
                                            : name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTheme.bodyFont(
                                          weight: FontWeight.w800,
                                        ),
                                      ),
                                      if (owner)
                                        Text(
                                          'Responsable de la réservation',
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
                                    _statusBadge(
                                      paid
                                          ? BookingPaymentFilter.paid
                                          : BookingPaymentFilter.unpaid,
                                      compact: true,
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      free
                                          ? '0,000 TND'
                                          : '${p['amount_due']} TND',
                                      style: AppTheme.bodyFont(
                                        size: 12,
                                        weight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.only(left: 58, top: 5),
                              child: Text(
                                paid
                                    ? (free
                                          ? 'Offert'
                                          : token
                                          ? 'Réglé par jeton'
                                          : 'Réglé en espèces')
                                    : 'Paiement en attente',
                                style: AppTheme.bodyFont(
                                  size: 11,
                                  color: paid
                                      ? AppColors.green
                                      : AppColors.muted,
                                ),
                              ),
                            ),
                            if (!disabled)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: PadelButton(
                                  label: 'Consommations / Facture',
                                  small: true,
                                  secondary: true,
                                  icon: Icons.local_cafe_outlined,
                                  onPressed: () async {
                                    await showDialog<void>(
                                      context: context,
                                      builder: (_) => BuvetteBillDialog(
                                        auth: widget.auth,
                                        player: p,
                                        prepaid: prepaid,
                                        allowToken:
                                            reservationLabel(_activeBooking!) ==
                                            'Match',
                                      ),
                                    );
                                    if (mounted)
                                      await _load(
                                        int.parse('${_activeBooking!['id']}'),
                                      );
                                  },
                                ),
                              ),
                            if (prepaid && paid)
                              const Padding(
                                padding: EdgeInsets.only(top: 8),
                                child: Text(
                                  'Jeton déduit lors de la réservation.',
                                ),
                              ),
                            if (!disabled && !paid && !prepaid) ...[
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (!owner)
                                    PadelButton(
                                      label: 'Choisir un client',
                                      small: true,
                                      secondary: true,
                                      onPressed: () => _pickClient(p),
                                    ),
                                  if (!owner)
                                    PadelButton(
                                      label: 'Invité',
                                      small: true,
                                      secondary: true,
                                      onPressed: () => _guest(p),
                                    ),
                                  PadelButton(
                                    label: 'Marquer payé',
                                    icon: Icons.check_circle_outline,
                                    small: true,
                                    onPressed: () => _markPaid(p),
                                  ),
                                  PadelButton(
                                    label: 'Gratuit',
                                    small: true,
                                    secondary: true,
                                    onPressed: () => _markFree(p),
                                  ),
                                ],
                              ),
                            ],
                            if (!disabled && paid && !prepaid)
                              TextButton(
                                onPressed: () => _reverse(p, token),
                                child: const Text('Annuler le paiement'),
                              ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              )
            else
              _bookingOverview(),
            if (_loading && _hasLoaded && _activeBooking != null)
              LinearProgressIndicator(color: AppColors.gold),
          ],
        ),
      ),
    );
  }
}

class _PaymentClientPicker extends StatefulWidget {
  final AuthState auth;
  final Set<String> excluded;
  const _PaymentClientPicker({required this.auth, required this.excluded});
  @override
  State<_PaymentClientPicker> createState() => _PaymentClientPickerState();
}

class _PaymentClientPickerState extends State<_PaymentClientPicker> {
  final _query = TextEditingController();
  List<dynamic> _users = [];
  bool _busy = false, _more = false;
  int _page = 1;
  String? _error;
  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search({bool next = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final page = next ? _page + 1 : 1;
    try {
      final result = await ApiClient.get(
        'admin.php?action=users&limit=50&page=$page&q=${Uri.encodeComponent(_query.text.trim())}',
        token: widget.auth.token,
      );
      if (!mounted) return;
      final rows = (result['users'] as List? ?? [])
          .where(
            (u) =>
                u['role'] == 'client' &&
                '${u['is_active']}' == '1' &&
                !widget.excluded.contains('${u['id']}'),
          )
          .toList();
      setState(() {
        _users = next ? [..._users, ...rows] : rows;
        _page = page;
        _more = result['has_more'] == true;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return AlertDialog(
      title: const Text('Choisir un client'),
      content: SizedBox(
        width: 500,
        height: 420,
        child: Column(
          children: [
            TextField(
              controller: _query,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                labelText: 'Nom, téléphone ou email',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: _busy ? null : () => _search(),
                ),
              ),
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_error != null) Text(_error!),
            Expanded(
              child: ListView.builder(
                itemCount: _users.length,
                itemBuilder: (ctx, i) {
                  final u = _users[i];
                  return ListTile(
                    title: Text('${u['full_name']}'),
                    subtitle: Text(
                      '${u['phone']} · ${u['reservation_tokens']} jetons',
                    ),
                    onTap: _busy
                        ? null
                        : () => Navigator.pop(
                            context,
                            Map<String, dynamic>.from(u),
                          ),
                  );
                },
              ),
            ),
            if (!_busy && _users.isEmpty)
              const Text('Aucun client dans ces résultats.'),
            if (_more)
              TextButton(
                onPressed: _busy ? null : () => _search(next: true),
                child: const Text('Plus de clients'),
              ),
          ],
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
