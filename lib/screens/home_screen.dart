import '../core/config/api_config.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/services/api_client.dart';
import '../core/services/booking_cancellation.dart';
import '../core/theme/app_theme.dart';
import '../widgets/portal_shell.dart';
import '../widgets/pro_footer.dart';
import '../widgets/home_club_life.dart';

class HomeScreen extends StatefulWidget {
  final AuthState auth;
  const HomeScreen({super.key, required this.auth});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  late final AnimationController _floatCtrl;
  late final AnimationController _orbitCtrl;
  late final AnimationController _tickerCtrl;
  late final AnimationController _ballCtrl;
  final ScrollController _galleryCtrl = ScrollController();
  final ScrollController _packsCtrl = ScrollController();
  Timer? _autoScrollTimer;
  bool _galleryUserInteracting = false;
  bool _packsUserInteracting = false;

  List<dynamic> _offers = [];
  bool _offersLoading = true;
  String? _offersError;
  List<Map<String, dynamic>> _upcomingBookings = [];
  bool _bookingsLoading = false;
  String? _bookingsError;
  int? _cancellingBookingId;

  Future<void> _loadUpcomingBookings() async {
    if (!widget.auth.isLoggedIn) return;
    setState(() {
      _bookingsLoading = true;
      _bookingsError = null;
    });
    try {
      final response = await ApiClient.get(
        'bookings.php?action=mine',
        token: widget.auth.token,
      );
      final rawBookings = response['bookings'];
      if (rawBookings is! List) {
        throw const FormatException(
          'Réservations reçues dans un format invalide.',
        );
      }
      final bookings = <Map<String, dynamic>>[];
      for (final item in rawBookings) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException(
            'Réservation reçue dans un format invalide.',
          );
        }
        if (isUpcomingOwnedBooking(item)) {
          final bookingId = int.tryParse('${item['id']}');
          if (bookingId == null || bookingId <= 0) {
            throw const FormatException(
              'Identifiant de réservation reçu dans un format invalide.',
            );
          }
          bookings.add(item);
        }
      }
      bookings.sort(
        (a, b) =>
            DateTime.parse('${a['starts_at']}')
                .compareTo(DateTime.parse('${b['starts_at']}')),
      );
      if (mounted) {
        setState(() {
          _upcomingBookings = bookings;
          _bookingsLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _bookingsError = e.toString();
          _bookingsLoading = false;
        });
      }
    }
  }

  Future<void> _cancelUpcomingBooking(Map<String, dynamic> booking) async {
    final bookingId = int.tryParse('${booking['id']}');
    if (bookingId == null || bookingId <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Identifiant de réservation invalide.')),
      );
      return;
    }
    final courtName = '${booking['court_name'] ?? 'terrain'}';
    final startsAt = _formatBookingStart('${booking['starts_at']}');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.dark,
        title: Text(
          'ANNULER LA RÉSERVATION ?',
          style: AppTheme.displayFont(size: 26),
        ),
        content: Text(
          'Confirmez l’annulation de $courtName le $startsAt. Tout jeton utilisé sera restitué.',
          style: AppTheme.bodyFont(color: AppColors.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Garder'),
          ),
          PadelButton(
            label: 'Oui, annuler',
            danger: true,
            small: true,
            onPressed: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _cancellingBookingId = bookingId);
    try {
      final response = await ApiClient.post('bookings.php?action=cancel', {
        'booking_id': bookingId,
      }, token: widget.auth.token);
      await widget.auth.refreshMe();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            response['restored_token'] == true
                ? 'Réservation annulée. Votre jeton a été restitué.'
                : 'Réservation annulée.',
          ),
        ),
      );
      await _loadUpcomingBookings();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _cancellingBookingId = null);
    }
  }

  String _formatBookingStart(String value) {
    final startsAt = DateTime.tryParse(value);
    if (startsAt == null) return value;
    final day = startsAt.day.toString().padLeft(2, '0');
    final month = startsAt.month.toString().padLeft(2, '0');
    final hour = startsAt.hour.toString().padLeft(2, '0');
    final minute = startsAt.minute.toString().padLeft(2, '0');
    return '$day/$month à $hour:$minute';
  }

  Widget _buildUpcomingReservations() {
    if (!widget.auth.isLoggedIn ||
        (!_bookingsLoading &&
            _bookingsError == null &&
            _upcomingBookings.isEmpty)) {
      return const SizedBox.shrink();
    }

    return PadelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'MES PROCHAINES RÉSERVATIONS',
            style: AppTheme.displayFont(size: 28),
          ),
          const SizedBox(height: 6),
          Text(
            'Annulation en ligne possible jusqu’à 2 heures avant le match.',
            style: AppTheme.bodyFont(size: 13, color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          if (_bookingsLoading)
            Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(color: AppColors.gold),
              ),
            )
          else if (_bookingsError != null)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Text(
                  _bookingsError!,
                  style: AppTheme.bodyFont(color: AppColors.red),
                ),
                TextButton(
                  onPressed: _loadUpcomingBookings,
                  child: const Text('Réessayer'),
                ),
              ],
            )
          else ...[
            for (final booking in _upcomingBookings.take(3)) ...[
              if (booking != _upcomingBookings.first)
                Divider(color: AppColors.line),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${booking['court_name'] ?? 'Terrain'}',
                          style: AppTheme.displayFont(
                            size: 20,
                            color: AppColors.gold,
                          ),
                        ),
                        Text(
                          _formatBookingStart('${booking['starts_at']}'),
                          style: AppTheme.bodyFont(
                            size: 13,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (canCancelBooking(booking))
                    PadelButton(
                      label: 'Annuler',
                      danger: true,
                      small: true,
                      loading:
                          _cancellingBookingId != null &&
                          _cancellingBookingId ==
                              int.tryParse('${booking['id']}'),
                      onPressed: _cancellingBookingId == null
                          ? () => _cancelUpcomingBooking(booking)
                          : null,
                    )
                  else
                    Text(
                      'Annulation fermée',
                      style: AppTheme.bodyFont(
                        size: 12,
                        color: AppColors.muted,
                      ),
                    ),
                ],
              ),
            ],
            if (_upcomingBookings.length > 3) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => context.go('/compte'),
                  child: const Text('Voir toutes mes réservations'),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Future<void> _loadOffers() async {
    setState(() {
      _offersLoading = true;
      _offersError = null;
    });
    try {
      final res = await ApiClient.get('offers.php');
      if (mounted)
        setState(() {
          _offers = List<dynamic>.from(res['offers']);
          _offersLoading = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _offersLoading = false;
          _offersError = 'Offres indisponibles. Réessayez.';
        });
    }
  }

  String _offerPrice(dynamic value) {
    final n = double.tryParse('$value') ?? 0;
    return n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(3);
  }

  @override
  void initState() {
    super.initState();
    _loadOffers();
    if (widget.auth.isLoggedIn) _loadUpcomingBookings();
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
    _orbitCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 22),
    )..repeat();
    _tickerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();
    _ballCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..repeat();

    // Auto-scroll without excessive rebuild work (20 ticks/s instead of 33).
    _autoScrollTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      _advanceScroll(_galleryCtrl, _galleryUserInteracting, step: 1.5);
      _advanceScroll(_packsCtrl, _packsUserInteracting, step: 1.33);
    });
  }

  void _advanceScroll(
    ScrollController ctrl,
    bool isInteracting, {
    required double step,
  }) {
    if (isInteracting || !ctrl.hasClients) return;
    try {
      final pos = ctrl.position;
      final max = pos.maxScrollExtent;
      if (max <= 0) return;

      final half = max / 2;
      double next = pos.pixels + step;
      // Seamless infinite loop when passing the middle duplicated point
      if (next >= half) {
        next = next - half;
      }
      ctrl.jumpTo(next);
    } catch (_) {
      // Ignore layout recomputations
    }
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _floatCtrl.dispose();
    _orbitCtrl.dispose();
    _tickerCtrl.dispose();
    _ballCtrl.dispose();
    _galleryCtrl.dispose();
    _packsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final w = MediaQuery.of(context).size.width;
    final isWide = w >= 900;

    return PortalShell(
      auth: widget.auth,
      activeRoute: '/',
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1280),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? 32 : 16,
              vertical: isWide ? 24 : 16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeroCard(context, isWide, w),
                const SizedBox(height: 18),
                _buildQuickActions(context, isWide),
                if (widget.auth.isLoggedIn &&
                    (_bookingsLoading ||
                        _bookingsError != null ||
                        _upcomingBookings.isNotEmpty)) ...[
                  const SizedBox(height: 18),
                  _buildUpcomingReservations(),
                ],
                const SizedBox(height: 24),
                _buildTicker(),
                const SizedBox(height: 32),
                const HomeClubLife(),
                const SizedBox(height: 32),
                _buildPacksSection(context, isWide, w),
                const SizedBox(height: 32),
                _buildPlaybookCard(context, isWide),
                const SizedBox(height: 32),
                _buildClubAndGallery(context, isWide),
                const SizedBox(height: 32),
                _buildManifestoCard(context),
                const SizedBox(height: 32),
                _buildVisitAndFaq(context, isWide),
                const SizedBox(height: 30),
                const ProFooter(),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCard(BuildContext context, bool isWide, double w) {
    final userName = widget.auth.user?['full_name']?.toString();
    final titleSize = w >= 1100
        ? 86.0
        : isWide
        ? 68.0
        : w < 360
        ? 44.0
        : 48.0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Container(
        height: isWide ? 440 : null,
        constraints: isWide ? null : const BoxConstraints(minHeight: 380),
        width: double.infinity,
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Stack(
          fit: isWide ? StackFit.expand : StackFit.loose,
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/1.jpeg',
                fit: BoxFit.cover,
                alignment: Alignment.center,
              ),
            ),
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      AppColors.ink.withValues(alpha: 0.95),
                      AppColors.ink.withValues(alpha: 0.65),
                      AppColors.ink.withValues(alpha: 0.30),
                    ],
                  ),
                ),
              ),
            ),
            if (isWide)
              Positioned(
                right: 48,
                top: 55,
                child: SizedBox(
                  width: 300,
                  height: 300,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      RotationTransition(
                        turns: _orbitCtrl,
                        child: Container(
                          width: 280,
                          height: 280,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.gold.withValues(alpha: 0.45),
                            ),
                          ),
                        ),
                      ),
                      AnimatedBuilder(
                        animation: _floatCtrl,
                        builder: (_, child) => Transform.translate(
                          offset: Offset(
                            0,
                            -10 * math.sin(_floatCtrl.value * math.pi),
                          ),
                          child: child,
                        ),
                        child: Image.asset(
                          'assets/images/logo.png',
                          width: 210,
                          fit: BoxFit.contain,
                        ),
                      ),
                      Positioned(
                        top: 8,
                        child: Transform.rotate(
                          angle: 0.1,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            color: AppColors.gold,
                            child: Text(
                              '4EVER ENERGY',
                              style: AppTheme.bodyFont(
                                size: 10,
                                color: AppColors.onAccent,
                                weight: FontWeight.w900,
                                letterSpacing: 1.8,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.all(
                isWide
                    ? 42
                    : w < 360
                    ? 16
                    : 20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: isWide ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  PadelEyebrow(
                    userName != null
                        ? 'Bienvenue, $userName'
                        : 'Sfax, Tunisie — Padel culture',
                  ),
                  SizedBox(height: isWide ? 14 : 10),
                  RichText(
                    text: TextSpan(
                      style: AppTheme.displayFont(
                        size: titleSize,
                        height: 0.84,
                        letterSpacing: -1.5,
                      ),
                      children: [
                        const TextSpan(text: 'PLAY '),
                        TextSpan(
                          text: '4EVER.',
                          style: AppTheme.displayFont(
                            size: titleSize,
                            color: AppColors.gold,
                            height: 0.84,
                            letterSpacing: -1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: isWide ? 14 : 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Text(
                      'Plus qu\'un terrain. Une passion, une énergie, une communauté. Réservez votre match de 1h30 en un clic.',
                      style: AppTheme.bodyFont(
                        size: isWide
                            ? 14.5
                            : w < 360
                            ? 13.5
                            : 14,
                        color: AppColors.adaptive(
                          const Color(0xFFD3DDD0),
                          const Color(0xFF42546B),
                        ),
                        height: isWide ? 1.6 : 1.5,
                      ),
                    ),
                  ),
                  SizedBox(height: isWide ? 22 : 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    children: [
                      PadelButton(
                        label: isWide ? 'Réserver un terrain ↗' : 'Réserver ↗',
                        small: !isWide,
                        onPressed: () => context.go('/reserver'),
                      ),
                      PadelButton(
                        label: isWide ? 'Boutique du club' : 'Boutique',
                        small: !isWide,
                        secondary: true,
                        onPressed: () => context.go('/boutique'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActions(BuildContext context, bool isWide) {
    final actions = [
      (
        'Réserver',
        'Créneaux 1h30',
        Icons.sports_tennis,
        () => context.go('/reserver'),
      ),
      (
        'Pro Shop',
        'Raquettes & balles',
        Icons.shopping_bag_outlined,
        () => context.go('/boutique'),
      ),
      (
        'Mes Matchs',
        widget.auth.isLoggedIn ? '${widget.auth.tokens} jetons' : 'Mon espace',
        Icons.calendar_month_outlined,
        () => context.go('/compte'),
      ),
      (
        'WhatsApp',
        '+216 26 073 118',
        Icons.chat_outlined,
        () => launchUrl(
          Uri.parse('https://wa.me/21626073118'),
          mode: LaunchMode.externalApplication,
        ),
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: actions.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: isWide ? 4 : 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        mainAxisExtent: 82,
      ),
      itemBuilder: (_, i) {
        final a = actions[i];
        return InkWell(
          onTap: a.$4,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.surface2, AppColors.cardDark],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(a.$3, color: AppColors.gold, size: 22),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        (!isWide && a.$1 == 'Mes Matchs' ? 'Matchs' : a.$1)
                            .toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.displayFont(size: isWide ? 20 : 15),
                      ),
                      Text(
                        a.$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.bodyFont(
                          size: 11.5,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTicker() {
    const phrase = 'PLAY HARD  ✳  PLAY TOGETHER  ✳  PLAY 4EVER  ✳  ';
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        color: AppColors.gold,
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          child: AnimatedBuilder(
            animation: _tickerCtrl,
            builder: (_, _) => FractionalTranslation(
              translation: Offset(-_tickerCtrl.value * 0.5, 0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(
                  6,
                  (_) => Text(
                    phrase,
                    style: AppTheme.displayFont(
                      size: 22,
                      color: AppColors.onAccent,
                      letterSpacing: 2,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPacksSection(BuildContext context, bool isWide, double w) {
    final packs = _offers.where((p) => p['kind'] == 'pack');
    final subscriptions = _offers.where((p) => p['kind'] == 'subscription');
    Widget buildPackCard(
      ({
        String tag,
        String title,
        String price,
        String bonus,
        String f1,
        String f2,
        bool featured,
        String image,
      })
      p,
    ) {
      return Container(
        width: isWide ? null : 270,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: p.featured
                ? [
                    AppColors.adaptive(
                      const Color(0xFF123B78),
                      const Color(0xFFEAF2FF),
                    ),
                    AppColors.dark,
                  ]
                : [AppColors.surface2, AppColors.cardDark],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: p.featured ? AppColors.gold : AppColors.line,
            width: p.featured ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    p.tag,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.displayFont(
                      size: 13,
                      color: AppColors.gold,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                if (p.featured) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.gold,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'POPULAIRE',
                      style: AppTheme.bodyFont(
                        size: 9.5,
                        color: AppColors.onAccent,
                        weight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            if (p.image.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  ApiConfig.assetUrl(p.image),
                  height: 100,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
              const SizedBox(height: 8),
            ],
            Text(p.title.toUpperCase(), style: AppTheme.displayFont(size: 26)),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  p.price,
                  style: AppTheme.displayFont(size: 40, color: AppColors.gold),
                ),
                const SizedBox(width: 6),
                Text(
                  'DT',
                  style: AppTheme.bodyFont(
                    size: 15,
                    color: AppColors.muted,
                    weight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (p.bonus.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: AppColors.gold.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  '🎁 ${p.bonus}',
                  style: AppTheme.bodyFont(
                    size: 11.5,
                    color: AppColors.gold,
                    weight: FontWeight.w800,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            if (p.f1.isNotEmpty)
              Text(
                '✓ ${p.f1}',
                style: AppTheme.bodyFont(size: 12.5, color: AppColors.muted),
              ),
            const SizedBox(height: 4),
            if (p.f2.isNotEmpty)
              Text(
                '✓ ${p.f2}',
                style: AppTheme.bodyFont(size: 12.5, color: AppColors.muted),
              ),
            if (!isWide) const Spacer(),
            const Divider(height: 14),
            Text(
              '📍 Accueil du club',
              style: AppTheme.bodyFont(size: 11.5, color: AppColors.muted),
            ),
          ],
        ),
      );
    }

    final mapped = packs
        .map(
          (p) => (
            tag: '${p['tag']}',
            title: '${p['title']}',
            price: _offerPrice(p['price_tnd']),
            bonus: '${p['bonus']}',
            f1: '${p['feature1']}',
            f2: '${p['feature2']}',
            featured: '${p['featured']}' == '1',
            image: '${p['image_path'] ?? ""}',
          ),
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PadelEyebrow('Offres & Avantages Membres'),
        const SizedBox(height: 10),
        Text(
          'PACKS DE JETONS & ABONNEMENTS.',
          style: AppTheme.displayFont(size: isWide ? 48 : 36),
        ),
        const SizedBox(height: 16),
        if (_offersLoading)
          const CircularProgressIndicator()
        else if (_offersError != null)
          TextButton(onPressed: _loadOffers, child: Text(_offersError!))
        else if (_offers.isEmpty)
          const Text('Aucune offre disponible actuellement.')
        else if (mapped.isEmpty)
          const SizedBox.shrink()
        else if (isWide)
          LayoutBuilder(
            builder: (context, box) {
              final cols = box.maxWidth >= 1060 ? 4 : 2;
              const spacing = 14.0;
              final cardWidth = (box.maxWidth - (cols - 1) * spacing) / cols;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final item in mapped)
                    SizedBox(width: cardWidth, child: buildPackCard(item)),
                ],
              );
            },
          )
        else
          SizedBox(
            height: 485,
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification is ScrollStartNotification) {
                  _packsUserInteracting = true;
                } else if (notification is ScrollEndNotification) {
                  _packsUserInteracting = false;
                }
                return false;
              },
              child: ListView.separated(
                controller: _packsCtrl,
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: mapped.length * 3,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) => buildPackCard(mapped[i % mapped.length]),
              ),
            ),
          ),
        const SizedBox(height: 16),
        for (final offer in subscriptions)
          PadelCard(
            borderColor: AppColors.green.withValues(alpha: 0.6),
            padding: const EdgeInsets.all(20),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 12,
              children: [
                if ('${offer['image_path'] ?? ''}'.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      ApiConfig.assetUrl('${offer['image_path']}'),
                      width: 160,
                      height: 100,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${offer['title']}',
                      style: AppTheme.displayFont(size: 26),
                    ),
                    const SizedBox(height: 4),
                    if ('${offer['feature1']}'.isNotEmpty)
                      Text(
                        '⚡ ${offer['feature1']}',
                        style: AppTheme.bodyFont(
                          size: 13,
                          color: AppColors.adaptive(
                            const Color(0xFF9DFF82),
                            const Color(0xFF18784A),
                          ),
                        ),
                      ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      _offerPrice(offer['price_tnd']),
                      style: AppTheme.displayFont(
                        size: 40,
                        color: AppColors.gold,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'DT / MOIS',
                      style: AppTheme.bodyFont(
                        size: 14,
                        color: AppColors.muted,
                        weight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildPlaybookCard(BuildContext context, bool isWide) {
    final courtVisual = Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.001)
        ..rotateX(0.22)
        ..rotateZ(-0.08),
      child: AspectRatio(
        aspectRatio: 1.35,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.courtGreen1, AppColors.courtGreen2],
            ),
            border: Border.all(color: AppColors.gold, width: 2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: LayoutBuilder(
            builder: (_, c) {
              final cw = c.maxWidth;
              final ch = c.maxHeight;
              return Stack(
                children: [
                  Positioned.fill(
                    child: Container(
                      margin: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white70, width: 1.5),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    right: 10,
                    top: ch * 0.25,
                    child: Container(height: 1.5, color: Colors.white70),
                  ),
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: ch * 0.25,
                    child: Container(height: 1.5, color: Colors.white70),
                  ),
                  Positioned(
                    left: cw * 0.5,
                    top: ch * 0.25,
                    bottom: ch * 0.25,
                    child: Container(width: 1.5, color: Colors.white70),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: ch * 0.48,
                    height: 7,
                    child: Container(
                      color: Colors.white.withValues(alpha: 0.4),
                    ),
                  ),
                  _playerDot(cw * 0.25, ch * 0.13),
                  _playerDot(cw * 0.72, ch * 0.13),
                  _playerDot(cw * 0.25, ch * 0.80),
                  _playerDot(cw * 0.72, ch * 0.80),
                  AnimatedBuilder(
                    animation: _ballCtrl,
                    builder: (_, _) {
                      final t = _ballCtrl.value;
                      final bx =
                          cw *
                          (0.22 +
                              0.52 * (0.5 - 0.5 * math.cos(t * 2 * math.pi)));
                      final by =
                          ch *
                          (0.22 +
                              0.52 * (0.5 + 0.5 * math.sin(t * 4 * math.pi)));
                      return Positioned(
                        left: bx,
                        top: by,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: AppColors.gold,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.gold.withValues(alpha: 0.8),
                                blurRadius: 14,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    final steps = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PadelEyebrow('Comment jouer'),
        const SizedBox(height: 10),
        Text(
          'PRÊT EN 3 ÉTAPES.',
          style: AppTheme.displayFont(size: isWide ? 48 : 36),
        ),
        const SizedBox(height: 16),
        _step(
          '01',
          'CRÉEZ VOTRE COMPTE',
          'Inscription en 30 secondes pour accéder au planning en direct.',
        ),
        _step(
          '02',
          'CHOISISSEZ VOTRE TERRAIN',
          'Sélectionnez votre jour et votre créneau de 1h30 sur nos 4 terrains.',
        ),
        _step(
          '03',
          'JOUEZ 4EVER',
          'Réglez sur place ou utilisez vos jetons directement dans l\'app.',
        ),
      ],
    );

    return PadelCard(
      child: isWide
          ? Row(
              children: [
                Expanded(child: courtVisual),
                const SizedBox(width: 48),
                Expanded(child: steps),
              ],
            )
          : Column(children: [courtVisual, const SizedBox(height: 28), steps]),
    );
  }

  Widget _playerDot(double left, double top) {
    return Positioned(
      left: left,
      top: top,
      child: Container(
        width: 18,
        height: 18,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
      ),
    );
  }

  Widget _step(String no, String title, String desc) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            no,
            style: AppTheme.displayFont(size: 22, color: AppColors.gold),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTheme.displayFont(size: 22)),
                Text(
                  desc,
                  style: AppTheme.bodyFont(size: 13, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClubAndGallery(BuildContext context, bool isWide) {
    final imgs = [
      'assets/images/3.jpeg',
      'assets/images/2.jpeg',
      'assets/images/4.jpeg',
      'assets/images/5.jpeg',
    ];
    final loopImgs = [...imgs, ...imgs];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PadelEyebrow('Le Club · Sfax'),
        const SizedBox(height: 10),
        Text(
          '04 TERRAINS PANORAMIQUES.',
          style: AppTheme.displayFont(size: isWide ? 48 : 36),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 220,
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification is ScrollStartNotification) {
                _galleryUserInteracting = true;
              } else if (notification is ScrollEndNotification) {
                _galleryUserInteracting = false;
              }
              return false;
            },
            child: ListView.separated(
              controller: _galleryCtrl,
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: loopImgs.length * 2,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, i) {
                final origIdx = i % imgs.length;
                return ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    width: isWide ? 310 : 260,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          loopImgs[i % loopImgs.length],
                          fit: BoxFit.cover,
                        ),
                        Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [Color(0xBB020B1E), Colors.transparent],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 16,
                          bottom: 14,
                          child: Text(
                            origIdx == 0 ? '04 / EVER' : '4EVER PADEL',
                            style: AppTheme.displayFont(
                              size: 20,
                              color: const Color(0xFFF1BD05),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildManifestoCard(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 44),
      decoration: BoxDecoration(
        color: AppColors.gold,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Text(
            'THE GAME NEVER ENDS',
            style: AppTheme.bodyFont(
              size: 11,
              color: AppColors.adaptive(
                const Color(0xFF243D70),
                const Color(0xFFFFFFFF),
              ),
              weight: FontWeight.w800,
              letterSpacing: 2.5,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'JOIN THE GAME.',
            textAlign: TextAlign.center,
            style: AppTheme.displayFont(size: 56, color: AppColors.onAccent),
          ),
          const SizedBox(height: 18),
          ElevatedButton(
            onPressed: () => context.go('/reserver'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.dark,
              foregroundColor: AppColors.white,
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              'RÉSERVER MAINTENANT ↗',
              style: AppTheme.bodyFont(
                size: 13,
                color: AppColors.white,
                weight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVisitAndFaq(BuildContext context, bool isWide) {
    final faqs = [
      (
        'Quelle est la durée d\'une réservation ?',
        'Chaque match dure exactement 1h30 (90 minutes) sur l\'un de nos 4 terrains panoramiques.',
      ),
      (
        'Comment fonctionnent les packs de jetons ?',
        'Les offres affichées ci-dessus sont disponibles à l\'accueil du club.',
      ),
      (
        'Puis-je annuler ma réservation ?',
        'Oui, depuis « Mon espace » jusqu\'à 2 heures avant le début du match.',
      ),
    ];

    return PadelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'QUESTIONS FRÉQUENTES & CONTACT',
            style: AppTheme.displayFont(size: 30),
          ),
          const SizedBox(height: 12),
          ...faqs.map(
            (f) => Material(
              color: Colors.transparent,
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                iconColor: AppColors.gold,
                collapsedIconColor: AppColors.gold,
                title: Text(
                  f.$1.toUpperCase(),
                  style: AppTheme.displayFont(size: 20),
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        f.$2,
                        style: AppTheme.bodyFont(
                          size: 13.5,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 28),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              PadelButton(
                label: 'Instagram @4everpadel ↗',
                small: true,
                secondary: true,
                onPressed: () => launchUrl(
                  Uri.parse('https://www.instagram.com/4everpadel/'),
                  mode: LaunchMode.externalApplication,
                ),
              ),
              PadelButton(
                label: 'WhatsApp +216 26 073 118 ↗',
                small: true,
                onPressed: () => launchUrl(
                  Uri.parse('https://wa.me/21626073118'),
                  mode: LaunchMode.externalApplication,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
