import 'dart:async';

import 'package:flutter/material.dart';

import '../live.dart';
import '../match_model.dart';
import '../theme.dart';
import '../widgets/brand.dart';
import '../widgets/pitch.dart';
import '../widgets/score.dart';
import 'player_view.dart';

const _wicketCodes = {'B', 'C', 'S', 'R', 'M', 'H', 'T', 'D'};

/// TV-style show view for commentators and streamers. Share this window into OBS / YouTube / Facebook.
class BroadcastScreen extends StatefulWidget {
  const BroadcastScreen({super.key, required this.code});
  final String code;
  @override
  State<BroadcastScreen> createState() => _BroadcastScreenState();
}

class _Card {
  _Card(this.kicker, this.title, this.sub, this.color);
  final String kicker, title, sub;
  final Color color;
}

class _BroadcastScreenState extends State<BroadcastScreen> with HitTracker {
  late final LiveMatch live = LiveMatch(code: widget.code.toUpperCase())..start();
  StreamSubscription<J>? sub;
  _Card? card;
  Timer? cardTimer;
  J? highlight;
  Timer? highlightTimer;
  BallFlight? lastFlight;
  BallFlight? replay;
  Timer? replayTimer;
  String? seenStriker, seenBowler;
  final Set<String> milestones = {};

  @override
  void initState() {
    super.initState();
    live.addListener(_onSnap);
    sub = live.results.listen(_onResult);
  }

  @override
  void dispose() {
    live.removeListener(_onSnap);
    sub?.cancel();
    cardTimer?.cancel();
    highlightTimer?.cancel();
    replayTimer?.cancel();
    live.dispose();
    super.dispose();
  }

  void _showCard(_Card c) {
    setState(() => card = c);
    cardTimer?.cancel();
    cardTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => card = null);
    });
  }

  void _onSnap() {
    final s = live.snap;
    if (s == null || !s.isLive) return;
    final f = flightOf(s);
    if (f != null) lastFlight = f;
    if (s.strikerId != null && s.strikerId != seenStriker) {
      final first = seenStriker == null;
      seenStriker = s.strikerId;
      final p = s.player(s.strikerId);
      final b = s.bat(s.strikerId);
      if (!first && p != null && b.balls == 0) {
        _showCard(_Card('NEW BATTER', p.name, '${s.teamName(p.team)} · skin ${s.skin + 1}', C.primary));
      }
    }
    if (s.bowlerId != null && s.bowlerId != seenBowler) {
      final first = seenBowler == null;
      seenBowler = s.bowlerId;
      final p = s.player(s.bowlerId);
      final b = s.bowl(s.bowlerId);
      if (!first && p != null) {
        _showCard(_Card('INTO THE ATTACK', p.name, b.legalBalls == 0 ? 'First over of the match' : 'Figures ${b.wickets}-${b.conceded} (${b.overs})', C.sky));
      }
    }
  }

  void _onResult(J r) {
    final s = live.snap!;
    final code = r['code'] as String? ?? '';
    final big = code == '4' || code == '6' || _wicketCodes.contains(code);
    if (big) {
      setState(() => highlight = r);
      highlightTimer?.cancel();
      highlightTimer = Timer(const Duration(milliseconds: 2200), () {
        if (mounted) setState(() => highlight = null);
      });
      final f = lastFlight;
      if (f != null) {
        replayTimer?.cancel();
        replayTimer = Timer(const Duration(milliseconds: 1300), () {
          if (!mounted) return;
          setState(
            () =>
                replay = BallFlight(id: '${f.id}-r', kind: f.kind, line: f.line, length: f.length, releasedAt: live.serverNow + 150, flightMs: f.flightMs * 2),
          );
          replayTimer = Timer(Duration(milliseconds: f.flightMs * 2 + 700), () {
            if (mounted) setState(() => replay = null);
          });
        });
      }
    }
    // Milestones.
    final batterId = r['batterId'] as String?;
    if (batterId != null) {
      final runs = s.bat(batterId).runs;
      for (final m in [25, 50, 100]) {
        final key = '${s.currentIdx}-$batterId-$m';
        if (runs >= m && !milestones.contains(key)) {
          milestones.add(key);
          _showCard(
            _Card(
              m == 50
                  ? 'FIFTY'
                  : m == 100
                  ? 'HUNDRED'
                  : 'MILESTONE',
              s.player(batterId)?.name ?? '',
              '$runs runs off ${s.bat(batterId).balls} balls',
              C.gold,
            ),
          );
        }
      }
    }
    final bowlerId = r['bowlerId'] as String?;
    if (bowlerId != null && _wicketCodes.contains(code)) {
      final mine = ((s.inn?['balls'] as List?) ?? []).cast<J>().where((b) => b['bowlerId'] == bowlerId && b['kind'] != 'reball').toList();
      if (mine.length >= 3 && mine.reversed.take(3).every((b) => b['kind'] == 'dismissal')) {
        final key = 'hat-${s.currentIdx}-$bowlerId-${mine.length}';
        if (!milestones.contains(key)) {
          milestones.add(key);
          _showCard(_Card('HAT-TRICK', s.player(bowlerId)?.name ?? '', 'Three wickets in three balls!', C.red));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: ListenableBuilder(
        listenable: live,
        builder: (context, _) {
          final s = live.snap;
          if (s == null) {
            return Center(
              child: live.error != null ? Text(live.error!, style: T.body(16, color: C.red)) : const CircularProgressIndicator(),
            );
          }
          trackHit(s);
          final flying = flightOf(s);
          return Stack(
            fit: StackFit.expand,
            children: [
              PitchView(clock: () => live.serverNow, flight: flying ?? replay, hit: replay == null ? hit : null),
              // Top bar
              Positioned(
                top: 18,
                left: 20,
                right: 20,
                child: Row(
                  children: [
                    const BrandMark(size: 40),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      color: C.surface,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.name.toUpperCase(), style: T.display(18, w: FontWeight.w600).copyWith(letterSpacing: 1)),
                          Text('${s.teamName(0)} v ${s.teamName(1)}', style: T.body(12.5, color: C.muted)),
                        ],
                      ),
                    ),
                    const Spacer(),
                    if (replay != null && flying == null) ...[
                      const Pill('Replay', color: C.gold, solid: true, icon: Icons.replay_rounded),
                      const SizedBox(width: 10),
                    ],
                    if (s.isLive) const LiveDot(),
                  ],
                ),
              ),
              if (card != null) Positioned(left: 24, bottom: 150, child: _IntroCard(card!)),
              if (highlight != null) Center(child: _Highlight(highlight!)),
              if (s.phase == 'result' && s.lastResult != null && highlight == null)
                Positioned(top: 90, left: 0, right: 0, child: Center(child: ResultBanner(s.lastResult!))),
              if (s.stage == 'setup')
                Center(
                  child: _Slate(title: 'Coming up', sub: '${s.teamName(0)} v ${s.teamName(1)}'),
                ),
              if (s.isLive) Positioned(left: 0, right: 0, bottom: 0, child: _ScoreBar(s)),
              if (s.isDone) Positioned.fill(child: _EndGraphic(s)),
            ],
          );
        },
      ),
    );
  }
}

