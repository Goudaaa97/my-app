// Exercise thumbnails, bundled from the same clips the website uses on its
// exercise cards (clips/<name>-t.webp there). Keyed the way the site keys them:
// the English exercise name, slugified. Regenerate with tool/gen_ex_thumbs.py
// after adding an exercise or a clip.

const Set<String> _bundled = {
  'assisted-pull-up',
  'back-extension',
  'back-squat',
  'barbell-curl',
  'barbell-ohp',
  'barbell-row',
  'bench-dips',
  'bench-press',
  'bulgarian-split-squat',
  'cable-crunch',
  'cable-curl',
  'cable-lateral-raise',
  'cable-overhead',
  'cable-pull-through',
  'chest-press-machine',
  'chest-supported-row',
  'cross-body-curl',
  'dead-bug',
  'dumbbell-curl',
  'dumbbell-press',
  'dumbbell-rdl',
  'face-pull',
  'glute-bridge',
  'goblet-squat',
  'hack-squat',
  'hammer-curl',
  'hip-thrust',
  'incline-barbell',
  'incline-db-press',
  'incline-machine',
  'lat-pulldown',
  'lateral-raise',
  'leg-curl',
  'leg-press',
  'leg-press-calf',
  'machine-lateral',
  'machine-row',
  'machine-shoulder-press',
  'nordic-curl',
  'one-arm-db-row',
  'overhead-triceps-extension',
  'plank',
  'rear-delt-fly',
  'reverse-pec-deck',
  'romanian-deadlift',
  'rope-cable-curl',
  'seated-cable-row',
  'seated-calf-raise',
  'seated-db-shoulder-press',
  'single-arm-pulldown',
  'skull-crushers',
  'standing-calf-raise',
  'step-ups',
  'straight-bar-pushdown',
  'swiss-ball-curl',
  't-bar-row',
  'triceps-pushdown',
  'walking-lunges',
};

String _slug(String n) => n.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');

/// Asset path for an exercise name, or null when there is no clip for it (the
/// card then shows the book icon, exactly like the site).
String? exThumb(String? name) {
  if (name == null || name.isEmpty) return null;
  final s = _slug(name);
  return _bundled.contains(s) ? 'assets/ex/$s-t.webp' : null;
}
