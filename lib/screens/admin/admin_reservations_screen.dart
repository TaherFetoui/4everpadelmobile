import 'admin_booking_payments_screen.dart';
import 'reservation_types.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/portal_shell.dart';
import 'admin_dashboard_screen.dart';

class AdminReservationsScreen extends StatefulWidget {
  final AuthState auth;
  final int? initialUserId;
  final DateTime? initialDate;
  const AdminReservationsScreen({super.key, required this.auth, this.initialUserId, this.initialDate});

  @override
  State<AdminReservationsScreen> createState() => _AdminReservationsScreenState();
}

class _AdminReservationsScreenState extends State<AdminReservationsScreen> {
  final _search = TextEditingController();
  DateTime _day = DateTime.now();
  bool _allDates = false;
  bool _calendarMode = true;
  String _status = 'all';
  int _courtId = 0;
  late int _userId;
  List<dynamic> _items = [];
  List<dynamic> _courts = [];
  int _page = 0;
  int _requestId = 0;
  bool _hasMore = false;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _userId = widget.initialUserId ?? 0;
    if (widget.initialDate != null) _day = widget.initialDate!;
    _calendarMode = _userId == 0;
    if (!_calendarMode) _load(reset: true);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({required bool reset}) async {
    if (_loading && !reset) return;
    final current = ++_requestId;
    final page = reset ? 1 : _page + 1;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) { _items = []; _page = 0; }
    });
    try {
      final query = <String, String>{
        'action': 'bookings_list',
        'date': _allDates ? '' : DateFormat('yyyy-MM-dd').format(_day),
        'status': _status,
        'court_id': '$_courtId',
        'user_id': '$_userId',
        'q': _search.text.trim(),
        'page': '$page',
        'limit': '20',
      };
      final endpoint = Uri(path: 'admin.php', queryParameters: query).toString();
      final response = await ApiClient.get(endpoint, token: widget.auth.token);
      if (!mounted || current != _requestId) return;
      setState(() {
        _items = [..._items, ...List<dynamic>.from(response['bookings'] ?? [])];
        _courts = List<dynamic>.from(response['courts'] ?? []);
        _page = page;
        _hasMore = response['has_more'] == true;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || current != _requestId) return;
      setState(() { _loading = false; _error = e.toString(); });
    }
  }

  Future<void> _cancel(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.dark,
        title: Text('ANNULER CETTE RÉSERVATION ?', style: AppTheme.displayFont(size: 26)),
        content: Text('Cette opération annule le match et restitue le jeton s’il a été utilisé.',
            style: AppTheme.bodyFont(color: AppColors.muted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Retour')),
          PadelButton(label: 'Confirmer l’annulation', danger: true, small: true,
              onPressed: () => Navigator.pop(ctx, true)),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await ApiClient.post('admin.php?action=cancel_booking', {'booking_id': id}, token: widget.auth.token);
      await _load(reset: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Réservation annulée.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    if (_calendarMode) {
      return AdminShell(
        auth: widget.auth,
        activeRoute: '/admin/reservations',
        title: 'Planning des terrains',
        child: AdminDashboardScreen(
          embedded: true,
          activeRoute: '/admin/reservations',
          auth: widget.auth,
          initialDay: _day,
          onDateChanged: (d) => _day = d,
          onShowList: () {
            setState(() { _calendarMode = false; _allDates = false; });
            _load(reset: true);
          },
        ),
      );
    }
    final w = MediaQuery.of(context).size.width;
    return AdminShell(
      auth: widget.auth,
      activeRoute: '/admin/reservations',
      title: 'Réservations',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 9, runSpacing: 9, children: [
          PadelButton(label: 'Vue calendrier · 4 terrains', icon: Icons.calendar_view_week_rounded,
            small: true, onPressed: () => setState(() { _calendarMode = true; _allDates = false; })),
          PadelButton(label: 'Vue liste', icon: Icons.view_list_rounded,
            small: true, secondary: true, onPressed: null),
        ]),
        const SizedBox(height: 18),
        const PadelEyebrow('Gestion des matchs · Historique complet'),
        const SizedBox(height: 11),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 20, runSpacing: 12,
          children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Réservations', style: AppTheme.bodyFont(size: w >= 780 ? 30 : 24, weight: FontWeight.w700)),
              Text('Consultez toutes les réservations, paiements et annulations.',
                  style: AppTheme.bodyFont(color: AppColors.muted, size: 13)),
            ]),
            PadelButton(label: 'Créer une réservation', icon: Icons.add_rounded,
                small: true, onPressed: () async { final created=await showAdminBookingDialog(context,auth:widget.auth,date:_day); if(created==true&&mounted){await _load(reset:true);} }),
          ],
        ),
        const SizedBox(height: 22),
        PadelCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('FILTRES DE RECHERCHE', style: AppTheme.displayFont(size: 21)),
          const SizedBox(height: 13),
          Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SizedBox(width: w >= 800 ? 275 : 235,
              child: TextField(controller: _search,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded, size: 19),
                  labelText: 'Nom du client ou téléphone',
                ),
                onSubmitted: (_) => _load(reset: true))),
            DropdownButton<String>(value: _status, dropdownColor: AppColors.dark,
              underline: const SizedBox.shrink(),
              items: const [
                DropdownMenuItem(value: 'all', child: Text('Tous les statuts')),
                DropdownMenuItem(value: 'confirmed', child: Text('Confirmées')),
                DropdownMenuItem(value: 'cancelled', child: Text('Annulées')),
              ], onChanged: (v) { if (v == null) return; setState(() => _status = v); _load(reset: true); }),
            DropdownButton<int>(value: _courtId, dropdownColor: AppColors.dark,
              underline: const SizedBox.shrink(),
              items: [
                const DropdownMenuItem<int>(value: 0, child: Text('Tous les terrains')),
                ..._courts.map((c) => DropdownMenuItem<int>(
                  value: int.tryParse('${c['id']}') ?? 0,
                  child: Text('${c['name']}'),
                )),
              ], onChanged: (v) { setState(() => _courtId = v ?? 0); _load(reset: true); }),
            PadelButton(label: _allDates ? 'Toutes les dates' : DateFormat('dd/MM/yyyy').format(_day),
              icon: Icons.calendar_month_outlined, secondary: true, small: true,
              onPressed: () async {
                final next = await showDatePicker(context: context, initialDate: _day,
                    firstDate: DateTime(2020), lastDate: DateTime(2035));
                if (next == null) return;
                setState(() { _day = next; _allDates = false; });
                _load(reset: true);
              }),
            FilterChip(label: const Text('Toutes les dates'), selected: _allDates,
              onSelected: (v) { setState(() => _allDates = v); _load(reset: true); }),
            if (_userId > 0) InputChip(label: const Text('Réservations du client'),
              onDeleted: () { setState(() => _userId = 0); _load(reset: true); }),
            PadelButton(label: 'Rechercher', icon: Icons.search, small: true,
                onPressed: () => _load(reset: true)),
          ]),
        ])),
        const SizedBox(height: 18),
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10, runSpacing: 8, children: [
            Text('MATCHS ${_allDates ? 'TOUTES DATES' : 'DU ${DateFormat('dd/MM/yyyy').format(_day)}'}',
                style: AppTheme.displayFont(size: 25)),
            Text('${_items.length} réservation(s) chargée(s)${_hasMore ? ' · suite disponible' : ''}',
                style: AppTheme.bodyFont(size: 12, color: AppColors.muted)),
          ]),
        const SizedBox(height: 12),
        if (_error != null) PadelCard(child: Wrap(spacing: 14,
            crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(_error!, style: AppTheme.bodyFont(color: AppColors.red)),
          PadelButton(label: 'Réessayer', secondary: true, small: true,
              onPressed: () => _load(reset: _page == 0)),
        ])),
        if (_items.isEmpty && !_loading && _error == null)
          PadelCard(child: Center(child: Padding(
            padding: const EdgeInsets.all(28), child: Column(children: [
               Icon(Icons.event_busy_outlined, color: AppColors.muted, size: 40),
              const SizedBox(height: 12),
              Text('Aucune réservation ne correspond aux filtres.',
                  style: AppTheme.bodyFont(color: AppColors.muted)),
            ]),
          ))),
        ..._items.map((raw) {
          final b = Map<String, dynamic>.from(raw);
          final id = int.tryParse('${b['id']}') ?? 0;
          final status = '${b['status']}';
          final active = status == 'confirmed';
          final paid = int.tryParse('${b['paid_players']}') ?? 0;
          final start = DateTime.tryParse('${b['starts_at']}');
          final end = DateTime.tryParse('${b['ends_at']}');
          final startText = start == null ? '${b['starts_at']}' : DateFormat('dd/MM · HH:mm').format(start);
          final endText = end == null ? '${b['ends_at']}' : DateFormat('HH:mm').format(end);
          final time = '$startText — $endText';
          return Padding(padding: const EdgeInsets.only(bottom: 10), child:
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                color: AppColors.dark, borderRadius: BorderRadius.circular(16),
                border: Border.all(color: active ? AppColors.line : AppColors.dangerBorder.withValues(alpha: .55)),
              ),
              child: Wrap(alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center, spacing: 22, runSpacing: 13, children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 46, height: 46,
                      decoration: BoxDecoration(color: AppColors.gold.withValues(alpha: .12),
                          borderRadius: BorderRadius.circular(13)),
                      child:  Icon(Icons.sports_tennis_rounded, color: AppColors.gold)),
                    const SizedBox(width: 12),
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${b['court_name']} · ${reservationLabel(b)}', style: AppTheme.bodyFont(weight: FontWeight.w800, size: 15)),
                      Text(time, style: AppTheme.bodyFont(color: AppColors.gold, size: 12)),
                    ]),
                  ]),
                  ConstrainedBox(constraints: BoxConstraints(maxWidth: w >= 900 ? 285 : 240),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${b['client_name']}', style: AppTheme.bodyFont(weight: FontWeight.w800, size: 13),
                          overflow: TextOverflow.ellipsis),
                      Text('${b['client_phone']} · ${b['client_email']}',
                          style: AppTheme.bodyFont(size: 11, color: AppColors.muted),
                          overflow: TextOverflow.ellipsis),
                    ])),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(active ? 'CONFIRMÉE' : 'ANNULÉE',
                        style: AppTheme.bodyFont(size: 11, weight: FontWeight.w800,
                            color: active ? AppColors.adaptive(const Color(0xFF7DE9B1), const Color(0xFF18784A)) : AppColors.red)),
                    Text('Payés : $paid / ${payerCount(b)} · ${b['used_token'] == 1 || b['used_token'] == '1' ? 'Jeton' : '${b['total_amount_tnd']} DT'}',
                        style: AppTheme.bodyFont(size: 11, color: AppColors.muted)),
                  ]),
                  Wrap(spacing: 7, runSpacing: 8, children: [
                    PadelButton(label: 'Paiements', icon: Icons.payments_outlined, secondary: true, small: true,
                        onPressed: () => context.go('/admin/paiement?booking_id=$id')),
                    if (active) PadelButton(label: 'Annuler', small: true, danger: true,
                        onPressed: () => _cancel(id)),
                  ]),
                ]),
            ));
        }),
        if (_loading)  Padding(padding: EdgeInsets.all(20),
          child: Center(child: CircularProgressIndicator(color: AppColors.gold))),
        if (_hasMore && !_loading) Center(child: Padding(
          padding: const EdgeInsets.all(12),
          child: PadelButton(label: 'Afficher les réservations suivantes', secondary: true,
              onPressed: () => _load(reset: false)),
        )),
      ]),
    );
  }
}
