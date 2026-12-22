import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'home.dart';
import 'jacket.dart';
import 'weather.dart';
import 'wear.dart';

/// A plain button: whatever it wraps, plus focus ring, press and semantics.
class Press extends StatefulWidget {
  const Press(
      {super.key, required this.label, required this.onTap, required this.child, this.selected, this.ring = ink, this.row = false});
  final String label;
  final VoidCallback onTap;
  final Widget child;
  final bool? selected;
  final Color ring;

  /// Full-width rows stay put under the pointer; growing would push them past the edge.
  final bool row;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool down = false, focus = false, hover = false;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: widget.label,
        selected: widget.selected,
        onTap: widget.onTap,
        excludeSemantics: true,
        child: FocusableActionDetector(
          mouseCursor: SystemMouseCursors.click,
          onShowFocusHighlight: (v) => setState(() => focus = v),
          onShowHoverHighlight: (v) => setState(() => hover = v),
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
              widget.onTap();
              return null;
            })
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => setState(() => down = true),
            onTapUp: (_) => setState(() => down = false),
            onTapCancel: () => setState(() => down = false),
            onTap: widget.onTap,
            child: AnimatedScale(
              duration: const Duration(milliseconds: 110),
              scale: down ? (widget.row ? .985 : .95) : (hover && !widget.row ? 1.03 : 1),
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: focus
                        ? Border.all(color: widget.ring, width: 3, strokeAlign: BorderSide.strokeAlignOutside)
                        : null),
                child: widget.child,
              ),
            ),
          ),
        ),
      );
}

/// Phones get a sheet from the bottom, bigger screens a card in the middle.
Future<void> showCard(BuildContext context, Widget child) {
  final size = MediaQuery.sizeOf(context);
  if (size.width < 600) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: cream,
      barrierLabel: 'Close',
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
        child: SafeArea(top: false, child: child),
      ),
    );
  }
  return showDialog<void>(
    context: context,
    barrierLabel: 'Close',
    builder: (c) => Dialog(
      backgroundColor: cream,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: child),
    ),
  );
}

class _Frame extends StatelessWidget {
  const _Frame({required this.title, required this.children, this.sub});
  final String title;
  final String? sub;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(
              child: Semantics(header: true, child: Text(title, style: type(25, ink, height: 1.15))),
            ),
            Press(
              label: 'Close',
              onTap: () => Navigator.pop(context),
              child: const SizedBox.square(dimension: 48, child: Center(child: CustomPaint(size: Size(16, 16), painter: _Cross())))),
          ]),
          if (sub != null) Text(sub!, style: type(16, _soft, weight: 500, height: 1.4)),
          const SizedBox(height: 14),
          ...children,
        ]),
      );
}

const _soft = Color(0xFF6B2A49);

class _Cross extends CustomPainter {
  const _Cross();
  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(svg('M1 1L15 15M15 1L1 15'), lineOf(ink, 3));
  @override
  bool shouldRepaint(_Cross old) => false;
}

class DaysCard extends StatelessWidget {
  const DaysCard(
      {super.key,
      required this.place,
      required this.now,
      required this.chosen,
      required this.days,
      required this.onPick});
  final Place place;
  final DateTime now;
  final Moment chosen;
  final List<(Moment, Reading)> days;
  final ValueChanged<Moment> onPick;

  @override
  Widget build(BuildContext context) => _Frame(
        title: 'Which day?',
        sub: '${place.name} at ${chosen.slot == 1 ? 'noon' : slotNames[chosen.slot]}',
        children: [
          for (final (m, r) in days)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Press(
                label: '${m.label(now)}, ${r.temp.round()} degrees. ${wearFor(r.feels).title}'
                    '${r.rain >= rainLikely ? '. ${rainNote(r.rain)}' : ''}',
                selected: m.hour == chosen.hour,
                onTap: () {
                  onPick(m);
                  Navigator.pop(context);
                },
                row: true,
                child: _DayRow(m.dayName(now), r, m.hour == chosen.hour),
              ),
            ),
        ],
      );
}

class _DayRow extends StatelessWidget {
  const _DayRow(this.name, this.r, this.on);
  final String name;
  final Reading r;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final fg = on ? cream : ink, dim = on ? const Color(0xFFFFE1EA) : _soft;
    return Container(
      constraints: const BoxConstraints(minHeight: 58),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(color: on ? ink : const Color(0xFFF6E8D2), borderRadius: BorderRadius.circular(8)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: type(17, fg, height: 1.25)),
            Text(rainNote(r.rain) ?? wearFor(r.feels).title, style: type(15, dim, weight: 500, height: 1.25)),
          ]),
        ),
        Text('${r.temp.round()}°'.replaceAll('-', '−'),
            style: TextStyle(fontFamily: 'Bagel', fontSize: 30, height: 1, color: fg)),
      ]),
    );
  }
}

class PlacesCard extends StatefulWidget {
  const PlacesCard({super.key, required this.service, required this.places, required this.onChange});
  final WeatherService service;
  final List<Place> places;
  final void Function(List<Place>, Place? select) onChange;

  @override
  State<PlacesCard> createState() => _PlacesCardState();
}

class _PlacesCardState extends State<PlacesCard> {
  late List<Place> mine = [...widget.places]..sort((a, b) => b.elevation.compareTo(a.elevation));
  final text = TextEditingController();
  Timer? wait;
  List<Place>? found;
  bool busy = false, failed = false;
  int asked = 0;

