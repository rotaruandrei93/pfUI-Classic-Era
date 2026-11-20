#!/usr/bin/env python3
"""Static check of pfUI against a client's real interface.

usage: apicheck.py <addon dir> <wow-ui-source checkout> <BlizzardInterfaceResources/Resources>

Reports every global, Namespace.member, event, template and Blizzard frame name that
pfUI reads but neither the client nor pfUI itself defines. Needs luac5.1 on PATH."""
import os, re, subprocess, sys, xml.etree.ElementTree as ET
from collections import defaultdict

addon, uisrc, res = sys.argv[1:4]
INS = re.compile(r'^\s*\d+\s+\[(\d+)\]\s+(\w+)\s+([-\d ]+?)\s*(?:;\s*(.*))?$')

def luac(path):
    try:
        out = subprocess.run(['luac5.1', '-l', '-p', path], capture_output=True, text=True, errors='replace')
    except Exception:
        return None
    if out.returncode:
        return None
    return out.stdout

def scan(path):
    """-> reads {name:[line]}, members {(name,member):[line]}, sets {name}, setmembers {(name,member)}"""
    reads, members, sets, setm = defaultdict(list), defaultdict(list), set(), set()
    txt = luac(path)
    if txt is None:
        return None
    reg = {}  # register -> global name loaded into it (per function, reset on new function)
    for raw in txt.splitlines():
        if raw.startswith(('main <', 'function <')):
            reg = {}; continue
        m = INS.match(raw)
        if not m: continue
        line, op, args, cmt = int(m.group(1)), m.group(2), m.group(3).split(), (m.group(4) or '').strip()
        if op == 'GETGLOBAL':
            reads[cmt].append(line); reg[args[0]] = cmt
        elif op == 'SETGLOBAL':
            sets.add(cmt)
        elif op in ('GETTABLE', 'SELF'):
            a, b = args[0], args[1]
            k = re.match(r'^"([^"]*)"', cmt.split(' ')[-1] if op == 'GETTABLE' else cmt)
            key = None
            kk = re.findall(r'"([^"]*)"', cmt)
            if kk: key = kk[-1] if op == 'GETTABLE' else kk[0]
            base = reg.get(b)
            if base and key is not None and op == 'GETTABLE':
                members[(base, key)].append(line)
                reg[a] = base + '.' + key
            else:
                reg.pop(a, None)
        elif op == 'SETTABLE':
            a = args[0]; kk = re.findall(r'"([^"]*)"', cmt)
            if a in reg and kk:
                setm.add((reg[a], kk[0]))
        elif args:
            reg.pop(args[0], None)
    return reads, members, sets, setm

# ---------------------------------------------------------------- client names
def listfile(name):
    return set(re.findall(r'^\s*"([^"]+)",', open(os.path.join(res, name), encoding='utf-8').read(), re.M))

client = set()
for f in ('GlobalAPI.lua', 'FrameXML.lua', 'Frames.lua', 'Mixins.lua'):
    client |= listfile(f)
client |= set(re.findall(r'^(\w+)\s*=', open(os.path.join(res, 'GlobalStrings.lua'), encoding='utf-8').read(), re.M))
events = set(re.findall(r'^\s*"([A-Z0-9_]+)",', open(os.path.join(res, 'Events.lua')).read(), re.M))
templates = set(re.findall(r'^\s*\["([^"]+)"\]\s*=', open(os.path.join(res, 'Templates.lua')).read(), re.M))
# Enum.X and Enum.X.Y
cur = None
for l in open(os.path.join(res, 'LuaEnum.lua')):
    m = re.match(r'^\t(\w+) = \{', l)
    if m: cur = m.group(1); client.add('Enum.' + cur); continue
    m = re.match(r'^\t\t(\w+) = ', l)
    if m and cur: client.add('Enum.%s.%s' % (cur, m.group(1)))
client.add('Enum')
# widget methods
widget_methods = set(re.findall(r'^\t\t\t"(\w+)",', open(os.path.join(res, 'WidgetAPI.lua')).read(), re.M))

# Lua and WoW-Lua builtins
builtins = set('''_G _VERSION assert collectgarbage error gcinfo getfenv getmetatable ipairs load loadstring next pairs pcall print rawequal rawget rawset select setfenv setmetatable tonumber tostring type unpack xpcall
string table math coroutine bit debug os strsplit strjoin strconcat strtrim strrev strlen strlower strupper strsub strfind strmatch strbyte strchar strrep gsub format tinsert tremove tContains wipe sort getn foreach foreachi
abs ceil floor max min mod fmod sqrt random exp log log10 frexp ldexp pow sin cos tan asin acos atan atan2 deg rad PI date time difftime newproxy securecall issecurevariable hooksecurefunc forceinsecure scrub issecure geterrorhandler seterrorhandler debugstack debugprofilestop strcmputf8i'''.split())
for t in ('string', 'table', 'math', 'coroutine', 'bit', 'os', 'debug'):
    for fn in '''byte char find format gmatch gfind gsub len lower match rep reverse sub upper join split trim concat insert remove sort getn setn maxn wipe foreach foreachi
abs ceil floor fmod frexp ldexp log log10 max min mod modf pow rad random randomseed sin sinh sqrt tan tanh cos cosh deg exp huge pi asin acos atan atan2
create resume running status wrap yield band bor bxor bnot lshift rshift arshift mod tobit tohex date time clock difftime getenv traceback getinfo'''.split():
        builtins.add(t + '.' + fn)

