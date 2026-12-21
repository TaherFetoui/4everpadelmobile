import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../core/services/api_client.dart';
import '../core/theme/app_theme.dart';
import '../widgets/portal_shell.dart';

class BookingScreen extends StatefulWidget {
  final AuthState auth;
  final int? initialOpenMatchId;
  const BookingScreen({super.key, required this.auth, this.initialOpenMatchId});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  DateTime _selectedDate = DateTime.now();
  List<dynamic> _courts = [];
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  String? _success;

  int? _selectedCourtId;
  String? _selectedCourtName;
  double _selectedCourtPrice = 0;
  String? _selectedStart;
  String? _selectedEnd;
  bool _useToken = false;
  bool _openMatch = false;
  int _openPlaces = 3;
  int _openMatchesRevision = 0;
  final _noteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadAvailability();
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  String get _dateStr => DateFormat('yyyy-MM-dd').format(_selectedDate);

  Future<void> _loadAvailability() async {
    setState(() {
      _loading = true;
      _error = null;
      _selectedCourtId = null;
      _selectedStart = null;
    });
    try {
      final res = await ApiClient.get(
        'bookings.php?action=availability&date=$_dateStr',
      );
      if (!mounted) return;
      setState(() {
        _courts = res['courts'] ?? [];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _submitBooking() async {
    if (!widget.auth.isLoggedIn) {
      context.go('/connexion');
      return;
    }
    if (_submitting || _selectedCourtId == null || _selectedStart == null)
      return;

    setState(() {
      _submitting = true;
      _error = null;
      _success = null;
    });
    try {
      await ApiClient.post('bookings.php?action=create', {
        'court_id': _selectedCourtId,
        'day': _dateStr,
        'start_time': _selectedStart,
        'players': 4,
        'note': _noteCtrl.text.trim(),
        'use_token': _useToken,
        'open_places': _openMatch ? _openPlaces : 0,
      }, token: widget.auth.token);
      await widget.auth.refreshMe();
      if (!mounted) return;
      setState(() {
        _success =
            'Réservation confirmée sur $_selectedCourtName ($_selectedStart – $_selectedEnd) !';
        if (_openMatch)
          _success =
              '${_success!} Match ouvert : $_openPlaces place(s) publiée(s).';
        _openMatchesRevision++;
        _openMatch = false;
        _openPlaces = 3;
        _submitting = false;
        _noteCtrl.clear();
      });
      await _loadAvailability();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final w = MediaQuery.of(context).size.width;
    final isWide = w >= 980;

    return PortalShell(
      auth: widget.auth,
      activeRoute: '/reserver',
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PadelEyebrow('4EVER PADEL · Réservation en ligne'),
                const SizedBox(height: 12),
                RichText(
                  text: TextSpan(
                    style: AppTheme.displayFont(
                      size: isWide ? 72 : 46,
                      height: 0.9,
                    ),
                    children: [
                      const TextSpan(text: 'PRÊT À '),
                      TextSpan(
                        text: 'JOUER ?',
                        style: AppTheme.displayFont(
                          size: isWide ? 72 : 46,
                          color: AppColors.gold,
                          height: 0.9,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Choisissez votre date et votre créneau de 1h30 sur l\'un de nos 4 terrains.',
                  style: AppTheme.bodyFont(size: 14.5, color: AppColors.muted),
                ),
                const SizedBox(height: 24),
                if (widget.auth.isLoggedIn)
                  _OpenMatches(
                    key: ValueKey(_openMatchesRevision),
                    auth: widget.auth,
                    highlightBookingId: widget.initialOpenMatchId,
                  )
                else
                  PadelCard(
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            "Trouvez des partenaires et rejoignez un match ouvert.",
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.go('/connexion'),
                          child: const Text("Se connecter"),
                        ),
                      ],
                    ),
                  ),
                if (_error != null) _banner(_error!, isError: true),
                if (_success != null) _banner(_success!, isError: false),
                const SizedBox(height: 16),
                if (isWide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 320, child: _buildSidebarSummary()),
                      const SizedBox(width: 24),
                      Expanded(child: _buildCourtsGrid(w)),
                    ],
                  )
                else
                  Column(
                    children: [
                      _buildSidebarSummary(),
                      const SizedBox(height: 20),
                      _buildCourtsGrid(w),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _banner(String msg, {required bool isError}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isError
            ? AppColors.dangerBg
            : AppColors.adaptive(
                const Color(0xFF263514),
                const Color(0xFFE8F5E9),
              ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isError
              ? AppColors.dangerBorder
              : AppColors.adaptive(
                  const Color(0xFF5F7C28),
                  const Color(0xFFB1D7B6),
                ),
        ),
      ),
      child: Text(
        msg,
        style: AppTheme.bodyFont(
          size: 13.5,
          color: isError
              ? AppColors.red
              : AppColors.adaptive(
                  const Color(0xFFFFF4BD),
                  const Color(0xFF24643C),
                ),
        ),
      ),
    );
  }

  Widget _buildSidebarSummary() {
    final userTokens = widget.auth.tokens;
    return PadelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('1. CHOISIR LA DATE', style: AppTheme.displayFont(size: 24)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(4, (i) {
              final d = DateTime.now().add(Duration(days: i));
              final dStr = DateFormat('yyyy-MM-dd').format(d);
              final selected = dStr == _dateStr;
              final label = i == 0
                  ? "Aujourd'hui"
                  : (i == 1 ? 'Demain' : DateFormat('dd/MM').format(d));
              return PadelButton(
                label: label,
                small: true,
                secondary: !selected,
                onPressed: () {
                  _selectedDate = d;
                  _loadAvailability();
                },
              );
            }),
          ),
          const SizedBox(height: 10),
          PadelButton(
            label:
                'Calendrier : ${DateFormat('dd/MM/yyyy').format(_selectedDate)}',
            secondary: true,
            small: true,
            icon: Icons.calendar_month,
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _selectedDate,
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 30)),
              );
              if (picked != null) {
                _selectedDate = picked;
                _loadAvailability();
              }
            },
          ),
          const SizedBox(height: 20),
          Text('2. VOTRE SÉLECTION', style: AppTheme.displayFont(size: 24)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _selectedStart != null
                  ? AppColors.adaptive(
                      const Color(0xFF3A310B),
                      const Color(0xFFE4EEFC),
                    )
                  : AppColors.ink,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _selectedStart != null ? AppColors.gold : AppColors.line,
              ),
            ),
            child: _selectedStart == null
                ? Text(
                    'Sélectionnez un créneau libre sur l\'un des terrains.',
                    style: AppTheme.bodyFont(size: 13, color: AppColors.muted),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$_selectedCourtName',
                        style: AppTheme.displayFont(
                          size: 22,
                          color: AppColors.gold,
                        ),
                      ),
                      Text(
                        'Date : ${DateFormat('dd/MM/yyyy').format(_selectedDate)}',
                        style: AppTheme.bodyFont(size: 13),
                      ),
                      Text(
                        'Horaire : $_selectedStart – $_selectedEnd (1h30)',
                        style: AppTheme.bodyFont(size: 13),
                      ),
                      Text(
                        'Tarif du match : ${_selectedCourtPrice.toStringAsFixed(3)} TND',
                        style: AppTheme.bodyFont(
                          size: 13,
                          color: AppColors.gold,
                          weight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        _useToken
                            ? 'Votre part : 1 jeton · Autres joueurs : ${(_selectedCourtPrice * 3 / 4).toStringAsFixed(3)} DT'
                            : 'Par joueur : ${(_selectedCourtPrice / 4).toStringAsFixed(3)} DT',
                      ),
                    ],
                  ),
          ),
          if (widget.auth.isLoggedIn && userTokens > 0) ...[
            const SizedBox(height: 14),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: AppColors.gold,
              checkColor: AppColors.onAccent,
              title: Text(
                'Utiliser 1 jeton ($userTokens dispo)',
                style: AppTheme.bodyFont(size: 13, weight: FontWeight.w700),
              ),
              value: _useToken,
              onChanged: (v) => setState(() => _useToken = v ?? false),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.gold.withValues(alpha: .5)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.groups_outlined),
                  title: const Text('Match ouvert'),
                  subtitle: const Text(
                    'Invitez d’autres joueurs à rejoindre votre match.',
                  ),
                  value: _openMatch,
                  onChanged: _submitting
                      ? null
                      : (v) => setState(() => _openMatch = v),
                ),
                if (_openMatch) ...[
                  const Text('Nombre de places disponibles'),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final n in [1, 2, 3])
                        ChoiceChip(
                          label: Text('$n place${n > 1 ? 's' : ''}'),
                          selected: _openPlaces == n,
                          onSelected: _submitting
                              ? null
                              : (_) => setState(() => _openPlaces = n),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Les participants règlent leur part au club. Votre propre paiement reste inchangé.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _noteCtrl,
            maxLines: 2,
            maxLength: 300,
            decoration: const InputDecoration(
              labelText: 'Note (optionnelle)',
              hintText: 'Ex: location raquettes...',
            ),
          ),
          const SizedBox(height: 14),
          PadelButton(
            label: widget.auth.isLoggedIn
                ? 'Confirmer la réservation ↗'
                : 'Se connecter pour réserver ↗',
            loading: _submitting,
            onPressed: (_selectedStart == null && widget.auth.isLoggedIn)
                ? null
                : _submitBooking,
          ),
        ],
      ),
    );
  }

  Widget _buildCourtsGrid(double w) {
    if (_loading) {
      return PadelCard(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(50),
            child: CircularProgressIndicator(color: AppColors.gold),
          ),
        ),
      );
    }
    final cols = w >= 720 ? 2 : 1;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _courts.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        mainAxisExtent: 340,
      ),
      itemBuilder: (_, i) {
        final c = _courts[i];
        final slots = List<dynamic>.from(c['slots'] ?? []);
        final cId = int.tryParse('${c['id']}') ?? 0;

        return PadelCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    (c['name'] ?? '').toString().toUpperCase(),
                    style: AppTheme.displayFont(size: 25),
                  ),
                  Text(
                    'Tarif selon horaire',
                    style: AppTheme.bodyFont(
                      size: 13,
                      color: AppColors.gold,
                      weight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: GridView.builder(
                  itemCount: slots.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 7,
                    mainAxisSpacing: 7,
                    mainAxisExtent: 52,
                  ),
                  itemBuilder: (_, j) {
                    final s = slots[j];
                    final price = double.tryParse('${s['price_tnd']}');
                    final avail = s['available'] == true && price != null;
                    final start = s['start'].toString();
                    final end = s['end'].toString();
                    final selected =
                        _selectedCourtId == cId && _selectedStart == start;

                    return InkWell(
                      onTap: avail
                          ? () => setState(() {
                              _selectedCourtId = cId;
                              _selectedCourtName = c['name'].toString();
                              _selectedCourtPrice = price;
                              _selectedStart = start;
                              _selectedEnd = end;
                            })
                          : null,
                      borderRadius: BorderRadius.circular(7),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected
                              ? AppColors.gold
                              : avail
                              ? AppColors.adaptive(
                                  const Color(0xFF0D3265),
                                  const Color(0xFFE4EEFC),
                                )
                              : AppColors.adaptive(
                                  const Color(0x330D3265),
                                  const Color(0xFFEFF4FA),
                                ),
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(
                            color: selected
                                ? AppColors.gold
                                : AppColors.adaptive(
                                    const Color(0xFF39659A),
                                    const Color(0xFFA6C4E8),
                                  ),
                          ),
                        ),
                        child: Text(
                          '$start\n${s['closure_reason'] != null
                              ? 'Fermé'
                              : price == null
                              ? '—'
                              : '${price.toStringAsFixed(0)} DT'}',
                          textAlign: TextAlign.center,
                          style:
                              AppTheme.bodyFont(
                                size: 12,
                                color: selected
                                    ? AppColors.onAccent
                                    : avail
                                    ? AppColors.white
                                    : AppColors.muted.withValues(alpha: 0.35),
                                weight: FontWeight.w800,
                              ).copyWith(
                                decoration: avail
                                    ? null
                                    : TextDecoration.lineThrough,
                              ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _OpenMatches extends StatefulWidget {
  final AuthState auth;
  final int? highlightBookingId;
  const _OpenMatches({super.key, required this.auth, this.highlightBookingId});
  @override
  State<_OpenMatches> createState() => _OpenMatchesState();
}

class _OpenMatchesState extends State<_OpenMatches> {
  List<dynamic> matches = [], mine = [];
  bool busy = false;
  String? message;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant _OpenMatches oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.highlightBookingId != widget.highlightBookingId) load();
  }

  Future<void> load() async {
    if (!mounted) return;
    setState(() => busy = true);
    try {
      final r = await ApiClient.get(
        'open_matches.php',
        token: widget.auth.token,
      );
      if (mounted)
        setState(() {
          matches = List.from(r['matches']);
          mine = List.from(r['mine']);
          matches.sort((a, b) {
            final target = widget.highlightBookingId;
            if (target == null) return 0;
            final aTarget = num(a['id']) == target;
            final bTarget = num(b['id']) == target;
            return aTarget == bTarget ? 0 : (aTarget ? -1 : 1);
          });
        });
    } catch (e) {
      if (mounted) setState(() => message = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> send(String action, Map<String, dynamic> data) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await ApiClient.post(
        'open_matches.php?action=$action',
        data,
        token: widget.auth.token,
      );
      if (mounted)
        setState(
          () => message = action == 'join'
              ? 'Participation confirmée. Paiement au club.'
              : 'Annonce mise à jour.',
        );
      await load();
    } catch (e) {
      if (mounted) setState(() => message = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  int num(dynamic v) => int.tryParse('$v') ?? 0;
  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: PadelCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'TROUVER DES JOUEURS',
                    style: AppTheme.displayFont(size: 28),
                  ),
                ),
                IconButton(
                  onPressed: busy ? null : load,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const Text(
              'Rejoignez un match ou proposez des places dans votre réservation.',
            ),
            if (message != null)
              Padding(padding: const EdgeInsets.all(8), child: Text(message!)),
            if (busy) const LinearProgressIndicator(),
            const SizedBox(height: 12),
            if (!busy &&
                !matches.any(
                  (m) => num(m['available']) > 0 || num(m['joined']) == 1,
                ))
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  'Aucun match ouvert pour le moment. Lancez votre propre match !',
                ),
              ),
            for (final m in matches.where(
              (m) => num(m['available']) > 0 || num(m['joined']) == 1,
            ))
              ListTile(
                selected: num(m['id']) == widget.highlightBookingId,
                selectedTileColor: AppColors.green.withValues(alpha: .14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                title: Text('${m['court_name']} · ${m['starts_at']}'),
                subtitle: Text(
                  '${m['organizer']} · ${m['available']} place(s) disponible(s)${m['price_per_player'] == null ? '' : ' · ${m['price_per_player']} DT / joueur'}',
                ),
                trailing: num(m['mine']) == 1
                    ? const Text('Votre match')
                    : num(m['joined']) == 1
                    ? const Text('Inscrit')
                    : PadelButton(
                        label: 'Rejoindre',
                        small: true,
                        onPressed: busy
                            ? null
                            : () async {
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (c) => AlertDialog(
                                    title: const Text('Rejoindre le match ?'),
                                    content: const Text(
                                      'Votre place sera réservée. Votre part reste à régler au club.',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(c, false),
                                        child: const Text('Annuler'),
                                      ),
                                      FilledButton(
                                        onPressed: () => Navigator.pop(c, true),
                                        child: const Text('Confirmer'),
                                      ),
                                    ],
                                  ),
                                );
                                if (ok == true && mounted)
                                  await send('join', {
                                    'booking_id': num(m['id']),
                                  });
                              },
                      ),
              ),
            const Divider(),
            Text(
              'MES MATCHS · RECHERCHE DE JOUEURS',
              style: AppTheme.displayFont(size: 22),
            ),
            for (final m in mine)
              ListTile(
                title: Text('${m['court_name']} · ${m['starts_at']}'),
                subtitle: Text('${m['open_places']} place(s) proposée(s)'),
                trailing: PopupMenuButton<int>(
                  enabled: !busy,
                  tooltip: 'Publier des places',
                  onSelected: (n) => send('publish', {
                    'booking_id': num(m['id']),
                    'places': n,
                  }),
                  itemBuilder: (_) => [
                    for (final n in [0, 1, 2, 3])
                      PopupMenuItem(
                        value: n,
                        child: Text(
                          n == 0 ? 'Fermer l’annonce' : 'Chercher $n joueur(s)',
                        ),
                      ),
                  ],
                  child: const Icon(Icons.group_add_outlined),
                ),
              ),
            if (mine.isEmpty)
              const Text(
                'Activez Match ouvert lors de votre réservation pour trouver des partenaires.',
              ),
          ],
        ),
      ),
    );
  }
}
