#!/bin/sh
# Kopierprogramm (rfdc.prg) in VICE ohne KFF2: echte 1541 auf 8, REU 1 MB.
#
#   VICEBUILD=<all-in-one-Build> VICESRC=<vice>/vice [RFDCBAU=/tmp/rfdc-bau] \
#   [WORK=/tmp/kopie] test/kopie-test.sh <fall> [vice-optionen]
#
# Faelle (Ziel):
#   leer     unformatierte Diskette (nur $55) - Formatieren mit Quell-ID
#   andere   formatiert mit ID "ZZ" (Zufallsdaten) - Schnellformat mit Quell-ID vor dem Schreiben
#   f        wie andere, aber F (Schnellformat mit Quell-ID vor dem Schreiben)
#   abbild   Taste I (ohne Lesen) - REU aus REUBIN oder vom vorigen Lauf in WORK, Ziel wie andere
#   gleich   formatiert mit der Quell-ID "Q9" (andere Daten) - Header bleiben
#   Mit KFF2=<KungFuFlash2, Branch hle> laeuft RFDC mit KFF2-HLE (Start ueber den Launcher,
#   R-G/R-A/R-N in der Firmware). Nur dann zusaetzlich -
#   speichern  wie gleich, danach S, ".D64" hinter den vorbelegten Namen, RETURN -
#              /RFDC/RFDC_QUELLE.D64 auf der SD-Karte (Endung wird weggelassen)
#   laden      leere REU, Taste I, erst XX.G64 (gibt es nicht - Meldung, neue Eingabe),
#              dann TEST.G64 (liegt in /RFDC/) - Ziel wie andere
#   Achtung - mit KFF2 linkt vice-link.sh x64sc im VICEBUILD neu. Nicht parallel zu
#   anderen Laeufen mit demselben VICEBUILD starten (am 14.12. so passiert).
# Quelle - D64 mit Zufallsdaten in allen 683 Sektoren (gueltige BAM, ID "Q9"), G64 mit test/d64g64.py.
# Tasten an festen Punkten (Monitor, Testregel 3)
#   Start (v8-Warteschleife pq9) - "v" (Verify) + Leertaste, bei Fall f zusaetzlich "f"
#   Zieldiskette (kz2 im Formatteil) - Ziel einlegen (attach), Leertaste
#   Ende (fw2, weitere Kopie?) - Bildschirmfoto, Ende
# Pruefung - Ziel (G64) -> D64 mit c1541, Vergleich aller Sektoren mit der Quelle.
set -e
T=$(cd "$(dirname "$0")" && pwd)
B=${VICEBUILD:?}; S=${VICESRC:?}
O=${RFDCBAU:-/tmp/rfdc-bau}
W=${WORK:-$(mktemp -d)}
F=${1:?fall}; shift
C=$B/src/c1541
mkdir -p "$W"; cd "$W"
rm -f ende.png ende2.png   # alte Ergebnisse (sonst meldet ein haengender Lauf "Ende erreicht")
xa -l kopie.lab -o "$W/xa1.bin" "$O/kopie.a65" 2>/dev/null || (cd "$O" && xa -l "$W/kopie.lab" -o "$W/xa1.bin" kopie.a65 2>/dev/null)
(cd "$O" && xa -DKOPIE=1 -l "$W/kfmt.lab" -o "$W/xa2.bin" t3.a65 2>/dev/null)
adr() { awk -F', ' -v n="$1" '$1 == n { print substr($2, 3) }' "$2"; }
PQ9=$(adr pq9 kopie.lab); FW2=$(adr fw2 kopie.lab); KZ2=$(adr kz2 kfmt.lab); EI1=$(adr ei1 kfmt.lab); KL8B=$(adr kl8b kfmt.lab)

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
# leeres G64 - 42 Spuren nur $55 (kein Sync); 36-42 braucht die Drehzahlmessung
import struct
n = 84; ms = 7928
offs = [0] * n; sp = [0] * n; data = b""; pos = 12 + n * 8
for t in range(1, 43):
    z = 3 if t <= 17 else 2 if t <= 24 else 1 if t <= 30 else 0
    l = (6250, 6666, 7142, 7692)[z]
    offs[(t - 1) * 2] = pos; sp[(t - 1) * 2] = z
    data += struct.pack("<H", l) + b"\x55" * l + b"\0" * (ms - l); pos += 2 + ms
