import os
import re
import shutil

DATA = '/tmp/r2/lib/data.dart'
SITE = '/tmp/site49/index.html'
CLIPDIR = '/tmp/site49/clips'
OUTDIR = '/tmp/r2/assets/ex'

src = open(DATA, encoding='utf-8').read()

# Ex('ar', 'en', 'type', 'cue', ['Alt One', 'Alt Two'])
pat = re.compile(r"Ex\('([^']*)',\s*'([^']*)',\s*'([^']*)',\s*'([^']*)',\s*\[([^\]]*)\]\)")
names = []
for m in pat.finditer(src):
    en = m.group(2)
    alts = [a.strip().strip("'") for a in m.group(5).split(',') if a.strip()]
    names.append(en)
    names.extend(alts)

site = open(SITE, encoding='utf-8').read()
m = re.search(r"const CLIPS=new Set\(\[([^\]]*)\]\);", site)
clips = set(re.findall(r'"([^"]+)"', m.group(1)))

def slug(n):
    s = re.sub(r'[^a-z0-9]+', '-', n.lower())
    return s.strip('-')

os.makedirs(OUTDIR, exist_ok=True)
bundled, missing = [], []
for n in names:
    s = slug(n)
    if s in clips and os.path.exists(os.path.join(CLIPDIR, s + '-t.webp')):
        if s not in bundled:
            bundled.append(s)
            shutil.copyfile(os.path.join(CLIPDIR, s + '-t.webp'),
                            os.path.join(OUTDIR, s + '-t.webp'))
    else:
        missing.append(n)

print('exercise names in the app:', len(names), 'unique:', len(set(names)))
print('bundled thumbs:', len(bundled))
print('without a clip (book icon fallback):', len(missing))
for n in missing:
    print('   no clip:', n)

body = '\n'.join("  '%s'," % s for s in sorted(bundled))
dart = """// Exercise thumbnails, bundled from the same clips the website uses on its
// exercise cards (clips/<name>-t.webp there). Keyed the way the site keys them:
// the English exercise name, slugified. Regenerate with tool/gen_ex_thumbs.py
// after adding an exercise or a clip.

const Set<String> _bundled = {
%s
};

String _slug(String n) => n.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');

/// Asset path for an exercise name, or null when there is no clip for it (the
/// card then shows the book icon, exactly like the site).
String? exThumb(String? name) {
  if (name == null || name.isEmpty) return null;
  final s = _slug(name);
  return _bundled.contains(s) ? 'assets/ex/$s-t.webp' : null;
}
""" % body
open('/tmp/r2/lib/ex_thumbs.dart', 'w', encoding='utf-8').write(dart)
print('wrote lib/ex_thumbs.dart')
print('total bytes of thumbs:', sum(os.path.getsize(os.path.join(OUTDIR, f)) for f in os.listdir(OUTDIR)))
