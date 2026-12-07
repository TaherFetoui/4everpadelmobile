import 'admin_booking_payments_screen.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';

/// Planning admin : les colonnes représentent les terrains, les positions verticales
/// sont de vraies heures (pas des index de créneaux). Ainsi le décalage de 30 min
/// du terrain 4 reste correctement aligné sur les autres terrains.
class AdminReservationsCalendar extends StatefulWidget {
  final AuthState auth;
  final DateTime initialDay;
  final ValueChanged<DateTime> onDateChanged;
  final VoidCallback onShowList;

  const AdminReservationsCalendar({
    super.key,
    required this.auth,
    required this.initialDay,
    required this.onDateChanged,
    required this.onShowList,
  });

  @override
  State<AdminReservationsCalendar> createState() => _AdminReservationsCalendarState();
}

class _AdminReservationsCalendarState extends State<AdminReservationsCalendar> {
  static const double _courtWidth = 232;
  static const double _axisWidth = 72;
  static const double _halfHourHeight = 49;
  static const int _matchMinutes = 90;

  late DateTime _day;
  final ScrollController _vertical = ScrollController();
  final ScrollController _headerHorizontal = ScrollController();
  final ScrollController _bodyHorizontal = ScrollController();
  List<Map<String, dynamic>> _courts = [];
  List<Map<String, dynamic>> _bookings = [];
  bool _loading = true;
  String? _error;
  int _requestSerial = 0;

  @override
  void initState() {
    super.initState();
    _day = DateUtils.dateOnly(widget.initialDay);
    _bodyHorizontal.addListener(_syncHeaderScroll);
    _load();
  }

  @override
  void dispose() {
    _requestSerial++;
    _bodyHorizontal.removeListener(_syncHeaderScroll);
    _vertical.dispose();
    _headerHorizontal.dispose();
    _bodyHorizontal.dispose();
    super.dispose();
  }

  String get _dayString => DateFormat('yyyy-MM-dd').format(_day);
  static const _months = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin',
    'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
  static const _days = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
  String _longDate(DateTime d) =>
    '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]} ${d.year}';
  static int _asInt(dynamic v) => int.tryParse('$v') ?? 0;
  static DateTime? _date(dynamic v) => DateTime.tryParse('$v');

  int _minute(DateTime date) =>
      date.difference(DateUtils.dateOnly(_day)).inMinutes;

  String _clock(int minutes) {
    final clock = minutes % 1440;
    final hour = clock ~/ 60;
    final minute = clock % 60;
    return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
  }

