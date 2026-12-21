import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/services/api_client.dart';

class TournamentLiveScreen extends StatefulWidget {
  final int tournamentId;
  const TournamentLiveScreen({super.key, required this.tournamentId});

  @override
  State<TournamentLiveScreen> createState() => _TournamentLiveScreenState();
}

class _TournamentLiveScreenState extends State<TournamentLiveScreen> {
  static const _background = Color(0xFF061323);
  static const _surface = Color(0xFF10243A);
  static const _surfaceRaised = Color(0xFF17314D);
  static const _gold = Color(0xFFFFCC55);
  static const _muted = Color(0xFF9FB1C5);

  Map<String, dynamic>? tournament;
  bool loading = true;
  bool refreshing = false;
  String? error;
  DateTime? updatedAt;
  Timer? refreshTimer;

  @override
  void initState() {
    super.initState();
    load();
    refreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && !loading) load(quiet: true);
    });
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> load({bool quiet = false}) async {
    if (!mounted || refreshing) return;
    refreshing = true;
    if (!quiet) {
      setState(() {
        loading = true;
        error = null;
      });
    }
    try {
      final response = await ApiClient.get(
        'tournaments.php?action=detail&id=${widget.tournamentId}',
      );
      if (mounted) {
        setState(() {
          tournament = Map<String, dynamic>.from(response['tournament']);
          updatedAt = DateTime.now();
          error = null;
        });
      }
    } catch (e) {
      if (mounted && !quiet) setState(() => error = '$e');
    } finally {
      refreshing = false;
      if (mounted && !quiet) setState(() => loading = false);
    }
  }

  List<Map<String, dynamic>> maps(dynamic value) =>
      List<Map<String, dynamic>>.from(
        (value as List? ?? const []).map(
          (item) => Map<String, dynamic>.from(item),
        ),
      );

  DateTime? matchStart(Map<String, dynamic> match) =>
      DateTime.tryParse('${match['starts_at'] ?? ''}');

  String dateTime(dynamic value) {
    final date = DateTime.tryParse('$value');
    if (date == null) return '';
    String two(int number) => number.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)} ${two(date.hour)}:${two(date.minute)}';
  }

  String matchName(Map<String, dynamic> match) {
    final first = '${match['team1_name'] ?? 'À déterminer'}';
    final second = '${match['team2_name'] ?? 'À déterminer'}';
    return '$first  —  $second';
  }

  String matchScore(Map<String, dynamic> match) {
    final sets = match['sets'] as List? ?? const [];
    if (sets.isNotEmpty) {
      return sets.map((set) => '${set[0]}-${set[1]}').join('  ·  ');
    }
    if (match['team1_score'] != null && match['team2_score'] != null) {
      return '${match['team1_score']} — ${match['team2_score']}';
    }
    return '';
  }

  List<Map<String, dynamic>> get matches => maps(tournament?['matches']);
  List<Map<String, dynamic>> get groups => maps(tournament?['groups']);
  List<Map<String, dynamic>> get standings => maps(tournament?['standings']);

  Widget _panel({required String title, required Widget child}) => Container(
    decoration: BoxDecoration(
      color: _surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          child: Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Divider(height: 1, color: Colors.white.withValues(alpha: 0.1)),
        Expanded(child: child),
      ],
    ),
  );

  Widget _courtCard(Map<String, dynamic> court) {
    final courtId = int.tryParse('${court['id']}') ?? 0;
    final courtMatches =
        matches.where((match) {
          return int.tryParse('${match['court_id'] ?? ''}') == courtId &&
              match['status'] != 'cancelled';
        }).toList()..sort((a, b) {
          final aStart = matchStart(a) ?? DateTime(9999);
          final bStart = matchStart(b) ?? DateTime(9999);
          return aStart.compareTo(bStart);
        });
    final now = DateTime.now();
    final started = courtMatches.where((match) {
      final start = matchStart(match);
      return match['status'] == 'scheduled' &&
          start != null &&
          !start.isAfter(now);
    }).toList();
    final upcoming = courtMatches.where((match) {
      final start = matchStart(match);
      return match['status'] == 'scheduled' &&
          start != null &&
          start.isAfter(now);
    }).toList();
    final completed = courtMatches
        .where((match) => match['status'] == 'completed')
        .toList();
    final current = started.isNotEmpty
        ? started.last
        : upcoming.isNotEmpty
        ? upcoming.first
        : completed.isNotEmpty
        ? completed.last
        : null;
    final label = started.isNotEmpty
        ? 'LIVE'
        : upcoming.isNotEmpty
        ? 'UP NEXT'
        : completed.isNotEmpty
        ? 'COMPLETED'
        : 'NO MATCH';
    final color = switch (label) {
      'LIVE' => const Color(0xFFFF7079),
      'UP NEXT' => _gold,
      'COMPLETED' => const Color(0xFF59D98E),
      _ => _muted,
    };
    final next = started.isNotEmpty && upcoming.isNotEmpty
        ? upcoming.first
        : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surfaceRaised,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${court['name'] ?? 'Terrain $courtId'}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (current == null)
            const Text(
              'Aucun match planifié',
              style: TextStyle(color: _muted, fontSize: 15),
            )
          else ...[
            Text(
              matchName(current),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              '${dateTime(current['starts_at'])}${matchScore(current).isEmpty ? '' : '  ·  ${matchScore(current)}'}',
              style: const TextStyle(color: _muted, fontSize: 13),
            ),
            if (current['winner_name'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Vainqueur : ${current['winner_name']}',
                  style: const TextStyle(
                    color: Color(0xFF59D98E),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
          if (next != null) ...[
            const SizedBox(height: 12),
            Divider(color: Colors.white.withValues(alpha: 0.12), height: 1),
            const SizedBox(height: 9),
            Text(
              'UP NEXT  ·  ${dateTime(next['starts_at'])}',
              style: const TextStyle(
                color: _gold,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              matchName(next),
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ],
        ],
      ),
    );
  }

  Widget _courtPanel() {
    final courts = maps(tournament?['courts']);
    if (courts.isNotEmpty) {
      return _panel(
        title: 'ACTIVE COURTS',
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [for (final court in courts) _courtCard(court)],
        ),
      );
    }
    final fallback = <int, String>{};
    for (final match in matches) {
      final id = int.tryParse('${match['court_id'] ?? ''}');
      if (id != null) fallback[id] = '${match['court_name'] ?? 'Terrain $id'}';
    }
    return _panel(
      title: 'ACTIVE COURTS',
      child: fallback.isEmpty
          ? const Center(
              child: Text(
                'Aucun terrain affecté.',
                style: TextStyle(color: _muted),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                for (final entry in fallback.entries)
                  _courtCard({'id': entry.key, 'name': entry.value}),
              ],
            ),
    );
  }

  Widget _standingRow(
    Map<String, dynamic> row,
    int rank, {
    bool player = false,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      border: Border(
        bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
    ),
    child: Row(
      children: [
        SizedBox(
          width: 34,
          child: Text(
            '$rank',
            style: const TextStyle(color: _gold, fontWeight: FontWeight.w900),
          ),
        ),
        Expanded(
          child: Text(
            '${player ? row['player_name'] : row['team_name'] ?? row['team_id']}',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          '${player ? row['points'] : row['match_points'] ?? row['points'] ?? 0} pts',
          style: const TextStyle(color: _gold, fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );

  Widget _standingsPanel() {
    if (groups.isNotEmpty) {
      return _panel(
        title: 'POOL STANDINGS',
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            for (final group in groups) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 7, 8, 4),
                child: Text(
                  '${group['name']}',
                  style: const TextStyle(
                    color: _gold,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              for (final row in maps(group['standings']))
                _standingRow(row, int.tryParse('${row['rank']}') ?? 0),
            ],
            if (matches.any((match) => match['bracket_type'] == 'main')) ...[
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 16, 8, 5),
                child: Text(
                  'KNOCKOUT',
                  style: TextStyle(
                    color: _gold,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              ..._bracketRows(),
            ],
          ],
        ),
      );
    }
    if (standings.isNotEmpty) {
      final rotating = [
        'americano',
        'mexicano',
      ].contains(tournament?['competition_format']);
      return _panel(
        title: 'LIVE STANDINGS',
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            for (var index = 0; index < standings.length; index++)
              _standingRow(standings[index], index + 1, player: rotating),
          ],
        ),
      );
    }
    return _panel(
      title: 'BRACKET',
      child: ListView(children: _bracketRows()),
    );
  }

  List<Widget> _bracketRows() {
    final bracketMatches =
        matches
            .where(
              (match) =>
                  match['bracket_type'] != 'group' &&
                  match['status'] != 'cancelled',
            )
            .toList()
          ..sort((a, b) {
            final round = (int.tryParse('${a['round_number']}') ?? 0).compareTo(
              int.tryParse('${b['round_number']}') ?? 0,
            );
            return round != 0
                ? round
                : (int.tryParse('${a['match_number']}') ?? 0).compareTo(
                    int.tryParse('${b['match_number']}') ?? 0,
                  );
          });
    return [
      for (final match in bracketMatches)
        ListTile(
          dense: true,
          title: Text(
            matchName(match),
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
          subtitle: Text(
            '${match['bracket_type'] == 'consolation' ? 'Consolation · ' : ''}Round ${match['round_number']} · ${match['status']}',
            style: const TextStyle(color: _muted, fontSize: 11),
          ),
          trailing: Text(
            matchScore(match),
            style: const TextStyle(color: _gold, fontWeight: FontWeight.w800),
          ),
        ),
    ];
  }

  Widget _header() {
    final item = tournament!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      child: Row(
        children: [
          const Icon(Icons.emoji_events, color: _gold, size: 34),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${item['title']}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  '${item['location'] ?? ''}  ·  ${item['status']}',
                  style: const TextStyle(color: _muted, fontSize: 13),
                ),
              ],
            ),
          ),
          if (updatedAt != null)
            Text(
              'UPDATED ${updatedAt!.hour.toString().padLeft(2, '0')}:${updatedAt!.minute.toString().padLeft(2, '0')}',
              style: const TextStyle(
                color: _muted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Actualiser',
            onPressed: refreshing ? null : () => load(),
            color: _gold,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Retour au tournoi',
            onPressed: () => context.go('/tournois/${widget.tournamentId}'),
            color: _muted,
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _background,
    body: SafeArea(
      child: loading && tournament == null
          ? const Center(child: CircularProgressIndicator(color: _gold))
          : error != null && tournament == null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(error!, style: const TextStyle(color: Colors.white)),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: load, child: const Text('Réessayer')),
                ],
              ),
            )
          : Column(
              children: [
                _header(),
                Divider(height: 1, color: Colors.white.withValues(alpha: 0.12)),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 980;
                      if (wide) {
                        return Padding(
                          padding: const EdgeInsets.all(18),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(flex: 11, child: _courtPanel()),
                              const SizedBox(width: 16),
                              Expanded(flex: 9, child: _standingsPanel()),
                            ],
                          ),
                        );
                      }
                      return SingleChildScrollView(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          children: [
                            SizedBox(height: 420, child: _courtPanel()),
                            const SizedBox(height: 14),
                            SizedBox(height: 500, child: _standingsPanel()),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: Text(
                    'Actualisation automatique toutes les 15 secondes',
                    style: TextStyle(color: _muted, fontSize: 11),
                  ),
                ),
              ],
            ),
    ),
  );
}
