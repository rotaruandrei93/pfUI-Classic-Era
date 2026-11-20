#!/usr/bin/env python3
"""Rewrite Lua 5.0 idioms that WoW's Lua 5.1 no longer runs, in addon code brought into pfUI.

  for k, v in t do         ->  for k, v in pairs(t) do       (5.0 iterated a table given directly)

A `for ... in` whose expression already calls pairs / ipairs / next / string.gfind / gmatch is left
alone. Comments and strings are skipped (the tokenizer of wrapscripts.py). Idempotent.

usage: lua50.py [--check] file.lua...   (--check: only report, exit 1 when something would change)"""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from wrapscripts import tokens

KEEP = {"pairs", "ipairs", "next", "gfind", "gmatch", "strgfind", "string_gfind", "inventory", "SortedPairs", "GetSortedCurses"}  # inventory, SortedPairs, GetSortedCurses: iterators of aux, pfQuest and Cursive


def rewrite(s):
    toks = list(tokens(s))
    edits = []  # (start, end, text)
    i = 0
    while i < len(toks):
        kind, text, a, b = toks[i]
        if kind == 'name' and text == 'for':
            # find 'in' before '=' / 'do'
            j = i + 1
            while j < len(toks) and not (toks[j][0] == 'name' and toks[j][1] in ('in', 'do')) and toks[j][1] != '=':
                j += 1
            if j < len(toks) and toks[j][1] == 'in':
                # expression up to the matching 'do' (depth 0)
                k, depth = j + 1, 0
                while k < len(toks):
                    t = toks[k]
                    if t[0] == 'op' and t[1] in '([{':
                        depth += 1
                    elif t[0] == 'op' and t[1] in ')]}':
                        depth -= 1
                    elif depth == 0 and t[0] == 'name' and t[1] == 'do':
                        break
                    k += 1
                expr = toks[j + 1:k]
                names = {t[1] for t in expr if t[0] == 'name'}
                # string.gfind / str:gmatch etc.
                if expr and not (names & KEEP) and not any(n.startswith('Enumerate') for n in names):
                    edits.append((expr[0][2], expr[-1][3], 'pairs(' + s[expr[0][2]:expr[-1][3]] + ')'))
                i = k
                continue
        i += 1
    for a, b, t in reversed(edits):
        s = s[:a] + t + s[b:]
    return s, len(edits)


if __name__ == '__main__':
    check = '--check' in sys.argv
    bad = 0
    for f in [a for a in sys.argv[1:] if a != '--check']:
        src = open(f, encoding='utf-8', errors='surrogateescape').read()
        out, n = rewrite(src)
        if n:
            bad += n
            print('%s: %d loop(s) %s' % (f, n, 'to rewrite' if check else 'rewritten'))
            if not check:
                open(f, 'w', encoding='utf-8', errors='surrogateescape').write(out)
    sys.exit(1 if check and bad else 0)
