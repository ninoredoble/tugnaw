import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import 'jacket.dart';
import 'person.dart';
import 'sheets.dart';
import 'weather.dart';
import 'wear.dart';

TextStyle type(double size, Color color, {double weight = 700, double? height, double? spacing}) =>
    TextStyle(
        fontFamily: 'Gabarito',
        fontSize: size,
        color: color,
        height: height,
        letterSpacing: spacing,
        fontWeight: FontWeight.values[(weight ~/ 100) - 1],
        fontVariations: [FontVariation('wght', weight)]);

class Home extends StatefulWidget {
  const Home({super.key, required this.service, required this.store, required this.clock});
  final WeatherService service;
  final Store store;
  final DateTime Function() clock;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with TickerProviderStateMixin, WidgetsBindingObserver {
  List<Place> places = firstPlaces.toList();
  Forecast? forecast;
  bool failed = false, loading = true;
  late Moment moment = Moment.next(now);
  late Place chosen = places[2];

  final zip = ValueNotifier<double>(0);
  bool dragging = false;
  late final AnimationController _spring = AnimationController.unbounded(vsync: this)
    ..addListener(() => zip.value = _spring.value);
  late final _beat = AnimationController(vsync: this, duration: const Duration(seconds: 6));
  late final _beanie = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  final _focus = FocusNode(debugLabel: 'zip');
  Timer? _minute;
  Cloth? _cloth;
  double _wheel = 0;
  int _request = 0;
  bool _still = false;

  DateTime get now => philippineTime(widget.clock());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    zip.addListener(_react);
    _minute = Timer.periodic(const Duration(minutes: 1), (_) => _tick());
    _begin();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final f = WidgetsBinding.instance.platformDispatcher.accessibilityFeatures;
    _still = MediaQuery.disableAnimationsOf(context) || f.disableAnimations || f.reduceMotion;
    if (_still) {
      _beat
        ..stop()
        ..value = .3;
    } else if (!_beat.isAnimating) {
      _beat.repeat();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _minute?.cancel();
    _spring.dispose();
    _beat.dispose();
    _beanie.dispose();
    _focus.dispose();
    zip.dispose();
    _cloth?.image.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _tick();
  }

  Future<void> _begin() async {
    final (saved, last) = await widget.store.load();
    if (!mounted) return;
    setState(() {
      places = saved;
      chosen = _startingPlace();
      if (last != null && last.covers(places, moment.hour)) {
        forecast = last;
        loading = false;
      }
    });
    zip.value = _lowest.elevation;
    if (forecast != null) _go(chosen);
    if (forecast == null || _isOld) await _refresh();
  }

  Place _startingPlace() {
    final up = [...places]..sort((a, b) => a.elevation.compareTo(b.elevation));
    return up[up.length ~/ 2];
  }

  bool get _isOld =>
      forecast == null || widget.clock().difference(forecast!.fetched) > const Duration(minutes: 30);

  /// Keeps an open app honest: moves on when a time has passed, and fetches again.
  void _tick() {
    if (!mounted) return;
    setState(() {
      if (!moment.hour.isAfter(now)) moment = Moment.next(now);
    });
    if (_isOld && !loading) _refresh();
  }

  Future<void> _refresh() async {
    final id = ++_request, asked = [...places], first = forecast == null;
    setState(() => loading = true);
    try {
      final f = await widget.service.fetch(asked);
      if (!mounted || id != _request) return;
      setState(() {
        forecast = f;
        failed = loading = false;
      });
      if (first) _go(chosen);
      await widget.store.save(places, f);
    } catch (_) {
      if (!mounted || id != _request) return;
      setState(() {
        failed = true;
        loading = false;
      });
    }
  }

  Place get _lowest => places.reduce((a, b) => a.elevation <= b.elevation ? a : b);
  Place get _highest => places.reduce((a, b) => a.elevation >= b.elevation ? a : b);

  Reading? get reading {
    final f = forecast;
    if (f == null) return null;
    return _settled ? f.at(chosen, moment.hour) : f.between(places, zip.value, moment.hour);
  }

  bool get _settled => !dragging && (zip.value - chosen.elevation).abs() < 12;

  void _react() {
    final want = (reading?.feels ?? 20) < 12;
    if (want != (_beanie.status == AnimationStatus.forward || _beanie.isCompleted)) {
      if (_still) {
        _beanie.value = want ? 1 : 0;
      } else {
        want ? _beanie.forward() : _beanie.reverse();
      }
    }
  }

  void _go(Place p, {double velocity = 0}) {
    setState(() {
      chosen = p;
      dragging = false;
    });
    if (_still) {
      _spring.stop();
      zip.value = p.elevation;
    } else {
      _spring.value = zip.value;
      _spring.animateWith(SpringSimulation(
          SpringDescription.withDampingRatio(mass: 1, stiffness: 130, ratio: .82),
          zip.value, p.elevation, velocity,
          tolerance: const Tolerance(distance: .5, velocity: 1), snapToEnd: true));
    }
    _react();
  }

  void _step(int by) {
    final up = [...places]..sort((a, b) => a.elevation.compareTo(b.elevation));
    final i = (up.indexOf(chosen) + by).clamp(0, up.length - 1);
    if (up[i] != chosen) {
      HapticFeedback.selectionClick();
      _go(up[i]);
    }
  }

  void _dragStart(DragStartDetails _) {
    _spring.stop();
    setState(() => dragging = true);
  }

  void _drag(Stage stage, double dy) {
    final before = _nearest(zip.value);
    final y = stage.yAt(zip.value) + dy;
    zip.value = stage.metresAt(y).clamp(_lowest.elevation, math.min(_highest.elevation, Stage.maxMetres));
    if (_nearest(zip.value) != before) HapticFeedback.selectionClick();
  }

  Place _nearest(double m) =>
      places.reduce((a, b) => (a.elevation - m).abs() <= (b.elevation - m).abs() ? a : b);

  void _dragEnd(Stage stage, double velocity) {
    final perUnit = Stage.maxMetres / (stage.bottom - Stage.top);
    final v = (-velocity * perUnit).clamp(-6000.0, 6000.0);
    _go(_nearest(zip.value + v * .12), velocity: v);
  }

  Future<void> _setPlaces(List<Place> next, {Place? select}) async {
    setState(() {
      places = next;
      if (select != null) {
        chosen = select;
      } else if (!next.contains(chosen)) {
        chosen = _nearest(chosen.elevation);
      }
    });
    unawaited(widget.store.save(places, forecast));
    await _refresh();
    if (mounted) _go(chosen);
  }

  void _openPlaces() => showCard(
      context,
      PlacesCard(
          service: widget.service,
          places: places,
          onChange: (p, select) => _setPlaces(p, select: select)));

  void _openDays() {
    final f = forecast;
    if (f == null) return;
    final first = Moment.today(now);
    showCard(
        context,
        DaysCard(
          place: chosen,
          now: now,
          chosen: moment,
          days: [
            for (var i = 0; i < 8; i++)
              if (Moment(first.add(Duration(days: i)), moment.slot) case final m
                  when m.hour.isAfter(now) && f.at(chosen, m.hour) != null)
                (m, f.at(chosen, m.hour)!)
          ],
          onPick: (m) => setState(() => moment = m),
        ));
    _go(chosen);
  }

  void _openAbout() => showCard(
      context, AboutCard(status: _status.replaceAll('\n', ' '), onRefresh: () => unawaited(_refresh())));

  String get _status {
    final f = forecast;
    if (f == null) return loading ? 'Getting the forecast' : 'No forecast yet';
    final when = ago(f.fetched, widget.clock());
    return failed ? 'No signal.\nSaved $when' : 'Updated $when';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        resizeToAvoidBottomInset: false,
        body: LayoutBuilder(builder: (context, box) {
          final pad = MediaQuery.paddingOf(context);
          final w = box.maxWidth, h = box.maxHeight;
          if (w < 50 || h < 50) return const SizedBox();
          final wide = w > h, phone = h / w > 1.45;
          // A phone fits the width; larger screens fit the height.
          var scale = phone
              ? math.min(w / 412, (h - pad.vertical) / 700)
              : (h - pad.vertical) / (wide ? 860 : 892);
          scale = scale.clamp(phone ? .7 : .85, 1.7);
          final inset = math.max(0.0, pad.top / scale - 26), foot = pad.bottom / scale;
          final width = w / scale;
          final height = math.max(700.0, h / scale - inset - foot);
          final stage = Stage(width, height, phone ? width - 120 : width * (wide ? .62 : .6), wide);
          final full = height + inset + foot;
          final scrolls = full * scale > h + 1;
          final scene = SizedBox(
            width: w,
            height: math.max(h, full * scale),
            child: FittedBox(
              fit: BoxFit.fill,
              child: SizedBox(
                width: width,
                height: full,
                child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.12, child: _scene(stage, inset, full, scale, phone, scrolls)),
              ),
            ),
          );
          return scrolls ? SingleChildScrollView(child: scene) : scene;
        }),
      );

