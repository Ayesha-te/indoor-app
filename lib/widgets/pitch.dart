import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme.dart';

/// What the pitch needs to know about the ball that is (or was) in the air.
class BallFlight {
  BallFlight({required this.id, required this.kind, required this.line, required this.length, required this.releasedAt, required this.flightMs});
  final String id;
  final String kind; // fast | medium | spin
  final String line; // off | middle | leg
  final String length; // short | good | full
  final int releasedAt; // server ms
  final int flightMs;
}

/// After-ball animation: which way it went.
class BallHit {
  BallHit({required this.code, required this.shot, required this.at});
  final String code;
  final String? shot;
  final int at; // local ms when the result arrived
}

/// A broadcast-style view from behind the batter: bowler at the top, ball comes at you.
class PitchView extends StatefulWidget {
  const PitchView({super.key, required this.clock, this.flight, this.hit, this.showZone = false, this.bowlerName, this.batterName, this.compact = false});
  final int Function() clock; // server time now
  final BallFlight? flight;
  final BallHit? hit;
  final bool showZone;
  final String? bowlerName;
  final String? batterName;
  final bool compact;
  @override
  State<PitchView> createState() => _PitchViewState();
}

class _PitchViewState extends State<PitchView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _tick = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) => _tick.value++)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _tick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _PitchPainter(repaint: _tick, clock: widget.clock, flight: widget.flight, hit: widget.hit, showZone: widget.showZone, compact: widget.compact),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _PitchPainter extends CustomPainter {
  _PitchPainter({required Listenable repaint, required this.clock, this.flight, this.hit, required this.showZone, required this.compact})
    : super(repaint: repaint);
  final int Function() clock;
  final BallFlight? flight;
  final BallHit? hit;
  final bool showZone;
  final bool compact;

  // Perspective helpers. d = 0 at the bowler's stumps, 1 at the batter's stumps.
  late double _w, _h, _top, _bot, _halfTop, _halfBot, _cx;

  double _yOf(double d) {
    final x = d.clamp(-0.3, 1.4);
    final f = x < 0 ? -(math.pow(-x, 1.35) as double) : (math.pow(x, 1.35) as double);
    return _top + (_bot - _top) * f;
  }

  double _halfAt(double d) {
    final f = (_yOf(d) - _top) / (_bot - _top);
    return _halfTop + (_halfBot - _halfTop) * f;
  }

  double _scaleAt(double d) => 0.32 + 0.68 * ((_yOf(d) - _top) / (_bot - _top)).clamp(0.0, 1.2);
  Offset _pt(double d, double lateral) => Offset(_cx + lateral * _halfAt(d), _yOf(d));

  @override
  void paint(Canvas canvas, Size size) {
    _w = size.width;
    _h = size.height;
    _cx = _w / 2;
    _top = _h * (compact ? 0.16 : 0.13);
    _bot = _h * 0.86;
    // Keep the strip in proportion on wide (TV) and tall (phone) screens alike.
    _halfBot = math.min(_w * 0.2, _h * 0.3);
    _halfTop = _halfBot * 0.28;

    _drawGround(canvas, size);
    _drawPitch(canvas);
    _drawStumps(canvas, 0);
    if (showZone) _drawZone(canvas);
    _drawBall(canvas);
    _drawStumps(canvas, 1);
  }

