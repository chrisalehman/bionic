#!/usr/bin/env python3
# screen.py <name> [rows] : replays cap/<name>.raw through a small terminal model (200x50) and prints the
# screen's last non-blank rows. Enough for Ink's redraws: cursor moves, erase, scroll; colours ignored.
import os, sys, re

W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
name = sys.argv[1]; want = int(sys.argv[2]) if len(sys.argv) > 2 else 40
H, C = 50, 200
data = open(os.path.join(W, 'cap', name + '.raw'), 'rb').read().decode('utf-8', 'replace')
g = [[' '] * C for _ in range(H)]
r = c = 0; saved = (0, 0)
tok = re.compile(r'\x1b\[([?>=]?)([0-9;]*)([@-~])|\x1b\][^\x07\x1b]*(?:\x07|\x1b\\)|\x1b[()][0-9A-Za-z]|\x1b[78=>DEM]|[\x00-\x1f]|[^\x00-\x1f\x1b]+', re.S)
def scroll():
    g.pop(0); g.append([' '] * C)
for m in tok.finditer(data):
    s = m.group(0)
    if m.group(3) is not None:
        pfx, ps, f = m.group(1), m.group(2), m.group(3)
        if pfx:
            continue
        a = [int(x) if x else 0 for x in ps.split(';')] if ps else []
        n = (a[0] if a and a[0] else 1)
        if f == 'A': r = max(0, r - n)
        elif f == 'B': r = min(H - 1, r + n)
        elif f == 'C': c = min(C - 1, c + n)
        elif f == 'D': c = max(0, c - n)
        elif f == 'E': r = min(H - 1, r + n); c = 0
        elif f == 'F': r = max(0, r - n); c = 0
        elif f == 'G': c = min(C - 1, n - 1)
        elif f in 'Hf':
            r = min(H - 1, (a[0] if len(a) > 0 and a[0] else 1) - 1); c = min(C - 1, (a[1] if len(a) > 1 and a[1] else 1) - 1)
        elif f == 'J':
            k = a[0] if a else 0
            if k == 0:
                g[r][c:] = [' '] * (C - c)
                for i in range(r + 1, H): g[i] = [' '] * C
            elif k == 1:
                for i in range(r): g[i] = [' '] * C
                g[r][:c + 1] = [' '] * (c + 1)
            else:
                g = [[' '] * C for _ in range(H)]
        elif f == 'K':
            k = a[0] if a else 0
            if k == 0: g[r][c:] = [' '] * (C - c)
            elif k == 1: g[r][:c + 1] = [' '] * (c + 1)
            else: g[r] = [' '] * C
        continue
    if s.startswith('\x1b'):
        if s == '\x1b7': saved = (r, c)
        elif s == '\x1b8': r, c = saved
        elif s in ('\x1bD', '\x1bE'):
            if r == H - 1: scroll()
            else: r += 1
            if s == '\x1bE': c = 0
        elif s == '\x1bM': r = max(0, r - 1)
        continue
    if len(s) == 1 and ord(s) < 32:
        if s == '\r': c = 0
        elif s == '\n':
            if r == H - 1: scroll()
            else: r += 1
        elif s == '\b': c = max(0, c - 1)
        elif s == '\t': c = min(C - 1, (c // 8 + 1) * 8)
        continue
    for ch in s:
        if c >= C:
            c = 0
            if r == H - 1: scroll()
            else: r += 1
        g[r][c] = ch; c += 1
rows = [''.join(x).rstrip() for x in g]
while rows and not rows[-1]: rows.pop()
print('\n'.join(rows[-want:]))