  @override
  void dispose() {
    wait?.cancel();
    text.dispose();
    super.dispose();
  }

  void _typed(String _) {
    wait?.cancel();
    final q = text.text.trim();
    if (q.length < 2) {
      asked++;
      setState(() {
        found = null;
        busy = failed = false;
      });
      return;
    }
    setState(() => busy = true);
    wait = Timer(const Duration(milliseconds: 350), () => _search(q));
  }

  Future<void> _search(String q) async {
    final id = ++asked;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final r = await widget.service.search(q);
      if (mounted && id == asked) setState(() => found = r);
    } catch (_) {
      if (mounted && id == asked) setState(() => failed = true);
    }
    if (mounted && id == asked) setState(() => busy = false);
  }

  void _pick(Place p) {
    final same = mine.where((m) => m.key == p.key).firstOrNull;
    if (same == null && mine.length >= maxPlaces) return;
    widget.onChange(same == null ? [...mine, p] : mine, same ?? p);
    Navigator.pop(context);
  }

  void _remove(Place p) {
    setState(() => mine = [...mine]..remove(p));
    widget.onChange(mine, null);
  }

  @override
  Widget build(BuildContext context) {
    final searching = text.text.trim().length >= 2, full = mine.length >= maxPlaces;
    return _Frame(
      title: 'Find a place',
      sub: 'Any town or peak in the Philippines.',
      children: [
        TextField(
          controller: text,
          onChanged: _typed,
          onSubmitted: (_) => _search(text.text.trim()),
          textInputAction: TextInputAction.search,
          style: type(18, ink, weight: 600),
          decoration: InputDecoration(
            labelText: 'Town or mountain',
            labelStyle: type(17, _soft, weight: 500),
            floatingLabelStyle: type(16, ink),
            filled: true,
            fillColor: Colors.white,
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: ink, width: 2)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: pink, width: 3)),
          ),
        ),
        const SizedBox(height: 12),
        if (searching) ...[
          if (full) _note('Your zipper holds $maxPlaces places. Clear the search and take one off first.'),
          if (failed)
            _note('The search did not go through. Check your signal and try again.')
          else if (busy && found == null)
            _note('Searching')
          else if (found?.isEmpty ?? false)
            _note('Nothing by that name. Try the nearest town.'),
          if (!failed)
            for (final p in found ?? const <Place>[])
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Press(
                  label: 'Show ${p.name}, ${p.region}, ${metres(p.elevation)}',
                  onTap: () => _pick(p),
                  row: true,
                  child: _PlaceRow(p),
                ),
              ),
        ] else ...[
          Text('On your zipper', style: type(17, ink)),
          const SizedBox(height: 8),
          for (final p in mine)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _PlaceRow(p,
                  trailing: mine.length <= 2
                      ? null
                      : Press(
                          label: 'Take ${p.name} off',
                          onTap: () => _remove(p),
                          child: SizedBox(
                              height: 48, width: 76, child: Center(child: Text('Take off', style: type(15, _soft)))))),
            ),
        ],
      ],
    );
  }

  Widget _note(String s) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Semantics(liveRegion: true, child: Text(s, style: type(16, _soft, weight: 500, height: 1.4))),
      );
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow(this.p, {this.trailing});
  final Place p;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.only(left: 14, right: 6),
        decoration: BoxDecoration(color: const Color(0xFFF6E8D2), borderRadius: BorderRadius.circular(8)),
        child: Row(children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, style: type(17, ink, height: 1.25)),
                Text([if (p.region.isNotEmpty) p.region, metres(p.elevation)].join(', '),
                    style: type(15, _soft, weight: 500, height: 1.25)),
              ]),
            ),
          ),
          ?trailing,
        ]),
      );
}

class AboutCard extends StatelessWidget {
  const AboutCard({super.key, required this.status, required this.onRefresh});
  final String status;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    Widget para(String head, String body) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(head, style: type(17, ink, height: 1.3)),
            Text(body, style: type(16, _soft, weight: 500, height: 1.45)),
          ]),
        );
    Widget link(String text, String url) => Press(
          label: text,
          onTap: () => unawaited(launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)),
          child: SizedBox(
            height: 44,
            child: Align(
                alignment: Alignment.centerLeft,
                child: Text(text, style: type(16, ink).copyWith(decoration: TextDecoration.underline))),
          ),
        );
    return _Frame(title: 'About this forecast', children: [
      para(status, 'It refreshes by itself while the app is open. The last one stays on your device for when the signal goes.'),
      para('It is a forecast, not a thermometer',
          'The numbers come from a weather model, adjusted for how high each place is. An open summit with wind can be colder. Between two places, Tugnaw estimates from the nearest ones above and below.'),
      para('Not for climb decisions',
          'Check PAGASA and your guide or the local tourism office before you go up a mountain.'),
      link('Check PAGASA', 'https://www.pagasa.dost.gov.ph/'),
      link('Weather data by Open-Meteo.com (CC BY 4.0)', 'https://open-meteo.com/'),
      const SizedBox(height: 10),
      Press(
        label: 'Refresh now',
        row: true,
        onTap: () {
          onRefresh();
          Navigator.pop(context);
        },
        child: Container(
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(25)),
            child: Text('Refresh now', style: type(17, cream))),
      ),
    ]);
  }
}
