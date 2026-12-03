import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../live.dart';
import '../match_model.dart';
import '../theme.dart';
import '../widgets/controls.dart';
import '../widgets/pitch.dart';
import '../widgets/score.dart';
import 'match_screen.dart';

BallFlight? flightOf(Snap s) {
  final b = s.ball;
  if (b == null || b['releasedAt'] == null) return null;
  return BallFlight(
    id: b['id'] as String,
    kind: b['kind'] as String,
    line: b['line'] as String,
    length: b['length'] as String,
    releasedAt: (b['releasedAt'] as num).toInt(),
    flightMs: (b['flightMs'] as num).toInt(),
  );
}

/// Remembers the last result so the pitch can animate where the ball went.
mixin HitTracker<W extends StatefulWidget> on State<W> {
  BallHit? hit;
  String? _hitId;
  void trackHit(Snap s) {
    final r = s.lastResult;
    final id = r?['id'] as String?;
    if (s.phase == 'result' && id != null && id != _hitId) {
      _hitId = id;
      hit = BallHit(code: r!['code'] as String, shot: r['shot'] as String?, at: DateTime.now().millisecondsSinceEpoch);
    }
    if (s.phase != 'result') hit = null;
  }
}

/// The player's screen during a live match. Shows bowling or batting controls when it's your turn.
class PlayerView extends StatefulWidget {
  const PlayerView({super.key, required this.live});
  final LiveMatch live;
  @override
  State<PlayerView> createState() => _PlayerViewState();
}

class _PlayerViewState extends State<PlayerView> with HitTracker {
  String kind = 'fast', line = 'off', length = 'good';
  String shot = 'drive';
  int? swungAt;
  String? swungBallId;
  bool bowling = false;
  Timer? _clock;
  final focus = FocusNode();

