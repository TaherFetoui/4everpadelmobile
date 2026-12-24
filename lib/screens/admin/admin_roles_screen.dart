import 'package:flutter/material.dart';

import '../../core/services/api_client.dart';
import '../../widgets/portal_shell.dart';

const permissionLabels = <String, String>{
  'dashboard': 'Vue financière et indicateurs',
  'reservations': 'Réservations et fermetures',
  'payments': 'Paiements des joueurs',
  'clients': 'Jetons et crédits clients',
  'subscriptions': 'Abonnements',
  'shop': 'Boutique',
  'offers': 'Packs et offres',
  'finances': 'Finances',
  'buvette': 'Buvette et stock',
  'coaches': 'Coachs et entraînements',
  'news': 'Actualités',
  'tournaments': 'Tournois',
  'settings': 'Réglages et horaires',
  'notifications': 'Notifications',
};

class StaffHomeScreen extends StatelessWidget {
  final AuthState auth;
  const StaffHomeScreen({super.key, required this.auth});
  @override
  Widget build(BuildContext context) => AdminShell(
    auth: auth,
    activeRoute: '/admin/accueil',
    title: 'Espace équipe',
    child: const Text(
      'Bienvenue. Vos modules autorisés sont disponibles dans le menu.',
    ),
  );
}

class AdminRolesScreen extends StatefulWidget {
  final AuthState auth;
  const AdminRolesScreen({super.key, required this.auth});
  @override
  State<AdminRolesScreen> createState() => _AdminRolesScreenState();
}

class _AdminRolesScreenState extends State<AdminRolesScreen> {
  List<dynamic> roles = [], users = [];
  final search = TextEditingController();
  bool loading = true, busy = false;
  String? error;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final g = ++generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final r = await ApiClient.get(
        'roles.php?q=${Uri.encodeComponent(search.text.trim())}',
        token: widget.auth.token,
      );
      if (mounted && g == generation)
        setState(() {
          roles = List<dynamic>.from(r['roles']);
          users = List<dynamic>.from(r['users']);
        });
    } catch (e) {
      if (mounted && g == generation) setState(() => error = '$e');
    } finally {
      if (mounted && g == generation) setState(() => loading = false);
    }
  }

  Future<void> mutate(Map<String, dynamic> data) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await ApiClient.post('roles.php', data, token: widget.auth.token);
      if (mounted) {
        await load();
        if (mounted)
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Droits mis à jour.')));
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> editRole([dynamic role]) async {
    String name = '${role?['name'] ?? ''}';
    final selected = Set<String>.from(role?['permissions'] ?? const <String>[]);
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text(role == null ? 'Nouveau rôle' : 'Modifier le rôle'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    initialValue: name,
                    onChanged: (v) => update(() => name = v),
                    decoration: const InputDecoration(labelText: 'Nom du rôle'),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Modules autorisés — accès en lecture et modification selon le module.',
                  ),
                  for (final e in permissionLabels.entries)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(e.value),
                      value: selected.contains(e.key),
                      onChanged: (v) => update(() {
                        if (v == true) {
                          selected.add(e.key);
                        } else {
                          selected.remove(e.key);
                        }
                      }),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: name.trim().isEmpty
                  ? null
                  : () => Navigator.pop(ctx, {
                      'action': 'save',
                      'id': role?['id'] ?? 0,
                      'name': name.trim(),
                      'permissions': selected.toList(),
                    }),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    if (result != null && mounted) await mutate(result);
  }

  Future<void> assign(dynamic user) async {
    String roleId = '${user['role_id'] ?? 0}';
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text('Accès : ${user['full_name']}'),
          content: SizedBox(
            width: 420,
            child: DropdownButtonFormField<String>(
              initialValue: roleId,
              isExpanded: true,
              items: [
                const DropdownMenuItem(
                  value: '0',
                  child: Text('Client — aucun accès staff'),
                ),
                for (final r in roles)
                  DropdownMenuItem(
                    value: '${r['id']}',
                    child: Text(
                      '${r['name']}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => update(() => roleId = v ?? '0'),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, roleId),
              child: const Text('Attribuer'),
            ),
          ],
        ),
      ),
    );
    if (result != null && mounted)
      await mutate({
        'action': 'assign',
        'user_id': user['id'],
        'role_id': int.parse(result),
      });
  }

  Future<void> deleteRole(dynamic role) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Supprimer ${role['name']} ?'),
        content: const Text(
          'Les comptes associés perdront immédiatement leurs droits staff.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (yes == true && mounted)
      await mutate({'action': 'delete', 'id': role['id']});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AdminShell(
      auth: widget.auth,
      activeRoute: '/admin/roles',
      title: 'Rôles & accès',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Rôles & accès',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Text('Gérez les autorisations de votre équipe.'),
                ],
              ),
              FilledButton.icon(
                onPressed: busy || loading ? null : () => editRole(),
                icon: const Icon(Icons.add),
                label: const Text('Nouveau rôle'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (loading || busy)
            const LinearProgressIndicator()
          else
            const SizedBox.shrink(),
          if (error != null)
            Text(error!, style: TextStyle(color: theme.colorScheme.error))
          else
            const SizedBox.shrink(),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final r in roles)
                SizedBox(
                  width: 300,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.badge_outlined,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${r['name']}',
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Modifier',
                                onPressed: busy ? null : () => editRole(r),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                              IconButton(
                                tooltip: 'Supprimer',
                                onPressed: busy ? null : () => deleteRole(r),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 5,
                            runSpacing: 5,
                            children: [
                              for (final p in r['permissions'])
                                Chip(
                                  label: Text(permissionLabels[p] ?? '$p'),
                                  visualDensity: VisualDensity.compact,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text('Utilisateurs & équipe', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          TextField(
            controller: search,
            onSubmitted: (_) => load(),
            decoration: InputDecoration(
              hintText: 'Nom ou adresse e-mail',
              suffixIcon: IconButton(
                onPressed: load,
                icon: const Icon(Icons.search),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                for (final u in users)
                  ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: Text('${u['full_name']}'),
                    subtitle: Text(
                      '${u['email']} · ${u['role'] == 'admin' ? 'Administrateur protégé' : roles.where((r) => '${r['id']}' == '${u['role_id']}').map((r) => r['name']).followedBy(['Client']).first}',
                    ),
                    trailing: u['role'] == 'admin'
                        ? const Icon(Icons.lock_outline)
                        : OutlinedButton(
                            onPressed: busy ? null : () => assign(u),
                            child: const Text('Attribuer'),
                          ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