  Widget _scene(Stage stage, double inset, double full, double scale, bool phone, bool scrolls) {
    final ratio = (scale * MediaQuery.devicePixelRatioOf(context)).clamp(1.0, 2.5);
    final clothHeight = full - inset + 4;
    if (_cloth == null || _cloth!.height != clothHeight || _cloth!.ratio != ratio) {
      final old = _cloth;
      _cloth = Cloth(clothHeight, ratio);
      WidgetsBinding.instance.addPostFrameCallback((_) => old?.image.dispose());
    }
    final zx = stage.zipX, n = stage.number, left = stage.wide ? math.max(56.0, zx - 700) : (phone ? 24.0 : 40.0);
    final bar = stage.height - 68;
    final headline = stage.wide ? 82.0 : (phone ? 31.0 : 46.0);
    final headTop = stage.wide ? 56.0 : (phone ? 44.0 : 56.0);

    return Stack(clipBehavior: Clip.hardEdge, children: [
      Positioned.fill(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _Shifted(
                inset,
                PersonPainter(stage, _mood, repaint: Listenable.merge([zip, _beat, _beanie])),
                Listenable.merge([zip, _beat, _beanie])),
          ),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        top: inset,
        bottom: 0,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: Listener(
              onPointerSignal: scrolls
                  ? null
                  : (e) {
                      if (e is! PointerScrollEvent) return;
                      _wheel += e.scrollDelta.dy;
                      if (_wheel.abs() > 60) {
                        _step(_wheel < 0 ? 1 : -1);
                        _wheel = 0;
                      }
                    },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onVerticalDragStart: scrolls ? null : _dragStart,
                onVerticalDragUpdate: scrolls ? null : (d) => _drag(stage, d.delta.dy),
                onVerticalDragEnd: scrolls ? null : (d) => _dragEnd(stage, d.velocity.pixelsPerSecond.dy),
                child: RepaintBoundary(child: CustomPaint(painter: JacketPainter(stage, _cloth!, zip))),
              ),
            ),
          ),
          Positioned(
            left: left,
            top: headTop,
            child: Semantics(
              header: true,
              child: Text('How cold\nis it up\nthere?', style: type(headline, ink, height: 1, spacing: -headline * .01)),
            ),
          ),
          Positioned(
            left: left,
            top: headTop + headline * 3 + (phone ? 12 : 22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _FindButton(onTap: _openPlaces, big: stage.wide),
              Press(
                label: '${_status.replaceAll('\n', ' ')}. About this forecast',
                onTap: _openAbout,
                child: SizedBox(
                  height: 44,
                  width: phone ? 158 : 240,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(_status,
                        style: type(stage.wide ? 16 : 14, ink, weight: 600, height: 1.15).copyWith(
                            decoration: TextDecoration.underline,
                            decorationStyle: TextDecorationStyle.dotted,
                            decorationColor: ink)),
                  ),
                ),
              ),
            ]),
          ),
          ..._tags(stage, phone),
          Positioned(
            left: zx - 232,
            top: n - 130,
            child: IgnorePointer(
              child: ValueListenableBuilder(
                  valueListenable: zip, builder: (_, _, _) => _Degrees(reading?.temp.round())),
            ),
          ),
          Positioned(
            left: zx - 228,
            top: n + 14,
            width: 212,
            child: IgnorePointer(
              child: ValueListenableBuilder(
                valueListenable: zip,
                builder: (_, _, _) => ExcludeSemantics(
                  excluding: !_settled,
                  child: Text(forecast == null ? '' : _settled ? chosen.name : '${metres(zip.value)} up',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: type(21, cream, height: 1.25)),
                ),
              ),
            ),
          ),
          if (forecast != null)
            Positioned(
              left: zx - 228,
              top: n + 39,
              child: Press(
                label: '${moment.label(now)}. Choose another day',
                onTap: _openDays,
                child: SizedBox(
                  height: 44,
                  child: Align(
                    alignment: const Alignment(-1, -.55),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(moment.label(now), style: type(17, const Color(0xFFFFE1EA), height: 1.2)),
                      const SizedBox(width: 6),
                      const CustomPaint(size: Size(11, 7), painter: _Caret()),
                    ]),
                  ),
                ),
              ),
            ),
          Positioned(
            left: zx - 230,
            top: n + 86,
            child: ValueListenableBuilder(valueListenable: zip, builder: (_, _, _) => _advice()),
          ),
          _pull(stage),
          Positioned(
            left: phone ? 16 : (stage.wide ? left : (stage.width - 520) / 2),
            width: phone ? stage.width - 32 : (stage.wide ? (zx - 384 - left).clamp(264.0, 350.0) : 520),
            top: bar,
            child: _TimeBar(
                slot: moment.slot,
                still: _still,
                onPick: (s) {
                  setState(() => moment = moment.withSlot(s, now));
                  _react();
                }),
          ),
        ]),
      ),
    ]);
  }

  Mood _mood() {
    final r = reading;
    final y = (zip.value / Stage.maxMetres).clamp(0.0, 1.0);
    return Mood(
        warmth: r?.feels ?? 22,
        beanie: Curves.easeOutBack.transform(_beanie.value).clamp(0, 1.06),
        beat: _beat.value,
        look: 1 - y * 1.6,
        rain: (r?.rain ?? 0) >= rainLikely);
  }

  Widget _advice() {
    final r = reading;
    if (r == null) {
      return loading
          ? const _Label(title: 'One moment', notes: ['Getting the forecast'])
          : Press(
              label: 'No forecast yet. Try again',
              onTap: () => unawaited(_refresh()),
              child: const _Label(title: 'Try again', notes: ['Tugnaw needs a signal']));
    }
    final low = _lowest, base = forecast!.at(low, moment.hour);
    final wear = wearFor(r.feels), rain = rainNote(r.rain);
    final isLow = _settled && chosen == low;
    return Semantics(
      liveRegion: _settled,
      child: _Label(title: wear.title, notes: [
        isLow || base == null ? 'Feels like ${r.feels.round()}°' : compare(r.temp, base.temp, low.tag),
        ?rain,
      ]),
    );
  }

  List<Widget> _tags(Stage stage, bool phone) {
    const gap = 38.0;
    final order = [...places]..sort((a, b) => b.elevation.compareTo(a.elevation));
    final ys = [for (final p in order) stage.yAt(p.elevation)];
    // Push neighbours apart, first down, then back up from the bottom.
    for (var i = 1; i < ys.length; i++) {
      ys[i] = math.max(ys[i], ys[i - 1] + gap);
    }
    final floor = stage.bottom + 14;
    for (var i = ys.length - 1; i >= 0; i--) {
      final limit = i == ys.length - 1 ? floor : ys[i + 1] - gap;
      ys[i] = math.min(ys[i], limit);
    }
    return [
      for (var i = 0; i < order.length; i++)
        Positioned(
          right: phone ? 0 : null,
          left: phone ? null : stage.zipX + 92,
          top: ys[i] - 19,
          child: Press(
            label: '${order[i].name}, ${metres(order[i].elevation)}',
            selected: order[i] == chosen,
            onTap: () {
              HapticFeedback.selectionClick();
              _go(order[i]);
            },
            child: _Tag(order[i].tag, on: order[i] == chosen, sewn: phone, max: phone ? 116 : 140),
          ),
        ),
    ];
  }

  Widget _pull(Stage stage) {
    String say(Place p) {
      final r = forecast?.at(p, moment.hour);
      return '${p.name}, ${metres(p.elevation)}${r == null ? '' : ', ${r.temp.round()} degrees'}';
    }

    final up = [...places]..sort((a, b) => a.elevation.compareTo(b.elevation));
    final i = up.indexOf(chosen);
    return ValueListenableBuilder(
      valueListenable: zip,
      builder: (_, m, child) => Positioned(left: stage.zipX - 34, top: stage.yAt(m) - 24, child: child!),
      child: Semantics(
        slider: true,
        label: 'Zipper, how high you are going',
        value: say(chosen),
        increasedValue: i < up.length - 1 ? say(up[i + 1]) : null,
        decreasedValue: i > 0 ? say(up[i - 1]) : null,
        onIncrease: i < up.length - 1 ? () => _step(1) : null,
        onDecrease: i > 0 ? () => _step(-1) : null,
        child: Focus(
          focusNode: _focus,
          onKeyEvent: (_, e) {
            if (e is KeyUpEvent) return KeyEventResult.ignored;
            final by = switch (e.logicalKey) {
              LogicalKeyboardKey.arrowUp || LogicalKeyboardKey.arrowRight => 1,
              LogicalKeyboardKey.arrowDown || LogicalKeyboardKey.arrowLeft => -1,
              LogicalKeyboardKey.end => places.length,
              LogicalKeyboardKey.home => -places.length,
              _ => 0,
            };
            if (by == 0) return KeyEventResult.ignored;
            _step(by);
            return KeyEventResult.handled;
          },
          child: MouseRegion(
            cursor: dragging ? SystemMouseCursors.grabbing : SystemMouseCursors.grab,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onVerticalDragStart: _dragStart,
              onVerticalDragUpdate: (d) => _drag(stage, d.delta.dy),
              onVerticalDragEnd: (d) => _dragEnd(stage, d.velocity.pixelsPerSecond.dy),
              child: ListenableBuilder(
                listenable: _focus,
                builder: (_, _) => CustomPaint(
                    size: const Size(68, 112),
                    painter: PullPainter(_focus.hasFocus &&
                        FocusManager.instance.highlightMode == FocusHighlightMode.traditional)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints another painter lower down, below a phone's status bar.
class _Shifted extends CustomPainter {
  _Shifted(this.dy, this.inner, Listenable repaint) : super(repaint: repaint);
  final double dy;
  final PersonPainter inner;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, fillOf(sceneColor(inner.mood().warmth, 0)));
    canvas.translate(0, dy);
    inner.paint(canvas, Size(size.width, size.height - dy));
  }

  @override
  bool shouldRepaint(_Shifted old) => true;
}

class _Degrees extends StatelessWidget {
  const _Degrees(this.value);
  final int? value;

  @override
  Widget build(BuildContext context) => Semantics(
        label: value == null ? null : '$value degrees',
        excludeSemantics: true,
        child: Baseline(
          baseline: 130,
          baselineType: TextBaseline.alphabetic,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(value == null ? '–' : '$value'.replaceAll('-', '−'),
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                      fontFamily: 'Bagel', fontSize: 124, height: 1, letterSpacing: -5, color: cream)),
              if (value != null)
                Container(
                    margin: const EdgeInsets.only(left: 9, top: 23),
                    width: 29,
                    height: 29,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle, border: Border.all(color: cream, width: 8.5))),
            ],
          ),
        ),
      );
}

/// A care label, stitched on.
class _Label extends StatelessWidget {
  const _Label({required this.title, required this.notes});
  final String title;
  final List<String> notes;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: const StitchPainter(),
        child: Container(
          constraints: const BoxConstraints(minWidth: 186, minHeight: 66),
          padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title, style: type(18, ink, height: 1.2)),
            for (final n in notes) Text(n, style: type(15, const Color(0xFF6B2A49), height: 1.3)),
          ]),
        ),
      );
}