# names defined by Blizzard's own Lua and XML
def walk(root, exts):
    for d, _, fs in os.walk(root):
        for f in fs:
            if f.endswith(exts): yield os.path.join(d, f)

blz_member = set()
roots = [os.path.join(uisrc, d) for d in os.listdir(uisrc) if d.startswith('Interface') and d != 'Interface_TBC']
for r in roots:
    for p in walk(r, ('.lua',)):
        s = scan(p)
        if not s: continue
        client |= s[2]
        for (b, k) in s[3]: client.add(b + '.' + k)
    for p in walk(r, ('.xml',)):
        try:
            tree = ET.parse(p)
        except Exception:
            # fall back to a regex for name= attributes without $parent
            for n in re.findall(r'\bname="([A-Za-z_]\w*)"', open(p, errors='replace').read()):
                client.add(n); templates.add(n)
            continue
        def rec(el, parent):
            name = el.get('name')
            full = None
            if name:
                full = name.replace('$parent', parent or '').replace('$Parent', parent or '')
                if el.get('virtual') == 'true': templates.add(full)
                else: client.add(full)
            pk = el.get('parentKey')
            for c in el:
                rec(c, full if full is not None else parent)
        rec(tree.getroot(), None)

# ---------------------------------------------------------------- pfUI names
pf_defined, pf_members = set(), set()
pf_scans = {}
def loaded_files(addon):
    """the .lua files the addon's TOC loads, through its XML includes"""
    toc = [f for f in os.listdir(addon) if f.endswith('.toc')][0]
    out, seen = [], set()
    def visit(path):
        path = os.path.normpath(path)
        if path in seen or not os.path.exists(path): return
        seen.add(path)
        if path.endswith('.lua'): out.append(path); return
        txt = open(path, errors='replace').read()
        for m in re.finditer(r'<(?:Include|Script)\s+file="([^"]+)"', txt):
            visit(os.path.join(os.path.dirname(path), m.group(1).replace('\\', '/')))
    for line in open(os.path.join(addon, toc), errors='replace'):
        line = line.strip()
        if line and not line.startswith('#'):
            visit(os.path.join(addon, line.replace('\\', '/')))
    return out
LOADED = set(loaded_files(addon))
for p in walk(addon, ('.lua',)):
    if os.path.normpath(p) not in LOADED: continue
    s = scan(p)
    rel = os.path.relpath(p, addon)
    if s is None:
        print('SYNTAX ERROR', rel); continue
    pf_scans[rel] = s
    pf_defined |= s[2]
    for (b, k) in s[3]:
        pf_members.add(b + '.' + k)
# pfUI.api.X / pfUI.env.X / envExtras.X / protectedEnv.X become plain names in pfUI's environment
for m in list(pf_members):
    for pre in ('pfUI.api.', 'pfUI.env.'):
        if m.startswith(pre): pf_defined.add(m[len(pre):])
src_all = ''
for p in walk(addon, ('.lua',)):
    src_all += open(p, errors='replace').read() + '\n'
for m in re.finditer(r'(?:envExtras|protectedEnv|pfUI\.env|pfUI\.api|api)\s*(?:\.\s*(\w+)|\[\s*"(\w+)"\s*\])\s*=', src_all):
    pf_defined.add(m.group(1) or m.group(2))
for m in re.finditer(r'function\s+(?:pfUI\.api|pfUI\.env|compat\.envExtras)[.:](\w+)', src_all):
    pf_defined.add(m.group(1))
# members created in compat on client namespaces: `X.Y = ` / `function X.Y(` / local alias `local c = X`
for m in re.finditer(r'\b(C_\w+|Enum(?:\.\w+)?|\w+Util|\w+Mixin)\s*\.\s*(\w+)\s*=', src_all):
    pf_members.add(m.group(1) + '.' + m.group(2))
for m in re.finditer(r'function\s+(C_\w+|\w+Util|\w+Mixin)[.:](\w+)', src_all):
    pf_members.add(m.group(1) + '.' + m.group(2))
# tables built as `NS = NS or {}` followed by `NS.f = ` via a local alias are listed by apicheck_extra.txt
extra = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'apicheck_known.txt')
known_extra = set()
if os.path.exists(extra):
    for l in open(extra):
        l = l.split('#')[0].strip()
        if l: known_extra.add(l)
# names created through _G[...] / rawset(_G, ...) in compat
for m in re.finditer(r'(?:_G|G|genv|env)\s*\[\s*"(\w+)"\s*\]\s*=', src_all):
    pf_defined.add(m.group(1))
