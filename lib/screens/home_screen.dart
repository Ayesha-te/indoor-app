import 'package:flutter/material.dart';

import '../api.dart';
import '../match_model.dart';
import '../theme.dart';
import 'auth_screen.dart';
import 'create_match_screen.dart';
import 'match_screen.dart';
import 'practice_screen.dart';
import 'watch_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int tab = 0;
  final matchesKey = GlobalKey<_MatchesTabState>();

  @override
  Widget build(BuildContext context) {
    final pages = [PlayTab(onOpenMatches: () => setState(() => tab = 1)), MatchesTab(key: matchesKey), const ProfileTab()];
    return Scaffold(
      
      body: Backdrop(
        child: SafeArea(
          bottom: false,
          child: IndexedStack(index: tab, children: pages),
        ),
      ),
      bottomNavigationBar: _NavBar(
        index: tab,
        onTap: (i) {
          setState(() => tab = i);
          if (i == 1) matchesKey.currentState?.load();
        },
      ),
    );
  }
}

class _NavBar extends StatelessWidget {
  const _NavBar({required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;
  @override
  Widget build(BuildContext context) {
    const items = ['PLAY', 'MATCHES', 'PROFILE'];
    return Container(
      decoration: const BoxDecoration(color: C.surface, border: Border(top: BorderSide(color: C.text, width: 1))),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 58,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => onTap(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(items[i], style: T.display(15, color: index == i ? C.text : C.faint, w: FontWeight.w600).copyWith(letterSpacing: 1.2)),
                        const SizedBox(height: 6),
                        Container(height: 3, width: 28, color: index == i ? C.red : Colors.transparent),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _page(List<Widget> children) => Center(
  child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 720),
    child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 30), children: children),
  ),
);

// ---------------- Play ----------------

class PlayTab extends StatelessWidget {
  const PlayTab({super.key, required this.onOpenMatches});
  final VoidCallback onOpenMatches;

  Future<void> _join(BuildContext context) async {
    final code = await askCode(context, title: 'Join a match', hint: 'Ask the organiser for the 6-letter code');
    if (code == null || !context.mounted) return;
    try {
      final r = await Api.i.join(code);
      if (!context.mounted) return;
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => MatchScreen(matchId: r['matchId'] as String)));
    } on ApiException catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _watch(BuildContext context) async {
    final code = await askCode(context, title: 'Watch a match');
    if (code == null || !context.mounted) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => WatchScreen(code: code)));
  }

  @override
  Widget build(BuildContext context) {
    final first = (Api.i.user?.name ?? 'Player').split(' ').first;
    return _page([
      // Masthead
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: Text('INDOOR CRICKET', style: T.display(30, w: FontWeight.w700).copyWith(letterSpacing: 0.5))),
          Text(first, style: T.body(14, color: C.muted, w: FontWeight.w600)),
        ],
      ),
      const SizedBox(height: 6),
      Container(height: 3, color: C.red),
      const SizedBox(height: 2),
      Container(height: 1, color: C.text),
      const SizedBox(height: 22),
      _HeroCard(onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PracticeScreen()))),
      const SizedBox(height: 26),
      Text('MATCHES', style: T.display(14, color: C.muted, w: FontWeight.w600).copyWith(letterSpacing: 1.5)),
      const SizedBox(height: 4),
      _MenuRow(no: '01', title: 'Join a match', subtitle: 'Enter the 6-letter code from your organiser', onTap: () => _join(context)),
      _MenuRow(no: '02', title: 'Create a match', subtitle: 'Set teams and overs, then umpire it', onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CreateMatchScreen()))),
      _MenuRow(no: '03', title: 'Watch live', subtitle: 'Audience screen or TV broadcast view', onTap: () => _watch(context)),
    ]);
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    const ink = C.surface;
    return Material(
      color: C.primary,
      borderRadius: BorderRadius.circular(4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 200,
          child: Stack(
            children: [
              Positioned(right: -10, top: 0, bottom: 0, child: CustomPaint(size: const Size(150, 200), painter: _MiniPitch())),
              Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('PRACTICE', style: T.display(13, color: ink.withValues(alpha: 0.7), w: FontWeight.w500).copyWith(letterSpacing: 2)),
                    const Spacer(),
                    Text('YOU v THE\nCOMPUTER', style: T.display(34, color: ink, w: FontWeight.w700)),
                    const SizedBox(height: 8),
                    SizedBox(width: 210, child: Text('Bat or bowl a few overs and find your timing.', style: T.body(14, color: ink.withValues(alpha: 0.8)))),
                    const SizedBox(height: 14),
                    Row(children: [
                      Text('START', style: T.display(16, color: ink, w: FontWeight.w600).copyWith(letterSpacing: 1.5)),
                      const SizedBox(width: 8),
                      const Icon(Icons.east, size: 18, color: ink),
                    ]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniPitch extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final strip = Path()
      ..moveTo(size.width * 0.42, 0)
      ..lineTo(size.width * 0.62, 0)
      ..lineTo(size.width * 0.9, size.height)
      ..lineTo(size.width * 0.18, size.height)
      ..close();
    canvas.drawPath(strip, Paint()..color = const Color(0xFFD9C79D).withValues(alpha: 0.22));
    final stump = Paint()
      ..color = C.surface.withValues(alpha: 0.85)
      ..strokeWidth = 3;
    for (final dx in [-7.0, 0.0, 7.0]) {
      canvas.drawLine(Offset(size.width * 0.54 + dx, size.height * 0.92), Offset(size.width * 0.54 + dx, size.height * 0.6), stump);
    }
    canvas.drawCircle(Offset(size.width * 0.5, size.height * 0.3), 10, Paint()..color = C.red);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.no, required this.title, required this.subtitle, required this.onTap});
  final String no, title, subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
        child: Row(
          children: [
            SizedBox(width: 40, child: Text(no, style: T.display(18, color: C.red, w: FontWeight.w500))),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title.toUpperCase(), style: T.display(20, w: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: T.body(13.5, color: C.muted)),
                ],
              ),
            ),
            const Icon(Icons.east, color: C.text, size: 20),
          ],
        ),
      ),
    );
  }
}
// ---------------- Matches ----------------

