import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'jacket.dart';

/// What the face reacts to. [warmth] is the feels-like temperature, [beanie] runs
/// from 0 (off) to 1 (on), [beat] loops 0 to 1, [look] is -1 (up) to 1 (down).
class Mood {
  const Mood({this.warmth = 22, this.beanie = 0, this.beat = 0, this.look = 0, this.rain = false});
  final double warmth, beanie, beat, look;
  final bool rain;

  bool get hot => warmth >= 31;
  bool get cold => warmth < 12;
}

const _hot = [Color(0xFFFFC56E), Color(0xFFFFB04F), Color(0xFFFF9C44)];
const _mild = [Color(0xFFBFE9EF), Color(0xFF97D3DC), Color(0xFF76BDC9)];
const _cold = [Color(0xFFDFF4F7), Color(0xFFC3E3EA), Color(0xFFA9D2DC)];

/// Sky and two ridges, warm to cold.
Color sceneColor(double warmth, int layer) => warmth >= 24
    ? Color.lerp(_mild[layer], _hot[layer], ((warmth - 24) / 6).clamp(0, 1))!
    : Color.lerp(_cold[layer], _mild[layer], ((warmth - 10) / 7).clamp(0, 1))!;

class PersonPainter extends CustomPainter {
  PersonPainter(this.stage, this.mood, {super.repaint});
  final Stage stage;
  final Mood Function() mood;

  static const _skin = Color(0xFFB9744A), _shade = Color(0xFF9A5A37), _fade = Color(0xFF6E3B2C);

  @override
  void paint(Canvas canvas, Size size) {
    final m = mood(), zx = stage.zipX;
    canvas.drawRect(Offset.zero & size, fillOf(sceneColor(m.warmth, 0)));
    canvas.save();
    canvas.translate(zx - 292, 0);
    if (stage.wide) {
      // Room for the whole mountain: a long climb to a summit on the right.
      canvas.drawPath(
          svg('M-2000 330C-1500 270 -1100 330 -760 268S-300 236 60 250C260 250 420 214 520 150'
              'Q560 118 600 104Q640 96 668 122C740 186 860 232 1000 246S1500 300 2400 270V2400H-2000Z'),
          fillOf(sceneColor(m.warmth, 1)));
      canvas.drawPath(
          svg('M-2000 420C-1500 360 -1000 440 -640 372S-100 330 260 352S760 300 960 330S1500 400 2400 350V2400H-2000Z'),
          fillOf(sceneColor(m.warmth, 2)));
      canvas.drawPath(
          svg('M-2000 640C-1400 560 -900 650 -520 596S300 640 700 560S1500 620 2400 560V2400H-2000Z'),
          fillOf(Color.lerp(sceneColor(m.warmth, 2), ink, .14)!));
    } else {
      canvas.drawPath(
          svg('M-600 262C-460 268 -300 214 -200 222S-60 250 0 232Q50 214 96 188Q124 174 150 196Q210 236 420 210Q520 196 900 180V2400H-600Z'),
          fillOf(sceneColor(m.warmth, 1)));
      canvas.drawPath(svg('M-600 300C-400 270 -200 310 0 280Q60 250 130 262T420 240T900 262V2400H-600Z'),
          fillOf(sceneColor(m.warmth, 2)));
    }
    canvas.restore();
    if (m.rain) _rain(canvas, size, m.beat);

    canvas.save();
    // A shiver: two quick bursts in every loop.
    final burst = m.cold && (m.beat % .5) < .16;
    canvas.translate(zx + (burst ? math.sin(m.beat * 2 * math.pi * 46) * 1.5 : 0), 158);
    _head(canvas, m);
    canvas.restore();
  }

