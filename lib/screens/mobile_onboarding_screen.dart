import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/services/api_client.dart';
import '../core/theme/app_theme.dart';

class MobileOnboardingScreen extends StatefulWidget {
  final AuthState auth;

  const MobileOnboardingScreen({super.key, required this.auth});

  @override
  State<MobileOnboardingScreen> createState() => _MobileOnboardingScreenState();
}

class _MobileOnboardingScreenState extends State<MobileOnboardingScreen>
    with SingleTickerProviderStateMixin {
  static const _ageRanges = [
    ('under_18', 'Moins de 18 ans'),
    ('18_24', '18–24 ans'),
    ('25_34', '25–34 ans'),
    ('35_44', '35–44 ans'),
    ('45_54', '45–54 ans'),
    ('55_plus', '55 ans et plus'),
  ];
  static const _skillLevels = [
    ('beginner', 'Débutant(e)'),
    ('intermediate', 'Intermédiaire'),
    ('advanced', 'Avancé(e)'),
    ('competitive', 'Compétition'),
  ];
  static const _playFrequencies = [
    ('occasional', 'De temps en temps'),
    ('once_week', 'Environ une fois par semaine'),
    ('2_3_week', '2 à 3 fois par semaine'),
    ('4_plus_week', '4 fois ou plus par semaine'),
  ];

  late final AnimationController _logoController;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  int _step = 0;
  String? _ageRange;
  String? _skillLevel;
  String? _playFrequency;

  @override
  void initState() {
    super.initState();
    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _logoScale = Tween<double>(begin: 0.72, end: 1).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.easeOutBack),
    );
    _logoFade = CurvedAnimation(
      parent: _logoController,
      curve: Curves.easeOutCubic,
    );
    _logoController.forward();
  }

  @override
  void dispose() {
    _logoController.dispose();
    super.dispose();
  }

  bool get _canContinue => switch (_step) {
    0 => true,
    1 => _ageRange != null,
    2 => _skillLevel != null,
    3 => _playFrequency != null,
    _ => false,
  };

  Future<void> _skip() async {
    await widget.auth.skipMobileOnboardingForSession();
    if (mounted) context.go('/');
  }

  void _continue() {
    if (!_canContinue) return;
    setState(() => _step++);
  }

  Future<void> _openAuth(String path) async {
    final profile = {
      'player_age_range': _ageRange!,
      'player_skill_level': _skillLevel!,
      'player_play_frequency': _playFrequency!,
    };
    if (widget.auth.isLoggedIn) {
      try {
        await widget.auth.updatePlayerProfile(profile);
        await widget.auth.clearPendingMobileOnboardingProfile();
        if (mounted) context.go('/');
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$e')),
          );
        }
      }
      return;
    }
    await widget.auth.saveMobileOnboardingDraftAndSkipForSession(profile);
    if (!mounted) return;
    context.go(Uri(path: path, queryParameters: {'redirect': '/'}).toString());
  }

  Widget _option(
    List<(String, String)> options,
    String? selected,
    ValueChanged<String> onSelected,
  ) => Column(
    children: [
      for (final (value, label) in options)
        Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            decoration: BoxDecoration(
              color: selected == value
                  ? const Color(0x24F1BD05)
                  : const Color(0xFF0B2B5B),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected == value
                    ? const Color(0xFFF1BD05)
                    : const Color(0xFF234B7D),
                width: selected == value ? 1.5 : 1,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onSelected(value),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: AppTheme.bodyFont(
                          color: Colors.white,
                          size: 14,
                          weight: selected == value
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                    Icon(
                      selected == value
                          ? Icons.check_circle
                          : Icons.circle_outlined,
                      size: 20,
                      color: selected == value
                          ? const Color(0xFFF1BD05)
                          : const Color(0xFF8DA8C8),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _welcome() => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      ScaleTransition(
        scale: _logoScale,
        child: FadeTransition(
          opacity: _logoFade,
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFF1BD05).withValues(alpha: 0.2),
                  blurRadius: 42,
                  spreadRadius: 4,
                ),
              ],
            ),
            child: Image.asset(
              'assets/images/logo.png',
              width: 184,
              height: 184,
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
      const SizedBox(height: 32),
      Text(
        'Bienvenue chez',
        textAlign: TextAlign.center,
        style: AppTheme.bodyFont(
          color: const Color(0xFFB7C8DC),
          size: 17,
          weight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        '4EVER PADEL',
        textAlign: TextAlign.center,
        style: AppTheme.displayFont(
          color: Colors.white,
          size: 34,
          weight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
      const SizedBox(height: 10),
      Text(
        'Ton club, tes matchs, ton rythme.',
        textAlign: TextAlign.center,
        style: AppTheme.bodyFont(color: const Color(0xFFB7C8DC), size: 15),
      ),
    ],
  );

  Widget _profileStep({
    required int number,
    required String title,
    required String subtitle,
    required Widget options,
  }) => SingleChildScrollView(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ÉTAPE $number SUR 3',
          style: AppTheme.bodyFont(
            color: const Color(0xFFF1BD05),
            size: 11,
            weight: FontWeight.w800,
            letterSpacing: 1.4,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          title,
          style: AppTheme.displayFont(
            color: Colors.white,
            size: 28,
            weight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: AppTheme.bodyFont(color: const Color(0xFFB7C8DC), size: 13),
        ),
        const SizedBox(height: 22),
        options,
      ],
    ),
  );

  Widget _accountChoice() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.sports_tennis, size: 42, color: Color(0xFFF1BD05)),
        const SizedBox(height: 18),
        Text(
          'Prêt(e) à jouer ?',
          textAlign: TextAlign.center,
          style: AppTheme.displayFont(
            color: Colors.white,
            size: 29,
            weight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Tes réponses seront associées à ton compte pour personnaliser ton expérience.',
          textAlign: TextAlign.center,
          style: AppTheme.bodyFont(color: const Color(0xFFB7C8DC), size: 14),
        ),
        const SizedBox(height: 28),
        if (widget.auth.isLoggedIn)
          PadelButton(
            label: 'Enregistrer mon profil',
            icon: Icons.check_circle_outline,
            onPressed: () => _openAuth('/'),
          )
        else ...[
          PadelButton(
            label: 'Creer mon compte',
            icon: Icons.person_add_alt_1,
            onPressed: () => _openAuth('/inscription'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _openAuth('/connexion'),
            icon: const Icon(Icons.login),
            label: const Text('J\'ai deja un compte'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFF54749C)),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ],
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () => setState(() => _step = 3),
          icon: const Icon(Icons.arrow_back, size: 17),
          label: const Text('Modifier mes réponses'),
          style: TextButton.styleFrom(foregroundColor: const Color(0xFFB7C8DC)),
        ),
      ],
    ),
  );

  Widget _content() => switch (_step) {
    0 => _welcome(),
    1 => _profileStep(
      number: 1,
      title: 'Ta tranche d’âge ?',
      subtitle: 'Choisis la catégorie qui te correspond.',
      options: _option(
        _ageRanges,
        _ageRange,
        (value) => setState(() => _ageRange = value),
      ),
    ),
    2 => _profileStep(
      number: 2,
      title: 'Ton niveau de jeu ?',
      subtitle: 'Il n’y a pas de mauvais niveau : on joue pour progresser.',
      options: _option(
        _skillLevels,
        _skillLevel,
        (value) => setState(() => _skillLevel = value),
      ),
    ),
    3 => _profileStep(
      number: 3,
      title: 'À quelle fréquence joues-tu ?',
      subtitle: 'Ça nous aide à mieux connaître ton rythme.',
      options: _option(
        _playFrequencies,
        _playFrequency,
        (value) => setState(() => _playFrequency = value),
      ),
    ),
    _ => _accountChoice(),
  };

  Widget _navigation() {
    if (_step == 4) return const SizedBox(height: 22);
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 20),
      child: Row(
        children: [
          if (_step > 0)
            IconButton(
              tooltip: 'Retour',
              onPressed: () => setState(() => _step--),
              icon: const Icon(Icons.arrow_back),
              color: Colors.white,
            )
          else
            const SizedBox(width: 48),
          Expanded(
            child: PadelButton(
              label: _step == 0 ? 'C’est parti' : 'Continuer',
              icon: Icons.arrow_forward,
              onPressed: _canContinue ? _continue : null,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF020B1E),
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF071B3D), Color(0xFF020B1E)],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 14, 4),
              child: Row(
                children: [
                  Image.asset('assets/images/logo.png', height: 36, width: 36),
                  const SizedBox(width: 9),
                  Text(
                    '4EVER PADEL',
                    style: AppTheme.bodyFont(
                      color: Colors.white,
                      size: 12,
                      weight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _skip,
                    child: Text(
                      'Passer',
                      style: AppTheme.bodyFont(
                        color: const Color(0xFFB7C8DC),
                        size: 13,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_step > 0 && _step < 4)
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 7, 22, 0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: _step / 3,
                    minHeight: 4,
                    backgroundColor: const Color(0xFF234B7D),
                    color: const Color(0xFFF1BD05),
                  ),
                ),
              ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 240),
                    switchInCurve: Curves.easeOut,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0.03, 0),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey(_step),
                      child: _content(),
                    ),
                  ),
                ),
              ),
            ),
            _navigation(),
          ],
        ),
      ),
    ),
  );
}
