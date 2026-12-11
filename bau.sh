#!/bin/sh
# Alle Programme bauen (xa, python3). Ergebnis in $OUT (Standard /tmp/rfdc-bau),
# nie im Repo (Testregeln, fork-pflege).
#
#   rfdc.prg            Kopierprogramm (c64/kopie/kopie.a65)
#   rfdc-format.prg     RFDC-FORMAT (c64/t3.a65 -DWERKZEUG)
#   rfdc-deepclean.prg  RFDC-DEEPCLEAN (c64/t3.a65 -DDEEPCLEAN -DWERKZEUG)
#   t3.prg              Test 3 Schnellformat
set -e
R=$(cd "$(dirname "$0")" && pwd)
O=${OUT:-/tmp/rfdc-bau}
rm -rf "$O"; mkdir -p "$O"; cd "$O"
cp "$R"/c64/*.inc "$R"/c64/t3.a65 "$R"/c64/kopie/* .
xa -o mess.bin "$R/drive/mess.a65"
xa -o sf.bin "$R/drive/schnellformat.a65"
xa -o dc.bin "$R/drive/deepclean.a65"
xa -DLASTTR=35 -o n3drv.bin "$R/drive/n3drv.a65"
xa -DNOWP=1 -o w3drv.bin "$R/drive/w3drv.a65"
python3 -I -c "d=open('w3drv.bin','rb').read(); assert len(d)<=1024; open('w3pad.bin','wb').write(d.ljust(1024,b'\0'))"
python3 -I mktab.py > /dev/null
python3 -I mkw.py > /dev/null
x() {                                   # Warnungen zur Adressoptimierung ausblenden,
    xa "$@" > xa.log 2>&1 || true       # Fehler beenden den Bau (xa endet auch dann mit 0)
    grep -v "Warning - Can't optimize" xa.log || true
    if grep -qi "error" xa.log; then echo "FEHLER beim Bau: $*" >&2; exit 1; fi
}
x -DKOPIE=1 -o kfmt.bin t3.a65
x -o rfdc.prg kopie.a65
x -DWERKZEUG=1 -o rfdc-format.prg t3.a65
x -DDEEPCLEAN=1 -DWERKZEUG=1 -o rfdc-deepclean.prg t3.a65
x -o t3.prg t3.a65
ls -l "$O"/*.prg
