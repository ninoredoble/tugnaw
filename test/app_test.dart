import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tugnaw/main.dart';
import 'package:tugnaw/weather.dart';

import 'weather_test.dart' show reply;

final clock = DateTime.utc(2026, 12, 21, 18); // 2 am on the 22nd in Manila

http.Response good(http.Request r) => r.url.path.contains('search')
    ? http.Response(
        jsonEncode({
          'results': [
            {'name': 'Baguio', 'latitude': 16.4, 'longitude': 120.6, 'elevation': 1493, 'admin2': 'Benguet'}
          ]
        }),
        200)
    : http.Response(
        jsonEncode([for (final e in r.url.queryParameters['elevation']!.split(',')) reply(30 - double.parse(e) / 130)]),
        200);

Future<void> open(WidgetTester t, http.Response Function(http.Request) answer,
    {Size size = const Size(412, 892)}) async {
  t.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(t.view.reset);
  await t.pumpWidget(TugnawApp(
      service: WeatherService(client: MockClient((r) async => answer(r))), store: Store(), clock: () => clock));
  await settle(t);
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 30; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final s in const [
    Size(320, 568), Size(360, 640), Size(375, 667), Size(412, 915), Size(430, 932), Size(844, 390), //
    Size(768, 1024), Size(800, 600), Size(1024, 768), Size(1440, 900), Size(2560, 1080)
  ]) {
    testWidgets('fits ${s.width.round()}x${s.height.round()}', (t) async {
      await open(t, good, size: s);
      expect(find.text('Today at 5 am'), findsOneWidget);
      expect(find.text('21'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('tapping a tag and dragging the zip both move up the mountain', (t) async {
    await open(t, good);
    await t.tap(find.text('Kitanglad'));
    await settle(t);
    expect(find.text('8'), findsOneWidget);
    expect(find.text('Jacket, beanie, gloves'), findsOneWidget);
    await t.timedDragFrom(const Offset(200, 330), const Offset(0, 500), const Duration(seconds: 1));
    await settle(t);
    expect(find.text('Cagayan de Oro'), findsOneWidget);
    expect(find.text('Feels like 29°'), findsOneWidget);
  });

  testWidgets('no signal, nothing saved: says so and recovers', (t) async {
    var up = false;
    await open(t, (r) => up ? good(r) : http.Response('', 503));
    expect(find.text('Try again'), findsOneWidget);
    up = true;
    await t.tap(find.text('Try again'));
    await settle(t);
    expect(find.text('21'), findsOneWidget);
  });

  testWidgets('no signal, one saved: shows it with its age', (t) async {
    final old = Forecast.parse(
        jsonEncode([for (final p in firstPlaces) reply(30 - p.elevation / 130)]),
        firstPlaces, clock.subtract(const Duration(hours: 3)));
    await Store().save(firstPlaces, old);
    await open(t, (_) => http.Response('', 503));
    expect(find.text('21'), findsOneWidget);
    expect(find.text('No signal.\nSaved 3 hours ago'), findsOneWidget);
  });

  testWidgets('adds a found place and remembers it', (t) async {
    await open(t, good);
    await t.tap(find.text('Find a place'));
    await settle(t);
    await t.enterText(find.byType(TextField), 'bagu');
    await settle(t);
    await t.tap(find.text('Baguio'));
    await settle(t);
    expect(find.text('19'), findsOneWidget);
    expect((await Store().load()).$1.map((p) => p.name), contains('Baguio'));
  });

  testWidgets('large text still fits', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await open(t, good, size: const Size(360, 640));
    await t.tap(find.text('Today at 5 am'));
    await settle(t);
    expect(find.text('Which day?'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
