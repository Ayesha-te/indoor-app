// Offline practice engine. A Dart copy of the backend's ball rules (Game_backend/src/game/play.js),
// so practice feels exactly like an online match. Keep the two in step if the rules change.

import 'dart:math' as math;

const kinds = ['fast', 'medium', 'spin'];
const lines = ['off', 'middle', 'leg'];
const lengths = ['short', 'good', 'full'];
const shots = ['defend', 'drive', 'pull', 'sweep', 'loft'];
const flightMs = {'fast': 1100, 'medium': 1450, 'spin': 1800};

const _baseWindows = {'fast': (70, 150, 260), 'medium': (85, 185, 300), 'spin': (95, 200, 330)};

Map<String, int> windowsFor(String kind) {
  final w = _baseWindows[kind] ?? _baseWindows['medium']!;
  return {'perfect': (w.$1 * 1.2).round(), 'good': (w.$2 * 1.2).round(), 'ok': (w.$3 * 1.2).round()};
}

const _lenFit = {
  'defend': {'full': 0.85, 'good': 0.85, 'short': 0.8},
  'drive': {'full': 1.0, 'good': 0.62, 'short': 0.15},
  'pull': {'full': 0.12, 'good': 0.5, 'short': 1.0},
  'sweep': {'full': 0.45, 'good': 0.9, 'short': 0.6},
  'loft': {'full': 0.9, 'good': 0.7, 'short': 0.4},
};
const _lineFit = {
  'defend': {'off': 0.9, 'middle': 1.0, 'leg': 0.9},
  'drive': {'off': 1.0, 'middle': 0.88, 'leg': 0.5},
  'pull': {'off': 0.45, 'middle': 0.85, 'leg': 1.0},
  'sweep': {'off': 0.5, 'middle': 0.8, 'leg': 1.0},
  'loft': {'off': 0.85, 'middle': 1.0, 'leg': 0.85},
};
const _kindFit = {
  'defend': {'fast': 1.0, 'medium': 1.0, 'spin': 1.0},
  'drive': {'fast': 1.0, 'medium': 1.0, 'spin': 0.85},
  'pull': {'fast': 0.9, 'medium': 1.0, 'spin': 0.7},
  'sweep': {'fast': 0.55, 'medium': 0.8, 'spin': 1.0},
  'loft': {'fast': 0.85, 'medium': 1.0, 'spin': 1.0},
};
const _aggr = {'defend': 0.0, 'drive': 0.55, 'pull': 0.65, 'sweep': 0.5, 'loft': 1.0};
const _timingFactor = {'perfect': 1.0, 'good': 0.8, 'early': 0.55, 'late': 0.55};
const _stumpLine = {'middle': 0.55, 'off': 0.3, 'leg': 0.22};
const _stumpKind = {'fast': 1.15, 'medium': 1.0, 'spin': 0.95};
const _wide = {'fast': 0.05, 'medium': 0.03, 'spin': 0.025};
const _noBall = {'fast': 0.03, 'medium': 0.02, 'spin': 0.01};

class Delivery {
  const Delivery(this.kind, this.line, this.length);
  final String kind, line, length;
}

class Outcome {
  Outcome(this.code, {this.runs = 0, this.extraRuns = 0, this.timing = 'none', this.shot});
  final String code;
  final int runs, extraRuns;
  final String timing;
  final String? shot;

  bool get isWicket => const {'B', 'C', 'S', 'R'}.contains(code);
  bool get isExtra => code == 'W' || code == 'N';

  /// Indoor cricket value: runs, extras = 2 + runs, wicket = -5.
  int get value => isWicket
      ? -5
      : isExtra
      ? 2 + extraRuns
      : runs;

  String get headline => switch (code) {
    'W' => 'WIDE',
    'N' => 'NO BALL',
    'B' => 'BOWLED',
    'S' => 'STUMPED',
    'C' => 'CAUGHT',
    'R' => 'RUN OUT',
    '0' => 'DOT BALL',
    '4' => 'FOUR',
    '6' => 'SIX',
    _ => '$code RUN${code == '1' ? '' : 'S'}',
  };
}

