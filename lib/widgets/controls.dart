import 'package:flutter/material.dart';

import '../theme.dart';
import 'pitch.dart';

const kindInfo = {'fast': ('Fast', Icons.speed_rounded), 'medium': ('Swing', Icons.air_rounded), 'spin': ('Spin', Icons.cyclone_rounded)};
const lengthInfo = {'short': 'Bouncer', 'good': 'Good length', 'full': 'Yorker'};
const lineInfo = {'off': 'Off stump', 'middle': 'Middle', 'leg': 'Leg stump'};
const shotInfo = {
  'defend': ('Defend', Icons.shield_outlined),
  'drive': ('Drive', Icons.north_east_rounded),
  'pull': ('Pull', Icons.west_rounded),
  'sweep': ('Sweep', Icons.south_west_rounded),
  'loft': ('Loft', Icons.flight_takeoff_rounded),
};

class ChoiceRow<V> extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.color = C.primary,
  });
  final String label;
  final Map<V, (String, IconData?)> options;
  final V value;
  final ValueChanged<V> onChanged;
  final bool enabled;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label.isNotEmpty) ...[Text(label, style: T.label()), const SizedBox(height: 7)],
        Row(
          children: [
            for (final e in options.entries) ...[
              Expanded(
                child: GestureDetector(
                  onTap: enabled ? () => onChanged(e.key) : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    height: 46,
                    decoration: BoxDecoration(
                      color: value == e.key ? color.withValues(alpha: 0.16) : C.surface2,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: value == e.key ? color : C.line, width: value == e.key ? 1.5 : 1),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (e.value.$2 != null) ...[Icon(e.value.$2, size: 16, color: value == e.key ? color : C.muted), const SizedBox(width: 6)],
                        Flexible(
                          child: Text(
                            e.value.$1,
                            overflow: TextOverflow.ellipsis,
                            style: T.body(13, color: value == e.key ? C.text : C.muted, w: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (e.key != options.keys.last) const SizedBox(width: 8),
            ],
          ],
        ),
      ],
    );
  }
}

/// The bowler's panel: pace, length, line, a landing-spot map and the release button.
class BowlControls extends StatelessWidget {
  const BowlControls({
    super.key,
    required this.kind,
    required this.line,
    required this.length,
    required this.onKind,
    required this.onLine,
    required this.onLength,
    required this.onBowl,
    this.stamina = 1,
    this.secondsLeft,
    this.busy = false,
  });
  final String kind, line, length;
  final ValueChanged<String> onKind, onLine, onLength;
  final VoidCallback? onBowl;
  final double stamina; // 0..1
  final int? secondsLeft;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Icon(Icons.sports_baseball_rounded, size: 18, color: C.sky),
            const SizedBox(width: 8),
            Text('Your ball', style: T.label(color: C.sky)),
            const Spacer(),
            _Stamina(stamina),
            if (secondsLeft != null) ...[
              const SizedBox(width: 10),
              Pill('${secondsLeft}s', color: secondsLeft! <= 5 ? C.red : C.muted, icon: Icons.timer_outlined),
            ],
          ],
        ),
        const SizedBox(height: 12),
        ChoiceRow<String>(
          label: 'Delivery',
          options: {for (final e in kindInfo.entries) e.key: (e.value.$1, e.value.$2)},
          value: kind,
          onChanged: onKind,
          color: C.sky,
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                children: [
                  ChoiceRow<String>(
                    label: 'Length',
                    options: {for (final e in lengthInfo.entries) e.key: (e.value.split(' ').first, null)},
                    value: length,
                    onChanged: onLength,
                    color: C.sky,
                  ),
                  const SizedBox(height: 12),
                  ChoiceRow<String>(
                    label: 'Line',
                    options: const {'off': ('Off', null), 'middle': ('Middle', null), 'leg': ('Leg', null)},
                    value: line,
                    onChanged: onLine,
                    color: C.sky,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _TargetMap(
              line: line,
              length: length,
              onPick: (l, len) {
                onLine(l);
                onLength(len);
              },
            ),
          ],
        ),
        const SizedBox(height: 14),
        PrimaryButton(label: 'Bowl', icon: Icons.bolt_rounded, color: C.sky, onTap: onBowl, busy: busy, height: 58),
      ],
    );
  }
}

