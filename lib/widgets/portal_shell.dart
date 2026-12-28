import 'admin_alerts.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/services/api_client.dart';
import '../core/theme/app_theme.dart';

class PortalShell extends StatefulWidget {
  final AuthState auth;
  final String activeRoute;
  final Widget child;
  final bool showFloatingContact;

  const PortalShell({
    super.key,
    required this.auth,
    required this.activeRoute,
    required this.child,
    this.showFloatingContact = true,
  });

  @override
  State<PortalShell> createState() => _PortalShellState();
}

class _PortalShellState extends State<PortalShell> {
  bool _contactOpen = false;

  static const _tabs = [
    ('Accueil', '/', Icons.home_outlined, Icons.home),
    (
      'Réserver',
      '/reserver',
      Icons.sports_tennis_outlined,
      Icons.sports_tennis,
    ),
    ('Coachs', '/coachs', Icons.sports_outlined, Icons.sports),
    ('Tournois', '/tournois', Icons.emoji_events_outlined, Icons.emoji_events),
    ('Actualités', '/actualites', Icons.article_outlined, Icons.article),
    ('Boutique', '/boutique', Icons.shopping_bag_outlined, Icons.shopping_bag),
    ('Mon espace', '/compte', Icons.person_outline, Icons.person),
  ];

