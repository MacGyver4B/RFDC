#!/usr/bin/env python3
# Laeuft eine selbststartende BASIC-Testfassung (z. B. RFDC-T1) in VICE mit echter 1541 auf 8.
# Ende: das Programm schreibt nach $C000 (poke49152,...) - Watchpoint, dann Bildschirmfoto,
# Laufwerksspeicher und Register ueber den Monitor (Emulation steht dabei).
#
#   PRG=t1t.prg DSK=ziel.p64 XOPT="-drive8rpm 30300" runbas.py 120
#
# DSK  : Diskette in Laufwerk 8 (wird nach WORK kopiert)
# DUMP : Laufwerksspeicher, der am Ende ausgegeben wird (Standard "0600 061f")
# WOBBLE=1: Wobble wie -default; sonst aus (Testregel 2)
# XOPT : weitere Optionen (Drehzahl, Schwankung, -drivestatuslog ...)
# ENDE : statt Watch auf $C000 ein Haltepunkt (hex) als Ende - fuer Fassungen ohne POKE
# KEYS : Tasten fuer den Tastaturpuffer (hoechstens 10), werden nach TWAIT s (Standard 4)
#        bei angehaltener Emulation ueber den Monitor eingetragen (Testregel 3).
#        Kleinbuchstaben verwenden (VICE setzt Grossbuchstaben als geshiftet um), \n = RETURN
import os, subprocess, time, socket, sys, random, shutil

X = os.environ.get('VICEBIN', '/home/claude/vice/aio/vice/src/x64sc')
D = os.environ.get('VICEDATA', '/home/claude/vice/aio/vice/data')
work = os.environ.get('WORK', '/tmp/kt')
port = int(os.environ.get('PORT', str(random.randint(20000, 29000))))
s = socket.socket()
try:
    s.bind(('127.0.0.1', port)); s.close()
except OSError:
    print('Port belegt', port); sys.exit(2)
tag = f'{work}/bas_{port}'
dsk = f'{tag}_dsk' + os.path.splitext(os.environ['DSK'])[1]
shutil.copy(os.environ['DSK'], dsk)
ende = f'break {os.environ["ENDE"]}' if os.environ.get('ENDE') else 'watch store c000'
open(f'{tag}_mc.txt', 'w').write(f'{ende}\ncommand 1 "bsave \\"{tag}_done.bin\\" 0 c000 c000"\n')
args = [X, '-default', '-directory', D, '-sounddev', 'dummy', '-seed', os.environ.get('SEED', '1'),
        '-drive8type', os.environ.get('DTYPE', '1541'), '-drive8truedrive', '-8', dsk,
        '+autostart-delay-random', '-autostartprgmode', '1', '-autostart', os.environ['PRG'],
        '-remotemonitor', '-remotemonitoraddress', f'ip4://127.0.0.1:{port}',
        '-moncommands', f'{tag}_mc.txt', '-warp']
if not os.environ.get('WOBBLE'):
    args += ['-drive8wobblefrequency', '0', '-drive8wobbleamplitude', '0']
args += os.environ.get('XOPT', '').split()
p = subprocess.Popen(args, stdout=open(f'{tag}_x.log', 'w'), stderr=subprocess.STDOUT)


def tm(cmds, wait=0.8):
    t = socket.create_connection(('127.0.0.1', port), timeout=5); t.settimeout(0.3); buf = b''
    for c in cmds:
        t.sendall((c + '\n').encode()); end = time.time() + wait
        while time.time() < end:
            try:
                ch = t.recv(65536)
                if not ch: break
                buf += ch
            except socket.timeout:
                pass
    t.close(); return buf.decode(errors='replace')


if os.environ.get('KEYS'):
    time.sleep(float(os.environ.get('TWAIT', '4')))
    tm([f'keybuf {os.environ["KEYS"]}', 'x'], 1.0)
t0 = time.time(); ok = False
while time.time() - t0 < float(sys.argv[1]):
    time.sleep(0.5)
    if p.poll() is not None: break
    if os.path.exists(f'{tag}_done.bin'):
        ok = True; break
o = ''
try:
    o = tm([f'screenshot "{tag}_bild.png" 2', 'r', 'device 8:', 'r',
            'm ' + os.environ.get('DUMP', '0600 061f'), 'device c:'], 1.0)
    tm(['quit'], 1.5)
except Exception as e:
    print('Monitor:', e)
try:
    p.wait(10)
except subprocess.TimeoutExpired:
    p.kill(); p.wait()
open(f'{tag}_mon.txt', 'w').write(o)
print('ENDE' if ok else 'ZEITLIMIT', int(time.time() - t0), 's')
print('\n'.join(l for l in o.splitlines() if l.startswith('>8:') or l.startswith('>C:') or '.;' in l))
print('Dateien:', tag + '_*')
