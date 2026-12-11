#!/usr/bin/env python3
# p64vergleich.py - Datenbloecke eines P64 gegen ein D64 pruefen (ohne c1541).
# c1541 findet Sektoren nicht, deren Kopf oder Block ueber den Spuranfang des P64
# (Position 0) laeuft - je Spur meist einer. Hier wird jede Spur zweimal dekodiert
# (normal und um eine halbe Umdrehung gedreht, wie p64spur.py alle).
#   p64vergleich.py bild.p64 vergleich.d64      Ausgabe: abweichende Sektoren je Spur
# Variable P64SPUR wie bei p64spur/p64spur.py.
import os
import sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "p64spur"))
os.environ.setdefault("P64SPUR", os.path.join(os.path.dirname(os.path.abspath(__file__)), "p64spur", "p64spur"))
import subprocess

G = {0x0a: 0, 0x0b: 1, 0x12: 2, 0x13: 3, 0x0e: 4, 0x0f: 5, 0x16: 6, 0x17: 7,
     0x09: 8, 0x19: 9, 0x1a: 10, 0x1b: 11, 0x0d: 12, 0x1d: 13, 0x1e: 14, 0x15: 15}
P = os.environ["P64SPUR"]


def zone(t):
    return 3 if t < 18 else 2 if t < 25 else 1 if t < 31 else 0


def spt(t):
    return 21 if t < 18 else 19 if t < 25 else 18 if t < 31 else 17


def bits(img, t, dreh):
    raw = subprocess.run([P, img, str(t * 2), str(zone(t))] + (["r"] if dreh else []),
                         capture_output=True).stdout
    return "".join(f"{b:08b}" for b in raw)


def dec(b, i, cnt):
    o = []
    for k in range(cnt):
        q = b[i + k * 10:i + k * 10 + 10]
        if len(q) < 10:
            return None
        a = G.get(int(q[:5], 2))
        c = G.get(int(q[5:], 2))
        if a is None or c is None:
            return None
        o.append(a * 16 + c)
    return o


def bloecke(img, t):
    found = {}
    for dreh in (False, True):
        b = bits(img, t, dreh)
        n = len(b)
        i = 0
        last = None
        while i < n - 20:
            j = b.find("1" * 10, i)
            if j < 0 or j > n - 3000:
                break
            k = j
            while k < n and b[k] == "1":
                k += 1
            h = dec(b, k, 8)
            if h and h[0] == 8 and h[3] == t and h[1] == h[2] ^ h[3] ^ h[4] ^ h[5]:
                last = h[2]
            elif h and h[0] == 7 and last is not None:
                d = dec(b, k, 260)
                if d:
                    c = 0
                    for v in d[1:257]:
                        c ^= v
                    if c == d[257] and last not in found:
                        found[last] = bytes(d[1:257])
                last = None
            i = k + 10
    return found


def main():
    img, ref = sys.argv[1], open(sys.argv[2], "rb").read()
    off = 0
    gesamt = 0
    for t in range(1, 36):
        f = bloecke(img, t)
        schlecht = []
        for s in range(spt(t)):
            if f.get(s) != ref[(off + s) * 256:(off + s + 1) * 256]:
                schlecht.append(s)
        off += spt(t)
        if schlecht:
            print("spur %d: %s" % (t, schlecht))
        gesamt += len(schlecht)
    print("Sektoren abweichend:", gesamt, "von 683")


main()
