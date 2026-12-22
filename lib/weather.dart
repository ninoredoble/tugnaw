import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class Place {
  const Place(this.name, this.lat, this.lon, this.elevation, {String? tag, this.region = ''})
      : tag = tag ?? name;

  final String name, tag, region;
  final double lat, lon, elevation;

  String get key => '$lat,$lon';

  Map<String, dynamic> toJson() =>
      {'n': name, 't': tag, 'r': region, 'a': lat, 'o': lon, 'e': elevation};

  factory Place.fromJson(Map<String, dynamic> j) => Place(
      j['n'] as String, _d(j['a']), _d(j['o']), _d(j['e']),
      tag: j['t'] as String?, region: j['r'] as String? ?? '');
}

double _d(Object? v) => (v as num).toDouble();

/// The summit's height is given by hand. Forecast grids flatten a peak, so asking
/// for the coordinates alone returns the weather of a much lower slope.
const firstPlaces = [
  Place('Cagayan de Oro', 8.4822, 124.6472, 9, tag: 'CDO', region: 'Misamis Oriental'),
  Place('Malaybalay', 8.1575, 125.1278, 629, region: 'Bukidnon'),
  Place('Dahilayan', 8.2203, 124.8517, 1128, region: 'Bukidnon'),
  Place('Mt. Kitanglad summit', 8.133, 124.917, 2899, tag: 'Kitanglad', region: 'Bukidnon'),
];

const maxPlaces = 6;

/// One hour of weather at one place.
class Reading {
  const Reading(this.temp, this.feels, this.rain);
  final double temp, feels, rain;

  static Reading lerp(Reading a, Reading b, double t) => Reading(a.temp + (b.temp - a.temp) * t,
      a.feels + (b.feels - a.feels) * t, a.rain + (b.rain - a.rain) * t);
}

const slots = [5, 12, 21];
const slotNames = ['5 am', 'Noon', '9 pm'];

/// The whole country keeps one clock, UTC+8 with no daylight saving. The result
/// is a UTC DateTime whose fields read as Philippine time.
DateTime philippineTime(DateTime t) => t.toUtc().add(const Duration(hours: 8));

class Forecast {
  Forecast(this.fetched, this.start, this.series);

  final DateTime fetched;

  /// Midnight of the first day, in the form [philippineTime] uses.
  final DateTime start;
  final Map<String, List<Reading?>> series;

  Reading? at(Place p, DateTime hour) {
    final list = series[p.key];
    final i = hour.difference(start).inHours;
    return list == null || i < 0 || i >= list.length ? null : list[i];
  }

  bool covers(List<Place> places, DateTime hour) => places.every((p) => at(p, hour) != null);

  /// Weather part way up, drawn straight between the nearest places above and below.
  Reading? between(List<Place> places, double metres, DateTime hour) {
    final known = [for (final p in places) if (at(p, hour) != null) p]
      ..sort((a, b) => a.elevation.compareTo(b.elevation));
    if (known.isEmpty) return null;
    if (metres <= known.first.elevation) return at(known.first, hour);
    for (var i = 1; i < known.length; i++) {
      final a = known[i - 1], b = known[i];
      if (metres <= b.elevation) {
        final gap = b.elevation - a.elevation;
        return Reading.lerp(
            at(a, hour)!, at(b, hour)!, gap == 0 ? 1 : (metres - a.elevation) / gap);
      }
    }
    return at(known.last, hour);
  }

  Map<String, dynamic> toJson() => {
        'f': fetched.millisecondsSinceEpoch,
        's': start.millisecondsSinceEpoch,
        'd': series.map((k, v) => MapEntry(
            k, [for (final r in v) r == null ? null : [r.temp, r.feels, r.rain]])),
      };

  factory Forecast.fromJson(Map<String, dynamic> j) => Forecast(
        DateTime.fromMillisecondsSinceEpoch(j['f'] as int),
        DateTime.fromMillisecondsSinceEpoch(j['s'] as int, isUtc: true),
        (j['d'] as Map<String, dynamic>).map((k, v) => MapEntry(k, [
              for (final r in v as List)
                r == null ? null : Reading(_d(r[0]), _d(r[1]), _d(r[2]))
            ])),
      );

  /// Reads an Open-Meteo reply: a list for several places, a bare object for one.
  factory Forecast.parse(String body, List<Place> places, DateTime fetched) {
    final json = jsonDecode(body);
    final replies = json is List ? json : [json];
    if (replies.length != places.length) throw const FormatException('Missing places');
    DateTime? start;
    final series = <String, List<Reading?>>{};
    for (var i = 0; i < places.length; i++) {
      final h = (replies[i] as Map<String, dynamic>)['hourly'] as Map<String, dynamic>;
      final t = h['temperature_2m'] as List, f = h['apparent_temperature'] as List;
      final r = h['precipitation_probability'] as List;
      start ??= DateTime.parse('${(h['time'] as List).first}:00Z');
      series[places[i].key] = [
        for (var n = 0; n < t.length; n++)
          t[n] == null || f[n] == null
              ? null
              : Reading(_d(t[n]), _d(f[n]), r[n] == null ? 0 : _d(r[n]))
      ];
    }
    return Forecast(fetched, start!, series);
  }
}