  void _drawGround(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF07140E), C.grass1, C.grass2, Color(0xFF0F4229)],
          stops: [0, 0.25, 0.7, 1],
        ).createShader(rect),
    );
    // Mowing stripes, closer together near the horizon.
    final stripe = Paint()..color = Colors.white.withValues(alpha: 0.028);
    for (var i = 0; i < 14; i += 2) {
      final a = _yOf(-0.3 + i * 0.12);
      final b = _yOf(-0.3 + (i + 1) * 0.12);
      canvas.drawRect(Rect.fromLTRB(0, a, _w, b), stripe);
    }
    // Floodlight haze at the top.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, _w, _h * 0.35),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: 0.06), Colors.transparent],
        ).createShader(Rect.fromLTWH(0, 0, _w, _h * 0.35)),
    );
    // Vignette.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, 0.1),
          radius: 0.95,
          colors: [Colors.transparent, Colors.black.withValues(alpha: 0.45)],
        ).createShader(rect),
    );
  }

  void _drawPitch(Canvas canvas) {
    final ext = 0.1;
    final path = Path()
      ..moveTo(_pt(-ext, -1).dx, _pt(-ext, -1).dy)
      ..lineTo(_pt(-ext, 1).dx, _pt(-ext, 1).dy)
      ..lineTo(_pt(1 + ext, 1).dx, _pt(1 + ext, 1).dy)
      ..lineTo(_pt(1 + ext, -1).dx, _pt(1 + ext, -1).dy)
      ..close();
    final bounds = path.getBounds();
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF8E7A55), Color(0xFFC4AC7C), Color(0xFFD4BD8C)],
        ).createShader(bounds),
    );
    // Worn patches where the ball lands.
    for (final d in [0.55, 0.72]) {
      final c = _pt(d, 0);
      canvas.drawOval(
        Rect.fromCenter(center: c, width: _halfAt(d) * 1.1, height: 18 * _scaleAt(d)),
        Paint()..color = const Color(0xFF9C8459).withValues(alpha: 0.35),
      );
    }
    final crease = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..strokeWidth = 2;
    for (final d in [0.0, 1.0]) {
      final y = _yOf(d + (d == 0 ? 0.04 : -0.06));
      final hw = _halfAt(d) * 1.25;
      canvas.drawLine(Offset(_cx - hw, y), Offset(_cx + hw, y), crease..strokeWidth = 1.2 + _scaleAt(d) * 1.4);
      final y2 = _yOf(d);
      canvas.drawLine(Offset(_cx - _halfAt(d) * 0.55, y2), Offset(_cx + _halfAt(d) * 0.55, y2), crease);
    }
  }

  void _drawStumps(Canvas canvas, double d) {
    final s = _scaleAt(d);
    final base = _pt(d, 0);
    final hgt = (compact ? 46 : 62) * s;
    final gap = 7.5 * s;
    final stump = Paint()
      ..color = const Color(0xFFF4EBDD)
      ..strokeWidth = 3.2 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(Rect.fromCenter(center: base.translate(0, 2), width: gap * 6, height: 6 * s), Paint()..color = Colors.black.withValues(alpha: 0.25));
    for (final k in [-1, 0, 1]) {
      canvas.drawLine(base.translate(k * gap, 0), base.translate(k * gap, -hgt), stump);
    }
    final bail = Paint()
      ..color = C.gold
      ..strokeWidth = 2.4 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(base.translate(-gap, -hgt), base.translate(gap, -hgt), bail);
  }

  void _drawZone(Canvas canvas) {
    final c = _pt(0.97, 0);
    final rect = Rect.fromCenter(center: c.translate(0, -30), width: _halfBot * 2.3, height: 70);
    canvas.drawOval(rect, Paint()..shader = RadialGradient(colors: [C.primary.withValues(alpha: 0.28), C.primary.withValues(alpha: 0)]).createShader(rect));
  }

  double _lateralFor(String line) => switch (line) {
    'off' => 0.42,
    'leg' => -0.42,
    _ => 0.0,
  };
  double _bounceFor(String length) => switch (length) {
    'short' => 0.5,
    'full' => 0.86,
    _ => 0.68,
  };

  void _drawBall(Canvas canvas) {
    final f = flight;
    final now = clock();
    if (f != null) {
      final t = (now - f.releasedAt) / f.flightMs;
      if (t < -0.05) return;
      if (t > 1.35) return;
      final d = t.clamp(0.0, 1.35);
      final bp = _bounceFor(f.length);
      var lateral = _lateralFor(f.line) * (0.25 + 0.75 * d);
      if (f.kind == 'spin' && d > bp) lateral += (d - bp) * -0.55; // turns after pitching
      if (f.kind == 'medium' && d > bp) lateral += (d - bp) * 0.25; // a touch of seam
      const releaseH = 70.0;
      double h;
      if (d < bp) {
        h = releaseH * (1 - math.pow(d / bp, 1.7));
      } else {
        final rise = f.length == 'short'
            ? 78.0
            : f.length == 'good'
            ? 54.0
            : 26.0;
        h = rise * math.sin(((d - bp) / (1.3 - bp)).clamp(0.0, 1.0) * math.pi * 0.62);
      }
      _paintBall(canvas, d, lateral, h, trail: f.kind == 'fast');
      if ((d - bp).abs() < 0.04) {
        final c = _pt(bp, lateral);
        canvas.drawOval(Rect.fromCenter(center: c, width: 30 * _scaleAt(bp), height: 9 * _scaleAt(bp)), Paint()..color = Colors.white.withValues(alpha: 0.35));
      }
      return;
    }
    final hv = hit;
    if (hv != null) {
      final age = (DateTime.now().millisecondsSinceEpoch - hv.at) / 1000.0;
      if (age > 1.6) return;
      final code = hv.code;
      if (!RegExp(r'^[1-6]$').hasMatch(code)) return;
      final dirX = switch (hv.shot) {
        'pull' => -1.0,
        'sweep' => -1.3,
        'drive' => 0.55,
        'loft' => 0.1,
        _ => 0.3,
      };
      final power = code == '6'
          ? 1.0
          : code == '4'
          ? 0.85
          : 0.45;
      final p = Curves.easeOutCubic.transform((age / 1.2).clamp(0.0, 1.0));
      final d = 1 - p * (0.9 + power);
      final lateral = dirX * p * 3.2 * power;
      final h =
          (code == '6'
              ? 240.0
              : code == '4'
              ? 50
              : 20) *
          math.sin(p * math.pi * 0.9);
      _paintBall(
        canvas,
        d,
        lateral,
        h,
        trail: true,
        color: code == '6'
            ? C.six
            : code == '4'
            ? C.gold
            : null,
      );
    }
  }

  void _paintBall(Canvas canvas, double d, double lateral, double h, {bool trail = false, Color? color}) {
    final s = _scaleAt(d);
    final ground = _pt(d, lateral);
    final r = (compact ? 6.0 : 7.5) * s + 1.5;
    canvas.drawOval(Rect.fromCenter(center: ground, width: r * 2.6, height: r * 0.9), Paint()..color = Colors.black.withValues(alpha: 0.35));
    final c = ground.translate(0, -h * s);
    if (trail) {
      canvas.drawCircle(
        c.translate(0, -r * 1.6),
        r * 1.6,
        Paint()
          ..color = (color ?? Colors.white).withValues(alpha: 0.12)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }
    canvas.drawCircle(
      c,
      r * 1.9,
      Paint()
        ..color = (color ?? const Color(0xFFFF6B5E)).withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.4, -0.4),
          colors: [Colors.white, color ?? const Color(0xFFE0362A), Color.lerp(color ?? const Color(0xFFE0362A), Colors.black, 0.45)!],
          stops: const [0, 0.35, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r * 0.75),
      -0.8,
      1.6,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.8, r * 0.14),
    );
  }

  @override
  bool shouldRepaint(covariant _PitchPainter old) => old.flight != flight || old.hit != hit || old.showZone != showZone;
}

