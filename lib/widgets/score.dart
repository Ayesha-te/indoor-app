import 'package:flutter/material.dart';

import '../match_model.dart';
import '../theme.dart';

Color chipColor(String kind) => switch (kind) {
  'four' => C.gold,
  'six' => C.six,
  'wicket' => C.red,
  'extra' => C.sky,
  'dot' => C.faint,
  'reball' => C.muted,
  _ => C.primary,
};

class BallChip extends StatelessWidget {
  const BallChip(this.b, {super.key, this.size = 34});
  final J b;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = ballChip(b);
    final color = chipColor(c.kind);
    final strong = c.kind == 'four' || c.kind == 'six' || c.kind == 'wicket';
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: strong ? color : color.withValues(alpha: 0.14),
        border: Border.all(color: color.withValues(alpha: strong ? 1 : 0.5), width: 1.4),
      ),
      child: Text(
        c.text,
        style: T.display(c.text.length > 2 ? size * 0.3 : size * 0.42, color: strong ? C.bg : color, w: FontWeight.w800),
      ),
    );
  }
}

class EmptyChip extends StatelessWidget {
  const EmptyChip({super.key, this.size = 34});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: C.line, width: 1.4),
    ),
  );
}

/// The six (or more) balls of the current over.
class OverStrip extends StatelessWidget {
  const OverStrip(this.s, {super.key, this.size = 34});
  final Snap s;
  final double size;
  @override
  Widget build(BuildContext context) {
    final balls = s.thisOver;
    final left = s.ballsLeft;
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [
        for (final b in balls) BallChip(b, size: size),
        for (var k = 0; k < left; k++) EmptyChip(size: size),
      ],
    );
  }
}

/// Big score block: team, total, overs, run rate, target.
class ScoreHeader extends StatelessWidget {
  const ScoreHeader(this.s, {super.key, this.showOver = true});
  final Snap s;
  final bool showOver;
  @override
  Widget build(BuildContext context) {
    final bt = s.battingTeam;
    final target = s.target;
    final other = s.innings.length > 1 ? s.scores[s.bowlingTeam] : null;
    return Panel(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _TeamBadge(s.teamShort(bt), color: C.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  s.teamName(bt),
                  overflow: TextOverflow.ellipsis,
                  style: T.body(15, w: FontWeight.w700),
                ),
              ),
              if (s.isLive) const LiveDot() else if (s.isDone) const Pill('Final', color: C.muted),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${s.total}', style: T.display(52, w: FontWeight.w800)),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('/ ${s.wickets}', style: T.display(24, color: C.muted)),
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${s.oversText} / ${s.totalOvers}', style: T.display(22)),
                  const SizedBox(height: 2),
                  Text('OVERS · RR ${s.runRate.toStringAsFixed(2)}', style: T.label()),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Pill('Skin ${s.skin + 1} of ${s.skins}', color: C.sky),
              const SizedBox(width: 8),
              Pill('Innings ${s.currentIdx + 1}', color: C.muted),
              const Spacer(),
              if (target != null)
                Text(
                  'Need ${target['need']} · target ${target['runs']}',
                  style: T.body(13, color: C.gold, w: FontWeight.w700),
                )
              else if (other != null)
                Text('${s.teamShort(s.bowlingTeam)} $other', style: T.body(13, color: C.muted)),
            ],
          ),
          if (showOver) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Text('This over', style: T.label()),
                const SizedBox(width: 12),
                Expanded(child: OverStrip(s, size: 30)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TeamBadge extends StatelessWidget {
  const _TeamBadge(this.short, {required this.color});
  final String short;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 36,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(4),
      gradient: LinearGradient(colors: [color.withValues(alpha: 0.35), color.withValues(alpha: 0.12)]),
      border: Border.all(color: color.withValues(alpha: 0.5)),
    ),
    child: Text(
      short,
      style: T.display(12, color: color, w: FontWeight.w800),
    ),
  );
}

