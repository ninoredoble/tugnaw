import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path_drawing/path_drawing.dart';

const ink = Color(0xFF3B0A24);
const cream = Color(0xFFFFF6E6);
const ice = Color(0xFFBFE9EF);
const pink = Color(0xFFE81C6C);
const _seam = Color(0xFF5E022A);
const _gleam = Color(0xFFFFB3CD);

const _puff = [
  Color(0xFFD3145F), Color(0xFFFF3F88), pink, Color(0xFFB80D54), Color(0xFF82053A) //
];
const _puffStops = [0.0, .22, .5, .84, 1.0];

/// Everything is drawn in design units. The zip runs down x = 0, so the same
/// jacket fits a phone (cropped at the right shoulder) and a wide screen.
class Stage {
  Stage(this.width, this.height, this.zipX, this.wide);
  final double width, height, zipX;
  final bool wide;

  static const top = 286.0, maxMetres = 3000.0;
  double get bottom => height - 150;

  double yAt(double metres) =>
      bottom - (metres.clamp(0, maxMetres) / maxMetres) * (bottom - top);
  double metresAt(double y) =>
      ((bottom - y) / (bottom - top) * maxMetres).clamp(0, maxMetres);

  /// Baseline of the big number, kept clear of the time bar on short screens.
  double get number => math.min(556 + math.max(0, height - 892) * .4, height - 252);
}

Paint _fill(Color c) => Paint()..color = c;
Paint _line(Color c, double w) => Paint()
  ..color = c
  ..strokeWidth = w
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;
Paint _soft(Color c, double blur) => _fill(c)..maskFilter = MaskFilter.blur(BlurStyle.normal, blur);

Shader _puffShader(Rect r) => ui.Gradient.linear(r.topCenter, r.bottomCenter, _puff, _puffStops);

/// Torso and sleeves, mirrored about the zip.
Path _torso(double h, double s) => Path()
  ..moveTo(0, 236)
  ..lineTo(s * 78, 236)
  ..cubicTo(s * 88, 276, s * 116, 294, s * 166, 308)
  ..cubicTo(s * 200, 317, s * 232, 329, s * 248, 340)
  ..cubicTo(s * 222, 420, s * 226, 640, s * 252, h)
  ..lineTo(0, h)
  ..close();

Path _sleeve(double h, double s) => Path()
  ..moveTo(s * 246, 338)
  ..cubicTo(s * 284, 352, s * 308, 382, s * 318, 430)
  ..cubicTo(s * 334, 520, s * 346, 680, s * 352, h)
  ..lineTo(s * 252, h)
  ..cubicTo(s * 226, 640, s * 222, 420, s * 246, 338)
  ..close();

