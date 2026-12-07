import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/api_client.dart';
import '../../widgets/portal_shell.dart';
import 'dashboard_overview.dart';
import 'admin_dashboard_screen.dart';

/// Operational overview and embedded reservation calendar.
class AdminClubDashboardScreen extends StatelessWidget {
  final AuthState auth;
  const AdminClubDashboardScreen({super.key, required this.auth});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AdminShell(auth: auth, activeRoute: '/admin', title: 'Tableau de bord',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12, runSpacing: 8, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Tableau de bord', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            Text('Suivi des activités et des encaissements du club', style: theme.textTheme.bodySmall),
          ]),
          if(auth.can('reservations')) OutlinedButton.icon(onPressed: () => context.go('/admin/reservations'),
            icon: const Icon(Icons.calendar_month_outlined), label: const Text('Voir les réservations')),
        ]),
        const SizedBox(height: 20),
        LayoutBuilder(builder:(context,box){
          final calendar=AdminDashboardScreen(auth:auth,embedded:true,activeRoute:'/admin');
          final overview=DashboardOverview(auth:auth);
          if(!auth.can('reservations')) return overview;
          if(box.maxWidth>=1250)return Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(flex:3,child:calendar),const SizedBox(width:12),Expanded(child:overview)]);
          return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[calendar,const SizedBox(height:16),overview]);
        }),
      ]));
  }
}
