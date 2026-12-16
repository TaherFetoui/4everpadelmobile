import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:forever_padel/core/services/api_client.dart';
import 'package:forever_padel/screens/mobile_onboarding_screen.dart';

GoRouter _router(AuthState auth) => GoRouter(
  initialLocation: '/bienvenue',
  routes: [
    GoRoute(
      path: '/bienvenue',
      builder: (_, _) => MobileOnboardingScreen(auth: auth),
    ),
    GoRoute(
      path: '/',
      builder: (_, _) => const Scaffold(body: Text('HOME_ROUTE')),
    ),
    GoRoute(
      path: '/inscription',
      builder: (_, _) => const Scaffold(body: Text('REGISTER_ROUTE')),
    ),
    GoRoute(
      path: '/connexion',
      builder: (_, _) => const Scaffold(body: Text('LOGIN_ROUTE')),
    ),
  ],
);

void main() {
  test(
    'skipping lasts only for this session and profile draft persists',
    () async {
      SharedPreferences.setMockInitialValues({});
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final firstLaunch = AuthState();
      await firstLaunch.init();
      expect(firstLaunch.shouldShowMobileOnboarding, isTrue);

      await firstLaunch.skipMobileOnboardingForSession();
      expect(firstLaunch.shouldShowMobileOnboarding, isFalse);

      final laterLaunch = AuthState();
      await laterLaunch.init();
      expect(laterLaunch.shouldShowMobileOnboarding, isTrue);

      await laterLaunch.saveMobileOnboardingDraftAndSkipForSession({
        'player_age_range': '25_34',
        'player_skill_level': 'intermediate',
        'player_play_frequency': '2_3_week',
      });
      final completedProfileLaunch = AuthState();
      await completedProfileLaunch.init();
      expect(completedProfileLaunch.shouldShowMobileOnboarding, isFalse);
    },
  );

  testWidgets('skip hides onboarding for the current session and opens home', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final auth = AuthState();
    final router = _router(auth);
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.text('Bienvenue chez'), findsOneWidget);

    await tester.tap(find.text('Passer'));
    await tester.pumpAndSettle();

    expect(find.text('HOME_ROUTE'), findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('mobile_onboarding_complete'), isNull);
    expect(preferences.getString('mobile_onboarding_profile_draft'), isNull);
  });

  testWidgets('profile steps save answers before account registration', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final auth = AuthState();
    final router = _router(auth);
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    await tester.tap(find.text('C’est parti'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('25–34 ans'));
    await tester.pump();
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();
    expect(find.text('Ton niveau de jeu ?'), findsOneWidget);
    await tester.tap(find.text('Intermédiaire'));
    await tester.pump();
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2 à 3 fois par semaine'));
    await tester.pump();
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Creer mon compte'));
    await tester.pumpAndSettle();

    expect(find.text('REGISTER_ROUTE'), findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('mobile_onboarding_complete'), isNull);
    expect(
      jsonDecode(preferences.getString('mobile_onboarding_profile_draft')!),
      {
        'player_age_range': '25_34',
        'player_skill_level': 'intermediate',
        'player_play_frequency': '2_3_week',
      },
    );
  });
}