/// A day and one of the three times the app shows.
class Moment {
  const Moment(this.day, this.slot);
  final DateTime day;
  final int slot;

  DateTime get hour => day.add(Duration(hours: slots[slot]));

  static DateTime today(DateTime now) => DateTime.utc(now.year, now.month, now.day);

  /// The first of the three times still ahead.
  static Moment next(DateTime now) {
    final day = today(now);
    for (var i = 0; i < slots.length; i++) {
      if (day.add(Duration(hours: slots[i])).isAfter(now)) return Moment(day, i);
    }
    return Moment(day.add(const Duration(days: 1)), 0);
  }

  /// Same day at another time, or the day after if that time has already gone.
  Moment withSlot(int s, DateTime now) {
    final m = Moment(day, s);
    return m.hour.isAfter(now) ? m : Moment(today(now).add(const Duration(days: 1)), s);
  }

  static const _week = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec' //
  ];

  String dayName(DateTime now) {
    final d = day.difference(today(now)).inDays;
    if (d == 0) return slot == 2 ? 'Tonight' : 'Today';
    if (d == 1) return 'Tomorrow';
    return '${_week[day.weekday - 1]} ${day.day} ${_months[day.month - 1]}';
  }

  String label(DateTime now) =>
      '${dayName(now)} at ${slot == 1 ? 'noon' : slotNames[slot]}';
}

String ago(DateTime then, DateTime now) {
  final m = math.max(0, now.difference(then).inMinutes);
  if (m < 2) return 'just now';
  if (m < 60) return '$m min ago';
  final h = m ~/ 60;
  if (h < 24) return h == 1 ? '1 hour ago' : '$h hours ago';
  final d = h ~/ 24;
  return d == 1 ? 'yesterday' : '$d days ago';
}

String metres(num m) {
  final s = m.round().toString();
  return s.length > 3 ? '${s.substring(0, s.length - 3)},${s.substring(s.length - 3)} m' : '$s m';
}

class WeatherService {
  WeatherService({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  Future<Forecast> fetch(List<Place> places) async {
    String join(double Function(Place) f) => places.map((p) => f(p).toString()).join(',');
    final url = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': join((p) => p.lat),
      'longitude': join((p) => p.lon),
      'elevation': join((p) => p.elevation),
      'hourly': 'temperature_2m,apparent_temperature,precipitation_probability',
      'timezone': 'Asia/Manila',
      'forecast_days': '7',
    });
    final r = await _client.get(url).timeout(const Duration(seconds: 12));
    if (r.statusCode != 200) throw http.ClientException('Forecast ${r.statusCode}', url);
    return Forecast.parse(r.body, places, DateTime.now());
  }

  Future<List<Place>> search(String text) async {
    final url = Uri.https('geocoding-api.open-meteo.com', '/v1/search',
        {'name': text, 'count': '20', 'language': 'en', 'countryCode': 'PH'});
    final r = await _client.get(url).timeout(const Duration(seconds: 8));
    if (r.statusCode != 200) throw http.ClientException('Search ${r.statusCode}', url);
    final seen = <String>{};
    final q = text.toLowerCase();
    return [
      ...firstPlaces.where((p) => p.name.toLowerCase().contains(q)),
      for (final j in (jsonDecode(utf8.decode(r.bodyBytes))['results'] as List? ?? []))
        // The geocoder pins Kitanglad to its foothills; the list above has the summit.
        if (!'${j['name']}'.contains('Kitanglad') &&
            j['elevation'] != null &&
            _d(j['elevation']) >= 0 &&
            seen.add('${j['name']}|${j['admin2']}|${_d(j['elevation']).round()}'))
          Place(j['name'] as String, _d(j['latitude']), _d(j['longitude']), _d(j['elevation']),
              region: ((j['admin2'] ?? j['admin1'] ?? '') as String).replaceFirst('Province of ', ''))
    ].take(8).toList();
  }
}

/// Keeps the last forecast and the chosen places on the device.
class Store {
  static const _f = 'forecast', _p = 'places';

  Future<(List<Place>, Forecast?)> load() async {
    final prefs = await SharedPreferences.getInstance();
    var places = firstPlaces.toList();
    Forecast? forecast;
    try {
      final p = prefs.getString(_p), f = prefs.getString(_f);
      if (p != null) {
        final saved = [for (final j in jsonDecode(p) as List) Place.fromJson(j)];
        if (saved.length >= 2) places = saved;
      }
      if (f != null) forecast = Forecast.fromJson(jsonDecode(f));
    } catch (_) {
      // Unreadable data from an older version: start fresh.
    }
    return (places, forecast);
  }

  Future<void> save(List<Place> places, Forecast? forecast) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_p, jsonEncode(places));
    if (forecast != null) await prefs.setString(_f, jsonEncode(forecast));
  }
}
