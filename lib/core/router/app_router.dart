import '../../screens/rewards_screen.dart';
import '../../screens/news_screen.dart';
import '../../screens/tournaments_screen.dart';
import '../../screens/tournament_detail_screen.dart';
import '../../screens/tournament_live_screen.dart';
import '../../screens/tournament_my_matches_screen.dart';
import '../../screens/admin/admin_tournaments_screen.dart';
import '../../screens/admin/admin_roles_screen.dart';
import '../../screens/admin/admin_buvette_screen.dart';
import '../../screens/coaches_screen.dart';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../../screens/account_screen.dart';
import '../../screens/admin/admin_booking_payments_screen.dart';
import '../../screens/admin/admin_token_ledger_screen.dart';
import '../../screens/admin/admin_club_dashboard_screen.dart';
import '../../screens/admin/admin_reservations_screen.dart';
import '../../screens/admin/admin_login_screen.dart';
import '../../screens/admin/admin_shop_finances_settings_screen.dart';
import '../../screens/admin/admin_users_subs_screen.dart';
import '../../screens/auth_screens.dart';
import '../../screens/password_recovery_screens.dart';
import '../../screens/booking_screen.dart';
import '../../screens/home_screen.dart';
import '../../screens/mobile_onboarding_screen.dart';
import '../../screens/shop_screen.dart';
import '../services/api_client.dart';

bool get isWindowsDesktop =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

