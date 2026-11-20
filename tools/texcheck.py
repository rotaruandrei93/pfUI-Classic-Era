#!/usr/bin/env python3
"""Find picture files pfUI's code names that are not in pfUI's folder: 1.12 drew nothing for a missing
texture, 1.14 draws its bright green. Checks the literal paths inside pfUI ("Interface\\AddOns\\pfUI\\...")
and pfQuest's (pfQuestConfig.path .. "\\img\\..."), each with .tga or .blp.

usage: texcheck.py pfUI   (prints each; exit status 1 if any)"""
import re, os, sys
root = sys.argv[1]
files = set()
for d, _, fs in os.walk(root):
    for f in fs: files.add(os.path.relpath(os.path.join(d, f), root).replace('\\', '/').lower())
def exists(rel):
    rel = rel.replace('\\\\', '/').replace('\\', '/').strip('/').lower()
    if rel in files: return True
    base, ext = os.path.splitext(rel)
    return any(base + e in files for e in ('.tga', '.blp')) or rel + '.tga' in files or rel + '.blp' in files
bad = 0
pat_full = re.compile(r'["\']Interface\\\\AddOns\\\\pfUI\\\\([^"\']+?)["\']', re.I)
pat_pfq = re.compile(r'pfQuestConfig\.path\s*\.\.\s*"([^"]+)"\s*(\.\.)?')
for d, _, fs in os.walk(root):
    for f in fs:
        if not f.endswith('.lua'): continue
        p = os.path.join(d, f)
        s = open(p, encoding='utf-8', errors='replace').read()
        for m in pat_full.finditer(s):
            rel = m.group(1)
            if rel.endswith('\\\\') or re.search(r'\.(ttf|otf|lua|xml|toc)\b', rel, re.I) or ':' in rel or not re.search(r'(img|media|textures?|icons?|art)\\\\', rel, re.I): continue
            if not exists(rel):
                bad += 1; print('   %s:%d: %s' % (os.path.relpath(p, root), s.count('\n', 0, m.start()) + 1, rel))
        for m in pat_pfq.finditer(s):
            if m.group(2) or m.group(1).endswith('\\'): continue  # a name follows / a folder: not a whole path
            rel = 'modules/pfquest' + m.group(1)
            if not exists(rel):
                bad += 1; print('   %s:%d: %s' % (os.path.relpath(p, root), s.count('\n', 0, m.start()) + 1, rel))
sys.exit(1 if bad else 0)
