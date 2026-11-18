#!/usr/bin/env python3
"""Find functions that read the implicit `arg` table of Lua 5.0 varargs.

WoW's Lua 5.1 is built without LUA_COMPAT_VARARG: in a function declared with `...`, `arg` is a plain
global there (nil), not the table of extra arguments. Desktop Lua 5.1 keeps the compatibility, so
the mock client cannot see this; this scan can. Reports a function whose own body (not a nested
function) reads `arg` while it has `...` in its parameters and no `local arg`.

usage: argcheck.py file.lua...   (exit 1 when something is found)"""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from wrapscripts import tokens, OPEN, CLOSE

def scan(path):
    src = open(path, encoding='utf-8', errors='replace').read()
    toks = [t for t in tokens(src)]
    found = []
    # stack of frames: {'vararg': bool, 'localarg': bool, 'depth': int, 'uses': [pos]}
    stack = [{'vararg': False, 'localarg': False, 'uses': []}]
    depth = 0
    i = 0
    n = len(toks)
    while i < n:
        kind, text, s, e = toks[i]
        if kind == 'name' and text == 'function':
            # parameter list
            j = i + 1
            while j < n and toks[j][1] != '(':
                j += 1
            k = j + 1
            vararg = False
            while k < n and toks[k][1] != ')':
                if toks[k][1] == '...':
                    vararg = True
                k += 1
            stack.append({'vararg': vararg, 'localarg': False, 'uses': [], 'depth': depth, 'line': src[:s].count('\n') + 1})
            depth += 1
            i = k + 1
            continue
        if kind == 'name' and text in OPEN and text != 'function':
            depth += 1
        elif kind == 'name' and text in CLOSE:
            depth -= 1
            if len(stack) > 1 and stack[-1].get('depth') == depth:
                fr = stack.pop()
                if fr['vararg'] and fr['uses'] and not fr['localarg']:
                    found.append((path, fr['line'], fr['uses'][0]))
        elif kind == 'name' and text == 'local' and i + 1 < n and toks[i + 1][1] == 'arg':
            stack[-1]['localarg'] = True
        elif kind == 'name' and text == 'arg':
            prev = toks[i - 1][1] if i else ''
            if prev not in ('.', ':'):
                stack[-1]['uses'].append(src[:s].count('\n') + 1)
        # `while`/`for` take `do`, already counted by OPEN; `then` does not open
        i += 1
    return found

bad = []
for p in sys.argv[1:]:
    bad += scan(p)
for path, line, use in bad:
    print(f"{path}:{use}: implicit `arg` in the vararg function at line {line}")
sys.exit(1 if bad else 0)