GoRouter buildRouter(AuthState auth) {
  return GoRouter(
    refreshListenable: auth,
    initialLocation: isWindowsDesktop ? '/admin' : '/',
    redirect: (context, state) {
      final path = state.uri.path;
      if (auth.initialized &&
          auth.shouldShowMobileOnboarding &&
          path != '/bienvenue') {
        return '/bienvenue';
      }
      if (auth.initialized &&
          !auth.shouldShowMobileOnboarding &&
          path == '/bienvenue') {
        return '/';
      }
      if (path == '/admin/rewards' && auth.initialized && !auth.isOwner)
        return auth.isAdmin ? auth.staffHome : '/connexion';

      if (auth.initialized &&
          auth.isLoggedIn &&
          auth.isAdmin &&
          path.startsWith('/admin') &&
          path != '/admin/login' &&
          path != '/admin/accueil' &&
          !auth.canRoute(path))
        return auth.staffHome;
      // On Windows Desktop: Dedicated Admin App
      if (isWindowsDesktop) {
        if (!auth.initialized) return null;
        if (!auth.isLoggedIn || !auth.isAdmin) {
          return (path == '/admin/login' ||
                  path == '/mot-de-passe-oublie' ||
                  path == '/reinitialiser-mot-de-passe')
              ? null
              : '/admin/login';
        }
        if (path == '/admin/login') {
          return '/admin';
        }
        if (path == '/mot-de-passe-oublie' ||
            path == '/reinitialiser-mot-de-passe')
          return null;
        if (!path.startsWith('/admin')) {
          return '/admin';
        }
        return null;
      }

      // On Mobile / Web: Client app with protected admin routes
      if (path.startsWith('/admin') &&
          path != '/admin/login' &&
          auth.initialized &&
          !auth.isAdmin) {
        return auth.isLoggedIn ? '/' : '/connexion';
      }
      return null;
    },
    routes: [
      if (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS))
        GoRoute(
          path: '/bienvenue',
          builder: (_, _) => MobileOnboardingScreen(auth: auth),
        ),
      if (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS))
        GoRoute(
          path: '/rewards',
          builder: (_, _) => RewardsScreen(auth: auth),
        ),
      if (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS))
        GoRoute(
          path: '/admin/rewards',
          builder: (_, _) => RewardsScreen(auth: auth, admin: true),
        ),
      GoRoute(
        path: '/admin/roles',
        builder: (_, _) => AdminRolesScreen(auth: auth),
      ),
      GoRoute(
        path: '/admin/accueil',
        builder: (_, _) => StaffHomeScreen(auth: auth),
      ),
      GoRoute(
        path: '/tournois',
        builder: (_, _) => TournamentsScreen(auth: auth),
      ),
      GoRoute(
        path: '/tournois/:id/live',
        builder: (_, state) => TournamentLiveScreen(
          tournamentId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
        ),
      ),
      GoRoute(
        path: '/tournois/:id',
        builder: (_, state) => TournamentDetailScreen(
          auth: auth,
          tournamentId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
        ),
      ),
      GoRoute(
        path: '/mes-matchs',
        builder: (_, _) => TournamentMyMatchesScreen(auth: auth),
      ),
      GoRoute(
        path: '/admin/tournois',
        builder: (_, _) => AdminTournamentsScreen(auth: auth),
      ),
      GoRoute(
        path: '/actualites',
        builder: (_, _) => NewsScreen(auth: auth),
      ),
      GoRoute(
        path: '/admin/actualites',
        builder: (_, _) => NewsScreen(auth: auth, admin: true),
      ),
      GoRoute(
        path: '/',
        builder: (_, _) => HomeScreen(auth: auth),
      ),
      GoRoute(
        path: '/coachs',
        builder: (_, _) => CoachesScreen(auth: auth),
      ),
      GoRoute(
        path: '/admin/buvette',
        builder: (_, _) => AdminBuvetteScreen(auth: auth),
      ),
      GoRoute(
        path: '/admin/coachs',
        builder: (_, _) => CoachesScreen(auth: auth, admin: true),
      ),
      GoRoute(
        path: '/boutique',
        builder: (_, _) => ShopScreen(auth: auth),
      ),
      GoRoute(
        path: '/reserver',
        builder: (_, state) => BookingScreen(
          auth: auth,
          initialOpenMatchId: int.tryParse(
            state.uri.queryParameters['open_match_id'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/compte',
        builder: (_, _) => AccountScreen(auth: auth),
      ),
      GoRoute(
        path: '/connexion',
        builder: (_, state) => LoginScreen(
          auth: auth,
          redirectTo: state.uri.queryParameters['redirect'],
        ),
      ),
      GoRoute(
        path: '/inscription',
        builder: (_, state) => RegisterScreen(
          auth: auth,
          redirectTo: state.uri.queryParameters['redirect'],
        ),
      ),
      GoRoute(
        path: '/mot-de-passe-oublie',
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/reinitialiser-mot-de-passe',
        builder: (_, state) => ResetPasswordScreen(
          token: state.uri.queryParameters['token'] ?? '',
        ),
      ),
      GoRoute(
        path: '/admin/login',
        builder: (_, _) => AdminLoginScreen(auth: auth),
      ),
      GoRoute(
        path: '/admin',
        builder: (_, _) => AdminClubDashboardScreen(auth: auth),
      ),
      // Legacy links no longer open a standalone creation page.
      GoRoute(
        path: '/admin/reserver',
        redirect: (_, state) => Uri(
          path: '/admin/reservations',
          queryParameters: state.uri.queryParameters,
        ).toString(),
      ),
      GoRoute(
        path: '/admin/reservations',
        builder: (_, state) {
          final uid = int.tryParse(state.uri.queryParameters['user_id'] ?? '');
          final date = DateTime.tryParse(
            state.uri.queryParameters['date'] ?? '',
          );
          return AdminReservationsScreen(
            key: ValueKey(
              'reservations-$uid-${state.uri.queryParameters['date']}',
            ),
            auth: auth,
            initialUserId: uid,
            initialDate: date,
          );
        },
      ),
      GoRoute(
        path: '/admin/paiement',
        builder: (_, state) {
          final id = int.tryParse(
            state.uri.queryParameters['booking_id'] ?? '',
          );
          return AdminPaymentsScreen(auth: auth, initialBookingId: id);
        },
      ),
      GoRoute(
        path: '/admin/abonnements',
        builder: (_, _) => AdminSubscriptionsScreen(auth: auth),
      ),
      GoRoute(
        path: '/admin/utilisateurs',
        builder: (_, _) => AdminUsersScreen(auth: auth),
      ),
      GoRoute(
        path: adminTokenLedgerRoute,
        builder: (_, _) => AdminTokenLedgerScreen(auth: auth),
      ),
      GoRoute(
        path: '/admin/produits',
        builder: (_, _) => AdminShopScreen(auth: auth),
      ),
      GoRoute(
        path: '/admin/offres',
        builder: (_, _) => AdminOffersScreen(auth: auth),
      ),
      GoRoute(
        path: '/admin/finances',
        builder: (_, _) => AdminFinancesScreen(auth: auth),
      ),
      GoRoute(
        path: '/admin/reglages',
        builder: (_, _) => AdminSettingsScreen(auth: auth),
      ),
    ],
  );
}