  Future<void> _load() async {
    final serial = ++_requestSerial;
    setState(() { _loading = true; _error = null; });
    try {
      final response = await ApiClient.get(
        'schedule.php?action=bookings_calendar&date=$_dayString',
        token: widget.auth.token,
      );
      if (!mounted || serial != _requestSerial) return;
      setState(() {
        _courts = (response['courts'] as List? ?? [])
            .map((v) => Map<String, dynamic>.from(v as Map)).toList();
        _bookings = (response['bookings'] as List? ?? [])
            .map((v) => Map<String, dynamic>.from(v as Map)).toList();
        _loading = false;
      });
      // Ne déplace pas automatiquement le planning : l'utilisateur garde
      // le contrôle du défilement et de la position de la grille.
    } catch (e) {
      if (!mounted || serial != _requestSerial) return;
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  void _syncHeaderScroll() {
    if (!_headerHorizontal.hasClients || !_bodyHorizontal.hasClients) return;
    final offset = _bodyHorizontal.offset.clamp(
      0.0, _headerHorizontal.position.maxScrollExtent).toDouble();
    if ((_headerHorizontal.offset - offset).abs() > 0.5) {
      _headerHorizontal.jumpTo(offset);
    }
  }

  (int, int) _range() {
    var minMinute = 1440;
    var maxMinute = 0;
    for (final court in _courts) {
      for (final s in (court['slots'] as List? ?? [])) {
        final slot = Map<String, dynamic>.from(s as Map);
        final begin = _date(slot['start_at']);
        final end = _date(slot['end_at']);
        if (begin == null || end == null) continue;
        final startMin = _minute(begin);
        final endMin = _minute(end);
        if (startMin < minMinute) minMinute = startMin;
        if (endMin > maxMinute) maxMinute = endMin;
      }
    }
    if (maxMinute <= minMinute) return (7 * 60, 23 * 60);
    return ((minMinute ~/ 30) * 30, ((maxMinute + 29) ~/ 30) * 30);
  }

  void _selectDay(DateTime date) {
    if (DateUtils.isSameDay(date, _day)) return;
    setState(() => _day = DateUtils.dateOnly(date));
    widget.onDateChanged(_day);
    _load();
  }

  Future<void> _pickDay() async {
    final chosen = await showDatePicker(
      context: context, initialDate: _day,
      firstDate: DateTime(2020), lastDate: DateTime(2035),
      helpText: 'Date du planning',
    );
    if (chosen != null) _selectDay(chosen);
  }

  Future<void> _cancelBooking(int id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.dark,
        title: Text('ANNULER CE MATCH ?', style: AppTheme.displayFont(size: 25)),
        content: Text(
          'Le créneau sera libéré. Si un jeton a été utilisé, il sera restitué au client.',
          style: AppTheme.bodyFont(color: AppColors.muted),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Retour')),
          PadelButton(label: 'Annuler le match', small: true, danger: true,
            onPressed: () => Navigator.pop(ctx, true)),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ApiClient.post('admin.php?action=cancel_booking',
        {'booking_id': id}, token: widget.auth.token);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Match annulé : le calendrier a été actualisé.')));
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  void _showBooking(Map<String, dynamic> booking) {
    final id = _asInt(booking['id']);
    final start = _date(booking['starts_at']);
    final end = _date(booking['ends_at']);
    final confirmed = booking['status'] == 'confirmed';
    final paid = _asInt(booking['paid_players']);
    showDialog<void>(context: context, builder: (dialogCtx) => AlertDialog(
      backgroundColor: AppColors.dark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18),
        side:  BorderSide(color: AppColors.line)),
      title: Text('DÉTAIL DU MATCH', style: AppTheme.displayFont(size: 31, color: AppColors.gold)),
      content: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 400),
        child: Column(mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            _detailLine(Icons.sports_tennis, '${booking['court_name']}'),
            _detailLine(Icons.schedule_outlined,
              start == null || end == null ? '' :
              '${DateFormat('dd/MM/yyyy · HH:mm').format(start)} – ${DateFormat('HH:mm').format(end)} (90 min)'),
            _detailLine(Icons.person_outline, '${booking['client_name']}'),
            _detailLine(Icons.phone_outlined, '${booking['client_phone']}'),
            _detailLine(Icons.payments_outlined,
              'Joueurs payés : $paid/4 · ${booking['used_token'] == 1 || booking['used_token'] == '1' ? 'Jeton' : '${booking['total_amount_tnd']} DT'}'),
            _detailLine(Icons.info_outline, confirmed ? 'Réservation confirmée' : 'Réservation annulée'),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogCtx), child: const Text('Fermer')),
        if (confirmed) TextButton(
          onPressed: () {
            Navigator.pop(dialogCtx);
            _cancelBooking(id);
          },
          child: Text('Annuler', style: AppTheme.bodyFont(color: AppColors.red)),
        ),
        PadelButton(label: 'Paiements', small: true,
          onPressed: () {
            Navigator.pop(dialogCtx);
            context.go('/admin/paiement?booking_id=$id');
          }),
      ],
    ));
  }

  Widget _detailLine(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 18, color: AppColors.gold),
      const SizedBox(width: 10),
      Expanded(child: Text(text, style: AppTheme.bodyFont(size: 13))),
    ]),
  );

  Future<void> _newBooking([int? courtId, String? hour]) async {
    final created=await showAdminBookingDialog(context,auth:widget.auth,date:_day,courtId:courtId,startTime:hour);
    if(created==true&&mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isCompact = MediaQuery.of(context).size.width < 720;
    final confirmed = _bookings.where((b) => b['status'] == 'confirmed').length;
    final cancelled = _bookings.length - confirmed;
    final available = _courts.fold<int>(0, (total, court) => total +
      (court['slots'] as List? ?? []).where((s) => s['bookable'] == true).length);
    final weekMonday = _day.subtract(Duration(days: _day.weekday - 1));

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const PadelEyebrow('Administration · Planification des terrains'),
      const SizedBox(height: 10),
      Wrap(alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center, spacing: 18, runSpacing: 12,
        children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('CALENDRIER DES TERRAINS.', style: AppTheme.displayFont(size: isCompact ? 33 : 42)),
            const SizedBox(height: 5),
            Text('Choisissez une date, puis un créneau libre pour réserver (90 min).',
              style: AppTheme.bodyFont(size: 12, color: AppColors.muted)),
          ]),
          Wrap(spacing: 8, runSpacing: 8, children: [
            PadelButton(label: 'Vue liste', icon: Icons.view_list_rounded, small: true,
              secondary: true, onPressed: widget.onShowList),
            PadelButton(label: '+ Réserver', small: true, icon: Icons.add_rounded,
              onPressed: () => _newBooking()),
          ]),
        ],
      ),
      const SizedBox(height: 22),
      PadelCard(padding: const EdgeInsets.all(16), child: Column(children: [
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12, runSpacing: 12, children: [
            Text(_longDate(_day).toUpperCase(),
              style: AppTheme.displayFont(size: isCompact ? 23 : 29)),
            Wrap(spacing: 7, runSpacing: 7, children: [
              _iconButton(Icons.chevron_left_rounded, 'Jour précédent',
                () => _selectDay(_day.subtract(const Duration(days: 1)))),
              PadelButton(label: DateFormat('dd/MM/yyyy').format(_day),
                small: true, secondary: true, icon: Icons.calendar_month_rounded, onPressed: _pickDay),
              _iconButton(Icons.chevron_right_rounded, 'Jour suivant',
                () => _selectDay(_day.add(const Duration(days: 1)))),
              _iconButton(Icons.today_rounded, "Aujourd'hui", () => _selectDay(DateTime.now())),
              _iconButton(Icons.refresh_rounded, 'Actualiser le planning', _load),
            ]),
          ],
        ),
        const SizedBox(height: 16),
        // Une semaine navigable ; le choix du jour recharge uniquement les données utiles.
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: List.generate(7, (i) {
          final day = weekMonday.add(Duration(days: i));
          final selected = DateUtils.isSameDay(day, _day);
          final today = DateUtils.isSameDay(day, DateTime.now());
          return Padding(padding: EdgeInsets.only(right: i == 6 ? 0 : 8),
            child: Material(color: selected ? AppColors.gold : AppColors.ink,
              borderRadius: BorderRadius.circular(11),
              child: InkWell(borderRadius: BorderRadius.circular(11), onTap: () => _selectDay(day),
                child: Container(width: isCompact ? 78 : 98, padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: selected ? AppColors.gold : AppColors.line)),
                  child: Column(children: [
                    Text(_days[day.weekday - 1].toUpperCase(),
                      style: AppTheme.bodyFont(size: 10, weight: FontWeight.w800,
                        color: selected ? AppColors.onAccent : AppColors.muted)),
                    const SizedBox(height: 3),
                    Text(DateFormat('dd').format(day),
                      style: AppTheme.displayFont(size: 25,
                        color: selected ? AppColors.onAccent : AppColors.white)),
                    if (today) Container(margin: const EdgeInsets.only(top: 3),
                      height: 4, width: 4,
                      decoration: BoxDecoration(shape: BoxShape.circle,
                        color: selected ? AppColors.onAccent : AppColors.gold)),
                  ])),
              )),
          );
        }))),
      ])),
      const SizedBox(height: 14),
      Wrap(spacing: 10, runSpacing: 10, children: [
        _statChip(Icons.sports_tennis, '$confirmed matchs réservés', AppColors.gold),
        _statChip(Icons.add_circle_outline, '$available créneaux à réserver', AppColors.adaptive(const Color(0xFF8ABEFF), const Color(0xFF075DBD))),
        _statChip(Icons.event_busy_outlined, '$cancelled annulés', AppColors.red),
        _statChip(Icons.timer_outlined, '1 match = $_matchMinutes min', AppColors.white),
      ]),
      const SizedBox(height: 16),
      if (_error != null) PadelCard(child: Wrap(spacing: 16, runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(_error!, style: AppTheme.bodyFont(color: AppColors.red)),
          PadelButton(label: 'Réessayer', small: true, onPressed: _load),
        ])),
      if (_loading)  Padding(padding: EdgeInsets.all(50),
        child: Center(child: CircularProgressIndicator(color: AppColors.gold))),
      if (!_loading && _error == null) _buildGrid(),
      if (!_loading && cancelled > 0) ...[
        const SizedBox(height: 20),
        PadelCard(padding: const EdgeInsets.all(18), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, children: [
                Text('RÉSERVATIONS ANNULÉES · $cancelled',
                  style: AppTheme.displayFont(size: 22)),
                PadelButton(label: 'Voir tout', secondary: true, small: true,
                  onPressed: widget.onShowList),
              ]),
            const SizedBox(height: 10),
            ..._bookings.where((b) => b['status'] == 'cancelled').take(8).map((b) {
              final time = _date(b['starts_at']);
              return ListTile(dense: true, contentPadding: EdgeInsets.zero,
                leading:  Icon(Icons.event_busy_outlined, color: AppColors.red),
                title: Text('${b['court_name']} · ${b['client_name']}',
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyFont(size: 12.5)),
                subtitle: Text(time == null ? '' : DateFormat('HH:mm').format(time),
                  style: AppTheme.bodyFont(size: 11, color: AppColors.muted)),
                trailing: IconButton(tooltip: 'Voir le match',
                  icon:  Icon(Icons.open_in_new_rounded, color: AppColors.muted, size: 18),
                  onPressed: () => _showBooking(b)));
            }),
          ],
        )),
      ],
      const SizedBox(height: 12),
      Text('Les matchs annulés ne bloquent pas les créneaux. La disponibilité est contrôlée à nouveau par le serveur lors de la réservation.',
        style: AppTheme.bodyFont(size: 11, color: AppColors.muted)),
    ]);
  }

  Widget _iconButton(IconData icon, String tip, VoidCallback action) =>
    IconButton(onPressed: action, tooltip: tip, style: IconButton.styleFrom(
      backgroundColor: AppColors.ink, side:  BorderSide(color: AppColors.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
      icon: Icon(icon, color: AppColors.gold, size: 21));

  Widget _statChip(IconData icon, String label, Color accent) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(color: AppColors.dark,
      borderRadius: BorderRadius.circular(11), border: Border.all(color: AppColors.line)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: accent, size: 16), const SizedBox(width: 8),
      Text(label, style: AppTheme.bodyFont(size: 12, weight: FontWeight.w700)),
    ]),
  );

  Widget _buildGrid() {
    if (_courts.isEmpty) {
      return PadelCard(child: Text('Aucun terrain configuré.',
        style: AppTheme.bodyFont(color: AppColors.muted)));
    }
    final (base, last) = _range();
    final halfHours = ((last - base) / 30).ceil();
    final height = halfHours * _halfHourHeight;
    final courtsWidth = _courts.length * _courtWidth;
    final confirmed = _bookings.where((b) => b['status'] == 'confirmed').toList();

    return Container(
      width: double.infinity, padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 15, runSpacing: 8, children: [
          _legend(AppColors.gold, 'Match réservé'),
          _legend(AppColors.adaptive(const Color(0xFF81B6F8), const Color(0xFF075DBD)), 'Libre : réserver'),
          _legend(AppColors.muted, 'Indisponible'),
        ]),
        const SizedBox(height: 8),
        Text('Les heures restent à gauche. Faites glisser horizontalement pour voir les terrains ; verticalement pour changer d’heure.',
          style: AppTheme.bodyFont(size: 11, color: AppColors.muted)),
        const SizedBox(height: 12),
        // En-têtes fixes : ils ne disparaissent pas en faisant défiler les heures.
        // La colonne des heures reste visible quand on parcourt les terrains.
        Row(children: [
          Container(width: _axisWidth, height: 66, alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.ink,
              border: Border.all(color: AppColors.line)),
            child: Text('HEURE', style: AppTheme.bodyFont(size: 10, weight: FontWeight.w800,
              color: AppColors.white))),
          Expanded(child: SingleChildScrollView(
            controller: _headerHorizontal,
            physics: const NeverScrollableScrollPhysics(),
            scrollDirection: Axis.horizontal,
            child: SizedBox(width: courtsWidth, child: Row(children: [
              for (final court in _courts)
                Container(width: _courtWidth, height: 66,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration:  BoxDecoration(color: AppColors.dark,
                    border: Border(top: BorderSide(color: AppColors.line),
                      bottom: BorderSide(color: AppColors.line),
                      right: BorderSide(color: AppColors.line))),
                  child: Row(children: [
                    Container(width: 36, height: 36, alignment: Alignment.center,
                      decoration: BoxDecoration(color: AppColors.gold.withValues(alpha: .14),
                        borderRadius: BorderRadius.circular(9)),
                      child:  Icon(Icons.sports_tennis_rounded,
                        size: 19, color: AppColors.gold)),
                    const SizedBox(width: 9),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text('${court['name']}', maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: AppTheme.bodyFont(size: 13, weight: FontWeight.w800)),
                        Text(court['active'] == true ? 'Disponible' : 'Fermé',
                          style: AppTheme.bodyFont(size: 10, color: AppColors.muted)),
                      ])),
                  ])),
            ])),
          )),
        ]),
        SizedBox(height: 575, child: Scrollbar(
          controller: _vertical, thumbVisibility: true,
          child: SingleChildScrollView(
            controller: _vertical, scrollDirection: Axis.vertical,
            child: SizedBox(height: height, child: Row(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                _timeColumn(base, halfHours, height),
                Expanded(child: SingleChildScrollView(
                  controller: _bodyHorizontal,
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(width: courtsWidth, height: height,
                    child: Row(children: [
                      for (final c in _courts)
                        _courtColumn(c, base, halfHours, height,
                          confirmed.where((b) => _asInt(b['court_id']) == _asInt(c['id'])).toList()),
                    ])),
                )),
              ],
            )),
          ),
        )),
      ]),
    );
  }

  Widget _legend(Color color, String label) => Row(mainAxisSize: MainAxisSize.min,
    children: [Container(width: 9, height: 9,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
      const SizedBox(width: 6),
      Text(label, style: AppTheme.bodyFont(size: 10.5, color: AppColors.muted))]);

  Widget _timeColumn(int base, int count, double height) => Container(
    width: _axisWidth, height: height,
    decoration:  BoxDecoration(color: AppColors.ink,
      border: Border(right: BorderSide(color: AppColors.line))),
    child: Stack(children: [
      for (int i = 0; i <= count; i++) Positioned(
        left: 4, right: 4,
        top: (i * _halfHourHeight - 7).clamp(0.0, height - 18).toDouble(),
        child: Text(_clock(base + i * 30), textAlign: TextAlign.center,
          style: AppTheme.bodyFont(size: 11,
            weight: (base + i * 30) % 60 == 0 ? FontWeight.w800 : FontWeight.w400,
            color: (base + i * 30) % 60 == 0 ? AppColors.white : AppColors.muted)),
      ),
    ]),
  );

  Widget _courtColumn(Map<String, dynamic> court, int base, int count, double height,
      List<Map<String, dynamic>> matches) {
    final courtId = _asInt(court['id']);
    final rawSlots = (court['slots'] as List? ?? []);
    return Container(width: _courtWidth, height: height,
      decoration:  BoxDecoration(border: Border(right: BorderSide(color: AppColors.line))),
      child: Stack(children: [
        for (int row = 0; row < count; row++) Positioned(
          top: row * _halfHourHeight, left: 0, right: 0,
          height: _halfHourHeight,
          child: Container(decoration: BoxDecoration(
            color: row.isEven ? AppColors.cardDark : AppColors.ink.withValues(alpha: .65),
            border: Border(bottom: BorderSide(color: AppColors.line.withValues(alpha: .24))),
          )),
        ),
        // Les créneaux sont issus de l'API et peuvent être décalés de 30 minutes.
        for (final raw in rawSlots)
          _slot(courtId, Map<String, dynamic>.from(raw as Map), base, matches),
        // Les réservations confirmées recouvrent exactement leur durée réelle.
        for (final booking in matches) _bookingCard(booking, base),
      ]),
    );
  }

  Widget _slot(int courtId, Map<String, dynamic> slot, int base,
      List<Map<String, dynamic>> matches) {
    final starts = _date(slot['start_at']);
    final ends = _date(slot['end_at']);
    if (starts == null || ends == null) return const SizedBox.shrink();
    final overlaps = matches.any((b) {
      final start = _date(b['starts_at']);
      final end = _date(b['ends_at']);
      return start != null && end != null && start.isBefore(ends) && end.isAfter(starts);
    });
    if (overlaps || slot['occupied'] == true) return const SizedBox.shrink();
    final available = slot['bookable'] == true;
    final top = ((_minute(starts) - base) / 30) * _halfHourHeight;
    final duration = ends.difference(starts).inMinutes;
    final h = duration / 30 * _halfHourHeight;
    return Positioned(top: top + 3, left: 5, right: 5, height: h - 6,
      child: Material(color: Colors.transparent, child: InkWell(
        onTap: available ? () => _newBooking(courtId, '${slot['start']}') : null,
        borderRadius: BorderRadius.circular(11),
        child: Container(padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: available ? AppColors.adaptive(const Color(0xFF102B4B), const Color(0xFFEFF5FD)) : AppColors.adaptive(const Color(0xFF071629), const Color(0xFFF0F2F5)),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: available ? AppColors.adaptive(const Color(0xFF386996), const Color(0xFFB7CBE3)) : AppColors.line.withValues(alpha: .35)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center, children: [
              Row(children: [
                Icon(available ? Icons.add_circle_outline_rounded : Icons.lock_clock_outlined,
                  size: 16, color: available ? AppColors.adaptive(const Color(0xFF9CCAFF), const Color(0xFF075DBD)) : AppColors.muted),
                const SizedBox(width: 6),
                Text(available ? 'CRÉNEAU LIBRE' : 'INDISPONIBLE',
                  style: AppTheme.bodyFont(size: 11.5,
                    color: available ? AppColors.adaptive(const Color(0xFFB7DAFF), const Color(0xFF304A69)) : AppColors.muted,
                    weight: FontWeight.w800)),
              ]),
              const SizedBox(height: 7),
              Text('${slot['start']} — ${slot['end']}',
                style: AppTheme.bodyFont(size: 13,
                  weight: FontWeight.w700, color: available ? AppColors.white : AppColors.muted)),
              if (available) Text('Appuyer pour réserver · 90 min',
                style: AppTheme.bodyFont(size: 10, color: AppColors.muted)),
            ]),
        ),
      )),
    );
  }

  Widget _bookingCard(Map<String, dynamic> booking, int base) {
    final starts = _date(booking['starts_at']);
    final ends = _date(booking['ends_at']);
    if (starts == null || ends == null) return const SizedBox.shrink();
    final id = _asInt(booking['id']);
    final paid = _asInt(booking['paid_players']);
    final top = ((_minute(starts) - base) / 30) * _halfHourHeight;
    final h = ends.difference(starts).inMinutes / 30 * _halfHourHeight;
    return Positioned(top: top + 3, left: 5, right: 5, height: h - 6,
      child: Material(color: Colors.transparent, child: InkWell(
        onTap: () => _showBooking(booking),
        borderRadius: BorderRadius.circular(11),
        child: Container(padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            gradient:  LinearGradient(colors: [AppColors.adaptive(const Color(0xFF473907), const Color(0xFFFFF0D2)), AppColors.adaptive(const Color(0xFF2C290E), const Color(0xFFFFF9EC))]),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: AppColors.gold.withValues(alpha: .9), width: 1.2),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center, children: [
              Row(children: [
                 Icon(Icons.sports_tennis, color: AppColors.gold, size: 14),
                const SizedBox(width: 6),
                Expanded(child: Text('${_clock(_minute(starts))} — ${_clock(_minute(ends))}',
                  style: AppTheme.bodyFont(size: 12.5, weight: FontWeight.w800,
                    color: AppColors.gold))),
                 Icon(Icons.check_circle_outline, size: 15, color: AppColors.gold),
              ]),
              const SizedBox(height: 7),
              Text('${booking['client_name']}', maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.bodyFont(size: 13, weight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('Payés : $paid/4 · Appuyer pour ouvrir', maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.bodyFont(size: 10.5, color: AppColors.muted)),
            ]),
        ),
      )),
    );
  }
}
