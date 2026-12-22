import 'package:companion/core/time_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 22, 10, 0);

  test('in 10 minutes', () {
    expect(parseTime('in 10 minutes', now)!.when,
        DateTime(2026, 12, 22, 10, 10));
  });

  test('in half an hour', () {
    expect(parseTime('in half an hour', now)!.when,
        DateTime(2026, 12, 22, 10, 30));
  });

  test('in 2 hours', () {
    expect(parseTime('in 2 hours', now)!.when, DateTime(2026, 12, 22, 12, 0));
  });

  test('at 8 pm tonight', () {
    expect(
        parseTime('at 8 pm', now)!.when, DateTime(2026, 12, 22, 20, 0));
  });

  test('at 8:30 am already passed rolls to tomorrow', () {
    expect(
        parseTime('at 8:30 am', now)!.when, DateTime(2026, 12, 23, 8, 30));
  });

  test('24h clock', () {
    expect(parseTime('at 20:15', now)!.when, DateTime(2026, 12, 22, 20, 15));
  });

  test('tomorrow at 7', () {
    expect(
        parseTime('tomorrow at 7', now)!.when, DateTime(2026, 12, 23, 7, 0));
  });

  test('tonight at 9 means 21:00', () {
    expect(
        parseTime('tonight at 9', now)!.when, DateTime(2026, 12, 22, 21, 0));
  });

  test('noon and midnight', () {
    expect(parseTime('at noon', now)!.when, DateTime(2026, 12, 22, 12, 0));
    expect(
        parseTime('at midnight', now)!.when, DateTime(2026, 12, 23, 0, 0));
  });

  test('no time found', () {
    expect(parseTime('pay the rent', now), isNull);
  });

  test('strip time leaves the title', () {
    expect(stripTime('call mom at 8 pm', 'at 8 pm'), 'call mom');
  });
}