class _ScoreBar extends StatelessWidget {
  const _ScoreBar(this.s);
  final Snap s;
  @override
  Widget build(BuildContext context) {
    final st = s.player(s.strikerId);
    final ns = s.player(s.nonStrikerId);
    final bw = s.player(s.bowlerId);
    final t = s.target;
    Widget bat(Player? p, bool strike) {
      final l = s.bat(p?.id);
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (strike) const Icon(Icons.play_arrow_rounded, size: 16, color: C.primary) else const SizedBox(width: 16),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: Text(
              p?.name ?? '—',
              overflow: TextOverflow.ellipsis,
              style: T.body(15, w: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 10),
          Text('${l.runs}', style: T.display(18)),
          Text(' (${l.balls})', style: T.body(12.5, color: C.muted)),
        ],
      );
    }

    final bl = s.bowl(bw?.id);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black.withValues(alpha: 0.75)]),
      ),
      padding: const EdgeInsets.fromLTRB(20, 40, 20, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (t != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(8)),
                child: Text(
                  '${s.teamShort(s.battingTeam)} NEED ${t['need']} TO WIN · TARGET ${t['runs']}',
                  style: T.body(12.5, color: C.bg, w: FontWeight.w800),
                ),
              ),
            ),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    decoration: const BoxDecoration(gradient: LinearGradient(colors: [C.primary, C.primaryDeep])),
                    child: Row(
                      children: [
                        Text(
                          s.teamShort(s.battingTeam),
                          style: T.display(22, color: C.bg, w: FontWeight.w900),
                        ),
                        const SizedBox(width: 14),
                        Text(
                          '${s.total}-${s.wickets}',
                          style: T.display(30, color: C.bg, w: FontWeight.w900),
                        ),
                        const SizedBox(width: 10),
                        Text(s.oversText, style: T.display(18, color: C.bg.withValues(alpha: 0.75))),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Container(
                      color: C.surface,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: LayoutBuilder(
                        builder: (context, c) {
                          final narrow = c.maxWidth < 560;
                          return Row(
                            children: [
                              Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [bat(st, true), const SizedBox(height: 4), bat(ns, false)],
                              ),
                              const SizedBox(width: 18),
                              Container(width: 1, color: C.line),
                              const SizedBox(width: 18),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      bw?.name ?? '—',
                                      overflow: TextOverflow.ellipsis,
                                      style: T.body(15, w: FontWeight.w700),
                                    ),
                                    const SizedBox(height: 2),
                                    Text('${bl.wickets}-${bl.conceded}  (${bl.overs})', style: T.display(16, color: C.sky)),
                                  ],
                                ),
                              ),
                              if (!narrow) OverStrip(s, size: 28),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  Container(
                    color: C.surface2,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('Skin', style: T.label().copyWith(fontSize: 9.5)),
                        Text('${s.skin + 1}/${s.skins}', style: T.display(18)),
                        Text('RR ${s.runRate.toStringAsFixed(1)}', style: T.body(11, color: C.muted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IntroCard extends StatelessWidget {
  const _IntroCard(this.c);
  final _Card c;
  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey('${c.kicker}${c.title}${c.sub}'),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      builder: (_, v, child) => Transform.translate(
        offset: Offset(-40 * (1 - v), 0),
        child: Opacity(opacity: v, child: child),
      ),
      child: Frost(
        radius: 16,
        child: Container(
          width: 340,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: C.bg.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(4),
            border: Border(left: BorderSide(color: c.color, width: 5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.kicker, style: T.label(color: c.color)),
              const SizedBox(height: 6),
              Text(c.title, style: T.display(28, w: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(c.sub, style: T.body(14, color: C.muted)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Highlight extends StatelessWidget {
  const _Highlight(this.r);
  final J r;
  @override
  Widget build(BuildContext context) {
    final code = r['code'] as String;
    final color = code == '4'
        ? C.gold
        : code == '6'
        ? C.six
        : C.red;
    final word = code == '4'
        ? 'FOUR'
        : code == '6'
        ? 'SIX'
        : (r['headline'] as String? ?? 'WICKET');
    return TweenAnimationBuilder<double>(
      key: ValueKey(r['id']),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.elasticOut,
      builder: (_, v, child) => Transform.scale(scale: 0.4 + 0.6 * v, child: child),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 10),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
              boxShadow: [BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 50)],
            ),
            child: Text(
              word,
              style: T.display(96, color: C.bg, w: FontWeight.w900),
            ),
          ),
          const SizedBox(height: 12),
          Frost(
            radius: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: C.surface,
              child: Text(r['text'] as String? ?? '', style: T.body(18, w: FontWeight.w600)),
            ),
          ),
        ],
      ),
    );
  }
}

class _Slate extends StatelessWidget {
  const _Slate({required this.title, required this.sub});
  final String title, sub;
  @override
  Widget build(BuildContext context) => Frost(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 28),
      color: C.surface.withValues(alpha: 0.95),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title.toUpperCase(), style: T.label(color: C.gold)),
          const SizedBox(height: 8),
          Text(sub, style: T.display(40, w: FontWeight.w800)),
        ],
      ),
    ),
  );
}

