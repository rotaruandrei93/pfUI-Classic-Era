#!/usr/bin/env python3
"""Find script handlers saved with GetScript and called with nothing: on 1.14 a handler takes the
frame and its values as parameters (Blizzard's start with self:...), so 'saved()' fails there with
"attempt to index local 'self' (a nil value)". Call it with pfUI.api.CallScript(saved).

usage: savedscripts.py dir   (prints each place; exit status 1 if any)"""
import re, sys, os
bad = 0
for root, _, files in os.walk(sys.argv[1]):
    for name in files:
        if not name.endswith('.lua'): continue
        p = os.path.join(root, name)
        if '/libs/' in p.replace('\\', '/'): continue
        s = open(p, encoding='utf-8', errors='replace').read()
        names = set(re.findall(r'(\w+(?:\.\w+)*)\s*=\s*[\w\.\[\]"]+:GetScript\(\s*"On\w+"\s*\)', s))
        for n in names:
            for m in re.finditer(r'(?<![\w.:])' + re.escape(n) + r'\(\s*\)', s):
                print('   %s:%d: %s() (a saved handler called with nothing)' % (os.path.relpath(p, sys.argv[1]), s.count('\n', 0, m.start()) + 1, n))
                bad += 1
sys.exit(1 if bad else 0)
