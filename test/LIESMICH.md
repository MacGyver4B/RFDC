# Tests

Regeln: docufolder `testregeln/vice-testlaeufe.md`. Arbeitsdateien und Ergebnisse
nie im Repo, sondern in `/tmp` (Variable `WORK`).

## Werkzeuge

| Datei | Zweck |
|---|---|
| `runkff.py` | RFDC in VICE mit KFF2-HLE: Launcher, RETURN, Tasten und Diskettenwechsel an Haltepunkten, Bildschirmfotos, Register von C64 und Floppy am Ende |
| `runbas.py` | Selbststartendes Testprogramm in VICE (ohne KFF2): Ende per `POKE 49152` oder Haltepunkt (`ENDE`), Tasten bei angehaltener Emulation (`KEYS`), Bildschirmfoto, Register und Laufwerksspeicher (`DUMP`) |
| `p64spur/` | Spuren eines P64 dekodieren (Syncs, Koepfe, Datenbloecke; `alle <id1> <id2>` meldet fehlende Koepfe und fremde Reste alter Spuren). C-Teil `p64spur.c` mit VICEs `src/lib/p64/p64.c` bauen (Kopfzeile der Datei) |
| `d64top64.sh` | D64 → P64 (über G64 und `g64top64` aus docufolder `vice/werkzeuge`) |
| `d64g64.py` | D64 → G64 mit Standard-Headern und gewählter ID – `c1541 -format ... g64` schreibt immer ID `$A0 $A0` in die Köpfe |
| `p64vergleich.py` | Datenblöcke eines P64 gegen ein D64 prüfen, ohne c1541 (c1541 findet Sektoren nicht, die über den P64-Spuranfang laufen – meist einer je Spur) |
| `kopie-test.sh` | Kopierprogramm `rfdc.prg` ohne KFF2: Fälle `leer`, `andere`, `f`, `gleich`; `P64=1` für Quelle/Ziel als P64; VICE-Optionen (Drehzahl, Wobble) als weitere Argumente |
| `pre-commit` | Git-Hook gegen Testdaten und erzeugte Dateien; einrichten mit `cp test/pre-commit .git/hooks/` |

Zurück von P64 nach D64: docufolder `vice/werkzeuge/p64tod64.sh` (über c1541 – siehe
`p64vergleich.py` zu Sektoren am Spuranfang).

## VICE bauen (headless)

```
git -C <vice-fork> fetch origin all-in-one     # Historie wird neu aufgebaut: kein Pull
cd <worktree>/vice && ./autogen.sh && ./configure --enable-headlessui \
    --disable-html-docs --without-pulse --without-alsa && make -j2
# KFF2-HLE dazulinken (KungFuFlash2, Branch hle):
cd <KungFuFlash2>/firmware/hle && make && VICEBUILD=<worktree>/vice sh test/vice-link.sh /tmp/x64sc-aio
```

## Ablauf eines Tests (Beispiel)

```
d64top64.sh <c1541> <g64top64> deus1.d64 /tmp/kt/deus1.p64          # Quelle
<c1541> -format "ziel,zz" g64 /tmp/kt/z.g64 && g64top64 /tmp/kt/z.g64 /tmp/kt/ziel.p64
PRG=... LAB=... SRC=/tmp/kt/deus1.p64 DST=/tmp/kt/ziel.p64 KEYS="V, " CFG=cfg11.bin test/runkff.py 400
p64tod64.sh <c1541> /tmp/kt/run_<port>_dst.p64 /tmp/kt/out.d64 && cmp /tmp/kt/out.d64 deus1.d64
```

`cfg11.bin`: `.KFF2.cfg` mit Laufwerk 11 (Bits 5–7 von Wort 3 = 3). Ohne `CFG`
steht das KFF2 auf 8 und faengt den Laufwerkscode fuer die echte 1541 ab.
Faelle mit Laufwerkstiming laufen zweimal: ohne und mit Wobble/Schwankung.
