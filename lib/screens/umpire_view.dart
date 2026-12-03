import 'package:flutter/material.dart';

import '../api.dart';
import '../live.dart';
import '../match_model.dart';
import '../theme.dart';
import '../widgets/pitch.dart';
import '../widgets/score.dart';
import 'match_screen.dart';
import 'player_view.dart';

/// The match referee: watches every ball, holds the official score, can step in.
class UmpireView extends StatefulWidget {
  const UmpireView({super.key, required this.live});
  final LiveMatch live;
  @override
  State<UmpireView> createState() => _UmpireViewState();
}

class _UmpireViewState extends State<UmpireView> with HitTracker {
  String? busy;
  LiveMatch get live => widget.live;

  Future<void> run(String key, Future<void> Function() f, {String? done}) async {
    setState(() => busy = key);
    try {
      await f();
      if (done != null && mounted) toast(context, done);
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => busy = null);
    }
  }

  Future<bool> confirm(String title, String body, String action) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: C.surface,
        title: Text(title, style: T.display(20)),
        content: Text(body, style: T.body(14, color: C.muted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: C.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return r == true;
  }

  void pickBowler(Snap s) {
    showModalBottomSheet(
      context: context,
      backgroundColor: C.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(6))),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(20),
          children: [
            Text('Change the bowler', style: T.display(22)),
            const SizedBox(height: 4),
            Text('Replaces the bowler for the current over.', style: T.body(13, color: C.muted)),
            const SizedBox(height: 12),
            for (final p in s.players(s.bowlingTeam))
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Avatar(p, size: 36, color: C.sky),
                title: Text(p.name, style: T.body(15, w: FontWeight.w600)),
                subtitle: Text('${s.bowl(p.id).overs} overs · ${s.bowl(p.id).wickets} wkts', style: T.body(12, color: C.muted)),
                trailing: p.id == s.bowlerId ? const Pill('Bowling', color: C.sky) : null,
                onTap: () {
                  Navigator.pop(ctx);
                  run('bowler', () => live.act('bowler', {'playerId': p.id}), done: '${p.name} is now bowling');
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = live.snap!;
    trackHit(s);
    final wide = MediaQuery.of(context).size.width >= 980;
    final canScore = s.stage == 'live' && (s.paused || !s.autoplay);

    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScoreHeader(s),
        const SizedBox(height: 14),
        SizedBox(
          height: wide ? 360 : 250,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Stack(
              fit: StackFit.expand,
              children: [
                PitchView(clock: () => live.serverNow, flight: flightOf(s), hit: hit, compact: true),
                Positioned(
                  top: 12,
                  left: 12,
                  child: Pill(phaseLabel(s), color: s.paused ? C.gold : C.primary, icon: s.paused ? Icons.pause_rounded : Icons.circle),
                ),
                if (s.phase == 'result' && s.lastResult != null) Center(child: ResultBanner(s.lastResult!)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        CreasePanel(s),
      ],
    );

    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Match control', style: T.label()),
              const SizedBox(height: 12),
              if (s.isDone)
                Text(s.result ?? 'Match over', style: T.display(20, color: C.gold))
              else ...[
                s.paused
                    ? PrimaryButton(
                        label: 'Resume match',
                        icon: Icons.play_arrow_rounded,
                        busy: busy == 'resume',
                        onTap: () => run('resume', () => live.act('resume')),
                      )
                    : PrimaryButton(
                        label: 'Pause match',
                        icon: Icons.pause_rounded,
                        color: C.gold,
                        busy: busy == 'pause',
                        onTap: () => run('pause', () => live.act('pause')),
                      ),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 3.2,
                  children: [
                    GhostButton(
                      dense: true,
                      label: 'Undo last ball',
                      icon: Icons.undo_rounded,
                      onTap: busy != null ? null : () => run('undo', () => live.act('undo'), done: 'Last ball removed'),
                    ),
                    GhostButton(
                      dense: true,
                      label: 'Extra ball',
                      icon: Icons.add_circle_outline_rounded,
                      onTap: busy != null ? null : () => run('extra', () => live.act('extra-ball'), done: 'Extra ball added'),
                    ),
                    GhostButton(
                      dense: true,
                      label: 'Swap strike',
                      icon: Icons.swap_horiz_rounded,
                      onTap: busy != null ? null : () => run('swap', () => live.act('swap-strike'), done: 'Strike swapped'),
                    ),
                    GhostButton(dense: true, label: 'Change bowler', icon: Icons.sports_baseball_outlined, onTap: busy != null ? null : () => pickBowler(s)),
                  ],
                ),
                const SizedBox(height: 10),
                GhostButton(
                  label: 'End match now',
                  icon: Icons.stop_circle_outlined,
                  color: C.red,
                  onTap: busy != null
                      ? null
                      : () async {
                          if (await confirm('End the match?', 'The match stops here and the current score becomes the final result.', 'End match')) {
                            run('end', () => live.act('end'));
                          }
                        },
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (!s.isDone)
          _ScorePad(
            enabled: canScore && busy == null,
            autoplay: s.autoplay,
            onScore: (code) => run('score', () => live.act('score', {'code': code, if (code == 'R') 'dismissalBatterId': s.strikerId})),
          ),
        if (!s.isDone) const SizedBox(height: 14),
        _BallLog(s),
        const SizedBox(height: 14),
        Panel(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: ShareLinks(code: s.code),
        ),
      ],
    );

    return Scaffold(
      body: Backdrop(
        glow: C.gold,
        child: SafeArea(
          child: Column(
            children: [
              MatchTopBar(
                live: live,
                title: 'Umpire · ${s.name}',
                actions: [IconButton(onPressed: () => showScorecard(context, s), icon: const Icon(Icons.table_chart_outlined), tooltip: 'Scorecard')],
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1280),
                    child: wide
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 6,
                                  child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 24), child: left),
                                ),
                                const SizedBox(width: 18),
                                Expanded(
                                  flex: 5,
                                  child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 24), child: controls),
                                ),
                              ],
                            ),
                          )
                        : ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 30), children: [left, const SizedBox(height: 14), controls]),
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

