#!/bin/sh
# Kopierprogramm (rfdc.prg) in VICE ohne KFF2: echte 1541 auf 8, REU 1 MB.
#
#   VICEBUILD=<all-in-one-Build> VICESRC=<vice>/vice [RFDCBAU=/tmp/rfdc-bau] \
#   [WORK=/tmp/kopie] test/kopie-test.sh <fall> [vice-optionen]
#
# Faelle (Ziel):
#   leer     unformatierte Diskette (nur $55) - Formatieren mit Quell-ID
#   andere   mit c1541 formatiert, andere ID - Header bleiben (kein F)
#   f        wie andere, aber F (Formatieren mit Quell-ID)
# Quelle - D64 mit Zufallsdaten in allen 683 Sektoren (gueltige BAM, ID "q9").
# Tasten an festen Punkten (Monitor, Testregel 3)
#   Start (v8-Warteschleife pq9) - "v" (Verify) + Leertaste, bei Fall f zusaetzlich "f"
#   Zieldiskette (kz2 im Formatteil) - Ziel einlegen (attach), Leertaste
#   Ende (fw2, weitere Kopie?) - Bildschirmfoto, Ende
# Pruefung - Ziel (G64) -> D64 mit c1541, Vergleich aller Sektoren mit der Quelle.
set -e
B=${VICEBUILD:?}; S=${VICESRC:?}
O=${RFDCBAU:-/tmp/rfdc-bau}
W=${WORK:-$(mktemp -d)}
F=${1:?fall}; shift
C=$B/src/c1541
mkdir -p "$W"; cd "$W"
xa -l kopie.lab -o /dev/null "$O/kopie.a65" 2>/dev/null || (cd "$O" && xa -l "$W/kopie.lab" -o /dev/null kopie.a65 2>/dev/null)
(cd "$O" && xa -DKOPIE=1 -l "$W/kfmt.lab" -o /dev/null t3.a65 2>/dev/null)
adr() { awk -F', ' -v n="$1" '$1 == n { print substr($2, 3) }' "$2"; }
PQ9=$(adr pq9 kopie.lab); FW2=$(adr fw2 kopie.lab); KZ2=$(adr kz2 kfmt.lab)

python3 -I - <<'PY'
import random
random.seed(1)
spt = lambda t: 21 if t <= 17 else 19 if t <= 24 else 18 if t <= 30 else 17
d = bytearray()
for t in range(1, 36):
    for s in range(spt(t)):
        d += bytes(random.randrange(256) for _ in range(256))
o = sum(spt(t) for t in range(1, 18)) * 256          # 18/0 - BAM
bam = bytearray(256); bam[0] = 18; bam[1] = 1; bam[2] = 0x41
bam[0x90:0xa0] = b"RFDC QUELLE".ljust(16, b"\xa0"); bam[0xa0:0xa2] = b"\xa0\xa0"
bam[0xa2:0xa4] = b"Q9"; bam[0xa4] = 0xa0; bam[0xa5:0xa7] = b"2A"; bam[0xa7:0xab] = b"\xa0" * 4
d[o:o + 256] = bam
open("quelle.d64", "wb").write(d)
# leeres G64 - 35 Spuren nur $55 (kein Sync)
import struct
n = 84; ms = 7928
offs = [0] * n; sp = [0] * n; data = b""; pos = 12 + n * 8
for t in range(1, 36):
    z = 3 if t <= 17 else 2 if t <= 24 else 1 if t <= 30 else 0
    l = (6250, 6666, 7142, 7692)[z]
    offs[(t - 1) * 2] = pos; sp[(t - 1) * 2] = z
    data += struct.pack("<H", l) + b"\x55" * l + b"\0" * (ms - l); pos += 2 + ms
open("leer.g64", "wb").write(b"GCR-1541" + bytes([0, n]) + struct.pack("<H", ms)
    + b"".join(struct.pack("<I", x) for x in offs) + b"".join(struct.pack("<I", x) for x in sp) + data)
PY
# Quelle als G64 (Format mit ID q9, dann alle Sektoren)
$C -format "rfdc quelle,q9" g64 quelle.g64 >/dev/null 2>&1
python3 -I - > cmds <<'PY'
spt = lambda t: 21 if t <= 17 else 19 if t <= 24 else 18 if t <= 30 else 17
print("attach quelle.d64 8"); print("attach quelle.g64 9")
for t in range(1, 36):
    for s in range(spt(t)):
        print("bcopy %d %d %d %d 8 9" % (t, s, t, s))
print("quit")
PY
$C < cmds > /dev/null 2>&1
case $F in
    leer) cp leer.g64 ziel.g64; K1='v\\x20' ;;
    andere) $C -format "fremd,zz" g64 ziel.g64 >/dev/null 2>&1; K1='v\\x20' ;;
    f) $C -format "fremd,zz" g64 ziel.g64 >/dev/null 2>&1; K1='vf\\x20' ;;
esac
cat > mon.txt <<MON
trace exec \$$PQ9
command 1 "disable 1; keybuf $K1"
trace exec \$$KZ2
command 2 "disable 2; attach \"$W/ziel.g64\" 8; keybuf \\\\x20"
trace exec \$$FW2
command 3 "disable 3; screenshot \"$W/ende.png\" 2; quit"
MON
"$B/src/x64sc" -default -directory "$S/data" -sounddev dummy -warp -seed 1 \
    -drive8wobblefrequency 0 -drive8wobbleamplitude 0 -drive8truedrive \
    -reu -reusize 1024 -8 quelle.g64 -autostartprgmode 1 -autostart "$O/rfdc.prg" \
    "$@" -moncommands mon.txt -monlog -monlogname mon.log \
    -limitcycles 600000000 -exitscreenshot ende2.png > x.log 2>&1 || true
$C ziel.g64 -imageinfo >/dev/null 2>&1 || true
rm -f ziel.d64
$C -format "x,xx" d64 ziel.d64 >/dev/null 2>&1
python3 -I - > cmds2 <<'PY'
spt = lambda t: 21 if t <= 17 else 19 if t <= 24 else 18 if t <= 30 else 17
print("attach ziel.g64 8"); print("attach ziel.d64 9")
for t in range(1, 36):
    for s in range(spt(t)):
        print("bcopy %d %d %d %d 8 9" % (t, s, t, s))
print("quit")
PY
$C < cmds2 2>&1 | grep -ic "cannot\|error" > fehler.txt || true
python3 -I - <<'PY'
a = open("quelle.d64", "rb").read(); b = open("ziel.d64", "rb").read()
bad = sum(1 for i in range(683) if a[i*256:(i+1)*256] != b[i*256:(i+1)*256])
print("Sektoren abweichend:", bad, "von 683")
PY
echo "Dateien: $W (ende.png, mon.log)"