/// Paints the quilted cloth once. The result is kept as an image and only
/// clipped while the zip moves, so dragging stays cheap.
void _paintCloth(Canvas canvas, double h) {
  final rnd = math.Random(11);
  void tubes(Path clip, double x0, double x1, List<double> seams, double Function(double) sag) {
    canvas.save();
    canvas.clipPath(clip);
    Path along(double y, {Path? into, bool back = false}) {
      final p = into ?? Path();
      for (var i = 0; i <= 20; i++) {
        final x = ui.lerpDouble(back ? x1 : x0, back ? x0 : x1, i / 20)!;
        i == 0 && into == null ? p.moveTo(x, y + sag(x)) : p.lineTo(x, y + sag(x));
      }
      return p;
    }

    final mid = (x0 + x1) / 2, span = x1 - x0;
    for (var i = 0; i < seams.length - 1; i++) {
      final a = seams[i], z = seams[i + 1];
      canvas.drawPath(along(z, into: along(a), back: true)..close(),
          Paint()..shader = _puffShader(Rect.fromLTRB(x0, a, x1, z + 9)));
      final gx = mid + (rnd.nextDouble() - .5) * span * .3;
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(gx, a + sag(gx) + 20), width: span * (.55 + rnd.nextDouble() * .2), height: 13),
          _soft(_gleam.withValues(alpha: .62), 5));
      // The cloth gathers at the stitching.
      for (var x = x0 + 8; x < x1; x += 11 + rnd.nextDouble() * 13) {
        final k = (rnd.nextDouble() - .5) * 13, y = z + sag(x), t = a + sag(x);
        final up = 9 + rnd.nextDouble() * 21, down = 7 + rnd.nextDouble() * 16;
        canvas.drawPath(
            Path()
              ..moveTo(x - 2.6, y)
              ..quadraticBezierTo(x + k * .3, y - up * .6, x + k, y - up)
              ..quadraticBezierTo(x + k * .3 + 2, y - up * .5, x + 3, y),
            _soft(const Color(0xFF7C0438).withValues(alpha: .25 + rnd.nextDouble() * .35), .8));
        canvas.drawPath(
            Path()
              ..moveTo(x - 2, t)
              ..quadraticBezierTo(x, t + down * .6, x + k * .7, t + down)
              ..quadraticBezierTo(x + 3, t + down * .5, x + 3.4, t),
            _soft(const Color(0xFFA90A4F).withValues(alpha: .5), .8));
      }
      canvas.drawPath(along(z), _line(_seam, 2.4));
      canvas.drawPath(along(z + 2.4), _line(const Color(0xFFFF77A8).withValues(alpha: .55), 1));
    }
    canvas.restore();
  }

  List<double> every(double first, double from, double step) =>
      [first, for (var y = from; y < h + step; y += step) y];
  for (final s in [-1.0, 1.0]) {
    tubes(_sleeve(h, s), s < 0 ? -360 : 215, s < 0 ? -215 : 360, every(330, 408, 74),
        (x) => (x.abs() - 215) * .16);
    tubes(_torso(h, s), s < 0 ? -262 : 0, s < 0 ? 0 : 262, [236, ...every(318, 392, 79)],
        (x) => (s < 0 ? 10 : 8) * math.sin(math.pi * (x.abs() / 262).clamp(0, 1)));
    // Armhole seam, with the sleeve falling into shade behind it.
    final arm = Path()
      ..moveTo(s * 248, 340)
      ..cubicTo(s * 222, 420, s * 226, 640, s * 252, h);
    canvas.save();
    canvas.clipPath(_sleeve(h, s));
    canvas.drawPath(arm, _line(_seam.withValues(alpha: .55), 26)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    canvas.restore();
    canvas.drawPath(arm, _line(_seam.withValues(alpha: .8), 4.5));
    canvas.drawPath(arm.shift(Offset(-s * 5, 1)), _line(const Color(0xFFFF77A8).withValues(alpha: .5), 1.4));
  }
}

class Cloth {
  Cloth(this.height, this.ratio) {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec)
      ..scale(ratio)
      ..translate(-left, -top);
    _paintCloth(c, height);
    final pic = rec.endRecording();
    image = pic.toImageSync((-2 * left * ratio).ceil(), ((height - top) * ratio).ceil());
    pic.dispose();
  }
  static const left = -356.0, top = 230.0;
  final double height, ratio;
  late final ui.Image image;

  void paint(Canvas canvas) => canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTWH(left, top, image.width / ratio, image.height / ratio),
      Paint()..filterQuality = FilterQuality.medium);
}

class JacketPainter extends CustomPainter {
  JacketPainter(this.stage, this.cloth, this.zip) : super(repaint: zip);
  final Stage stage;
  final Cloth cloth;
  final ValueNotifier<double> zip;