open("leer.g64", "wb").write(b"GCR-1541" + bytes([0, n]) + struct.pack("<H", ms)
    + b"".join(struct.pack("<I", x) for x in offs) + b"".join(struct.pack("<I", x) for x in sp) + data)
PY
# Quelle als G64 (Format mit ID q9, dann alle Sektoren)
python3 -I "$T/d64g64.py" quelle.d64 quelle.g64 Q9     # c1541 setzt die ID in G64-Headern nicht
python3 -I -c "import random; random.seed(2); open('fremd.d64', 'wb').write(bytes(random.randrange(256) for _ in range(174848)))"
python3 -I "$T/d64g64.py" fremd.d64 fremd.g64 ZZ
python3 -I "$T/d64g64.py" fremd.d64 gleich.g64 Q9
case $F in
    leer) cp leer.g64 ziel.g64; K1='v\\x20' ;;
    andere) cp fremd.g64 ziel.g64; K1='v\\x20' ;;
    f) cp fremd.g64 ziel.g64; K1='vf\\x20' ;;
    gleich) cp gleich.g64 ziel.g64; K1='v\\x20' ;;
    speichern) cp fremd.g64 ziel.g64; K1='v\\x20' ;;     # nur mit KFF2 - danach S, RETURN
    laden) cp fremd.g64 ziel.g64; K1='vi'                 # nur mit KFF2 - I, TEST.G64 aus /RFDC/
        python3 -I -c "open('reu.bin','wb').write(bytes(1048576))" ;;
    abbild) cp fremd.g64 ziel.g64; K1='vi'      # G64 der Quelle steht schon in der REU, I = schreiben
        # REU mit Aufnahme und Infoblock - REUBIN, sonst reu.bin eines vorigen Laufs in WORK
        if [ -n "${REUBIN:-}" ]; then cp "$REUBIN" reu.bin
        elif [ ! -f reu.bin ]; then echo "abbild: erst einen anderen Fall mit demselben WORK laufen lassen (oder REUBIN)"; exit 1; fi ;;
esac
# NURDATEN=1 - nur Quelle/Ziel anlegen (fuer test/kff2-schreiben.sh), kein Lauf
if [ "${NURDATEN:-0}" = 1 ]; then
    python3 -I - > cmds2 <<'PY'
spt = lambda t: 21 if t <= 17 else 19 if t <= 24 else 18 if t <= 30 else 17
print("attach ziel.g64 8"); print("attach ziel.d64 9")
for t in range(1, 36):
    for s in range(spt(t)):
        print("bcopy %d %d %d %d 8 9" % (t, s, t, s))
print("quit")
PY
    exit 0
fi
# P64=1 - Quelle und Ziel als P64 (Flusswechsel; mit -drive8rpm wie echte Drehzahl)
ZI=ziel.g64; QU=quelle.g64
if [ "${P64:-0}" = 1 ]; then
    G2P=${G2P:-/tmp/tools/g64top64}
    "$G2P" ziel.g64 ziel.p64 >/dev/null && "$G2P" quelle.g64 quelle.p64 >/dev/null
    ZI=ziel.p64; QU=quelle.p64