  int get _currentIndex {
    if (widget.activeRoute == '/rewards') {
      return _tabs.indexWhere((t) => t.$2 == '/compte');
    }
    final idx = _tabs.indexWhere((t) => t.$2 == widget.activeRoute);
    return idx < 0 ? 0 : idx;
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isWide = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      backgroundColor: AppColors.ink,
      bottomNavigationBar: isWide
          ? null
          : Container(
              decoration: BoxDecoration(
                color: AppColors.headerBg,
                border: Border(top: BorderSide(color: Color(0x33F1BD05))),
              ),
              child: NavigationBar(
                height: 72,
                backgroundColor: AppColors.headerBg,
                indicatorColor: AppColors.gold.withValues(alpha: 0.18),
                indicatorShape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                selectedIndex: _currentIndex,
                onDestinationSelected: (i) => context.go(_tabs[i].$2),
                labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>(
                  (states) => TextStyle(
                    color: states.contains(WidgetState.selected)
                        ? AppColors.gold
                        : AppColors.muted,
                    fontSize: 10,
                    height: 1.1,
                    letterSpacing: -0.1,
                    fontWeight: states.contains(WidgetState.selected)
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
                destinations: _tabs
                    .map(
                      (t) => NavigationDestination(
                        icon: Icon(t.$3, color: AppColors.muted, size: 22),
                        selectedIcon: Icon(
                          t.$4,
                          color: AppColors.gold,
                          size: 22,
                        ),
                        label: t.$1,
                      ),
                    )
                    .toList(),
              ),
            ),
      body: Stack(
        children: [
          Column(
            children: [
              _buildAppHeader(context, isWide),
              Expanded(child: SingleChildScrollView(child: widget.child)),
            ],
          ),
          if (widget.showFloatingContact) ...[
            if (_contactOpen)
              Positioned(
                right: 18,
                bottom: 88,
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    width: 310,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.surface2,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.45),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.65),
                          blurRadius: 36,
                          offset: const Offset(0, 16),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'PARLONS PADEL !',
                          style: AppTheme.displayFont(
                            size: 26,
                            color: AppColors.white,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Une réservation, une question ou un événement ? Écrivez-nous directement.',
                          style: AppTheme.bodyFont(
                            size: 13,
                            color: AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: PadelButton(
                            label: 'Instagram @4everpadel ↗',
                            small: true,
                            onPressed: () => launchUrl(
                              Uri.parse(
                                'https://www.instagram.com/4everpadel/',
                              ),
                              mode: LaunchMode.externalApplication,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: PadelButton(
                            label: 'WhatsApp : +216 26 073 118 ↗',
                            small: true,
                            onPressed: () => launchUrl(
                              Uri.parse('https://wa.me/21626073118'),
                              mode: LaunchMode.externalApplication,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Positioned(
              right: 18,
              bottom: 18,
              child: FloatingActionButton(
                backgroundColor: AppColors.gold,
                foregroundColor: AppColors.onAccent,
                elevation: 6,
                onPressed: () => setState(() => _contactOpen = !_contactOpen),
                child: Icon(
                  _contactOpen ? Icons.close : Icons.chat_bubble_outline,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAppHeader(BuildContext context, bool isWide) {
    final w = MediaQuery.sizeOf(context).width;
    final compactMobile = w < 420;
    final showBrandText = w >= 1180;
    return SafeArea(
      bottom: false,
      child: Container(
        height: 68,
        padding: EdgeInsets.symmetric(horizontal: isWide ? 24 : (compactMobile ? 10 : 16)),
        decoration: BoxDecoration(
          color: AppColors.headerBg,
          border: Border(bottom: BorderSide(color: Color(0x28F1BD05))),
        ),
        child: Row(
          children: [
            InkWell(
              onTap: () => context.go('/'),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/images/logo.png',
                    height: compactMobile ? 36 : 42,
                    fit: BoxFit.contain,
                  ),
                  if (showBrandText) ...[
                    const SizedBox(width: 10),
                    Text(
                      '4EVER PADEL',
                      style: AppTheme.displayFont(
                        size: 24,
                        color: AppColors.white,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (isWide) ...[
              const SizedBox(width: 12),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ..._tabs.map((t) => _navTab(context, t.$1, t.$2, t.$4)),
                        _navTab(context, 'Récompenses', '/rewards', Icons.card_giftcard),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ] else
              const Spacer(),
            if (!isWide)
              IconButton(
                tooltip: 'Récompenses',
                onPressed: () => context.go('/rewards'),
                icon: const Icon(Icons.card_giftcard_outlined),
              ),
            IconButton(
              tooltip: 'Changer le thème',
              onPressed: toggleAdminTheme,
              icon: Icon(
                adminLight.value
                    ? Icons.dark_mode_outlined
                    : Icons.light_mode_outlined,
              ),
            ),
            if (widget.auth.isAdmin)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: IconButton(
                  tooltip: 'Administration',
                  icon: Icon(
                    Icons.admin_panel_settings_outlined,
                    color: AppColors.gold,
                  ),
                  onPressed: () => context.go('/admin'),
                ),
              ),
            if (widget.auth.isLoggedIn) ...[
              AnimatedBuilder(
                animation: widget.auth,
                builder: (context, _) => InkWell(
                  onTap: () => context.go('/rewards'),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.green.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.green.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.stars_rounded, size: 15, color: AppColors.green),
                        const SizedBox(width: 5),
                        Text(
                          '${widget.auth.rewardPoints} pts',
                          style: AppTheme.bodyFont(
                            size: 12,
                            color: AppColors.green,
                            weight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: () => context.go('/compte'),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.gold.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.toll, size: 15, color: AppColors.gold),
                      const SizedBox(width: 6),
                      Text(
                        '${widget.auth.tokens} jetons',
                        style: AppTheme.bodyFont(
                          size: 12,
                          color: AppColors.gold,
                          weight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Déconnexion',
                icon: Icon(Icons.logout, color: AppColors.muted, size: 20),
                onPressed: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlertDialog(
                      backgroundColor: AppColors.dark,
                      title: Text(
                        'DÉCONNEXION',
                        style: AppTheme.displayFont(size: 24),
                      ),
                      content: Text(
                        'Voulez-vous vraiment vous déconnecter ?',
                        style: AppTheme.bodyFont(color: AppColors.muted),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Annuler'),
                        ),
                        PadelButton(
                          label: 'Se déconnecter',
                          danger: true,
                          small: true,
                          onPressed: () => Navigator.pop(context, true),
                        ),
                      ],
                    ),
                  );
                  if (confirm == true) {
                    await widget.auth.logout();
                    if (context.mounted) context.go('/');
                  }
                },
              ),
            ] else
              PadelButton(
                label: 'Connexion',
                small: true,
                onPressed: () => context.go('/connexion'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _navTab(
    BuildContext context,
    String label,
    String route,
    IconData icon,
  ) {
    final active = widget.activeRoute == route;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: TextButton.icon(
        onPressed: () => context.go(route),
        style: TextButton.styleFrom(
          backgroundColor: active
              ? AppColors.gold.withValues(alpha: 0.14)
              : Colors.transparent,
          foregroundColor: active ? AppColors.gold : AppColors.muted,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        icon: Icon(
          icon,
          size: 18,
          color: active ? AppColors.gold : AppColors.muted,
        ),
        label: Text(
          label,
          style: AppTheme.bodyFont(
            size: 13,
            color: active ? AppColors.gold : AppColors.white,
            weight: active ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class AdminShell extends StatelessWidget {
  final AuthState auth;
  final String activeRoute;
  final String title;
  final Widget child;

  const AdminShell({
    super.key,
    required this.auth,
    required this.activeRoute,
    required this.title,
    required this.child,
  });

  static final _items = [
    ('Tableau de bord', '/admin', Icons.dashboard_outlined),
    ('Réservations', '/admin/reservations', Icons.event_note_outlined),
    ('Paiements', '/admin/paiement', Icons.payments_outlined),
    ('Abonnements', '/admin/abonnements', Icons.card_membership_outlined),
    ('Clients & Jetons', '/admin/utilisateurs', Icons.people_outline),
    ('Historique des jetons', adminTokenLedgerRoute, Icons.history),
    ('Boutique', '/admin/produits', Icons.storefront_outlined),
    ('Packs & abonnements', '/admin/offres', Icons.local_offer_outlined),
    ('Finances', '/admin/finances', Icons.account_balance_wallet_outlined),
    ('Buvette', '/admin/buvette', Icons.local_cafe_outlined),
    ('Gestion des coachs', '/admin/coachs', Icons.sports_outlined),
    ('Tournois', '/admin/tournois', Icons.emoji_events_outlined),
    ('Actualités', '/admin/actualites', Icons.article_outlined),
    ('Réglages', '/admin/reglages', Icons.settings_outlined),
    ('Récompenses', '/admin/rewards', Icons.card_giftcard),
    ('Rôles & accès', '/admin/roles', Icons.admin_panel_settings_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isWide = MediaQuery.of(context).size.width >= 1040;

    return ValueListenableBuilder<bool>(
      valueListenable: adminLight,
      builder: (context, light, _) {
        return Scaffold(
          backgroundColor: light ? const Color(0xfff5f5f7) : AppColors.ink,
          appBar: isWide
              ? null
              : AppBar(
                  backgroundColor: light ? Colors.white : AppColors.headerBg,
                  title: Text(
                    title.toUpperCase(),
                    style: TextStyle(
                      fontSize: 20,
                      color: light ? Colors.black87 : AppColors.gold,
                    ),
                  ),
                ),
          drawer: isWide
              ? null
              : Drawer(
                  backgroundColor: light ? Colors.white : AppColors.dark,
                  child: _sidebarContent(context, true),
                ),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isWide)
                Container(
                  width: 260,
                  decoration: BoxDecoration(
                    color: light ? Colors.white : AppColors.cardDark,
                    border: Border(
                      right: BorderSide(
                        color: light ? Colors.black12 : AppColors.line,
                      ),
                    ),
                  ),
                  child: _sidebarContent(context, false),
                ),
              Expanded(
                child: SingleChildScrollView(
                  // Le menu reste fixe ; seule la zone centrale peut défiler.
                  physics: const ClampingScrollPhysics(),
                  padding: EdgeInsets.all(isWide ? 32 : 16),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: double.infinity),
                      child: child,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _sidebarContent(BuildContext context, bool closeOnTap) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Image.asset('assets/images/logo.png', height: 42),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'Espace Admin',
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.bodyFont(
                      size: 17,
                      weight: FontWeight.w800,
                      color: AppColors.gold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
              children: [
                ..._items
                    .where(
                      (item) => (item.$2 == '/admin/rewards'
                          ? auth.isOwner
                          : auth.canRoute(item.$2)),
                    )
                    .map((item) {
                      final active = activeRoute == item.$2;
                      final light = adminLight.value;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          clipBehavior: Clip.antiAlias,
                          child: Ink(
                            decoration: BoxDecoration(
                              color: active
                                  ? (light
                                        ? const Color(0xffe5efff)
                                        : AppColors.gold.withValues(
                                            alpha: 0.14,
                                          ))
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              border: active
                                  ? Border.all(
                                      color: AppColors.gold.withValues(
                                        alpha: 0.4,
                                      ),
                                    )
                                  : null,
                            ),
                            child: ListTile(
                              dense: true,
                              leading: Icon(
                                item.$3,
                                color: active
                                    ? (light
                                          ? const Color(0xff007aff)
                                          : AppColors.gold)
                                    : (light
                                          ? Colors.black54
                                          : AppColors.muted),
                                size: 20,
                              ),
                              title: Text(
                                item.$1,
                                style: AppTheme.bodyFont(
                                  size: 13,
                                  color: active
                                      ? (light
                                            ? const Color(0xff007aff)
                                            : AppColors.gold)
                                      : (light
                                            ? Colors.black87
                                            : AppColors.white),
                                  weight: active
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                              onTap: () {
                                if (closeOnTap) Navigator.pop(context);
                                context.go(item.$2);
                              },
                            ),
                          ),
                        ),
                      );
                    }),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Divider(height: 1),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
                  child: Text(
                    'PRÉFÉRENCES',
                    style: AppTheme.bodyFont(
                      size: 10,
                      color: AppColors.muted,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
                if (auth.can('notifications'))
                  AdminAlerts(auth: auth, sidebar: true),
                ListTile(
                  dense: true,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  leading: Icon(
                    adminLight.value
                        ? Icons.dark_mode_outlined
                        : Icons.light_mode_outlined,
                    size: 20,
                    color: AppColors.muted,
                  ),
                  title: Text(
                    adminLight.value ? 'Mode sombre' : 'Mode clair',
                    style: AppTheme.bodyFont(size: 13, weight: FontWeight.w600),
                  ),
                  onTap: toggleAdminTheme,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
            child: Text(
              '© 4EVER PADEL · FOREVER SOFTWARE',
              textAlign: TextAlign.center,
              style: AppTheme.bodyFont(size: 9, color: AppColors.muted),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!kIsWeb &&
                    defaultTargetPlatform != TargetPlatform.windows) ...[
                  PadelButton(
                    label: '← Retour à l\'app',
                    secondary: true,
                    small: true,
                    onPressed: () => context.go('/'),
                  ),
                  const SizedBox(height: 8),
                ],
                PadelButton(
                  label: 'Déconnexion',
                  danger: true,
                  small: true,
                  onPressed: () async {
                    await auth.logout();
                    if (context.mounted) {
                      context.go(
                        !kIsWeb &&
                                defaultTargetPlatform == TargetPlatform.windows
                            ? '/admin/login'
                            : '/',
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
