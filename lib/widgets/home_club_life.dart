import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/config/api_config.dart';
import '../core/services/api_client.dart';
import '../core/theme/app_theme.dart';

/// Public landing page only; uses the existing publication visibility rules.
class HomeClubLife extends StatefulWidget {
  const HomeClubLife({super.key});
  @override
  State<HomeClubLife> createState() => _HomeClubLifeState();
}

class _HomeClubLifeState extends State<HomeClubLife> {
  List<Map<String, dynamic>> _posts = [], _sessions = [], _coaches = [];
  bool _newsLoading = true, _trainingLoading = true;
  bool _newsError = false, _trainingError = false;

  @override
  void initState() {
    super.initState();
    _loadNews();
    _loadTraining();
  }

  List<Map<String, dynamic>> _rows(dynamic value) =>
      (value as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  Future<void> _loadNews() async {
    setState(() { _newsLoading = true; _newsError = false; });
    try {
      final r = await ApiClient.get('news.php?action=public');
      final rows = _rows(r['posts']);
      if (mounted) setState(() => _posts = rows);
    } catch (_) {
      if (mounted) setState(() => _newsError = true);
    } finally {
      if (mounted) setState(() => _newsLoading = false);
    }
  }

  Future<void> _loadTraining() async {
    setState(() { _trainingLoading = true; _trainingError = false; });
    try {
      final r = await ApiClient.get('coaches.php?action=public');
      final sessions = _rows(r['sessions']);
      final coaches = _rows(r['coaches']);
      sessions.sort((a,b) => '${a['starts_at']}'.compareTo('${b['starts_at']}'));
      if (mounted) setState(() { _sessions = sessions; _coaches = coaches; });
    } catch (_) {
      if (mounted) setState(() => _trainingError = true);
    } finally {
      if (mounted) setState(() => _trainingLoading = false);
    }
  }

  String _date(dynamic raw) {
    final d = DateTime.tryParse('${raw ?? ''}');
    if (d == null) return '';
    String two(int x) => x.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} · ${two(d.hour)}h${two(d.minute)}';
  }

  String _time(dynamic raw) {
    final d = DateTime.tryParse('${raw ?? ''}');
    return d == null ? '' : '${d.hour.toString().padLeft(2,'0')}h${d.minute.toString().padLeft(2,'0')}';
  }