class Avatar extends StatelessWidget {
  const Avatar(this.p, {super.key, this.size = 36, this.color = C.primary});
  final Player? p;
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final bot = p?.bot ?? false;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: bot ? [C.surface2, C.line] : [color, Color.lerp(color, Colors.black, 0.45)!],
        ),
      ),
      child: bot
          ? Icon(Icons.smart_toy_outlined, size: size * 0.5, color: C.muted)
          : Text(
              p?.initials ?? '?',
              style: T.display(size * 0.38, color: C.bg, w: FontWeight.w800),
            ),
    );
  }
}

/// Striker, non-striker and bowler with their figures.
class CreasePanel extends StatelessWidget {
  const CreasePanel(this.s, {super.key});
  final Snap s;
  @override
  Widget build(BuildContext context) {
    final st = s.player(s.strikerId);
    final ns = s.player(s.nonStrikerId);
    final bw = s.player(s.bowlerId);
    Widget batRow(Player? p, bool strike) {
      final l = s.bat(p?.id);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Avatar(p, size: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      p?.name ?? '—',
                      overflow: TextOverflow.ellipsis,
                      style: T.body(14, w: strike ? FontWeight.w700 : FontWeight.w500),
                    ),
                  ),
                  if (strike) ...[const SizedBox(width: 6), const Icon(Icons.sports_cricket, size: 14, color: C.primary)],
                ],
              ),
            ),
            Text('${l.runs}', style: T.display(18)),
            const SizedBox(width: 4),
            SizedBox(
              width: 34,
              child: Text('(${l.balls})', style: T.body(12, color: C.muted)),
            ),
          ],
        ),
      );
    }

    final bl = s.bowl(bw?.id);
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('At the crease', style: T.label()),
          const SizedBox(height: 4),
          batRow(st, true),
          batRow(ns, false),
          const Divider(height: 18),
          Row(
            children: [
              Avatar(bw, size: 32, color: C.sky),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  bw?.name ?? '—',
                  overflow: TextOverflow.ellipsis,
                  style: T.body(14, w: FontWeight.w600),
                ),
              ),
              Text('${bl.wickets}-${bl.conceded}', style: T.display(18)),
              const SizedBox(width: 6),
              SizedBox(
                width: 34,
                child: Text('(${bl.overs})', style: T.body(12, color: C.muted)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Result headline that pops over the pitch.
class ResultBanner extends StatelessWidget {
  const ResultBanner(this.r, {super.key, this.big = false});
  final J r;
  final bool big;
  @override
  Widget build(BuildContext context) {
    final code = r['code'] as String? ?? '';
    final color = switch (code) {
      '4' => C.gold,
      '6' => C.six,
      'B' || 'C' || 'S' || 'R' || 'M' || 'H' || 'T' || 'D' => C.red,
      'W' || 'N' || 'LS' || 'V' => C.sky,
      _ => C.primary,
    };
    final timing = r['timing'] as String?;
    return TweenAnimationBuilder<double>(
      key: ValueKey(r['id']),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      builder: (context, v, child) => Transform.scale(
        scale: 0.7 + 0.3 * v,
        child: Opacity(opacity: v.clamp(0, 1), child: child),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Frost(
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: big ? 28 : 20, vertical: big ? 18 : 12),
            decoration: BoxDecoration(
              color: C.bg.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: color.withValues(alpha: 0.7), width: 1.5),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  r['headline'] as String? ?? '',
                  style: T.display(big ? 46 : 32, color: color, w: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                Text(
                  r['text'] as String? ?? '',
                  textAlign: TextAlign.center,
                  style: T.body(big ? 16 : 13, color: C.text),
                ),
                if (timing != null && timing != 'none') ...[
                  const SizedBox(height: 8),
                  Pill(
                    'Timing: $timing',
                    color: timing == 'perfect'
                        ? C.primary
                        : timing == 'good'
                        ? C.gold
                        : C.red,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
