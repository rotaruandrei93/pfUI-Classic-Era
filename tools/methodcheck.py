#!/usr/bin/env python3
"""Lists method calls (obj:Name(...)) in pfUI that no 1.14.2 widget has and that no Lua code
(Blizzard's UI source, pfUI itself) defines: candidates for "attempt to call method 'X' (a nil
value)" in the game. usage: methodcheck.py <pfUI dir> <ui-source dir> <resources dir>"""
import os, re, sys
from collections import defaultdict

addon, uisrc, res = sys.argv[1:4]
known = set()
# every widget method of the 1.14.2 client
w = open(os.path.join(res, 'WidgetAPI.lua'), encoding='utf-8', errors='replace').read()
for block in re.findall(r'methods\s*=\s*\{([^}]*)\}', w):
    known.update(re.findall(r'"(\w+)"', block))
# Lua's string methods (s:find, s:gsub, ...)
known.update('byte char dump find format gmatch gsub len lower match rep reverse sub upper'.split())
DEF = [re.compile(r'function\s+[\w.]+[:.](\w+)\s*\('),          # function X:Name( / X.Name(
       re.compile(r'[.:](\w+)\s*=\s*function\b'),                # t.Name = function
       re.compile(r'\b(\w+)\s*=\s*function\b'),                  # Name = function (table fields)
       re.compile(r'\[\s*"(\w+)"\s*\]\s*=\s*function\b'),
       re.compile(r'\b\w+\.(\w+)\s*=\s*\w+\s*$', re.M),          # t.Name = fn (aliases)
       re.compile(r'\bfill\(\s*\w+\s*,\s*"(\w+)"')]                # compat: fill(idx, "Name", fn)
def scan_defs(root):
    for d, _, files in os.walk(root):
        for f in files:
            if f.endswith('.lua'):
                s = open(os.path.join(d, f), encoding='utf-8', errors='replace').read()
                for r in DEF: known.update(r.findall(s))
scan_defs(uisrc)
scan_defs(addon)
# the files pfUI loads
calls = defaultdict(set)
for d, _, files in os.walk(addon):
    for f in files:
        if not f.endswith('.lua'): continue
        p = os.path.join(d, f); rel = os.path.relpath(p, addon)
        for n, line in enumerate(open(p, encoding='utf-8', errors='replace'), 1):
            code = line.split('--', 1)[0]
            code = re.sub(r'"(?:[^"\\]|\\.)*"|\'(?:[^\'\\]|\\.)*\'', '""', code)
            for m in re.findall(r':(\w+)\s*[\(\{"\']', code):
                if m not in known: calls[m].add(f"{rel}:{n}")
print(f"== methods pfUI calls that 1.14.2 widgets and the Lua code do not define ({len(calls)})")
for m in sorted(calls):
    locs = sorted(calls[m])
    print(f"  {m:40s} {' '.join(locs[:4])}{' ...' if len(locs) > 4 else ''}")