  @override
  void paint(Canvas canvas, Size size) {
    final h = cloth.height, pullY = stage.yAt(zip.value);
    const top = Stage.top;
    final len = math.max(1.0, pullY - top), widest = math.min(74.0, math.max(0.0, len - 24) * .32);
    double open(double y) => y >= pullY || len <= 24
        ? 0
        : widest * math.pow(math.min(1, (pullY - math.max(top - 10, y)) / len), 1.12);

    Path edge(double s, [double extra = 0]) {
      final p = Path()..moveTo(s * (open(top - 40) + extra), top - 40);
      for (var y = top - 34; y <= h + 6; y += 6) {
        p.lineTo(s * (open(y) + extra), y);
      }
      return p;
    }

    canvas.save();
    canvas.translate(stage.zipX, 0);

    // Shirt and lining, seen through the opening.
    final hole = edge(-1)..extendWithPath(_reversed(open, top, h), Offset.zero);
    hole.close();
    canvas.save();
    canvas.clipPath(hole);
    canvas.drawRect(Rect.fromLTRB(-90, 236, 90, h), _fill(cream));
    canvas.drawPath(
        Path()
          ..moveTo(-60, 262)
          ..quadraticBezierTo(0, 330, 60, 262),
        _line(ink, 9));
    canvas.drawPath(edge(-1, -9), _line(ice, 15));
    canvas.drawPath(edge(1, -9), _line(const Color(0xFFA5D9E2), 15));
    canvas.restore();

    for (final s in [-1.0, 1.0]) {
      final e = edge(s);
      canvas.save();
      canvas.clipPath(Path.from(e)
        ..lineTo(s * 420, h + 6)
        ..lineTo(s * 420, top - 60)
        ..lineTo(s * open(top - 40), top - 60)
        ..close());
      cloth.paint(canvas);
      canvas.clipPath(_torso(h, s));
      canvas.drawPath(e,
          _line(_seam.withValues(alpha: .42), 30)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9));
      canvas.drawPath(edge(s, 5), _line(ink, 10)..strokeCap = StrokeCap.butt);
      canvas.restore();
    }
    final tooth = _fill(cream);
    for (var y = top - 28; y < h; y += 7) {
      final w = open(y) + (y < pullY ? 3 : 0);
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(-w - 6.5, y, 6.5, 3.6), const Radius.circular(1.2)), tooth);
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(w, y + 3.5, 6.5, 3.6), const Radius.circular(1.2)), tooth);
    }
    _collar(canvas, open(top));
    canvas.restore();
  }

  static Path _reversed(double Function(double) open, double top, double h) {
    final p = Path()..moveTo(open(h + 6), h + 6);
    for (var y = h; y >= top - 40; y -= 6) {
      p.lineTo(open(y), y);
    }
    return p;
  }

  void _collar(Canvas canvas, double co) {
    for (final s in [-1.0, 1.0]) {
      final a = s * (co + 1), z = s * (90 + co * .35);
      for (var i = 0; i < 2; i++) {
        final y = 226.0 + i * 38;
        final tube = Path()
          ..moveTo(a, y + 4)
          ..quadraticBezierTo((a + z) / 2, y - 6, z - s * (6 - i * 4), y)
          ..quadraticBezierTo(z + s * 13, y + 19, z + s * i * 8, y + 38)
          ..quadraticBezierTo((a + z) / 2, y + 36, a, y + 43)
          ..close();
        canvas.drawPath(tube, Paint()..shader = _puffShader(tube.getBounds()));
        canvas.drawPath(
            Path()
              ..moveTo(a + (z - a) * .25, y + 13)
              ..quadraticBezierTo((a + z) / 2, y + 6, a + (z - a) * .8, y + 11),
            _line(_gleam.withValues(alpha: .7), 5)..maskFilter = const MaskFilter.blur(BlurStyle.normal, .8));
      }
      canvas.drawLine(Offset(a, 230), Offset(a, 308), _line(ink, 9)..strokeCap = StrokeCap.butt);
    }
  }

  @override
  bool shouldRepaint(JacketPainter old) => old.cloth != cloth || old.stage != stage;
}

/// The slider that rides the zip. Its origin is the middle of the slider body.
class PullPainter extends CustomPainter {
  const PullPainter(this.focused);
  final bool focused;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, 24);
    final body = Path()
      ..moveTo(-15, -12)
      ..quadraticBezierTo(0, -20, 15, -12)
      ..lineTo(11, 15)
      ..quadraticBezierTo(0, 21, -11, 15)
      ..close();
    canvas.drawPath(body, _fill(cream));
    canvas.drawPath(body, _line(ink, 3));
    canvas.rotate(7 * math.pi / 180);
    canvas.drawRect(const Rect.fromLTWH(-5, 6, 10, 14), _fill(ink));
    final tab = RRect.fromRectAndRadius(const Rect.fromLTWH(-14, 16, 28, 62), const Radius.circular(13));
    if (focused) {
      canvas.drawRRect(tab.inflate(6), _line(ink, 3));
      canvas.drawRRect(tab.inflate(3.5), _line(cream, 3));
    }
    canvas.drawRRect(tab, _fill(ice));
    canvas.drawRRect(tab, _line(ink, 3));
    canvas.drawPath(
        Path()
          ..moveTo(0, 30)
          ..lineTo(0, 64)
          ..moveTo(-6, 37)
          ..lineTo(0, 30)
          ..lineTo(6, 37)
          ..moveTo(-6, 57)
          ..lineTo(0, 64)
          ..lineTo(6, 57),
        _line(ink, 3));
  }

  @override
  bool shouldRepaint(PullPainter old) => old.focused != focused;
}

final _paths = <String, Path>{};
Path svg(String d) => _paths.putIfAbsent(d, () => parseSvgPathData(d));
Paint fillOf(Color c) => _fill(c);
Paint lineOf(Color c, double w) => _line(c, w);
