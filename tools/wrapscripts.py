#!/usr/bin/env python3
"""Wrap the handler of every X:SetScript(name, fn) / X:HookScript(name, fn) call in pfScript(name, fn).

pfScript (compat/compat114.lua) gives a 1.12-style handler the globals this/event/arg1..9 while it
runs. Wrapping at the call site means Blizzard frames never get addon methods written onto them.
Idempotent: calls whose handler already starts with pfScript( are left alone.

usage: wrapscripts.py [--check] file.lua...   (--check: only report, exit 1 if a call is unwrapped)"""
import re, sys

OPEN = {'function', 'if', 'do', 'repeat'}
CLOSE = {'end', 'until'}

LONGCOMMENT = re.compile(r'--\[(=*)\[')
LONGSTRING = re.compile(r'\[(=*)\[')
NAME = re.compile(r'[A-Za-z_]\w*')
NUM = re.compile(r'0[xX][0-9a-fA-F]+|\d+\.?\d*(?:[eE][-+]?\d+)?|\.\d+')
OP = re.compile(r'\.\.\.|\.\.|==|~=|<=|>=|.', re.S)

def tokens(s):
    """yield (kind, text, start, end); kinds: name, str, num, op, ws/comment skipped
    (patterns matched at a position, never on a copy of the rest: large database files stay fast)"""
    i, n = 0, len(s)
    while i < n:
        c = s[i]
        if c in ' \t\r\n':
            i += 1; continue
        if s.startswith('--', i):
            m = LONGCOMMENT.match(s, i)
            if m:
                close = ']' + m.group(1) + ']'
                j = s.find(close, m.end())
                i = n if j < 0 else j + len(close)
            else:
                j = s.find('\n', i)
                i = n if j < 0 else j
            continue
        if c == '[':
            m = LONGSTRING.match(s, i)
            if m:
                close = ']' + m.group(1) + ']'
                j = s.find(close, m.end())
                j = n if j < 0 else j + len(close)
                yield ('str', s[i:j], i, j); i = j; continue
        if c in '"\'':
            j = i + 1
            while j < n and s[j] != c:
                j += 2 if s[j] == '\\' else 1
            j += 1
            yield ('str', s[i:j], i, j); i = j; continue
        m = NAME.match(s, i)
        if m:
            yield ('name', m.group(0), i, m.end()); i = m.end(); continue
        m = NUM.match(s, i)
        if m:
            yield ('num', m.group(0), i, m.end()); i = m.end(); continue
        m = OP.match(s, i)
        yield ('op', m.group(0), i, m.end()); i = m.end()

def process(src):
    toks = list(tokens(src))
    inserts = []  # (pos, text)
    unwrapped = []
    for k in range(len(toks) - 3):
        # (a method definition "function obj:SetScript(" is not a call)
        if toks[k][1] == ':' and toks[k + 1][0] == 'name' and toks[k + 1][1] in ('SetScript', 'HookScript') and toks[k + 2][1] == '(' \
                and not (k >= 2 and toks[k - 2][1] == 'function'):
            # split the argument list at depth 0
            depth, args, cur, j = 0, [], [], k + 3
            while j < len(toks):
                kind, text, a, b = toks[j]
                if kind == 'op' and text in '([{':
                    depth += 1
                elif kind == 'op' and text in ')]}':
                    if depth == 0: break
                    depth -= 1
                elif kind == 'name' and text in OPEN:
                    depth += 1
                elif kind == 'name' and text in CLOSE:
                    depth -= 1
                if kind == 'op' and text == ',' and depth == 0:
                    args.append(cur); cur = []
                else:
                    cur.append(toks[j])
                j += 1
            args.append(cur)
            if len(args) < 2 or not args[1]:
                continue
            first, second = args[0], args[1]
            if second[0][1] == 'nil' and len(second) == 1:
                continue
            if second[0][1] == 'pfScript':
                continue
            name_src = src[first[0][2]:first[-1][3]]
            unwrapped.append(src.count('\n', 0, toks[k][2]) + 1)
            inserts.append((second[0][2], 'pfScript(' + name_src + ', '))
            inserts.append((second[-1][3], ')'))
    out = src
    for pos, text in sorted(inserts, key=lambda x: -x[0]):
        out = out[:pos] + text + out[pos:]
    return out, unwrapped

if __name__ == '__main__':
    check = '--check' in sys.argv
    files = [a for a in sys.argv[1:] if a != '--check']
    bad = 0
    for f in files:
        s = open(f, encoding='utf-8', errors='surrogateescape').read()
        out, lines = process(s)
        if lines:
            bad += len(lines)
            if check:
                print('%s: unwrapped handler at lines %s' % (f, ','.join(map(str, lines[:20]))))
            else:
                open(f, 'w', encoding='utf-8', errors='surrogateescape').write(out)
                print('%s: %d wrapped' % (f, len(lines)))
    sys.exit(1 if (check and bad) else 0)
