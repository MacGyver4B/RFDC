#!/bin/sh
# Schreibauftrag aus dem KFF2-Menue (Shift+RETURN auf .D64/.G64, "Write to disk (drive 8)")
# in VICE mit KFF2-HLE.
#
#   VICEBUILD=<all-in-one-Build> VICESRC=<vice>/vice KFF2=<KungFuFlash2, Branch hle> \
#   [RFDCBAU=/tmp/rfdc-bau] [WORK=/tmp/kff2s] test/kff2-schreiben.sh <v|f|a>
#
# SD-Karte - /RFDC/RFDC.PRG, /TEST.G64 (Quelle wie kopie-test.sh, ID Q9). Laufwerk 8 -
# formatiert mit ID ZZ (fremde Daten). Tasten an festen Punkten (Monitor, Testregel 3):
#   Launcher (menuLoop) - Cursor runter, Shift+RETURN; dann Cursor runter, RETURN
#   RFDC-Abfrage (au3) - v (mit Verify), f (schnell) oder a (Abbruch)
#   Ende (fwa) - Leertaste -> R-M; im Launcher Bildschirmfoto menu.png, Ende
# Pruefung - v/f: Ziel = Quelle (alle 683 Sektoren); a: Ziel unveraendert.
# Mit KFF2 linkt vice-link.sh x64sc im VICEBUILD neu - nicht parallel zu anderen Laeufen
# mit demselben VICEBUILD starten. Arbeitsdateien in /tmp (WORK), nie im Repo.
set -e
T=$(cd "$(dirname "$0")" && pwd)
B=${VICEBUILD:?}; S=${VICESRC:?}; K=${KFF2:?}
O=${RFDCBAU:-/tmp/rfdc-bau}
W=${WORK:-$(mktemp -d)}
F=${1:?v, f oder a}
C=$B/src/c1541
mkdir -p "$W"; cd "$W"
rm -f menu.png e.png mon.log reu.bin
"$K/firmware/hle/test/vice-link.sh" "$W/x64sc-kff2" >/dev/null
# Quelle und Ziel wie kopie-test.sh (Fall andere)
NURDATEN=1 WORK=$W/q VICEBUILD=$B VICESRC=$S "$T/kopie-test.sh" andere >/dev/null
cp q/quelle.g64 q/quelle.d64 q/cmds2 .
cp q/fremd.g64 ziel.g64; cp q/fremd.g64 ziel0.g64
(cd "$O" && xa -l "$W/kopie.lab" -o "$W/xa1.bin" kopie.a65 2>/dev/null)
adr() { awk -F', ' -v n="$1" '$1 == n { print substr($2, 3) }' "$2"; }
AU3=$(adr au3 kopie.lab); FWA=$(adr fwa kopie.lab)
LB=$K/launcher/build/KungFuLauncher_v2.XX
A=$(python3 -I - "$LB" <<'PY'
import sys
lbl = {}
for line in open(sys.argv[1] + ".bin.lbl"):
    f = line.split()
    lbl[f[2]] = int(f[1], 16)
b = open(sys.argv[1] + ".bin", "rb").read()
w, i = lbl["._waitRelease"], lbl["._menuLoop"] - 0x8000
print("%04x" % (0x8000 + b.index(bytes([0x20, w & 0xff, w >> 8]), i) + 3))
PY
)
python3 -I - <<'PY'
c = b"KFF2\x01" + bytes([0]) + bytes(2) + bytes(4) + bytes([0]) + bytes(6)
c += bytes(1 + 256 + 128) + b"/".ljust(512, b"\0") + bytes(128) + bytes(273 * 10)
assert len(c) == 3774
open("cfg.bin", "wb").write(c)
PY
rm -f sd.img; truncate -s 128M sd.img
mkfs.fat -F 32 -n KFF2 sd.img >/dev/null
mmd -i sd.img ::RFDC
mcopy -i sd.img "$O/rfdc.prg" ::RFDC/RFDC.PRG
mcopy -i sd.img quelle.g64 ::TEST.G64
mcopy -i sd.img cfg.bin ::.KFF2.cfg
if [ "$F" = a ]; then CMD3="disable 3; enable 5; keybuf a"; else CMD3="disable 3; keybuf $F"; fi
cat > mon.txt <<MON
trace exec \$$A
command 1 "disable 1; keybuf \\\\x11\\\\x8d"
trace exec \$$A
ignore 2 1
command 2 "disable 2; keybuf \\\\x11\\\\x0d"
trace exec \$$AU3
command 3 "$CMD3"
trace exec \$$FWA
command 4 "disable 4; enable 5; keybuf \\\\x20"
trace exec \$$A
disable 5
command 5 "disable 5; screenshot \"$W/menu.png\" 2; quit"
MON
./x64sc-kff2 -default -directory "$S/data" -sounddev dummy -warp -seed 1 \
    -drive8wobblefrequency 0 -drive8wobbleamplitude 0 -drive8truedrive \
    -reu -reusize 1024 -reuimage "$W/reu.bin" -reuimagerw -8 ziel.g64 -cartkff2 sd.img \
    -moncommands mon.txt -monlog -monlogname mon.log \
    -limitcycles 700000000 -exitscreenshot e.png > x.log 2>&1 || true
if [ "$F" = a ]; then
    cmp -s ziel.g64 ziel0.g64 && echo "Ziel unveraendert (richtig)" || echo "FEHLER: Ziel veraendert"
else
    rm -f ziel.d64; $C -format "x,xx" d64 ziel.d64 >/dev/null 2>&1
    $C < cmds2 >/dev/null 2>&1 || true
    python3 -I -c "
a=open('quelle.d64','rb').read(); b=open('ziel.d64','rb').read()
print('Sektoren abweichend:', sum(1 for i in range(683) if a[i*256:(i+1)*256]!=b[i*256:(i+1)*256]), 'von 683')"
fi
if [ -f menu.png ]; then
    echo "Zurueck im KFF2-Menue (menu.png - Ordner / mit TEST.G64 erwartet)"
else
    echo "FEHLER: KFF2-Menue nicht erreicht (siehe e.png)"
fi
echo "Dateien: $W"