class StitchPainter extends CustomPainter {
  const StitchPainter({this.fill = cream, this.thread = ink});
  final Color fill, thread;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8));
    canvas.drawRRect(r, fillOf(fill));
    final path = Path()..addRRect(r.deflate(5));
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 8) {
        canvas.drawPath(m.extractPath(d, d + 4), lineOf(thread, 1.6)..strokeCap = StrokeCap.butt);
      }
    }
  }

  @override
  bool shouldRepaint(StitchPainter old) => old.fill != fill || old.thread != thread;
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {required this.on, required this.sewn, required this.max});
  final String text;
  final bool on, sewn;
  final double max;

  @override
  Widget build(BuildContext context) {
    final a = on ? ink : cream, b = on ? cream : ink;
    return Container(
      height: 38,
      alignment: Alignment.center,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 30,
        constraints: BoxConstraints(maxWidth: max),
        padding: EdgeInsets.fromLTRB(6, 5, sewn ? 14 : 12, 5),
        decoration: BoxDecoration(
            color: a, borderRadius: BorderRadius.horizontal(left: const Radius.circular(5), right: Radius.circular(sewn ? 0 : 5))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          CustomPaint(size: const Size(2, 20), painter: _Stitches(b)),
          const SizedBox(width: 7),
          Flexible(
              child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: type(15, b, height: 1.2))),
        ]),
      ),
    );
  }
}