class Engine {
  Engine([int? seed]) : rng = math.Random(seed);
  final math.Random rng;
  double r() => rng.nextDouble();

  double shotSuit(String shot, Delivery d) => (_lenFit[shot]?[d.length] ?? 0.5) * (_lineFit[shot]?[d.line] ?? 0.5) * (_kindFit[shot]?[d.kind] ?? 0.8);

  String? rollExtra(String kind) {
    final x = r();
    final w = _wide[kind] ?? 0.03;
    if (x < w) return 'W';
    if (x < w + (_noBall[kind] ?? 0.02)) return 'N';
    return null;
  }

  String timingClass(double? err, String kind) {
    if (err == null) return 'none';
    final w = windowsFor(kind);
    final a = err.abs();
    if (a <= w['perfect']!) return 'perfect';
    if (a <= w['good']!) return 'good';
    if (a <= w['ok']!) return err < 0 ? 'early' : 'late';
    return 'miss';
  }

  double _noise(double amount) => (r() + r() + r() - 1.5) * (amount / 0.75);

  Outcome resolve(Delivery d, String? extra, String? shot, double? err) {
    if (extra == 'W') return Outcome('W');
    final swung = shot != null && err != null;
    final timing = swung ? timingClass(err, d.kind) : 'none';
    String code;
    int runs = 0;
    if (!swung || timing == 'miss') {
      final p = (_stumpLine[d.line] ?? 0.3) * (_stumpKind[d.kind] ?? 1);
      if (r() < p) {
        code = 'B';
      } else if (d.kind == 'spin' && swung && r() < 0.1) {
        code = 'S';
      } else {
        code = '0';
      }
    } else {
      final suit = shotSuit(shot, d);
      final quality = (suit * _timingFactor[timing]! + _noise(0.05)).clamp(0.0, 1.0);
      var pEdge = (1 - suit) * 0.3;
      if (timing == 'early' || timing == 'late') pEdge += 0.09;
      if (shot == 'loft') pEdge += (1 - quality) * 0.25;
      if (shot == 'defend') pEdge *= 0.35;
      pEdge = pEdge.clamp(0.0, 0.55);
      if (r() < pEdge) {
        code = 'C';
      } else {
        final a = _aggr[shot]!;
        final p = quality * (0.25 + 0.75 * a) + _noise(0.03) - r() * 0.14;
        if (p < 0.14) {
          runs = 0;
        } else if (p < 0.26) {
          runs = 1;
        } else if (p < 0.38) {
          runs = 2;
        } else if (p < 0.5) {
          runs = 3;
        } else if (p < 0.7) {
          runs = 4;
        } else {
          runs = a >= 0.65 && quality > 0.85 ? 6 : 4;
        }
        if ((runs == 2 || runs == 3) && r() < 0.035) {
          code = 'R';
          runs = 0;
        } else {
          code = '$runs';
        }
      }
    }
    if (extra == 'N') {
      final rr = RegExp(r'^\d+$').hasMatch(code) ? int.parse(code) : 0;
      return Outcome('N', extraRuns: rr, runs: rr, timing: timing, shot: swung ? shot : null);
    }
    return Outcome(code, runs: runs, timing: timing, shot: swung ? shot : null);
  }

  Delivery botDelivery() {
    T pick<T>(List<T> items, List<double> w) {
      var x = r() * w.reduce((a, b) => a + b);
      for (var i = 0; i < items.length; i++) {
        x -= w[i];
        if (x <= 0) return items[i];
      }
      return items.last;
    }

    return Delivery(pick(kinds, [0.4, 0.35, 0.25]), pick(lines, [0.4, 0.35, 0.25]), pick(lengths, [0.25, 0.45, 0.3]));
  }

  ({String shot, double err}) botSwing(Delivery d, {double timingSd = 150, double shotNoise = 0.4}) {
    var best = 'defend';
    var bestScore = -1.0;
    for (final s in shots) {
      final score = shotSuit(s, d) * (0.6 + 0.4 * (0.4 + _aggr[s]!)) + _noise(shotNoise);
      if (score > bestScore) {
        bestScore = score;
        best = s;
      }
    }
    return (shot: best, err: _noise(timingSd * 1.5).roundToDouble());
  }
}