/// Horizontal timing marker: the needle runs with the ball; tap inside the bright band.
class TimingBar extends StatefulWidget {
  const TimingBar({super.key, required this.clock, required this.flight, required this.windows, this.swungAt});
  final int Function() clock;
  final BallFlight? flight;
  final Map<String, dynamic>? windows; // perfect / good / ok in ms
  final int? swungAt;
  @override
  State<TimingBar> createState() => _TimingBarState();
}

class _TimingBarState extends State<TimingBar> with SingleTickerProviderStateMixin {
  late final Ticker _t;
  @override
  void initState() {
    super.initState();
    _t = createTicker((_) => setState(() {}))..start();
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.flight;
    final w = widget.windows ?? const {'perfect': 90, 'good': 190, 'ok': 320};
    final ok = (w['ok'] as num).toDouble();
    final good = (w['good'] as num).toDouble();
    final perfect = (w['perfect'] as num).toDouble();
    final flightMs = (f?.flightMs ?? 1400).toDouble();
    // Bar shows the last part of the flight: [flight - 2*ok, flight + ok]
    final start = flightMs - ok * 2.2;
    final end = flightMs + ok * 1.1;
    double pos(double ms) => ((ms - start) / (end - start)).clamp(0.0, 1.0);
    final elapsed = f == null ? null : (widget.swungAt ?? widget.clock()) - f.releasedAt;
    return LayoutBuilder(
      builder: (context, c) {
        final width = c.maxWidth;
        Widget band(double a, double b, Color color) => Positioned(
          left: pos(flightMs - a) * width,
          width: (pos(flightMs + b) - pos(flightMs - a)) * width,
          top: 0,
          bottom: 0,
          child: Container(
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
          ),
        );
        return SizedBox(
          height: 26,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                top: 8,
                bottom: 8,
                child: Container(
                  decoration: BoxDecoration(color: C.surface2, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              Positioned.fill(
                top: 8,
                bottom: 8,
                child: Stack(
                  children: [band(ok, ok, C.red.withValues(alpha: 0.35)), band(good, good, C.gold.withValues(alpha: 0.55)), band(perfect, perfect, C.primary)],
                ),
              ),
              if (elapsed != null && elapsed >= start)
                Positioned(
                  left: pos(elapsed.toDouble()) * width - 2,
                  top: 0,
                  bottom: 0,
                  child: Container(
                    width: 4,
                    decoration: BoxDecoration(
                      color: C.text,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