fi
cat > mon.txt <<MON
trace exec \$$PQ9
command 1 "disable 1; keybuf $K1"
trace exec \$$KZ2
command 2 "disable 2; attach \"$W/$ZI\" 8; keybuf \\\\x20"
MON
case $F in
speichern) cat >> mon.txt <<MON
trace exec \$$FW2
command 3 "disable 3; keybuf s"
MON
;;
*) cat >> mon.txt <<MON
trace exec \$$FW2
command 3 "disable 3; screenshot \"$W/ende.png\" 2; quit"
MON
;;
esac
if [ -n "${KFF2:-}" ]; then
    # KFF2-HLE - RFDC als Utility "RFDC" im Launcher (F3, RETURN), REU = die von VICE,
    # R-G / R-A rechnet die Firmware-Bibliothek
    [ -x x64sc-kff2 ] || "$KFF2/firmware/hle/test/vice-link.sh" "$W/x64sc-kff2" >/dev/null
    LB=$KFF2/launcher/build/KungFuLauncher_v2.XX
    ANCHOR=$(python3 -I - "$LB" <<'PY'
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
c += bytes(1 + 256 + 128) + b"/".ljust(512, b"\0") + bytes(128)
c += b"RFDC".ljust(17, b"\0") + b"/RFDC.PRG".ljust(256, b"\0") + bytes(273 * 9)
assert len(c) == 3774
open("cfg.bin", "wb").write(c)
PY
    case $F in
    speichern) cat >> mon.txt <<MON
trace exec \$$EI1
command 4 "disable 4; m 0400 07e7; keybuf .d64\\\\x0d"
trace exec \$$FW2
ignore 5 1
command 5 "disable 5; screenshot \"$W/ende.png\" 2; quit"
MON
    ;;
    laden) cat >> mon.txt <<MON
trace exec \$$EI1
command 4 "disable 4; keybuf xx.g64\\\\x0d"
trace exec \$$PQ9
ignore 5 1
command 5 "disable 5"
MON
    ;;
    abbild) cat >> mon.txt <<MON
trace exec \$$EI1
command 4 "disable 4; keybuf \\\\x0d"
trace exec \$$PQ9
ignore 5 1
command 5 "disable 5"
MON
    ;;
    *) cat >> mon.txt <<MON
trace exec \$$EI1
command 4 "disable 4"
trace exec \$$PQ9
ignore 5 1
command 5 "disable 5"
MON
    ;;
    esac
    # ei1 liegt im Bereich der Launcher-ROM ($8xxx) - erst scharf, wenn RFDC so weit ist
    printf 'disable 4\n' >> mon.txt
    case $F in
    speichern) sed -i 's/command 3 "disable 3; keybuf s"/command 3 "disable 3; enable 4; keybuf s"/' mon.txt ;;
    laden|abbild) sed -i 's/command 1 "disable 1; keybuf/command 1 "disable 1; enable 4; keybuf/' mon.txt ;;
    esac
    cat >> mon.txt <<MON
trace exec \$$ANCHOR
command 6 "disable 6; keybuf \\\\x86"
trace exec \$$ANCHOR
ignore 7 1
command 7 "disable 7; keybuf \\\\x0d"
MON
    if [ "$F" = laden ]; then    # erst ein Name, den es nicht gibt - Fehler, neue Eingabe, TEST.G64
        cat >> mon.txt <<MON
trace exec \$$KL8B
command 8 "disable 8; enable 9"
trace exec \$$EI1
disable 9
command 9 "disable 9; keybuf test.g64\\\\x0d"
MON
    fi
    rm -f sd.img; truncate -s 128M sd.img
    mkfs.fat -F 32 -n KFF2 sd.img >/dev/null
    mcopy -i sd.img "$O/rfdc.prg" ::RFDC.PRG
    mcopy -i sd.img cfg.bin ::.KFF2.cfg
    if [ "$F" = laden ]; then mmd -i sd.img ::RFDC; mcopy -i sd.img quelle.g64 ::RFDC/TEST.G64; fi
    ./x64sc-kff2 -default -directory "$S/data" -sounddev dummy -warp -seed 1 \
        -drive8wobblefrequency 0 -drive8wobbleamplitude 0 -drive8truedrive \
        -reu -reusize 1024 -reuimage "$W/reu.bin" -reuimagerw -8 $QU -cartkff2 sd.img \
        "$@" -moncommands mon.txt -monlog -monlogname mon.log \
        -limitcycles 700000000 -exitscreenshot ende2.png > x.log 2>&1 || true