  LiveMatch get live => widget.live;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    focus.dispose();
    super.dispose();
  }

  Future<void> doBowl() async {
    setState(() => bowling = true);
    try {
      await live.bowl(kind, line, length);
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => bowling = false);
    }
  }

  void doSwing() {
    final s = live.snap!;
    final b = s.ball;
    if (b == null || swungBallId == b['id']) return;
    swungBallId = b['id'] as String;
    swungAt = live.serverNow;
    setState(() {});
    live.swing(shot).catchError((e) {
      if (mounted) toast(context, e.toString(), error: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = live.snap!;
    trackHit(s);
    final me = s.me;
    final flight = flightOf(s);
    final ball = s.ball;
    if (ball == null || ball['id'] != swungBallId) {
      if (ball != null) swungAt = null;
    }
    final myBowl = me != null && s.bowlerId == me.id && s.phase == 'waiting_bowler' && !s.paused;
    final striker = me != null && s.strikerId == me.id;
    final myBat = striker && (s.phase == 'in_flight' || s.phase == 'waiting_bowler') && !s.paused;
    final canSwing = striker && s.phase == 'in_flight' && ball != null && swungBallId != ball['id'] && ball['extra'] != 'W';

    Widget panel;
    if (s.isDone) {
      panel = _Done(s: s);
    } else if (myBowl) {
      final used = s.bowl(me.id).legalBalls / 6.0;
      final deadline = s.turnDeadline;
      panel = BowlControls(
        kind: kind,
        line: line,
        length: length,
        onKind: (v) => setState(() => kind = v),
        onLine: (v) => setState(() => line = v),
        onLength: (v) => setState(() => length = v),
        onBowl: doBowl,
        busy: bowling,
        stamina: 1 - (used / (s.oversPerPlayer + 0.5)),
        secondsLeft: deadline == null ? null : ((deadline - live.serverNow) / 1000).ceil().clamp(0, 99),
      );
    } else if (myBat) {
      panel = BatControls(
        shot: shot,
        onShot: (v) => setState(() => shot = v),
        onSwing: canSwing ? doSwing : null,
        clock: () => live.serverNow,
        flight: flight,
        windows: (ball?['windows'] as Map?)?.cast<String, dynamic>(),
        swungAt: swungAt,
        waiting: s.phase == 'waiting_bowler',
      );
    } else {
      panel = _Status(s: s, live: live);
    }

    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: KeyboardListener(
            focusNode: focus,
            autofocus: true,
            onKeyEvent: (e) {
              if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.space && canSwing) doSwing();
            },
            child: Column(
              children: [
                MatchTopBar(
                  live: live,
                  title: s.name,
                  actions: [IconButton(onPressed: () => showScorecard(context, s), icon: const Icon(Icons.table_chart_outlined), tooltip: 'Scorecard')],
                ),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: Column(
                        children: [
                          Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 10), child: _MiniScore(s)),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: GestureDetector(
                                  onTap: canSwing ? doSwing : null,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      PitchView(clock: () => live.serverNow, flight: flight, hit: hit, showZone: myBat),
                                      Positioned(
                                        top: 12,
                                        left: 12,
                                        right: 12,
                                        child: _PhaseBar(s: s, live: live, me: me),
                                      ),
                                      if (s.phase == 'result' && s.lastResult != null) Center(child: ResultBanner(s.lastResult!)),
                                      if (s.paused)
                                        Center(
                                          child: Pill('Paused by the umpire', color: C.gold, icon: Icons.pause_rounded),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 250),
                              child: KeyedSubtree(key: ValueKey(panel.runtimeType), child: panel),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniScore extends StatelessWidget {
  const _MiniScore(this.s);
  final Snap s;
  @override
  Widget build(BuildContext context) {
    final t = s.target;
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(s.teamShort(s.battingTeam), style: T.display(15, color: C.muted)),
              const SizedBox(width: 10),
              Text('${s.total}', style: T.display(34, w: FontWeight.w800)),
              Padding(
                padding: const EdgeInsets.only(bottom: 4, left: 4),
                child: Text('/${s.wickets}', style: T.display(18, color: C.muted)),
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${s.oversText} ov', style: T.display(18)),
                  Text(
                    t != null && !s.isDone ? 'NEED ${t['need']}' : 'SKIN ${s.skin + 1}/${s.skins}',
                    style: T.label(color: t != null && !s.isDone ? C.gold : C.muted),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Align(alignment: Alignment.centerLeft, child: OverStrip(s, size: 26)),
        ],
      ),
    );
  }
}

class _PhaseBar extends StatelessWidget {
  const _PhaseBar({required this.s, required this.live, required this.me});
  final Snap s;
  final LiveMatch live;
  final Player? me;
  @override
  Widget build(BuildContext context) {
    final bowler = s.player(s.bowlerId);
    final striker = s.player(s.strikerId);
    final until = s.breakUntil;
    final secs = until == null ? null : ((until - live.serverNow) / 1000).ceil();
    return Frost(
      radius: 14,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: C.bg.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(4)),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${bowler?.name ?? '—'}  →  ${striker?.name ?? '—'}',
                overflow: TextOverflow.ellipsis,
                style: T.body(12.5, w: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              secs != null && secs > 0 ? '${phaseLabel(s)} · ${secs}s' : phaseLabel(s),
              style: T.body(12, color: C.gold, w: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.s, required this.live});
  final Snap s;
  final LiveMatch live;
  @override
  Widget build(BuildContext context) {
    final me = s.me;
    String title;
    String sub;
    IconData icon;
    if (me == null) {
      title = 'Watching';
      sub = 'You are not in a team for this match.';
      icon = Icons.visibility_outlined;
    } else if (me.team == s.battingTeam) {
      if (s.nonStrikerId == me.id) {
        title = 'Non-striker\'s end';
        sub = 'You bat when the strike changes. Stay ready.';
        icon = Icons.directions_run_rounded;
      } else if (s.strikerId == me.id) {
        title = 'You are on strike';
        sub = 'Wait for the next ball.';
        icon = Icons.sports_cricket_rounded;
      } else {
        title = 'Padded up';
        sub = 'Your team is batting. Your skin is coming.';
        icon = Icons.hourglass_top_rounded;
      }
    } else if (s.bowlerId == me.id) {
      title = 'You are bowling this over';
      sub = 'Your controls appear when the next ball is ready.';
      icon = Icons.sports_baseball_rounded;
    } else {
      title = 'In the field';
      sub = '${s.player(s.bowlerId)?.name ?? 'A teammate'} is bowling. You may be called to bowl next over.';
      icon = Icons.shield_moon_outlined;
    }
    final myBat = me == null ? null : s.bat(me.id);
    final myBowl = me == null ? null : s.bowl(me.id);
    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: C.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(4)),
                child: Icon(icon, color: C.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: T.body(16, w: FontWeight.w700)),
                    Text(sub, style: T.body(12.5, color: C.muted)),
                  ],
                ),
              ),
            ],
          ),
          if (me != null) ...[
            const Divider(height: 24),
            Row(
              children: [
                _Mini('MY RUNS', '${myBat!.runs}'),
                _Mini('BALLS', '${myBat.balls}'),
                _Mini('WICKETS', '${myBowl!.wickets}'),
                _Mini('OVERS', myBowl.overs),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini(this.l, this.v);
  final String l, v;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Text(v, style: T.display(20)),
        const SizedBox(height: 2),
        Text(l, style: T.label().copyWith(fontSize: 9.5)),
      ],
    ),
  );
}

class _Done extends StatelessWidget {
  const _Done({required this.s});
  final Snap s;
  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.all(18),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.emoji_events_rounded, color: C.gold, size: 34),
        const SizedBox(height: 8),
        Text(s.result ?? 'Match over', textAlign: TextAlign.center, style: T.display(22)),
        const SizedBox(height: 14),
        GhostButton(label: 'Full scorecard', icon: Icons.table_chart_outlined, onTap: () => showScorecard(context, s)),
      ],
    ),
  );
}
