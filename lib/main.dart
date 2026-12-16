import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'core/router/app_router.dart';
import 'core/services/api_client.dart';
import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final auth = AuthState();
  await auth.init();
  await loadAdminTheme();
  runApp(ForeverPadelApp(auth: auth));
}

class ForeverPadelApp extends StatefulWidget {
  final AuthState auth;
  const ForeverPadelApp({super.key, required this.auth});

  @override
  State<ForeverPadelApp> createState() => _ForeverPadelAppState();
}

class _ForeverPadelAppState extends State<ForeverPadelApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = buildRouter(widget.auth);
    // Push setup must not delay the first frame. Match alerts open their listing.
    NotificationService.initialize(
      widget.auth,
      onOpenMatch: (bookingId) =>
          _router.go('/reserver?open_match_id=$bookingId'),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(valueListenable: adminLight, builder: (context, light, _) => MaterialApp.router(
      title: '4EVER PADEL — PLAY FOREVER.',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      routerConfig: _router,
    ));
  }
}
