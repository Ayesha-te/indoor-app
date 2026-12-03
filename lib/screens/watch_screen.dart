import 'dart:async';

import 'package:flutter/material.dart';

import '../live.dart';
import '../match_model.dart';
import '../theme.dart';
import '../widgets/pitch.dart';
import '../widgets/score.dart';
import 'broadcast_screen.dart';
import 'match_screen.dart';
import 'player_view.dart';

/// Public audience page, opened by code or link. No sign-in needed.
class WatchScreen extends StatefulWidget {
  const WatchScreen({super.key, required this.code});
  final String code;
  @override
  State<WatchScreen> createState() => _WatchScreenState();
}

class _WatchScreenState extends State<WatchScreen> {
  late final LiveMatch live = LiveMatch(code: widget.code.toUpperCase())..start();
  @override
  void dispose() {
    live.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: live,
    builder: (context, _) {
      if (live.snap == null) {
        return Scaffold(
          appBar: AppBar(),
          body: Backdrop(
            child: Center(
              child: live.error != null ? Text(live.error!, style: T.body(15, color: C.red)) : const CircularProgressIndicator(),
            ),
          ),
        );
      }
      return AudienceView(live: live);
    },
  );
}

/// Read-only live view for friends, family and fans.
class AudienceView extends StatefulWidget {
  const AudienceView({super.key, required this.live});
  final LiveMatch live;
  @override
  State<AudienceView> createState() => _AudienceViewState();
}

class _AudienceViewState extends State<AudienceView> with HitTracker {
  StreamSubscription<J>? sub;
  J? moment;
  Timer? momentTimer;

  @override
  void initState() {
    super.initState();
    sub = widget.live.results.listen((r) {
      final code = r['code'] as String? ?? '';
      if (code == '4' || code == '6' || const {'B', 'C', 'S', 'R', 'M', 'H', 'T', 'D'}.contains(code)) {
        setState(() => moment = r);
        momentTimer?.cancel();
        momentTimer = Timer(const Duration(milliseconds: 2600), () {
          if (mounted) setState(() => moment = null);
        });
      }
    });
  }

  @override
  void dispose() {
    sub?.cancel();
    momentTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final live = widget.live;
    final s = live.snap!;
    trackHit(s);
    final wide = MediaQuery.of(context).size.width >= 980;

    Widget content;
    if (s.stage == 'setup') {
      content = ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Panel(
            child: Column(
              children: [
                const Icon(Icons.schedule_rounded, color: C.gold, size: 36),
                const SizedBox(height: 10),
                Text('Starting soon', style: T.display(26)),
                const SizedBox(height: 6),
                Text('${s.teamName(0)} vs ${s.teamName(1)}', style: T.body(15, color: C.muted)),
                const SizedBox(height: 4),
                Text(
                  'This page updates by itself when the first ball is bowled.',
                  textAlign: TextAlign.center,
                  style: T.body(13, color: C.faint),
                ),
              ],
            ),
          ),
        ],
      );
    } else {
      final pitch = SizedBox(
        height: wide ? 380 : 260,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Stack(
            fit: StackFit.expand,
            children: [
              PitchView(clock: () => live.serverNow, flight: flightOf(s), hit: hit, compact: true),
              Positioned(top: 12, left: 12, child: Pill(phaseLabel(s), color: C.primary)),
              if (s.phase == 'result' && s.lastResult != null) Center(child: ResultBanner(s.lastResult!)),
            ],
          ),
        ),
      );
      final side = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (s.isDone) ...[
            Panel(
              color: C.gold.withValues(alpha: 0.08),
              border: C.gold.withValues(alpha: 0.4),
              child: Column(
                children: [
                  const Icon(Icons.emoji_events_rounded, color: C.gold, size: 34),
                  const SizedBox(height: 6),
                  Text(s.result ?? 'Match over', textAlign: TextAlign.center, style: T.display(22)),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Scorecard(s),
          ] else ...[
            CreasePanel(s),
            const SizedBox(height: 14),
            _Moments(s),
          ],
        ],
      );
      final main = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [ScoreHeader(s), const SizedBox(height: 14), pitch]);
      content = wide
          ? SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 6, child: main),
                  const SizedBox(width: 18),
                  Expanded(flex: 4, child: side),
                ],
              ),
            )
          : ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 30), children: [main, const SizedBox(height: 14), side]);
    }

    return Scaffold(
      body: Backdrop(
        glow: C.six,
        child: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  MatchTopBar(
                    live: live,
                    title: s.name,
                    actions: [
                      IconButton(
                        tooltip: 'Broadcast view',
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BroadcastScreen(code: s.code))),
                        icon: const Icon(Icons.live_tv_rounded),
                      ),
                      IconButton(onPressed: () => showScorecard(context, s), icon: const Icon(Icons.table_chart_outlined), tooltip: 'Scorecard'),
                    ],
                  ),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1280), child: content),
                    ),
                  ),
                ],
              ),
              if (moment != null) Positioned.fill(child: IgnorePointer(child: _MomentOverlay(moment!))),
            ],
          ),
        ),
      ),
    );
  }
}

class _MomentOverlay extends StatelessWidget {
  const _MomentOverlay(this.r);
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
        ? 'FOUR!'
        : code == '6'
        ? 'SIX!'
        : 'WICKET!';
    return TweenAnimationBuilder<double>(
      key: ValueKey(r['id']),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 600),
      curve: Curves.elasticOut,
      builder: (_, v, child) => Container(
        color: color.withValues(alpha: 0.10 * v.clamp(0, 1)),
        alignment: Alignment.center,
        child: Transform.scale(scale: 0.5 + 0.5 * v, child: child),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            word,
            style: T.display(84, color: color, w: FontWeight.w900).copyWith(shadows: [Shadow(color: color.withValues(alpha: 0.6), blurRadius: 40)]),
          ),
          Text(r['text'] as String? ?? '', style: T.body(16)),
        ],
      ),
    );
  }
}

/// Fours, sixes and wickets from this innings, newest first.
class _Moments extends StatelessWidget {
  const _Moments(this.s);
  final Snap s;
  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    for (var i = s.innings.length - 1; i >= 0; i--) {
      final balls = ((s.innings[i]['balls'] as List?) ?? []).cast<J>();
      for (final b in balls.reversed) {
        final c = ballChip(b);
        if (c.kind != 'four' && c.kind != 'six' && c.kind != 'wicket') continue;
        final who = c.kind == 'wicket' ? s.player(b['bowlerId'] as String?)?.name : s.player(b['strikerId'] as String?)?.name;
        items.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                BallChip(b, size: 30),
                const SizedBox(width: 12),
                Expanded(child: Text(c.kind == 'wicket' ? '${b['label']} · wicket for ${who ?? '?'}' : '${who ?? '?'} hits a ${c.kind}', style: T.body(13.5))),
                Text('S${(b['skin'] as num) + 1}·${(b['over'] as num) + 1}', style: T.body(12, color: C.faint)),
              ],
            ),
          ),
        );
        if (items.length >= 8) break;
      }
      if (items.length >= 8) break;
    }
    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Big moments', style: T.label()),
          const SizedBox(height: 6),
          if (items.isEmpty) Text('Boundaries and wickets will show up here.', style: T.body(13, color: C.muted)),
          ...items,
        ],
      ),
    );
  }
}