  void _rain(Canvas canvas, Size size, double beat) {
    final rnd = math.Random(4);
    final p = lineOf(const Color(0xFFFFFFFF).withValues(alpha: .75), 3);
    final n = (size.width / 16).round();
    for (var i = 0; i < n; i++) {
      final x = rnd.nextDouble() * (size.width + 80), off = rnd.nextDouble(), speed = 3 + rnd.nextInt(2);
      final y = ((off + beat * speed) % 1) * 460 - 30, l = 12 + rnd.nextDouble() * 12;
      canvas.drawLine(Offset(x - y * .22, y), Offset(x - (y + l) * .22, y + l), p);
    }
  }

  void _head(Canvas canvas, Mood m) {
    final chill = ((24 - m.warmth) / 14).clamp(0.0, 1.0);
    // neck
    canvas.drawPath(svg('M-38 40H38V124H-38Z'), fillOf(_shade));
    canvas.drawPath(svg('M-39 112Q0 140 39 112L62 138Q0 188 -62 138Z'), fillOf(_skin));
    // ears
    for (final s in [-1.0, 1.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(s * 68, 12), width: 25, height: 36), fillOf(_skin));
      canvas.drawPath(
          Path()
            ..moveTo(s * 72, 2)
            ..quadraticBezierTo(s * 79, 10, s * 71, 22),
          lineOf(_shade, 3.4));
    }
    // a square jaw
    canvas.drawPath(
        svg('M-65 -24C-67 -90 67 -90 65 -24L64 24C63 50 48 64 28 75Q0 87 -28 75C-48 64 -63 50 -64 24Z'),
        fillOf(_skin));
    // faded sides, then the longer hair swept over the top
    canvas.drawPath(svg('M-66 -2C-71 -30 -70 -56 -56 -72L-48 -44Q-56 -30 -57 -8Z'), fillOf(_fade));
    canvas.drawPath(svg('M66 -2C71 -30 70 -56 56 -72L48 -44Q56 -30 57 -8Z'), fillOf(_fade));
    final blush = Color.lerp(const Color(0xFFC9614D), const Color(0xFFD9526B), chill)!
        .withValues(alpha: .28 + chill * .5);
    for (final s in [-1.0, 1.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(s * 42, 29), width: 26, height: 17), fillOf(blush));
    }
    canvas.drawPath(svg('M-4 6Q-7 20 -12 23Q-11 30 -3 29Q3 32 9 28'), lineOf(_shade, 4.6));
    if (m.beanie < 1) {
      canvas.drawPath(
          svg('M-67 -30C-78 -58 -70 -86 -50 -92C-38 -112 -4 -116 14 -108C44 -112 72 -92 71 -62'
              'C72 -50 69 -38 66 -30C64 -42 58 -50 50 -54C34 -46 6 -46 -16 -58C-22 -50 -40 -46 -52 -48C-60 -44 -65 -38 -67 -30Z'),
          fillOf(ink));
      canvas.drawPath(svg('M-36 -82C-18 -96 6 -98 22 -92M-14 -74C6 -84 30 -84 46 -76'),
          lineOf(const Color(0xFF6B2A4A), 3.4));
    }
    _brows(canvas, m);
    _eyes(canvas, m);
    _mouth(canvas, m);
    if (m.beanie > 0) _beanie(canvas, m.beanie);
    if (m.hot) _sweat(canvas, m.beat);
    if (m.cold) _breath(canvas, m.beat);
  }

  void _brows(Canvas canvas, Mood m) {
    final up = m.cold ? -1.0 : 0.0;
    canvas.save();
    canvas.translate(0, up);
    canvas.drawPath(
        svg(m.cold
            ? 'M-43 -10Q-30 -17 -16 -16M43 -10Q30 -17 16 -16'
            : 'M-44 -13Q-32 -22 -15 -16M44 -13Q32 -22 15 -16'),
        lineOf(ink, 7.4));
    canvas.restore();
  }

  void _eyes(Canvas canvas, Mood m) {
    if (m.cold) {
      canvas.drawPath(svg('M-38 9Q-27 0 -16 9M16 9Q27 0 38 9'), lineOf(ink, 5));
    } else if (m.hot || (m.beat > .93 && m.beat < .965)) {
      canvas.drawPath(svg('M-38 4Q-27 12 -16 4M16 4Q27 12 38 4'), lineOf(ink, 5));
    } else {
      final dy = m.look * 3.2;
      for (final s in [-1.0, 1.0]) {
        canvas.drawOval(Rect.fromCenter(center: Offset(s * 27, 4 + dy), width: 11.6, height: 14.6), fillOf(ink));
        canvas.drawCircle(Offset(s * 27 + 2, 1.5 + dy), 2, fillOf(Colors.white));
      }
    }
  }

  void _mouth(Canvas canvas, Mood m) {
    if (m.cold) {
      canvas.drawPath(svg('M-17 51L-10 46L-3 51L4 46L11 51L18 46'), lineOf(ink, 4.2));
    } else if (m.hot) {
      canvas.drawPath(svg('M-13 44Q0 40 13 44Q11 60 0 60Q-11 60 -13 44Z'), fillOf(ink));
      canvas.drawPath(svg('M-7 54Q0 48 7 54Q5 60 0 60Q-5 60 -7 54Z'), fillOf(const Color(0xFFFF7D9C)));
    } else {
      canvas.drawPath(svg('M-17 45Q2 58 19 43'), lineOf(ink, 4.8));
    }
  }

  void _beanie(Canvas canvas, double t) {
    canvas.save();
    canvas.translate(0, (t - 1) * 270);
    canvas.drawPath(svg('M-74 -28C-79 -124 79 -124 74 -28Z'), fillOf(cream));
    final rib = lineOf(const Color(0xFFE5D3BB), 3);
    for (var x = -54.0; x <= 54; x += 18) {
      canvas.drawPath(
          Path()
            ..moveTo(x, -34)
            ..quadraticBezierTo(x * .95, -74, x * .35, -98),
          rib);
    }
    canvas.drawCircle(const Offset(0, -106), 19, fillOf(pink));
    canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-80, -52, 160, 33), const Radius.circular(13)), fillOf(cream));
    for (var i = 0; i < 14; i++) {
      canvas.drawLine(Offset(-70 + i * 10.8, -47), Offset(-70 + i * 10.8, -24), rib);
    }
    canvas.restore();
  }

  void _sweat(Canvas canvas, double beat) {
    for (final (x, y, k, o) in [(-55.0, -34.0, 1.0, .0), (56.0, -8.0, .8, .4), (-60.0, 14.0, .7, .7)]) {
      final t = (beat * 2 + o) % 1;
      canvas.save();
      canvas.translate(x, y + t * t * 34);
      canvas.scale(k * math.min(1, t * 5 + .3));
      canvas.drawPath(svg('M0 0c5 8 6 10 6 14a6 6 0 0 1 -12 0c0 -4 1 -6 6 -14Z'),
          fillOf(const Color(0xFFEAFCFF).withValues(alpha: t > .8 ? (1 - t) * 5 : 1)));
      canvas.restore();
    }
  }

  void _breath(Canvas canvas, double beat) {
    final t = (beat * 2) % 1;
    final a = math.sin(math.pi * math.min(1, t * 1.25)).clamp(0.0, 1.0) * .92;
    if (a <= .02) return;
    canvas.save();
    canvas.translate(-44 - t * 34, 56 - t * 8);
    canvas.scale(.55 + t * .5);
    final cloud = Path();
    for (final (x, y, r) in [
      (-22.0, 2.0, 17.0), (-46.0, -6.0, 22.0), (-70.0, 4.0, 15.0), (-44.0, 10.0, 16.0), (0.0, -2.0, 7.0) //
    ]) {
      cloud.addOval(Rect.fromCircle(center: Offset(x, y), radius: r));
    }
    canvas.drawPath(cloud, fillOf(Colors.white.withValues(alpha: a)));
    canvas.restore();
  }

  @override
  bool shouldRepaint(PersonPainter old) => true;
}
