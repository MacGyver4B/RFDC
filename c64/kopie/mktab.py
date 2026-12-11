# Tabellen T0..T3 fuer das Laufwerk und Konstante K fuer den C64
GCR=[0x0a,0x0b,0x12,0x13,0x0e,0x0f,0x16,0x17,0x09,0x19,0x1a,0x1b,0x0d,0x1d,0x1e,0x15]
def enc(bs):
    bits=0
    for b in bs: bits=bits<<10|GCR[b>>4]<<5|GCR[b&15]
    n=len(bs)*10; return [(bits>>(n-8-8*i))&255 for i in range(n//8)]
T=bytearray(1024)
for k in range(4):
    for b in range(256):
        d=(b>>(2*k+1))&1; c=(b>>(2*k))&1
        T[k*256+b]=((1-d)<<1)|((1-c)<<3)
open('tables.bin','wb').write(T)
def c64(pb_list, low=7):
    rs=[]
    for pb in pb_list:
        dat=0 if pb&2 else 1; clk=0 if pb&8 else 1
        rs.append(dat<<7|clk<<6|low)
    a=rs[0]
    for r in rs[1:]: a=(a>>2)^r
    return a&255
K=c64([T[0]|0,T[256]|0,T[512],T[768]] if False else [0x0a,0x0a,0x0a,0x0a])
print('K = $%02x'%K)
ok=all((c64([T[k*256+b] for k in range(4)])^K)==b for b in range(256))
print('Tabellen + K stimmen:', ok)
# Sektor-0-Erkennung im Header-GCR
for t in (1,18,35):
    for s in range(3):
        g=enc([8,s^t^0x5a^0x54,s,t])+enc([0x54,0x5a,0x0f,0x0f])
        print(t,s,'%02x %02x %02x %02x'%tuple(g[:4]), 'sektor0?', g[0]==0x52 and (g[2]&0x0f)==5 and (g[3]&0xfc)==0x28)
