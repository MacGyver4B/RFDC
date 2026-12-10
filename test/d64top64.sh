#!/bin/sh
# D64 -> P64 auf Sektorebene (Gegenstueck zu docufolder vice/werkzeuge/p64tod64.sh).
# Formatiert mit Name und ID aus der BAM des D64 und kopiert alle 683 Sektoren.
#
# Weg: D64 -> G64 (c1541 format + bcopy) -> P64 (g64top64 aus docufolder vice/werkzeuge).
#
#   d64top64.sh <c1541> <g64top64> ein.d64 aus.p64
C=${1:?c1541}; G2P=${2:?g64top64}; IN=${3:?ein.d64}; OUT=${4:?aus.p64}
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
cp "$IN" "$W/ein.d64"
NAMEID=$(python3 -I - "$IN" <<'EOF'
import sys
d = open(sys.argv[1], 'rb').read(); b = d[357 * 256:358 * 256]
name = b[0x90:0xa0].rstrip(b'\xa0').decode('latin1').lower() or 'rfdc'
print('%s,%s' % (name.replace(',', ' '), b[0xa2:0xa4].decode('latin1').lower()))
EOF
)
rm -f "$OUT"; "$C" -format "$NAMEID" g64 "$W/zw.g64" >/dev/null 2>&1 || exit 1
python3 -I - "$W/ein.d64" "$W/zw.g64" > "$W/cmds" <<'EOF'
import sys
spt = lambda t: 21 if t <= 17 else 19 if t <= 24 else 18 if t <= 30 else 17
print("attach %s 8" % sys.argv[1]); print("attach %s 9" % sys.argv[2])
for t in range(1, 36):
    for s in range(spt(t)):
        print("bcopy %d %d %d %d 8 9" % (t, s, t, s))
print("quit")
EOF
"$C" < "$W/cmds" 2>&1 | grep -iv "opencbm\|recognised\|attached\|detached" | grep -i "err\|fail\|cannot"
"$G2P" "$W/zw.g64" "$OUT" || exit 1
exit 0
