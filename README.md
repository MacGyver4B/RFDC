# RFDC – umgezogen

**RFDC liegt seit dem 14.12.2026 im Repo MacGyver4B/KungFuFlash2, Ordner
`rfdc/`** (Branch `launcher-enhancement`, Tests mit KFF2-HLE im Branch `hle`).
Die Historie wurde übernommen. Dieses Repo wird nicht mehr gepflegt.

---

# RFDC – REU Fast Disk Copy (v9)

Schneller 1541-Kopierer mit einem Laufwerk, ohne Parallelkabel, mit REU
(KFF2, echte REU, Ultimate, RAD im REU-Modus).

v9 wird neu aufgebaut. Entwurf und Stand liegen im docufolder unter
`pet-iec-bridge/k3-kopierer/` (`ENTWURF-v9.md`, `STAND.md`); v8 war der
Proof of Concept.

Aufbau (entsteht):

| Ordner | Inhalt |
|---|---|
| `drive/` | Laufwerksmodule (Setup, Lesen, Schreiben mit Verify, Format, Deepclean) |
| `c64/` | C64-Seite (Ablauf, Anzeige, REU, KFF2) |
| `test/` | Testwerkzeuge fuer VICE, siehe `test/LIESMICH.md` |