class _Stamina extends StatelessWidget {
  const _Stamina(this.v);
  final double v;
  @override
  Widget build(BuildContext context) {
    final color = v > 0.6
        ? C.primary
        : v > 0.3
        ? C.gold
        : C.red;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Stamina', style: T.label().copyWith(fontSize: 9.5)),
        const SizedBox(width: 6),
        Container(
          width: 64,
          height: 6,
          decoration: BoxDecoration(color: C.line, borderRadius: BorderRadius.circular(3)),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: v.clamp(0.05, 1),
            child: Container(
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
            ),
          ),
        ),
      ],
    );
  }
}

/// A 3x3 pitch map: tap where the ball should land.
class _TargetMap extends StatelessWidget {
  const _TargetMap({required this.line, required this.length, required this.onPick});
  final String line, length;
  final void Function(String line, String length) onPick;
  @override
  Widget build(BuildContext context) {
    const lines = ['leg', 'middle', 'off'];
    const lengths = ['short', 'good', 'full'];
    return Container(
      width: 96,
      height: 136,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFA08B62), Color(0xFFCDB585)]),
        border: Border.all(color: C.line),
      ),
      child: Column(
        children: [
          for (final len in lengths)
            Expanded(
              child: Row(
                children: [
                  for (final l in lines)
                    Expanded(
                      child: GestureDetector(
                        onTap: () => onPick(l, len),
                        child: Container(
                          margin: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            color: (l == line && len == length) ? C.red.withValues(alpha: 0.9) : Colors.black.withValues(alpha: 0.08),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                          ),
                          child: (l == line && len == length) ? const Icon(Icons.circle, size: 10, color: Colors.white) : null,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          Container(height: 3, margin: const EdgeInsets.only(top: 3), color: Colors.white.withValues(alpha: 0.8)),
        ],
      ),
    );
  }
}

/// The batter's panel: shot choice, timing marker and the swing button.
class BatControls extends StatelessWidget {
  const BatControls({
    super.key,
    required this.shot,
    required this.onShot,
    required this.onSwing,
    required this.clock,
    this.flight,
    this.windows,
    this.swungAt,
    this.waiting = false,
  });
  final String shot;
  final ValueChanged<String> onShot;
  final VoidCallback? onSwing;
  final int Function() clock;
  final BallFlight? flight;
  final Map<String, dynamic>? windows;
  final int? swungAt;
  final bool waiting;

  @override
  Widget build(BuildContext context) {
    final f = flight;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Icon(Icons.sports_cricket_rounded, size: 18, color: C.primary),
            const SizedBox(width: 8),
            Text('You are on strike', style: T.label(color: C.primary)),
            const Spacer(),
            if (waiting && f == null) Text('Bowler is choosing…', style: T.body(12.5, color: C.muted)),
          ],
        ),
        if (f != null) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Pill('${kindInfo[f.kind]?.$1 ?? f.kind} · ${lengthInfo[f.length]} · ${lineInfo[f.line]}', color: C.gold, icon: Icons.visibility_outlined),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            for (final e in shotInfo.entries) ...[
              Expanded(
                child: GestureDetector(
                  onTap: swungAt == null ? () => onShot(e.key) : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    height: 62,
                    decoration: BoxDecoration(
                      color: shot == e.key ? C.primary.withValues(alpha: 0.16) : C.surface2,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: shot == e.key ? C.primary : C.line, width: shot == e.key ? 1.5 : 1),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(e.value.$2, size: 19, color: shot == e.key ? C.primary : C.muted),
                        const SizedBox(height: 4),
                        Text(
                          e.value.$1,
                          style: T.body(12, color: shot == e.key ? C.text : C.muted, w: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (e.key != 'loft') const SizedBox(width: 7),
            ],
          ],
        ),
        const SizedBox(height: 14),
        TimingBar(clock: clock, flight: f, windows: windows, swungAt: swungAt),
        const SizedBox(height: 10),
        PrimaryButton(label: swungAt != null ? 'SWUNG' : 'SWING', icon: Icons.sports_cricket_rounded, onTap: onSwing, height: 64),
        const SizedBox(height: 6),
        Text(
          'Tap when the ball reaches the green band · Space bar works too',
          textAlign: TextAlign.center,
          style: T.body(11.5, color: C.faint),
        ),
      ],
    );
  }
}
