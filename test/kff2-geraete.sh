#!/bin/sh
# KFF2 und 1541 finden (c64/geraete.inc) - Start aus dem KFF2-Utility-Menue.
#
#   VICEBUILD=<all-in-one-Build> VICESRC=<vice-Quellbaum>/vice \
#   KFF2=<KungFuFlash2, Branch hle> test/kff2-geraete.sh
#
# T3 in der TEST-Fassung (ohne Tastenabfragen) steht als Utility "T3" in der
# .KFF2.cfg und wird ueber F3, RETURN gestartet (Tasten am festen Punkt, wie
# KungFuFlash2 firmware/hle/test/vice-launcher.sh). Das KFF2 legt seine
# Zusatznummer auf das erste freie Geraet aus 8-11, T3 sucht KFF2 und 1541.
# Faelle (Bildschirm wird angesehen, je zwei Laeufe muessen gleich sein):
#   1  1541 auf 8            -> "1541 AUF GERAET 8, KFF2 AUF 9", Format laeuft
#   2  1541 auf 9, 8 aus     -> KFF2 auf 8, "1541 AUF GERAET 9, KFF2 AUF 8"
#   3  keine 1541            -> "KEINE 1541 AUF GERAET 8-11"
# Arbeitsdateien in /tmp (WORK), nie im Repo.
set -e
B=${VICEBUILD:?}; S=${VICESRC:?}; K=${KFF2:?}
R=$(cd "$(dirname "$0")/.." && pwd)
W=${WORK:-$(mktemp -d)}
mkdir -p "$W"
"$K/firmware/hle/test/vice-link.sh" "$W/x64sc-kff2" >/dev/null
LB=$K/launcher/build/KungFuLauncher_v2.XX
ANCHOR=$(python3 -I - "$LB" <<'PY'
import sys
lbl = {}
for line in open(sys.argv[1] + ".bin.lbl"):
    f = line.split()
    lbl[f[2]] = int(f[1], 16)
b = open(sys.argv[1] + ".bin", "rb").read()
w, i = lbl["._waitRelease"], lbl["._menuLoop"] - 0x8000
jsr = bytes([0x20, w & 0xff, w >> 8])
print("%04x" % (0x8000 + b.index(jsr, i) + 3))
PY
)
cd "$W"
xa -o mess.bin "$R/drive/mess.a65"
xa -o sf.bin "$R/drive/schnellformat.a65"
cp "$R"/c64/*.inc "$R/c64/t3.a65" .
xa -DTEST=1 -o t3.prg t3.a65 2>&1 | grep -v Warning || true
python3 -I - <<'PY'
c = b"KFF2\x01" + bytes([0]) + bytes(2) + bytes(4) + bytes([0]) + bytes(6)
c += bytes(1 + 256 + 128) + b"/".ljust(512, b"\0") + bytes(128)
c += b"T3".ljust(17, b"\0") + b"/T3.PRG".ljust(256, b"\0") + bytes(273 * 9)
assert len(c) == 3774
open("cfg.bin", "wb").write(c)
PY
: > mon.txt
n=0
for k in 'x86' 'x0d'; do
    n=$((n+1))
    keys=$(printf '%s' "$k" | sed 's/ *x/\\\\x/g')
    printf 'trace exec $%s\n' "$ANCHOR" >> mon.txt
    [ $n -gt 1 ] && printf 'ignore %d %d\n' $n $((n-1)) >> mon.txt
    printf 'command %d "disable %d; keybuf %s"\n' $n $n "$keys" >> mon.txt
done
"$B/src/c1541" -format "rfdc,rf" g64 leer.g64 >/dev/null
run() {    # run <nummer> <optionen>
    N=$1; shift
    rm -f sd$N.img; cp leer.g64 d$N.g64
    truncate -s 128M sd$N.img
    mkfs.fat -F 32 -n KFF2 sd$N.img >/dev/null
    mcopy -i sd$N.img t3.prg ::T3.PRG
    mcopy -i sd$N.img cfg.bin ::.KFF2.cfg
    ./x64sc-kff2 -default -directory "$S/data" -sounddev dummy -warp -seed 1 \
        -drive8wobblefrequency 0 -drive8wobbleamplitude 0 \
        -drive9wobblefrequency 0 -drive9wobbleamplitude 0 "$@" \
        -moncommands mon.txt -monlog -monlogname mon$N.log -cartkff2 sd$N.img \
        -limitcycles 120000000 -exitscreenshot s$N.png > x$N.log 2>&1 || true
}
for N in 1 2; do run $N -8 d$N.g64; done
for N in 3 4; do run $N -drive8type 0 -drive9type 1541 -9 d$N.g64; done
for N in 5 6; do run $N -drive8type 0; done
ok=1
for p in "1 2" "3 4" "5 6"; do set -- $p; cmp -s s$1.png s$2.png || ok=0; done
if [ $ok = 1 ]; then
    echo "Laeufe gleich - bitte ansehen: $W/s1.png $W/s3.png $W/s5.png"
else
    echo "FEHLER: Laeufe ungleich (Dateien in $W)"; exit 1
fi
