#!/usr/bin/env bash
# فحص الفتح على إيموليتور أندرويد — الجزء اللي بيمسك الشاشة السودا.
#
#   tool/emulator_smoke.sh <apk>
#
# بيعمل حاجتين، وكل واحدة لازم تنجح:
#   1) فتح عادي (cold start): أول فريم حقيقي لازم يظهر في مدة معقولة، والعملية تفضل عايشة،
#      والشاشة مش لون واحد (الشاشة السودا بالظبط = لون واحد #111214).
#   2) فتح من غير نت (airplane mode): برضه لازم يرسم شاشة (شاشة الاعتذار)، مش شاشة سودا.
#
# أي فشل = exit 1، والصور بتتحفظ في /tmp/emu-shots للتقرير.
set -uo pipefail

APK="${1:?usage: emulator_smoke.sh <apk>}"
PKG="app.rafiq.elhadid"
ACT="$PKG/.MainActivity"
OUT="/tmp/emu-shots"
FIRST_FRAME_TIMEOUT="${FIRST_FRAME_TIMEOUT:-90}"
mkdir -p "$OUT"
fail=0

shot() { # $1 = name
  adb exec-out screencap -p > "$OUT/$1.png" 2>/dev/null
  python3 - "$OUT/$1.png" "$1" <<'PY'
import sys, zlib, struct
p, name = sys.argv[1], sys.argv[2]
try:
    from PIL import Image
except Exception:
    print(f"{name}: pillow missing, pixel check skipped")
    sys.exit(2)
im = Image.open(p).convert('RGB')
im2 = im.resize((60, 120))
px = list(im2.getdata())
uniq = len(set(px))
# أكثر لون متكرر: لو الشاشة لون واحد، ده هو اللي بيحصل في الشاشة السودا
from collections import Counter
top, n = Counter(px).most_common(1)[0]
share = n / len(px)
print(f"{name}: {uniq} distinct colours (60x120 sample), dominant {top} = {share:.0%}")
sys.exit(0 if share < 0.90 and uniq > 12 else 1)
PY
  return $?
}

cold_start() { # $1 = label
  local label="$1"
  adb shell am force-stop "$PKG"
  adb shell pidof "$PKG" >/dev/null 2>&1 && { echo "$label: process survived force-stop"; fail=1; }
  adb logcat -c 2>/dev/null || true
  adb shell am start -W -n "$ACT" >/dev/null 2>&1
  local waited=0 ok=0
  while [ "$waited" -lt "$FIRST_FRAME_TIMEOUT" ]; do
    if adb logcat -d 2>/dev/null | grep -q "Displayed $PKG/.MainActivity"; then ok=1; break; fi
    sleep 2; waited=$((waited+2))
  done
  if [ "$ok" = 1 ]; then
    echo "$label: first frame displayed after ~${waited}s"
    adb logcat -d | grep "Displayed $PKG" | tail -1
  else
    echo "$label: FAILED — no first frame within ${FIRST_FRAME_TIMEOUT}s"
    adb logcat -d | tail -40
    fail=1
  fi
  if adb shell pidof "$PKG" >/dev/null 2>&1; then echo "$label: process alive"; else echo "$label: FAILED — process died"; fail=1; fi
  sleep 3
  if shot "$label"; then echo "$label: screen is not a single flat colour"; else echo "$label: FAILED — screen looks blank/black"; fail=1; fi
}

echo "== install"
adb install -r "$APK" || { echo "install failed"; exit 1; }
adb shell pm list packages | grep -q "$PKG" || { echo "package not installed"; exit 1; }

echo "== launch 1: normal cold start"
adb shell cmd connectivity airplane-mode disable >/dev/null 2>&1 || true
cold_start "1-normal"

echo "== launch 2: cold start with no network"
adb shell svc wifi disable >/dev/null 2>&1 || true
adb shell svc data disable >/dev/null 2>&1 || true
adb shell cmd connectivity airplane-mode enable >/dev/null 2>&1 || true
sleep 3
cold_start "2-offline"

echo "== done (fail=$fail)"
ls -la "$OUT"
exit "$fail"