  Widget _photo(dynamic path, IconData icon, {bool poster = false}) {
    final url = '${path ?? ''}'.trim();
    Widget fallback() => Center(child: Icon(icon, size: 42, color: AppColors.gold));
    return AspectRatio(aspectRatio: 16/10, child: ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ColoredBox(color: AppColors.inputBg, child: url.isEmpty ? fallback() :
        Image.network(ApiConfig.assetUrl(url), fit: poster ? BoxFit.contain : BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback())),
    ));
  }

  Widget _avatar(dynamic path, String name) {
    final url = '${path ?? ''}'.trim();
    Widget fallback() => Center(child: Text(name.trim().isEmpty ? '?' : name.trim().substring(0,1).toUpperCase(), style: AppTheme.bodyFont(color: AppColors.gold, weight: FontWeight.w800)));
    return SizedBox(width: 44, height: 44, child: ClipOval(child: ColoredBox(color: AppColors.inputBg,
      child: url.isEmpty ? fallback() : Image.network(ApiConfig.assetUrl(url), fit: BoxFit.cover, errorBuilder: (_,__,___) => fallback()))));
  }

  void _details(Map<String,dynamic> item, {required bool training}) {
    showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: Text('${item['title'] ?? ''}'),
      content: SizedBox(width: 560, child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _photo(item['image_path'], training ? Icons.sports_tennis : Icons.event_outlined, poster: training || item['kind']=='event'),
        const SizedBox(height: 12),
        if (training) ...[_coachLine(item), const SizedBox(height: 8), Text('${_date(item['starts_at'])} – ${_date(item['ends_at'])}')]
        else if (item['kind']=='event') Text(_date(item['event_at'])),
        const SizedBox(height: 8), SelectableText('${item[training ? 'description' : 'body'] ?? ''}'),
      ]))),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fermer'))],
    ));
  }

  Widget _coachLine(Map<String,dynamic> s) => Row(children: [
    _avatar(s['coach_image'], '${s['coach_name'] ?? ''}'), const SizedBox(width: 10),
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${s['coach_name'] ?? ''}', style: AppTheme.bodyFont(weight: FontWeight.w700, size: 13)),
      Text(s['coach_kind']=='staff' ? 'Coach du club' : 'Coach indépendant', style: AppTheme.bodyFont(size: 11, color: AppColors.muted)),
    ])),
  ]);

  Widget _card(Map<String,dynamic> item, {required bool training}) {
    final event = item['kind']=='event';
    return PadelCard(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      InkWell(onTap: () => _details(item, training: training), child: _photo(item['image_path'], training ? Icons.sports_tennis : event ? Icons.event_outlined : Icons.article_outlined, poster: training || event)),
      const SizedBox(height: 12),
      Text(training ? 'ENTRAÎNEMENT' : event ? 'ÉVÉNEMENT' : 'ACTUALITÉ', style: AppTheme.bodyFont(size: 11, color: AppColors.gold, weight: FontWeight.w800, letterSpacing: 1)),
      const SizedBox(height: 4),
      Text('${item['title'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.displayFont(size: 21)),
      if (training || event) ...[const SizedBox(height: 6), Row(children: [Icon(Icons.schedule, size: 16, color: AppColors.gold), const SizedBox(width: 6), Expanded(child: Text(training ? '${_date(item['starts_at'])} – ${_time(item['ends_at'])}' : _date(item['event_at']), style: AppTheme.bodyFont(size: 12, color: AppColors.muted)))] )],
      const SizedBox(height: 8),
      Text('${item[training ? 'description' : 'body'] ?? ''}', maxLines: 3, overflow: TextOverflow.ellipsis, style: AppTheme.bodyFont(size: 13, color: AppColors.muted)),
      if (training) ...[const SizedBox(height: 10), _coachLine(item)],
      const SizedBox(height: 8),
      TextButton.icon(onPressed: () => _details(item, training: training), icon: const Icon(Icons.arrow_forward, size: 16), label: Text(training ? 'Découvrir la séance' : 'Lire la suite')),
    ]));
  }

  Widget _grid(List<Widget> cards) => LayoutBuilder(builder: (_, c) {
    final n = c.maxWidth >= 900 ? 3 : c.maxWidth >= 560 ? 2 : 1;
    return Wrap(spacing: 16, runSpacing: 16, children: [for (final card in cards) SizedBox(width: (c.maxWidth - (n-1)*16)/n, child: card)]);
  });

  Widget _heading(String title, String subtitle, String route, String action) => Wrap(spacing: 14, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: AppTheme.displayFont(size: 28)), Text(subtitle, style: AppTheme.bodyFont(size: 13, color: AppColors.muted))]),
    TextButton.icon(onPressed: () => context.go(route), icon: const Icon(Icons.arrow_forward, size: 16), label: Text(action)),
  ]);

  Widget _status(bool loading, bool error, bool empty, VoidCallback retry, String message, Widget content) {
    if (loading) return const LinearProgressIndicator();
    if (error) return PadelCard(child: Row(children: [const Expanded(child: Text('Contenu temporairement indisponible.')), TextButton(onPressed: retry, child: const Text('Réessayer'))]));
    if (empty) return PadelCard(padding: const EdgeInsets.all(16), child: Text(message, style: AppTheme.bodyFont(color: AppColors.muted)));
    return content;
  }

  @override
  Widget build(BuildContext context) {
    // The club operates in Tunisia (UTC+1). Compare local SQL event dates
    // against club time rather than the visitor's device timezone.
    final now = DateTime.now().toUtc().add(const Duration(hours: 1));
    final clubNow = DateTime(now.year, now.month, now.day, now.hour, now.minute, now.second);
    final events = _posts.where((p) => p['kind']=='event' && (DateTime.tryParse('${p['event_at']}')?.isBefore(clubNow)==false)).toList()
      ..sort((a,b) => '${a['event_at']}'.compareTo('${b['event_at']}'));
    final news = _posts.where((p) => p['kind']=='news').toList();
    final featured = [...events.take(3), ...news.take(3-events.take(3).length)];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('LA VIE DU CLUB', style: AppTheme.bodyFont(size: 12, color: AppColors.gold, weight: FontWeight.w800, letterSpacing: 2)),
      const SizedBox(height: 8),
      _heading('Actualités & événements', 'Les prochains rendez-vous et nouveautés de 4EVER PADEL.', '/actualites', 'Toutes les actualités'),
      const SizedBox(height: 16),
      _status(_newsLoading, _newsError, featured.isEmpty, _loadNews, 'De nouvelles actualités arrivent bientôt.', _grid([for (final p in featured) _card(p, training: false)])),
      const SizedBox(height: 32),
      _heading('Entraînez-vous avec nos coachs', 'Découvrez les séances programmées et progressez à votre rythme.', '/coachs', 'Tous les entraînements'),
      const SizedBox(height: 16),
      _status(_trainingLoading, _trainingError, _sessions.isEmpty, _loadTraining, 'Aucune séance programmée pour le moment.', _grid([for (final s in _sessions.take(3)) _card(s, training: true)])),
      if (!_trainingLoading && !_trainingError && _coaches.isNotEmpty) ...[
        const SizedBox(height: 20), Text('Rencontrez nos coachs', style: AppTheme.displayFont(size: 20)), const SizedBox(height: 12),
        _grid([for (final c in _coaches.take(6)) PadelCard(padding: const EdgeInsets.all(12), child: Row(children: [
          _avatar(c['image_path'], '${c['name'] ?? ''}'), const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${c['name'] ?? ''}', style: AppTheme.bodyFont(weight: FontWeight.w700)),
            Text(c['kind']=='staff' ? 'Coach du club' : 'Coach indépendant', style: AppTheme.bodyFont(size: 12, color: AppColors.gold)),
            if ('${c['specialty'] ?? ''}'.isNotEmpty) Text('${c['specialty']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.bodyFont(size: 12, color: AppColors.muted)),
          ])),
        ]))]),
      ],
    ]);
  }
}