for m in re.finditer(r'(?:Define|Backfill|define|backfill|fill|set|Set)\w*\(\s*"([\w.]+)"', src_all):
    pf_defined.add(m.group(1)); pf_members.add(m.group(1))

# names the mock client really has after loading pfUI (test/client/boot.lua with DUMP_NAMES):
# the client's API, Blizzard's Lua, compat's backfills and pfUI's environment
dump = os.environ.get('NAMES')
runtime = set()
if dump and os.path.exists(dump):
    runtime = set(l.strip() for l in open(dump) if l.strip())
defined = client | builtins | pf_defined | pf_members | known_extra | runtime

# ---------------------------------------------------------------- report
missing = defaultdict(list)
missing_member = defaultdict(list)
skip_prefix = ('pfUI', 'SLASH_', 'BINDING_')
for rel, (reads, members, sets, setm) in sorted(pf_scans.items()):
    if rel.startswith(('compat/', 'env/')):
        continue  # compat feature-detects on purpose; env only defines tables
    for name, lines in reads.items():
        if name in defined or name.startswith(skip_prefix): continue
        missing[name].append('%s:%d' % (rel, lines[0]))
    for (b, k), lines in members.items():
        full = b + '.' + k
        if full in defined: continue
        root = b.split('.')[0]
        if root.startswith('pfUI') or root in ('C', 'T', 'L', '_G', 'string', 'table', 'math', 'this', 'pfUI_config'): continue
        # only namespaces the client owns: C_*, Enum, *Util, *Mixin, and client tables
        if not (root.startswith('C_') or root == 'Enum' or root.endswith(('Util', 'Mixin')) or (root in client and root[0].isupper() and not root.endswith(('Frame', 'Button')))):
            continue
        missing_member[full].append('%s:%d' % (rel, lines[0]))

print('== globals read by pfUI that 1.14.2 and pfUI do not define (%d)' % len(missing))
for n in sorted(missing):
    print('  %-45s %s' % (n, ' '.join(missing[n][:4]) + (' +%d' % (len(missing[n]) - 4) if len(missing[n]) > 4 else '')))
print('== namespace members read by pfUI that are missing (%d)' % len(missing_member))
for n in sorted(missing_member):
    print('  %-45s %s' % (n, ' '.join(missing_member[n][:4])))

# events and templates from string literals (a CreateFrame's arguments end at its closing bracket:
# a comment after it is not one)
ev_bad, tpl_bad = defaultdict(list), defaultdict(list)
custom_events = set()
for p in walk(addon, ('.lua',)):
    rel = os.path.relpath(p, addon)
    if rel.startswith('env/'): continue
    for i, l in enumerate(open(p, errors='replace'), 1):
        for e in re.findall(r'(?:RegisterEvent|RegisterUnitEvent|RegisterFrameEventAndCallback|UnregisterEvent|IsEventValid)\s*\(\s*"([A-Z0-9_]+)"', l):
            if e not in events: ev_bad[e].append('%s:%d' % (rel, i))
        for e in re.findall(r'^\s*"([A-Z][A-Z0-9_]{5,})",?\s*$', l):
            pass
        for t in re.findall(r'CreateFrame\s*\(\s*"\w+"\s*,(?:[^,()]|\([^()]*\))*,(?:[^,()]|\([^()]*\))*,\s*"([^"]+)"', l):
            for tt in t.split(','):
                tt = tt.strip()
                if tt and tt not in templates: tpl_bad[tt].append('%s:%d' % (rel, i))
# pfUI's own XML templates
pf_tpl = set()
for p in walk(addon, ('.xml',)):
    pf_tpl |= set(re.findall(r'name="([^"$]+)"[^>]*virtual="true"', open(p, errors='replace').read()))
    pf_tpl |= set(re.findall(r'virtual="true"[^>]*name="([^"$]+)"', open(p, errors='replace').read()))
# legacy names compat/events114.lua maps onto a 1.14 event (the handler still sees the legacy name)
aliases = {}
ev_src = os.path.join(addon, 'compat', 'events114.lua')
if os.path.exists(ev_src):
    block = re.search(r'local ALIAS = \{(.*?)\n\}', open(ev_src).read(), re.S)
    if block:
        for k, v in re.findall(r'(\w+)\s*=\s*"(\w+)"', block.group(1)):
            aliases[k] = v
mapped = {e: v for e, v in ev_bad.items() if e in aliases}
print('== events registered by pfUI that 1.14.2 does not have (%d, %d of them mapped by compat)' % (len(ev_bad), len(mapped)))
for e in sorted(ev_bad):
    note = ('-> ' + aliases[e]) if e in aliases else ''
    print('  %-34s %-24s %s' % (e, note, ' '.join(ev_bad[e][:3])))
print('== templates pfUI inherits that 1.14.2 does not have (%d)' % len([t for t in tpl_bad if t not in pf_tpl]))
for t in sorted(tpl_bad):
    if t in pf_tpl: continue
    print('  %-45s %s' % (t, ' '.join(tpl_bad[t][:4])))
