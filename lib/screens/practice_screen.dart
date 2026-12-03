import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../match_model.dart';
import '../practice/engine.dart';
import '../theme.dart';
import '../widgets/controls.dart';
import '../widgets/pitch.dart';
import '../widgets/score.dart';

/// Practice against the computer. Runs fully on the device, no server needed.
class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key});
  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  final engine = Engine();
  final focus = FocusNode();
  String? mode; // bat | bowl
  int overs = 2;
  String phase = 'idle'; // idle | ready | flight | result | done
  final balls = <J>[];
  int total = 0, wickets = 0, legal = 0, fours = 0, sixes = 0, perfects = 0;

  // current ball
  Delivery? delivery;
  String? extra;
  BallFlight? flight;
  int? swungAt;
  String shot = 'drive';
  BallHit? hit;
  J? result;
  Timer? timer;
  int ballNo = 0;

  // bowler choices
  String kind = 'fast', line = 'off', length = 'good';

  int now() => DateTime.now().millisecondsSinceEpoch;

  @override
  void dispose() {
    timer?.cancel();
    focus.dispose();
    super.dispose();
  }

  void begin(String m) {
    setState(() {
      mode = m;
      balls.clear();
      total = wickets = legal = fours = sixes = perfects = 0;
      result = null;
      hit = null;
    });
    nextBall();
  }

  void nextBall() {
    timer?.cancel();
    if (legal >= overs * 6) {
      setState(() => phase = 'done');
      return;
    }
    setState(() {
      phase = 'ready';
      flight = null;
      swungAt = null;
      result = null;
      hit = null;
    });
    if (mode == 'bat') {
      timer = Timer(const Duration(milliseconds: 1300), () => release(engine.botDelivery()));
    }
  }

  void release(Delivery d) {
    delivery = d;
    extra = engine.rollExtra(d.kind);
    final ms = flightMs[d.kind]!;
    ballNo++;
    setState(() {
      phase = 'flight';
      flight = BallFlight(id: 'p$ballNo', kind: d.kind, line: d.line, length: d.length, releasedAt: now(), flightMs: ms);
    });
    if (mode == 'bowl') {
      final sw = engine.botSwing(d);
      timer = Timer(Duration(milliseconds: ms + 150), () => settle(extra == 'W' ? null : sw.shot, extra == 'W' ? null : sw.err));
    } else {
      final ok = windowsFor(d.kind)['ok']!;
      timer = Timer(Duration(milliseconds: ms + ok + 350), () => settle(null, null));
    }
  }

  void swing() {
    if (phase != 'flight' || swungAt != null || mode != 'bat' || extra == 'W') return;
    final t = now();
    swungAt = t;
    final err = (t - flight!.releasedAt - flight!.flightMs).toDouble();
    timer?.cancel();
    final wait = (flight!.releasedAt + flight!.flightMs + 150 - t).clamp(0, 5000);
    setState(() {});
    timer = Timer(Duration(milliseconds: wait), () => settle(shot, err));
  }

  void settle(String? s, double? err) {
    final o = engine.resolve(delivery!, extra, s, err);
    final kindTag = o.isWicket
        ? 'dismissal'
        : o.isExtra
        ? 'extra'
        : 'run';
    final b = {'code': o.code, 'kind': kindTag, 'value': o.value};
    setState(() {
      balls.add(b);
      total += o.value;
      legal++;
      if (o.isWicket) wickets++;
      if (o.code == '4') fours++;
      if (o.code == '6') sixes++;
      if (o.timing == 'perfect') perfects++;
      phase = 'result';
      flight = null;
      hit = BallHit(code: o.code, shot: o.shot, at: now());
      result = {'id': 'r$ballNo', 'code': o.code, 'headline': o.headline, 'text': _describe(o), 'timing': o.timing};
    });
    timer = Timer(const Duration(milliseconds: 2200), nextBall);
  }

  String _describe(Outcome o) {
    final who = mode == 'bat' ? 'You' : 'The batter';
    final shotName = o.shot == null ? 'plays' : '${o.shot}s';
    return switch (o.code) {
      'W' => 'Wide ball. +2',
      'N' => 'No ball. +${2 + o.extraRuns}',
      'B' => mode == 'bat' ? 'Bowled! Watch the line. −5' : 'Through the gate! Bowled. −5',
      'C' => '$who $shotName it in the air. Caught! −5',
      'S' => 'Beaten by the spin. Stumped! −5',
      'R' => 'Run out going for a quick one. −5',
      '0' => o.shot == null ? 'Left alone. Dot ball.' : 'No gap found.',
      _ => '$who $shotName for ${o.code}.',
    };
  }

  @override
  Widget build(BuildContext context) {
    // Balls of the over in progress (keep the finished over on screen while its last result shows).
    final shown = phase == 'result' || phase == 'done' ? balls.length - 1 : balls.length;
    final current = balls.isEmpty ? <J>[] : balls.sublist((shown.clamp(0, balls.length) ~/ 6) * 6);
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: KeyboardListener(
            focusNode: focus,
            autofocus: true,
            onKeyEvent: (e) {
              if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.space) swing();
            },
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded)),
                    Expanded(
                      child: Text('Practice', style: T.body(17, w: FontWeight.w700)),
                    ),
                    if (mode != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Pill(mode == 'bat' ? 'Batting vs computer' : 'Bowling vs computer', color: C.primary),
                      ),
                  ],
                ),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: mode == null ? _setup() : _game(current)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _setup() {
    Widget choice(String m, IconData icon, String title, String sub, Color color) => Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: () => begin(m),
        child: Panel(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(4)),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: T.display(22)),
                    const SizedBox(height: 3),
                    Text(sub, style: T.body(13, color: C.muted)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: C.muted),
            ],
          ),
        ),
      ),
    );
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Choose your role', style: T.display(30)),
        const SizedBox(height: 6),
        Text('Same rules as online matches. Indoor scoring: wides and no-balls +2, a wicket costs 5 runs.', style: T.body(14, color: C.muted)),
        const SizedBox(height: 20),
        choice('bat', Icons.sports_cricket_rounded, 'Bat', 'Pick a shot, tap at the perfect moment', C.primary),
        const SizedBox(height: 12),
        choice('bowl', Icons.sports_baseball_rounded, 'Bowl', 'Pace, line and length to beat the bat', C.sky),
        const SizedBox(height: 20),
        ChoiceRow<int>(
          label: 'Length of game',
          options: const {1: ('1 over', null), 2: ('2 overs', null), 4: ('4 overs', null)},
          value: overs,
          onChanged: (v) => setState(() => overs = v),
        ),
      ],
    );
  }

  Widget _game(List<J> current) {
    Widget panel;
    if (phase == 'done') {
      panel = Panel(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(mode == 'bat' ? 'You scored $total' : 'You conceded $total', textAlign: TextAlign.center, style: T.display(30)),
            const SizedBox(height: 8),
            Text(
              '$wickets wickets · $fours fours · $sixes sixes${mode == 'bat' ? ' · $perfects perfect hits' : ''}',
              textAlign: TextAlign.center,
              style: T.body(14, color: C.muted),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: GhostButton(label: 'Switch role', onTap: () => begin(mode == 'bat' ? 'bowl' : 'bat')),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PrimaryButton(label: 'Play again', onTap: () => begin(mode!)),
                ),
              ],
            ),
          ],
        ),
      );
    } else if (mode == 'bowl') {
      panel = BowlControls(
        kind: kind,
        line: line,
        length: length,
        onKind: (v) => setState(() => kind = v),
        onLine: (v) => setState(() => line = v),
        onLength: (v) => setState(() => length = v),
        stamina: 1 - (legal / (overs * 6 + 3)),
        onBowl: phase == 'ready' ? () => release(Delivery(kind, line, length)) : null,
      );
    } else {
      panel = BatControls(
        shot: shot,
        onShot: (v) => setState(() => shot = v),
        onSwing: phase == 'flight' && swungAt == null ? swing : null,
        clock: now,
        flight: flight,
        windows: delivery == null ? null : windowsFor(delivery!.kind),
        swungAt: swungAt,
        waiting: phase == 'ready',
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: Panel(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Text('$total', style: T.display(34, w: FontWeight.w800)),
                Padding(
                  padding: const EdgeInsets.only(top: 10, left: 4),
                  child: Text('/$wickets', style: T.display(18, color: C.muted)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [for (final b in current) BallChip(b, size: 26), for (var k = current.length; k < 6; k++) const EmptyChip(size: 26)],
                  ),
                ),
                Text('${legal ~/ 6}.${legal % 6}/$overs', style: T.display(18)),
              ],
            ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: GestureDetector(
                onTap: swing,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PitchView(clock: now, flight: flight, hit: hit, showZone: mode == 'bat'),
                    if (phase == 'ready' && mode == 'bat')
                      Positioned(
                        top: 14,
                        left: 0,
                        right: 0,
                        child: Center(child: Pill('Computer is running in…', color: C.gold)),
                      ),
                    if (phase == 'ready' && mode == 'bowl')
                      Positioned(
                        top: 14,
                        left: 0,
                        right: 0,
                        child: Center(child: Pill('Pick your delivery and bowl', color: C.sky)),
                      ),
                    if (result != null) Center(child: ResultBanner(result!)),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 14), child: panel),
      ],
    );
  }
}