class MatchesTab extends StatefulWidget {
  const MatchesTab({super.key});
  @override
  State<MatchesTab> createState() => _MatchesTabState();
}

class _MatchesTabState extends State<MatchesTab> {
  List<J>? items;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final r = await Api.i.myMatches();
      if (mounted) {
        setState(() {
          items = r;
          error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = items;
    return RefreshIndicator(
      onRefresh: load,
      child: _page([
        Row(
          children: [
            Expanded(child: Text('Your matches', style: T.display(28))),
            IconButton(
              onPressed: load,
              icon: const Icon(Icons.refresh_rounded, color: C.muted),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (error != null) Text(error!, style: T.body(14, color: C.red)),
        if (list == null && error == null)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (list != null && list.isEmpty)
          Panel(
            child: Column(
              children: [
                const Icon(Icons.sports_cricket_outlined, size: 40, color: C.faint),
                const SizedBox(height: 10),
                Text('No matches yet', style: T.body(16, w: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  'Create one or join with a code from the Play tab.',
                  textAlign: TextAlign.center,
                  style: T.body(13, color: C.muted),
                ),
              ],
            ),
          ),
        for (final m in list ?? const <J>[]) ...[
          _MatchCard(
            m,
            onTap: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => MatchScreen(matchId: m['id'] as String)));
              load();
            },
          ),
          const SizedBox(height: 12),
        ],
      ]),
    );
  }
}

class _MatchCard extends StatelessWidget {
  const _MatchCard(this.m, {required this.onTap});
  final J m;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final stage = m['stage'] as String;
    final teams = (m['teams'] as List).cast<String>();
    final scores = (m['scores'] as List).map((e) => (e as num).toInt()).toList();
    final role = m['role'] as String;
    final status = switch (stage) {
      'setup' => const Pill('Lobby', color: C.sky),
      'complete' => const Pill('Final', color: C.muted),
      _ => const LiveDot(),
    };
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: onTap,
        child: Panel(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      m['name'] as String,
                      overflow: TextOverflow.ellipsis,
                      style: T.body(15, w: FontWeight.w700),
                    ),
                  ),
                  status,
                ],
              ),
              const SizedBox(height: 12),
              for (var i = 0; i < 2; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(teams[i], style: T.body(14, color: C.text.withValues(alpha: 0.85))),
                      ),
                      Text(stage == 'setup' ? '—' : '${scores[i]}', style: T.display(20)),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Pill(
                    role == 'umpire' ? 'Umpire' : 'Player',
                    color: role == 'umpire' ? C.gold : C.primary,
                    icon: role == 'umpire' ? Icons.gavel_rounded : Icons.sports_cricket_rounded,
                  ),
                  const SizedBox(width: 8),
                  Text('Code ${m['code']}', style: T.body(12, color: C.muted)),
                ],
              ),
              if (m['result'] != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.emoji_events_outlined, size: 16, color: C.gold),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        m['result'] as String,
                        overflow: TextOverflow.ellipsis,
                        style: T.body(13, color: C.gold, w: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------- Profile ----------------

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});
  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  _Career? career;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await Api.i.myMatches();
      final c = _Career();
      final uid = Api.i.user!.id;
      for (final m in list.where((m) => m['stage'] == 'complete' && m['role'] == 'player').take(25)) {
        final snap = Snap(await Api.i.match(m['id'] as String), myUserId: uid);
        final me = snap.me;
        if (me == null) continue;
        c.matches++;
        for (var i = 0; i < snap.innings.length; i++) {
          final b = snap.bat(me.id, i);
          final w = snap.bowl(me.id, i);
          c.runs += b.runs;
          c.balls += b.balls;
          c.outs += b.outs;
          c.wickets += w.wickets;
          c.bowled += w.legalBalls;
          c.conceded += w.conceded;
        }
        final s = snap.scores;
        if (s[me.team] > s[1 - me.team]) c.wins++;
      }
      if (mounted) setState(() => career = c);
    } catch (_) {
      if (mounted) setState(() => career = _Career());
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = Api.i.user!;
    final c = career;
    return _page([
      Text('Profile', style: T.display(28)),
      const SizedBox(height: 16),
      Panel(
        child: Row(
          children: [
            Container(
              width: 60,
              height: 60,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [C.primary, C.primaryDeep]),
              ),
              child: Text(
                u.name.isEmpty ? '?' : u.name[0].toUpperCase(),
                style: T.display(26, color: C.bg, w: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(u.name, style: T.display(22)),
                  const SizedBox(height: 2),
                  Text(u.email, style: T.body(13, color: C.muted)),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      Text('Career', style: T.label()),
      const SizedBox(height: 10),
      if (c == null)
        const Padding(
          padding: EdgeInsets.all(30),
          child: Center(child: CircularProgressIndicator()),
        )
      else
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.15,
          children: [
            _Stat('Matches', '${c.matches}'),
            _Stat('Wins', '${c.wins}', color: C.primary),
            _Stat('Runs', '${c.runs}', color: C.gold),
            _Stat('Strike rate', c.balls == 0 ? '—' : (c.runs * 100 / c.balls).toStringAsFixed(0)),
            _Stat('Wickets', '${c.wickets}', color: C.red),
            _Stat('Economy', c.bowled == 0 ? '—' : (c.conceded / (c.bowled / 6)).toStringAsFixed(1)),
          ],
        ),
      const SizedBox(height: 22),
      GhostButton(label: 'Sign out', icon: Icons.logout_rounded, color: C.red, onTap: () => Api.i.signOut()),
      const SizedBox(height: 14),
      Center(
        child: Text('Server: $apiBase', style: T.body(11, color: C.faint)),
      ),
    ]);
  }
}

class _Career {
  int matches = 0, wins = 0, runs = 0, balls = 0, outs = 0, wickets = 0, bowled = 0, conceded = 0;
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, {this.color = C.text});
  final String label;
  final String value;
  final Color color;
  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.all(12),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(value, style: T.display(26, color: color)),
        const SizedBox(height: 4),
        Text(label.toUpperCase(), textAlign: TextAlign.center, style: T.label().copyWith(fontSize: 9.5)),
      ],
    ),
  );
}
