/// What to wear, decided from the "feels like" temperature and the chance of rain.
class Wear {
  const Wear(this.title, this.beanie);
  final String title;
  final bool beanie;
}

/// Thresholds are in °C, for someone used to the lowlands.
Wear wearFor(double feels) {
  if (feels >= 26) return const Wear('No jacket needed', false);
  if (feels >= 21) return const Wear('Bring a light layer', false);
  if (feels >= 15) return const Wear('Bring a jacket', false);
  if (feels >= 9) return Wear('Wear a thick jacket', feels < 12);
  return const Wear('Jacket, beanie, gloves', true);
}

const rainLikely = 50;

String? rainNote(double chance) =>
    chance >= rainLikely ? 'Rain likely, ${chance.round()}%' : null;

/// "7° colder than CDO". Both numbers are rounded first, so the sentence always
/// matches the two temperatures a person can read on screen.
String compare(double here, double there, String thereName) {
  final d = there.round() - here.round();
  if (d == 0) return 'Same as $thereName';
  return '${d.abs()}° ${d > 0 ? 'colder' : 'warmer'} than $thereName';
}
