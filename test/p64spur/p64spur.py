#!/usr/bin/env python3
# Spuren eines P64 dekodieren (ueber p64spur): Syncs, Koepfe, Datenbloecke.
#   p64spur.py bild.p64 <spur>          Liste einer Spur
#   p64spur.py bild.p64 alle <id1> <id2>  alle Spuren pruefen: fehlende Koepfe,
#                                        fremde Koepfe/Syncs (z. B. Reste alter Spuren)
# Variable P64SPUR: Pfad zum Programm p64spur (Standard: neben diesem Skript).
import sys,os,subprocess,re
P=os.environ.get('P64SPUR',os.path.join(os.path.dirname(os.path.abspath(__file__)),'p64spur'))
G={0x0a:0,0x0b:1,0x12:2,0x13:3,0x0e:4,0x0f:5,0x16:6,0x17:7,0x09:8,0x19:9,0x1a:10,0x1b:11,0x0d:12,0x1d:13,0x1e:14,0x15:15}
def zone(t): return 3 if t<18 else 2 if t<25 else 1 if t<31 else 0
def spur(img,t,dreh=False):
    raw=subprocess.run([P,img,str(t*2),str(zone(t))]+(['r'] if dreh else []),capture_output=True).stdout
    bits=''.join(f'{b:08b}' for b in raw); n=len(bits); b2=bits+bits
    def dec(i,cnt):
        o=[]
        for k in range(cnt):
            q=b2[i+k*10:i+k*10+10]; a=G.get(int(q[:5],2)); b=G.get(int(q[5:],2))
            o.append(None if a is None or b is None else a*16+b)
        return o
    res=[];ones=0
    for i in range(n):
        if b2[i]=='1': ones+=1
        else:
            if ones>=10: res.append((i-ones,ones,dec(i,8)))
            ones=0
    return n,res   # Hinweis: Eintraege kurz vor Ende (n-120) sind Umlauf-Artefakte
def text(p,o,h):
    if h[0]==8:
        ok=None not in h[:6] and h[1]==h[2]^h[3]^h[4]^h[5]
        return f'{p:6} sync{o:3} HDR sec={h[2]} trk={h[3]} id={h[5]},{h[4]} '+('ok' if ok else 'BAD '+str(h))
    if h[0]==7: return f'{p:6} sync{o:3} DATA'
    return f'{p:6} sync{o:3} ??? {h}'
img=sys.argv[1]
if sys.argv[2]!='alle':
    n,res=spur(img,int(sys.argv[2])); print('bits/rev',n)
    for r in res: print(text(*r))
    sys.exit()
i1,i2=int(sys.argv[3]),int(sys.argv[4]); fehler=0
# Jede Spur zweimal: normal und um eine halbe Umdrehung gedreht. Am Spurende
# (P64-Position 0) dekodiert die Umwandlung nicht sauber - was dort liegt, sieht
# die gedrehte Fassung in der Mitte.
def eintraege(t,dreh):
    n,res=spur(img,t,dreh); out=[]
    for p,o,h in res:
        if p<120 or p>n-120: continue            # Rand - gilt nur fuer die andere Fassung
        q=(p+n//2)%n if dreh else p               # Position in der normalen Fassung
        out.append((q,o,h))
    return n,out
for t in range(1,36):
    n,a1=eintraege(t,False); _,a2=eintraege(t,True)
    rand=[e for e in a2 if e[0]<120 or e[0]>n-120]   # nur, was die normale Fassung nicht sieht
    ns=21 if t<18 else 19 if t<25 else 18 if t<31 else 17
    ok=set(); bad=[]
    for p,o,h in a1+rand+a2:
        if h[0]==8 and None not in h[:6] and h[1]==h[2]^h[3]^h[4]^h[5] and h[3]==t and h[5]==i1 and h[4]==i2: ok.add(h[2])
    for p,o,h in a1+rand:
        if h[0]==8 and None not in h[:6] and h[1]==h[2]^h[3]^h[4]^h[5] and h[3]==t and h[5]==i1 and h[4]==i2: continue
        if h[0]==7: continue
        bad.append(text(p,o,h))
    miss=sorted(set(range(ns))-ok)
    if bad or miss:
        fehler+=1; print('spur',t,'fehlt',miss,'fremd',bad)
print('spuren mit befund:',fehler)