class _Stitches extends CustomPainter {
  const _Stitches(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    for (var y = 0.0; y < size.height; y += 6) {
      canvas.drawRect(Rect.fromLTWH(0, y, 2, 3), fillOf(color));
    }
  }

  @override
  bool shouldRepaint(_Stitches old) => old.color != color;
}

class _Caret extends CustomPainter {
  const _Caret();
  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawPath(svg('M1.5 1L5.5 5.5L9.5 1'), lineOf(const Color(0xFFFFE1EA), 2.4));
  @override
  bool shouldRepaint(_Caret old) => false;
}

class _FindButton extends StatelessWidget {
  const _FindButton({required this.onTap, required this.big});
  final VoidCallback onTap;
  final bool big;

  @override
  Widget build(BuildContext context) => Press(
        label: 'Find a place',
        onTap: onTap,
        child: Container(
          height: big ? 50 : 44,
          padding: EdgeInsets.symmetric(horizontal: big ? 20 : 16),
          decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(25)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text('Find a place', style: type(big ? 19 : 16, cream, height: 1.2)),
          ]),
        ),
      );
}

class _TimeBar extends StatelessWidget {
  const _TimeBar({required this.slot, required this.onPick, required this.still});
  final int slot;
  final ValueChanged<int> onPick;
  final bool still;

  @override
  Widget build(BuildContext context) => Container(
        height: 52,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(26)),
        child: Stack(children: [
          AnimatedAlign(
            duration: Duration(milliseconds: still ? 0 : 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment(slot - 1.0, 0),
            child: FractionallySizedBox(
              widthFactor: 1 / 3,
              heightFactor: 1,
              child: DecoratedBox(decoration: BoxDecoration(color: ice, borderRadius: BorderRadius.circular(21))),
            ),
          ),
          Row(children: [
            for (var i = 0; i < 3; i++)
              Expanded(
                child: Press(
                  label: slotNames[i],
                  selected: i == slot,
                  ring: cream,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onPick(i);
                  },
                  child: SizedBox(
                    height: 42,
                    child: Center(child: Text(slotNames[i], style: type(17, i == slot ? ink : cream))),
                  ),
                ),
              ),
          ]),
        ]),
      );
}
