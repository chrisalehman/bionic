#!/usr/bin/env python3
# drive.py <name> <cwd> <cmd...> : runs <cmd> on a pty (200x50), detached. Output -> cap/<name>.raw,
# pid -> cap/<name>.pid, exit -> cap/<name>.exit. Each file dropped in in/<name>/ is typed (sorted by name);
# a file whose name ends .key is sent raw, any other is typed then followed by a carriage return.
import os, sys, pty, select, time, fcntl, termios, struct

W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
name, cwd, cmd = sys.argv[1], sys.argv[2], sys.argv[3:]
cap = os.path.join(W, 'cap'); inbox = os.path.join(W, 'in', name)
os.makedirs(inbox, exist_ok=True)

if os.fork() > 0:
    sys.exit(0)
os.setsid()
if os.fork() > 0:
    os._exit(0)
devnull = os.open(os.devnull, os.O_RDWR)
for fd in (0, 1, 2):
    os.dup2(devnull, fd)

pid, master = pty.fork()
if pid == 0:
    os.chdir(cwd)
    os.execvp(cmd[0], cmd)
fcntl.ioctl(master, termios.TIOCSWINSZ, struct.pack('HHHH', 50, 200, 0, 0))
with open(os.path.join(cap, name + '.pid'), 'w') as f:
    f.write(str(pid))
raw = open(os.path.join(cap, name + '.raw'), 'ab', buffering=0)
status = None
while True:
    try:
        r, _, _ = select.select([master], [], [], 0.2)
    except InterruptedError:
        continue
    if master in r:
        try:
            data = os.read(master, 65536)
        except OSError:
            data = b''
        if not data:
            break
        raw.write(data)
    for fn in sorted(os.listdir(inbox)):
        p = os.path.join(inbox, fn)
        try:
            with open(p, 'rb') as f:
                b = f.read()
            os.remove(p)
        except OSError:
            continue
        if fn.endswith('.key'):
            os.write(master, b)
        else:
            os.write(master, b)
            time.sleep(0.4)
            os.write(master, b'\r')
        time.sleep(0.2)
    wp, st = os.waitpid(pid, os.WNOHANG)
    if wp == pid:
        status = st
        break
if status is None:
    _, status = os.waitpid(pid, 0)
with open(os.path.join(cap, name + '.exit'), 'w') as f:
    f.write(str(os.waitstatus_to_exitcode(status)) + '\n')