else
"$B/src/x64sc" -default -directory "$S/data" -sounddev dummy -warp -seed 1 \
    -drive8wobblefrequency 0 -drive8wobbleamplitude 0 -drive8truedrive \
    -reu -reusize 1024 -reuimage "$W/reu.bin" -reuimagerw -8 $QU -autostartprgmode 1 -autostart "$O/rfdc.prg" \
    "$@" -moncommands mon.txt -monlog -monlogname mon.log \
    -limitcycles 600000000 -exitscreenshot ende2.png > x.log 2>&1 || true
fi
$C $ZI -imageinfo >/dev/null 2>&1 || true
rm -f ziel.d64
$C -format "x,xx" d64 ziel.d64 >/dev/null 2>&1
python3 -I - "$ZI" > cmds2 <<'PY'
import sys
spt = lambda t: 21 if t <= 17 else 19 if t <= 24 else 18 if t <= 30 else 17
print("attach %s 8" % sys.argv[1]); print("attach ziel.d64 9")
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
# Ende erreicht? Sonst hing das Programm (z. B. im Verify) - die Sektoren koennen trotzdem
# stimmen, wenn das Schreiben fertig war. 13.12.: das wurde so eine Weile uebersehen.
# G64 aus der REU (ab Adresse 0, v9) - als Datei und ueber c1541 gegen die Quelle
if [ -f reu.bin ]; then
python3 -I - <<'PY'
import struct
r = open("reu.bin", "rb").read()
i = r[0x5ff00:0x5ff00+43]
if i[:5] == b"RFDC\x01":
    print("REU-Infoblock: ID %s%s, Spuren %d" % (chr(i[5]), chr(i[6]), sum(i[8:43])))
else:
    print("REU: kein Infoblock")
if r[:8] != b"GCR-1541":
    print("REU: kein G64 (ohne KFF2 richtig)")
else:
    n = r[9]; end = 0x0c + n * 8
    for i in range(n):
        o = struct.unpack("<I", r[0x0c+i*4:0x10+i*4])[0]
        if o:
            end = max(end, o + 2 + struct.unpack("<H", r[o:o+2])[0])
    open("reu.g64", "wb").write(r[:end])
    print("REU: G64", end, "Bytes")
PY
if [ -f reu.g64 ]; then
    rm -f g64.d64; $C -format "x,xx" d64 g64.d64 >/dev/null 2>&1
    sed 's/^attach [^ ]* 8$/attach reu.g64 8/; s/attach ziel.d64 9/attach g64.d64 9/' cmds2 > cmds3
    $C < cmds3 >/dev/null 2>&1 || true
    python3 -I -c "
a=open('quelle.d64','rb').read(); b=open('g64.d64','rb').read()
print('G64 in der REU - Sektoren abweichend:', sum(1 for i in range(683) if a[i*256:(i+1)*256]!=b[i*256:(i+1)*256]), 'von 683')"
fi
fi
if [ "$F" = speichern ]; then
    rm -f sd.d64; mcopy -n -i sd.img ::RFDC/RFDC_QUELLE.D64 sd.d64 2>/dev/null || true
    mdir -i sd.img ::RFDC 2>/dev/null | grep -i "d64\|g64" || true
    if [ -f sd.d64 ]; then
        python3 -I -c "
a=open('quelle.d64','rb').read(); b=open('sd.d64','rb').read()
print('/RFDC/RFDC_QUELLE.D64 - Sektoren abweichend:', sum(1 for i in range(683) if a[i*256:(i+1)*256]!=b[i*256:(i+1)*256]), 'von 683')"
    else echo "FEHLER: /RFDC/RFDC_QUELLE.D64 fehlt"; fi
fi
if [ -f ende.png ]; then
    echo "Ende erreicht (ende.png)"
else
    echo "FEHLER: Ende nicht erreicht - Programm haengt (siehe ende2.png)"
fi
echo "Dateien: $W (ende.png, mon.log)"
