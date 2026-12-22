import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tugnaw/weather.dart';
import 'package:tugnaw/wear.dart';

final day = DateTime.utc(2026, 12, 22);
const a = Place('A', 1, 1, 0), b = Place('B', 2, 2, 1000);

Map<String, dynamic> reply(double t, {bool gap = false}) => {
      'hourly': {
        'time': [for (var i = 0; i < 48; i++) '2026-12-${22 + i ~/ 24}T${'${i % 24}'.padLeft(2, '0')}:00'],
        'temperature_2m': [for (var i = 0; i < 48; i++) gap && i == 5 ? null : t],
        'apparent_temperature': [for (var i = 0; i < 48; i++) t - 1],
        'precipitation_probability': [for (var i = 0; i < 48; i++) i == 12 ? 70 : null],
      }
    };

void main() {
  test('reads several places, and one', () {
    final f = Forecast.parse(jsonEncode([reply(30), reply(20)]), [a, b], day);
    expect(f.at(b, day.add(const Duration(hours: 5)))!.temp, 20);
    expect(f.at(b, day.add(const Duration(hours: 12)))!.rain, 70);
    expect(f.at(b, day.add(const Duration(hours: 48))), isNull);
    expect(f.at(b, day.subtract(const Duration(hours: 1))), isNull);
    expect(Forecast.parse(jsonEncode(reply(9)), [a], day).at(a, day)!.temp, 9);
    expect(() => Forecast.parse(jsonEncode([reply(1)]), [a, b], day), throwsFormatException);
  });

  test('estimates between places and never beyond them', () {
    final f = Forecast.parse(jsonEncode([reply(30), reply(20)]), [a, b], day);
    expect(f.between([b, a], 500, day)!.temp, 25);
    expect(f.between([a, b], 5000, day)!.temp, 20);
    expect(f.between([a, b], -5, day)!.temp, 30);
  });

  test('skips a missing hour and survives saving', () {
    final f = Forecast.parse(jsonEncode([reply(30, gap: true), reply(20)]), [a, b], day);
    final g = Forecast.fromJson(jsonDecode(jsonEncode(f)));
    final five = day.add(const Duration(hours: 5));
    expect(g.at(a, five), isNull);
    expect(g.covers([a, b], five), isFalse);
    expect(g.between([a, b], 10, five)!.temp, 20);
    expect(g.at(b, five)!.feels, 19);
  });

  test('picks the next time still ahead', () {
    DateTime at(int h, [int m = 0]) => DateTime.utc(2026, 12, 22, h, m);
    expect(Moment.next(at(4)).label(at(4)), 'Today at 5 am');
    expect(Moment.next(at(5)).label(at(5)), 'Today at noon');
    expect(Moment.next(at(13)).label(at(13)), 'Tonight at 9 pm');
    expect(Moment.next(at(21)).label(at(21)), 'Tomorrow at 5 am');
    // A time already gone means tomorrow's.
    expect(Moment.next(at(13)).withSlot(1, at(13)).label(at(13)), 'Tomorrow at noon');
    expect(Moment(day.add(const Duration(days: 3)), 0).label(at(1)), 'Fri 25 Dec at 5 am');
  });

  test('uses Philippine time wherever the phone is', () {
    expect(philippineTime(DateTime.utc(2026, 12, 21, 20)).day, 22);
  });

  test('what to wear', () {
    expect(wearFor(33).title, 'No jacket needed');
    expect(wearFor(21).title, 'Bring a light layer');
    expect(wearFor(17).title, 'Bring a jacket');
    expect(wearFor(10).beanie, isTrue);
    expect(wearFor(4).title, 'Jacket, beanie, gloves');
    expect(rainNote(49), isNull);
    expect(compare(17.6, 25.4, 'CDO'), '7° colder than CDO');
    expect(compare(25.4, 25.1, 'CDO'), 'Same as CDO');
  });

  test('small words', () {
    expect(metres(2899), '2,899 m');
    expect(metres(9), '9 m');
    expect(ago(day, day.add(const Duration(minutes: 65))), '1 hour ago');
    expect(ago(day, day.add(const Duration(days: 2))), '2 days ago');
  });
}