class _ScorePad extends StatelessWidget {
  const _ScorePad({required this.enabled, required this.autoplay, required this.onScore});
  final bool enabled, autoplay;
  final ValueChanged<String> onScore;
  @override
  Widget build(BuildContext context) {
    const runs = ['0', '1', '2', '3', '4', '5', '6'];
    const extras = [('W', 'Wide'), ('N', 'No ball')];
    const outs = [('B', 'Bowled'), ('C', 'Caught'), ('S', 'Stumped'), ('R', 'Run out')];
    Widget key(String label, String code, Color color) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Material(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(4),
          child: InkWell(
            borderRadius: BorderRadius.circular(4),
            onTap: enabled ? () => onScore(code) : null,
            child: Container(
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: color.withValues(alpha: 0.35)),
              ),
              child: Text(
                label,
                style: T.body(label.length > 2 ? 12.5 : 16, color: color, w: FontWeight.w800),
              ),
            ),
          ),
        ),
      ),
    );
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: Panel(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text('Score by hand', style: T.label()),
                const Spacer(),
                if (!enabled && autoplay) Text('Pause the match first', style: T.body(12, color: C.muted)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final r in runs)
                  key(
                    r,
                    r,
                    r == '4'
                        ? C.gold
                        : r == '6'
                        ? C.six
                        : C.primary,
                  ),
              ],
            ),
            Row(children: [for (final e in extras) key(e.$2, e.$1, C.sky)]),
            Row(children: [for (final o in outs) key(o.$2, o.$1, C.red)]),
          ],
        ),
      ),
    );
  }
}

class _BallLog extends StatelessWidget {
  const _BallLog(this.s);
  final Snap s;
  @override
  Widget build(BuildContext context) {
    final inn = s.inn;
    final balls = ((inn?['balls'] as List?) ?? []).cast<J>().reversed.take(30).toList();
    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Ball by ball', style: T.label()),
          const SizedBox(height: 8),
          if (balls.isEmpty) Text('Waiting for the first ball.', style: T.body(13, color: C.muted)),
          for (final b in balls)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    child: Text('S${(b['skin'] as num) + 1}·${(b['over'] as num) + 1}', style: T.body(12, color: C.faint)),
                  ),
                  BallChip(b, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${s.player(b['bowlerId'] as String?)?.name ?? '?'} to ${s.player(b['strikerId'] as String?)?.name ?? '?'}',
                      overflow: TextOverflow.ellipsis,
                      style: T.body(13),
                    ),
                  ),
                  Text(
                    b['label'] as String? ?? '',
                    style: T.body(12.5, color: C.muted, w: FontWeight.w600),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
