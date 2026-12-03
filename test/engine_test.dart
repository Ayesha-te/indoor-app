import 'package:flutter_test/flutter_test.dart';
import 'package:indoor_cricket/practice/engine.dart';

void main() {
  test('timing classes match the backend windows', () {
    final e = Engine(1);
    expect(e.timingClass(0, 'fast'), 'perfect');
    expect(e.timingClass(-150, 'fast'), 'good');
    expect(e.timingClass(-300, 'fast'), 'early');
    expect(e.timingClass(300, 'fast'), 'late');
    expect(e.timingClass(1000, 'fast'), 'miss');
    expect(e.timingClass(null, 'fast'), 'none');
  });

  test('a well timed cover drive to a full ball on off scores well', () {
    final e = Engine(7);
    var runs = 0, outs = 0;
    for (var i = 0; i < 2000; i++) {
      final o = e.resolve(const Delivery('fast', 'off', 'full'), null, 'drive', 0);
      runs += o.runs;
      if (o.isWicket) outs++;
    }
    expect(runs / 2000, greaterThan(2.5));
    expect(outs / 2000, lessThan(0.1));
  });

  test('a pull to a full ball gets out far more often', () {
    final e = Engine(7);
    var outs = 0;
    for (var i = 0; i < 2000; i++) {
      if (e.resolve(const Delivery('fast', 'off', 'full'), null, 'pull', 0).isWicket) outs++;
    }
    expect(outs / 2000, greaterThan(0.15));
  });

  test('indoor values: wide +2, wicket -5', () {
    expect(Outcome('W').value, 2);
    expect(Outcome('B').value, -5);
    expect(Outcome('4', runs: 4).value, 4);
  });
}
