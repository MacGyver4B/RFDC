#!/usr/bin/env python3
# RFDC in VICE mit KFF2-HLE (x64sc aus all-in-one + libkff2hle), echte 1541 auf 8 (True Drive).
# Bisher fuer v8 (Labels pq9/zw2/fw2/fdone aus dessen .lab); v9 bekommt eigene Haltepunkte.
# Ablauf wie auf echter Hardware: Launcher, RETURN auf RFDC.PRG, Tasten, Zieldiskette.
# Tasten und Diskettenwechsel nur an Haltepunkten (Emulation steht dort) - reproduzierbar.
#
#   PRG=RFDC-v8.prg LAB=k3.lab SRC=deus1.p64 DST=ziel.p64 KEYS="V, " CFG=cfg11.bin runkff.py 400
#
# SRC/DST: D64, G64 oder P64 (P64: Drehzahl und Schwankung wirksam, z. B.
#   XOPT="-drive8rpm 30300 -drive8wobblerandom 500 -drive8wobblerandomtime 500 -drive8wobblerev 1500")
# XOPT: weitere VICE-Optionen, z. B. -drivestatuslog datei
# Arbeitsdateien landen in WORK (Standard /tmp/kt), nie im Repo.
#
# KEYS: Tasten fuer das Startmenue (pq9), durch Komma getrennt; leerer Eintrag = Leertaste
# CFG : .KFF2.cfg fuer das SD-Abbild (z. B. Laufwerk 11), ohne = Auslieferungszustand (8)
# WOBBLE=1: Wobble wie -default (Testregel: Faelle mit Laufwerkstiming ohne UND mit Wobble)
# VICE: Branch all-in-one + libkff2hle (KungFuFlash2 Branch hle); VICEBIN/VICEDATA
import os, subprocess, time, socket, re, sys, random, shutil, struct

X = os.environ.get('VICEBIN', '/tmp/x64sc-aio')
D = os.environ.get('VICEDATA', '/home/claude/vice/aio/vice/data')
work = os.environ.get('WORK', '/tmp/kt')
prg, lab = os.environ['PRG'], os.environ['LAB']
L = {l.split(',')[0]: l.split(',')[1].strip()[2:] for l in open(lab)}
port = int(os.environ.get('PORT', str(random.randint(20000, 29000))))
s = socket.socket()
try:
    s.bind(('127.0.0.1', port)); s.close()
except OSError:
    print('Port belegt', port); sys.exit(2)
tag = f'{work}/run_{port}'

# SD-Abbild: nur RFDC.PRG (Launcher steht darauf), ggf. .KFF2.cfg mit Laufwerksnummer
sd = f'{tag}_sd.img'
subprocess.run(['truncate', '-s', '128M', sd], check=True)
subprocess.run(['mkfs.fat', '-F', '32', '-n', 'KFF2', sd], check=True, stdout=subprocess.DEVNULL)
subprocess.run(['mcopy', '-i', sd, prg, '::RFDC.PRG'], check=True)
if os.environ.get('CFG'):
    subprocess.run(['mcopy', '-i', sd, os.environ['CFG'], '::.KFF2.cfg'], check=True)

dst = f'{tag}_dst' + os.path.splitext(os.environ['DST'])[1]; shutil.copy(os.environ['DST'], dst)
src = f'{tag}_src.d64'; shutil.copy(os.environ['SRC'], src)
keys = [k.strip() for k in os.environ.get('KEYS', ' ').split(',')]
keys = [0x20 if k == '' else ord(k.upper()) for k in keys]

mc = (f'break {L["fdone"]}\ncommand 1 "bsave \\"{tag}_done.bin\\" 0 0002 0002"\n'
      f'break {L["pq9"]}\ncommand 2 "bsave \\"{tag}_key.bin\\" 0 0002 0002"\n'
      f'break {L["zw2"]}\ncommand 3 "bsave \\"{tag}_swap.bin\\" 0 0002 0002"\n'
      f'break {L["fw2"]}\ncommand 4 "bsave \\"{tag}_more.bin\\" 0 0002 0002"\n')
open(f'{tag}_mc.txt', 'w').write(mc)
args = [X, '-default', '-directory', D, '-sounddev', 'dummy',
        '-drive8type', os.environ.get('DTYPE', '1541'), '-drive8truedrive', '-seed', os.environ.get('SEED', '1'),
        ] + ([] if os.environ.get('WOBBLE') else ['-drive8wobblefrequency', '0', '-drive8wobbleamplitude', '0']) + ['-8', src,
        '+autostart-delay-random', '-cartkff2', sd, '-keybuf', '\\x0d',
        '-remotemonitor', '-remotemonitoraddress', f'ip4://127.0.0.1:{port}',
        '-moncommands', f'{tag}_mc.txt', '-warp'] + os.environ.get('XOPT', '').split()
p = subprocess.Popen(args, stdout=open(f'{tag}_x.log', 'w'), stderr=subprocess.STDOUT)


def tm(cmds, wait=0.8):
    t = socket.create_connection(('127.0.0.1', port), timeout=5); t.settimeout(0.3); buf = b''
    for c in cmds:
        t.sendall((c + '\n').encode()); end = time.time() + wait
        while time.time() < end:
            try:
                ch = t.recv(4096)
                if not ch: break
                buf += ch
            except socket.timeout:
                pass
    t.close(); return buf.decode(errors='replace')


def key(k):
    return [f'> 0277 {k:02x}', '> 00c6 01']


def shot(name):
    return f'screenshot "{tag}_{name}.png" 2'


t0 = time.time(); ok = False; log = []
while time.time() - t0 < float(sys.argv[1]):
    time.sleep(0.5)
    if p.poll() is not None: break
    if os.path.exists(f'{tag}_done.bin'):
        ok = True; break
    if ok: break
    for ev in ('key', 'swap', 'more'):
        f = f'{tag}_{ev}.bin'
        if not os.path.exists(f): continue
        os.remove(f); dt = int(time.time() - t0)
        if ev == 'key':
            if keys:
                k = keys.pop(0); log.append(f'{dt}s Taste {k:02x}')
                tm(key(k) + ['x'], 0.5)
            else:
                tm(['disable 2', 'x'], 0.5)
        elif ev == 'swap':
            log.append(f'{dt}s Zieldiskette'); tm([shot('vorwechsel'), f'attach "{dst}" 8'] + key(0x20) + ['disable 3', 'x'], 1.0)
        elif ev == 'more':
            log.append(f'{dt}s Ende-Frage'); tm([shot('ende')], 1.0); ok = True
o = ''
try:
    o = tm([shot('schluss'), 'r', 'device 8:', 'r', 'm 0000 0010', 'device c:'], 1.0)
    tm(['quit'], 1.5)
except Exception as e:
    print('Monitor:', e)
try:
    p.wait(10)
except subprocess.TimeoutExpired:
    p.kill(); p.wait()
open(f'{tag}_mon.txt', 'w').write(o)
print('\n'.join(log))
print('ENDE' if ok else 'ZEITLIMIT', int(time.time() - t0), 's', ' | '.join(re.findall(r'\.;\w+ [^\n]*', o)))
print('Dateien:', tag + '_*', 'PID', p.pid)
