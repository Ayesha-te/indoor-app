import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../live.dart';
import '../match_model.dart';
import '../theme.dart';
import '../widgets/controls.dart';
import '../widgets/score.dart';
import 'match_screen.dart';

/// Before the first ball: teams, invites, bots and the start button.
class LobbyView extends StatefulWidget {
  const LobbyView({super.key, required this.live});
  final LiveMatch live;
  @override
  State<LobbyView> createState() => _LobbyViewState();
}

class _LobbyViewState extends State<LobbyView> {
  String skill = 'normal';
  String? busy;

  LiveMatch get live => widget.live;

  Future<void> run(String key, Future<void> Function() f) async {
    setState(() => busy = key);
    try {
      await f();
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = live.snap!;
    final umpire = live.role == 'umpire';
    final me = s.me;
    final ready = s.players(0).length >= s.required && s.players(1).length >= s.required;
    final wide = MediaQuery.of(context).size.width > 820;

    final teams = [
      for (var t = 0; t < 2; t++)
        _TeamCard(
          s: s,
          team: t,
          umpire: umpire,
          mine: me?.team == t,
          busy: busy,
          onJoin: umpire ? null : () => run('join$t', () => live.act('team', {'team': t})),
          onAddBot: umpire ? () => run('bot$t', () => live.act('bot', {'team': t, 'skill': skill})) : null,
          onRemove: umpire ? (id) => run('rm$id', () => live.act('remove', {'playerId': id})) : null,
        ),
    ];

    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Column(
            children: [
              MatchTopBar(live: live, title: s.name),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 980),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
                      children: [
                        _CodeCard(s: s, umpire: umpire),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            Pill(plural(s.skins, 'skin'), color: C.sky),
                            Pill('${plural(s.oversPerSkin, 'over')} per skin', color: C.sky),
                            Pill('${plural(s.oversPerPlayer, 'over')} per bowler', color: C.sky),
                            Pill('${s.required} players per team', color: C.gold),
                            Pill(s.autoplay ? 'Automatic play' : 'Umpire scoring', color: C.muted),
                          ],
                        ),
                        const SizedBox(height: 16),
                        if (wide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: teams[0]),
                              const SizedBox(width: 16),
                              Expanded(child: teams[1]),
                            ],
                          )
                        else ...[
                          teams[0],
                          const SizedBox(height: 14),
                          teams[1],
                        ],
                        const SizedBox(height: 18),
                        if (umpire) ...[
                          Panel(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text('Computer players', style: T.label()),
                                const SizedBox(height: 10),
                                ChoiceRow<String>(
                                  label: '',
                                  options: const {
                                    'easy': ('Easy', Icons.sentiment_satisfied_alt_rounded),
                                    'normal': ('Normal', Icons.adjust_rounded),
                                    'hard': ('Hard', Icons.local_fire_department_outlined),
                                  },
                                  value: skill,
                                  onChanged: (v) => setState(() => skill = v),
                                ),
                                const SizedBox(height: 12),
                                GhostButton(
                                  label: busy == 'fill' ? 'Filling…' : 'Fill empty spots with bots',
                                  icon: Icons.smart_toy_outlined,
                                  onTap: busy != null ? null : () => run('fill', () => live.act('fill-bots', {'skill': skill})),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (!ready)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Text(
                                'Each team needs ${s.required} players to start.',
                                textAlign: TextAlign.center,
                                style: T.body(13, color: C.muted),
                              ),
                            ),
                          PrimaryButton(
                            label: 'Start match',
                            icon: Icons.play_arrow_rounded,
                            busy: busy == 'start',
                            onTap: ready ? () => run('start', () => live.act('start')) : null,
                          ),
                        ] else
                          Panel(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                    me == null ? 'Pick a team to join the match.' : 'You are in ${s.teamName(me.team)}. Waiting for ${s.umpireName} to start…',
                                    style: T.body(14),
                                  ),
                                ),
                                if (me != null)
                                  TextButton(
                                    onPressed: () => run('leave', () => live.act('leave')),
                                    child: Text(
                                      'Leave',
                                      style: T.body(13, color: C.red, w: FontWeight.w700),
                                    ),
                                  ),
                              ],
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
    );
  }
}

class _CodeCard extends StatelessWidget {
  const _CodeCard({required this.s, required this.umpire});
  final Snap s;
  final bool umpire;
  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Match code', style: T.label()),
                    const SizedBox(height: 6),
                    Text(
                      s.code,
                      style: T.display(40, color: C.primary, w: FontWeight.w800).copyWith(letterSpacing: 6),
                    ),
                  ],
                ),
              ),
              GhostButton(
                label: 'Copy',
                icon: Icons.copy_rounded,
                dense: true,
                onTap: () {
                  Clipboard.setData(ClipboardData(text: s.code));
                  toast(context, 'Code copied');
                },
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(umpire ? 'Share this code so players can join. You are the umpire.' : 'Umpire: ${s.umpireName}', style: T.body(13, color: C.muted)),
          const Divider(height: 26),
          ShareLinks(code: s.code),
        ],
      ),
    );
  }
}

class _TeamCard extends StatelessWidget {
  const _TeamCard({
    required this.s,
    required this.team,
    required this.umpire,
    required this.mine,
    required this.busy,
    this.onJoin,
    this.onAddBot,
    this.onRemove,
  });
  final Snap s;
  final int team;
  final bool umpire, mine;
  final String? busy;
  final VoidCallback? onJoin, onAddBot;
  final void Function(String id)? onRemove;

  @override
  Widget build(BuildContext context) {
    final players = s.players(team);
    final color = team == 0 ? C.primary : C.sky;
    final need = s.required;
    return Panel(
      border: mine ? color.withValues(alpha: 0.6) : null,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(s.teamName(team), style: T.body(17, w: FontWeight.w800)),
              ),
              Text('${players.length}/$need', style: T.display(18, color: players.length >= need ? color : C.muted)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: (players.length / need).clamp(0, 1), minHeight: 4, backgroundColor: C.line, color: color),
          ),
          const SizedBox(height: 10),
          if (players.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'No players yet',
                textAlign: TextAlign.center,
                style: T.body(13, color: C.faint),
              ),
            ),
          for (final p in players)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Avatar(p, size: 34, color: color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.name,
                          overflow: TextOverflow.ellipsis,
                          style: T.body(14, w: FontWeight.w600),
                        ),
                        if (p.bot) Text('Computer · ${p.skill}', style: T.body(11.5, color: C.muted)),
                        if (p.userId == Api.i.user?.id)
                          Text(
                            'You',
                            style: T.body(11.5, color: color, w: FontWeight.w700),
                          ),
                      ],
                    ),
                  ),
                  if (onRemove != null)
                    IconButton(
                      onPressed: busy != null ? null : () => onRemove!(p.id),
                      icon: const Icon(Icons.close_rounded, size: 18, color: C.muted),
                      tooltip: 'Remove',
                    ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          if (onJoin != null && !mine)
            GhostButton(label: 'Join ${s.teamName(team)}', icon: Icons.login_rounded, color: color, onTap: busy != null ? null : onJoin),
          if (onAddBot != null) GhostButton(label: 'Add a bot', icon: Icons.add_rounded, dense: true, onTap: busy != null ? null : onAddBot),
        ],
      ),
    );
  }
}