class _EndGraphic extends StatelessWidget {
  const _EndGraphic(this.s);
  final Snap s;
  @override
  Widget build(BuildContext context) {
    // Top scorer and best bowler across both innings.
    Player? topBat;
    var topRuns = -999, topBalls = 0;
    Player? topBowl;
    var bestW = -1, bestR = 9999;
    for (var t = 0; t < 2; t++) {
      for (final p in s.players(t)) {
        var runs = 0, balls = 0, w = 0, r = 0;
        for (var i = 0; i < s.innings.length; i++) {
          runs += s.bat(p.id, i).runs;
          balls += s.bat(p.id, i).balls;
          w += s.bowl(p.id, i).wickets;
          r += s.bowl(p.id, i).conceded;
        }
        if (balls > 0 && runs > topRuns) {
          topRuns = runs;
          topBalls = balls;
          topBat = p;
        }
        if (s.bowl(p.id, 0).legalBalls + (s.innings.length > 1 ? s.bowl(p.id, 1).legalBalls : 0) > 0 && (w > bestW || (w == bestW && r < bestR))) {
          bestW = w;
          bestR = r;
          topBowl = p;
        }
      }
    }
    Widget award(String k, String name, String v, Color c) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: C.surface.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: c.withValues(alpha: 0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(k, style: T.label(color: c)),
            const SizedBox(height: 6),
            Text(name, overflow: TextOverflow.ellipsis, style: T.display(24)),
            Text(v, style: T.body(14, color: C.muted)),
          ],
        ),
      ),
    );
    return Container(
      color: C.bg.withValues(alpha: 0.94),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(30),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Result', style: T.label(color: C.gold)),
            const SizedBox(height: 10),
            Text(
              s.result ?? 'Match over',
              textAlign: TextAlign.center,
              style: T.display(44, w: FontWeight.w900),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var t = 0; t < 2; t++) ...[
                  Column(
                    children: [
                      Text(
                        s.teamName(t),
                        style: T.body(16, color: C.muted, w: FontWeight.w600),
                      ),
                      Text(
                        '${s.scores[t]}',
                        style: T.display(54, color: t == 0 ? C.primary : C.sky, w: FontWeight.w900),
                      ),
                    ],
                  ),
                  if (t == 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 30),
                      child: Text('v', style: T.display(28, color: C.faint)),
                    ),
                ],
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                award('TOP SCORER', topBat?.name ?? '—', topBat == null ? '' : '$topRuns runs off $topBalls balls', C.gold),
                const SizedBox(width: 14),
                award('BEST BOWLER', topBowl?.name ?? '—', topBowl == null ? '' : '$bestW wickets for $bestR', C.sky),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
