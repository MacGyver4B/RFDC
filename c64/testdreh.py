#!/usr/bin/env python3
# Erzeugt das BASIC-Testprogramm RFDC-T1-DREHZAHL (Text fuer petcat) mit dem
# Laufwerksmodul drive/mess.a65 als DATA-Zeilen.
#
#   testdreh.py mess.bin > t1.bas ; petcat -w2 -o t1.prg -- t1.bas
import sys

code = open(sys.argv[1], 'rb').read()
test = '--test' in sys.argv     # Testfassung fuer VICE - ohne Tastenabfragen (Testregel 3)
L = []
add = lambda n, t: L.append('%d %s' % (n, t))
add(10, 'rem rfdc v9 - test 1 - drehzahlmessung (spur 36)')
add(20, 'poke53280,0:poke53281,0:print"{wht}{clr}rfdc v9 - test 1 - drehzahl":print')
add(30, 'print"spur 36 der diskette wird beschrieben,":print"spur 1-35 bleiben unveraendert.":print')
add(40, 'print"diskette einlegen, taste druecken.":poke198,0:wait198,1:poke198,0' if not test else 'rem testfassung')
add(50, 'open15,8,15')
add(60, 'print#15,"m-r"chr$(0)chr$(28)chr$(1):get#15,a$:a=asc(a$+chr$(0))')
add(70, 'if(aand16)=0thenprint"{rvon}schreibgeschuetzt{rvof}":goto400')
add(80, 'print"lade laufwerkscode ...":ad=768:n=%d' % len(code))
add(90, 'fori=0ton-1step32:s$="":m=n-i:ifm>32thenm=32')
add(100, 'forj=1tom:readd:s$=s$+chr$(d):next')
add(110, 'h=int((ad+i)/256):print#15,"m-w"chr$(ad+i-h*256)chr$(h)chr$(m)s$:next')
add(120, 'z=72:gosub500:ifok=0thenprint"{rvon}wiederholung auf spur 36,5{rvof}":z=73:gosub500')
add(130, 'ifok=0thenprint:print"{rvon}keine diskette im laufwerk oder{rvof}":print"{rvon}diskette ist fehlerhaft{rvof}":goto400')
add(140, 'goto600')
# Messung - Parameter, M-E, warten, Ergebnis lesen
add(500, 'print"messung auf spur";z/2;"...":ok=0')
add(510, 'print#15,"m-w"chr$(0)chr$(6)chr$(1)chr$(z):print#15,"m-e"chr$(0)chr$(3)')
add(520, 't=ti')
add(530, 'ifti-t<330then530')
add(540, 'print#15,"m-r"chr$(1)chr$(6)chr$(4):get#15,a$,b$,c$,d$')
add(550, 'e=asc(a$+chr$(0)):mn=asc(b$+chr$(0)):mx=asc(c$+chr$(0)):f=asc(d$+chr$(0))')
add(560, 'print#15,"m-r"chr$(16)chr$(6)chr$(12):fori=0to5:get#15,a$,b$')
add(570, 'w(i)=asc(a$+chr$(0))+256*asc(b$+chr$(0)):next')
add(575, 'wa=w(0):wb=w(0):fori=1to5:ifw(i)<wathenwa=w(i)')
add(576, 'ifw(i)>wbthenwb=w(i)')
add(577, 'next')
add(580, 'ife=0andwb-wa<=57thenok=1')
add(590, 'return')
# Auswertung
add(600, 'deffnt(n)=105*n+14*int(n/256)+52')
add(610, 'ta=fnt(wa):tb=fnt(wb):ra=6e7/ta:rb=6e7/tb')
add(620, 'print:print"umlaeufe (us):"')
add(630, 'fori=0to5:printint(fnt(w(i)));:next:print:print"bytes min/max";mn;mx;"flags";f')
add(640, 'print:print"drehzahl";int((ra+rb)*50+.5)/100;"u/min"')
add(650, 'print"bereich ";int(rb*100+.5)/100;"-";int(ra*100+.5)/100')
add(660, 'r=(ra+rb)/2:if(fand1)thenprint"{rvon}ueber 320 u/min (messbereich){rvof}"')
add(665, 'if(fand2)thenprint"{rvon}unter 280 u/min (messbereich){rvof}"')
add(670, 'ifr<290thenprint"{rvon}zu niedrig - floppy pruefen{rvof}"')
add(680, 'ifr>=290andr<297thenprint"hinweis - etwas langsam"')
add(690, 'ifr>=297andr<303thenprint"in ordnung"')
add(700, 'ifr>=303thenprint"{rvon}warnung - schnell{rvof}"')
# Gaps je Zone aus dem kuerzesten Umlauf, Reserve = max(8, Spanne)
add(710, 'print:print"zone sekt kap. res. gap"')
add(720, 'fork=1to4:readns,bt:cp=int(ta/bt):rs=int((tb-ta)/bt+.99):ifrs<8thenrs=8')
add(730, 'g=int((cp-rs-ns*353)/ns)')
add(740, 'printk;ns;cp;rs;g;:ifg<4thenprint"{rvon}zu eng{rvof}";')
add(750, 'print:next')
add(760, 'print:print"bitte bildschirm fotografieren."')
add(770, 'goto400')
add(400, 'close15:print:print"nochmal (j/n)?"' if not test else 'close15:poke49152,123:end')
add(410, 'geta$:ifa$=""then410')
add(420, 'ifa$="j"thenrestore:run')
add(430, 'end')
add(9000, 'data 21,26,19,28,18,30,17,32')
n = 1000
for i in range(0, len(code), 16):
    add(n, 'data ' + ','.join(str(b) for b in code[i:i + 16])); n += 10
# Zeilen nach Nummer ordnen; Zonentabelle (9000) steht hinter den Code-Daten
L.sort(key=lambda s: int(s.split(' ', 1)[0]))
print('\n'.join(L))
