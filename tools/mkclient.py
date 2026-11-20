#!/usr/bin/env python3
"""Turn a wow-ui-source checkout into Lua data for the offline mock client (test/client).

usage: mkclient.py <wow-ui-source checkout> <out.lua>

Follows the Vanilla load order (Interface/FrameXML/FrameXML_Vanilla.toc, then every Blizzard_*
addon's _Vanilla.toc or plain .toc) through <Include>/<Script> and writes, per load unit, the Lua
files to run and the XML element trees to instantiate (frames, regions, templates)."""
import os, re, sys, xml.etree.ElementTree as ET

src, out = sys.argv[1], sys.argv[2]
addon_toc = sys.argv[3] if len(sys.argv) > 3 else None
REGION_TAGS = {'Texture', 'FontString', 'Line', 'MaskTexture'}
SPECIAL = {  # child elements that become a region with a setter on the parent
    'NormalTexture', 'PushedTexture', 'HighlightTexture', 'DisabledTexture', 'CheckedTexture',
    'DisabledCheckedTexture', 'ThumbTexture', 'BarTexture', 'ButtonText', 'ColorWheelTexture',
    'ColorWheelThumbTexture', 'ColorValueTexture', 'ColorValueThumbTexture', 'FontString',
    'HeaderText', 'ActionBarTexture'}
SKIP = {'Anchors', 'Size', 'Color', 'TexCoords', 'Gradient', 'Shadow', 'Offset', 'Backdrop',
        'HitRectInsets', 'ResizeBounds', 'TextInsets', 'FontHeight', 'Animations', 'Attributes',
        'PushedTextOffset', 'NormalFont', 'HighlightFont', 'DisabledFont', 'NormalColor',
        'HighlightColor', 'DisabledColor', 'BarColor', 'Rect', 'MaxResize', 'MinResize',
        'TitleRegion', 'MaskedTextures', 'ViewInsets', 'Inset', 'Margins', 'EdgeSize', 'TileSize',
        'BackgroundInsets', 'AbsInset', 'AbsValue', 'RelValue'}

def strip_ns(tag):
    return tag.split('}')[-1]

def lua_str(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n').replace('\r', '') + '"'

def parse_size(el):
    for c in el:
        if strip_ns(c.tag) == 'Size':
            x, y = c.get('x'), c.get('y')
            for d in c:
                if strip_ns(d.tag) == 'AbsDimension':
                    x, y = d.get('x', x), d.get('y', y)
            try:
                return float(x) if x is not None else None, float(y) if y is not None else None
            except ValueError:
                return None, None
    return None, None

def parse_anchors(el):
    # <Anchors><Anchor point relativeTo relativeKey relativePoint x y>[<Offset>...]</Anchor></Anchors>
    out = []
    for c in el:
        if strip_ns(c.tag) != 'Anchors': continue
        for a in c:
            if strip_ns(a.tag) != 'Anchor': continue
            x, y = a.get('x'), a.get('y')
            for o in a:
                if strip_ns(o.tag) == 'Offset':
                    x, y = o.get('x', x), o.get('y', y)
                    for d in o:
                        if strip_ns(d.tag) == 'AbsDimension':
                            x, y = d.get('x', x), d.get('y', y)
            try:
                x = float(x) if x is not None else 0.0
                y = float(y) if y is not None else 0.0
            except ValueError:
                x, y = 0.0, 0.0
            pt = a.get('point', 'CENTER')
            out.append((pt, a.get('relativeTo') or '', a.get('relativeKey') or '', a.get('relativePoint') or pt, x, y))
    return out

def node(el, layer=None, special=None):
    tag = strip_ns(el.tag)
    n = {'t': tag}
    for a, k in (('name', 'n'), ('parentKey', 'pk'), ('parentArray', 'pa'), ('inherits', 'inh'),
                 ('mixin', 'mix'), ('secureMixin', 'smix'), ('text', 'text'), ('id', 'id'),
                 ('file', 'file'), ('atlas', 'atlas'), ('parent', 'par')):
        if el.get(a) is not None: n[k] = el.get(a)
    if el.get('virtual') == 'true': n['v'] = True
    if el.get('intrinsic') == 'true': n['intr'] = True
    if el.get('hidden') == 'true': n['hid'] = True
    if el.get('protected') == 'true': n['prot'] = True
    if layer: n['lay'] = layer
    if special: n['sp'] = special
    w, h = parse_size(el)
    if w is not None: n['w'] = w
    if h is not None: n['h'] = h
    if el.get('setAllPoints') == 'true': n['sap'] = True
    if el.get('clipChildren') == 'true': n['clip'] = True
    an = parse_anchors(el)
    if an: n['an'] = an
    ch, kv, sc, attrs = [], [], [], []
    for c in el:
        ct = strip_ns(c.tag)
        if ct == 'Layers':
            for layerEl in c:
                lv = layerEl.get('level', 'ARTWORK')
                for r in layerEl:
                    if strip_ns(r.tag) in REGION_TAGS:
                        ch.append(node(r, layer=lv))
        elif ct == 'Frames':
            for f in c:
                if isinstance(f.tag, str): ch.append(node(f))
        elif ct == 'ScrollChild':
            for f in c:
                if isinstance(f.tag, str):
                    sn = node(f); sn['scrollchild'] = True; ch.append(sn)
        elif ct == 'KeyValues':
            for k in c:
                if strip_ns(k.tag) == 'KeyValue':
                    kv.append((k.get('key'), k.get('value'), k.get('type', 'string')))
        elif ct == 'Attributes':
            for k in c:
                if strip_ns(k.tag) == 'Attribute':
                    attrs.append((k.get('name'), k.get('value'), k.get('type', 'string')))
        elif ct == 'Scripts':
            for s in c:
                st = strip_ns(s.tag)
                if not isinstance(s.tag, str): continue
                sc.append((st, s.get('method'), s.get('function'), (s.text or '').strip(), s.get('inherit'), s.get('intrinsicOrder')))
        elif ct in SPECIAL and ct not in REGION_TAGS or ct in ('ButtonText', 'NormalTexture'):
            ch.append(node(c, layer='ARTWORK', special=ct))
        elif ct in SPECIAL:
            ch.append(node(c, layer='ARTWORK', special=ct))
        elif ct in SKIP:
            pass
        elif isinstance(c.tag, str) and ct[0].isupper() and len(list(c)) >= 0 and ct not in SKIP:
            # unknown structural child (e.g. a widget declared directly) -> keep for inspection
            pass
    if ch: n['ch'] = ch
    if kv: n['kv'] = kv
    if sc: n['sc'] = sc
    if attrs: n['at'] = attrs
    return n

def emit(n, ind=''):
    parts = []
    for k in ('t', 'n', 'pk', 'pa', 'inh', 'mix', 'smix', 'text', 'id', 'lay', 'sp', 'file', 'atlas', 'par'):
        if k in n: parts.append('%s=%s' % (k, lua_str(n[k])))
    if 'an' in n:
        parts.append('an={' + ','.join('{%s,%s,%s,%s,%g,%g}' % (lua_str(a), lua_str(b), lua_str(c), lua_str(d), x, y) for a, b, c, d, x, y in n['an']) + '}')
    for k in ('v', 'intr', 'hid', 'prot', 'scrollchild', 'sap', 'clip'):
        if n.get(k): parts.append('%s=true' % k)
    for k in ('w', 'h'):
        if k in n: parts.append('%s=%g' % (k, n[k]))
    if 'kv' in n:
        parts.append('kv={' + ','.join('{%s,%s,%s}' % (lua_str(a or ''), lua_str(b or ''), lua_str(c or 'string')) for a, b, c in n['kv']) + '}')
    if 'at' in n:
        parts.append('at={' + ','.join('{%s,%s,%s}' % (lua_str(a or ''), lua_str(b or ''), lua_str(c or 'string')) for a, b, c in n['at']) + '}')
    if 'sc' in n:
        parts.append('sc={' + ','.join('{%s,%s,%s,%s,%s,%s}' % (lua_str(a), lua_str(b) if b else 'nil', lua_str(c) if c else 'nil', lua_str(d) if d else 'nil', lua_str(e) if e else 'nil', lua_str(f) if f else 'nil') for a, b, c, d, e, f in n['sc']) + '}')
    if 'ch' in n:
        parts.append('ch={\n' + ''.join(ind + '  ' + emit(c, ind + '  ') + ',\n' for c in n['ch']) + ind + '}')
    return '{' + ','.join(parts) + '}'

def resolve(base_dir, rel):
    p = os.path.normpath(os.path.join(base_dir, rel.replace('\\', '/')))
    if os.path.exists(p): return p
    # case-insensitive fallback
    d, f = os.path.split(p)
    if os.path.isdir(d):
        for x in os.listdir(d):
            if x.lower() == f.lower(): return os.path.join(d, x)
    return None

# the client's load warnings for an addon's own files (addon mode): a file it cannot open, a template
# defined again, an EditBox whose byte limit sits on its FontString. Printed as the client words them;
# test/run_all.sh fails on any.
warnings = []
virtuals = {}

def check_xml(el, path):
    for e in el.iter():
        if not isinstance(e.tag, str): continue
        t = strip_ns(e.tag)
        if e.get('virtual') == 'true' and e.get('name'):
            n = e.get('name')
            if n in virtuals:
                warnings.append('Deferred XML Node object named %s already exists (%s, first in %s)' % (n, path, virtuals[n]))
            else:
                virtuals[n] = path
        if t == 'EditBox':
            for c in e:
                if isinstance(c.tag, str) and strip_ns(c.tag) == 'FontString' and c.get('bytes') is not None:
                    warnings.append('%s: Set bytes attribute on EditBox element instead of child FontString (%s)' % (e.get('name') or '?', path))

def load_file(path, items, seen, wanted=None):
    if path is None:
        if wanted: warnings.append("Couldn't open %s" % wanted)
        return
    if path in seen: return
    seen.add(path)
    if path.endswith('.lua'):
        items.append(('lua', os.path.relpath(path, src)))
        return
    try:
        root = ET.parse(path).getroot()
    except Exception as e:
        sys.stderr.write('XML parse failed %s: %s\n' % (path, e))
        return
    d = os.path.dirname(path)
    for el in root:
        if not isinstance(el.tag, str): continue
        t = strip_ns(el.tag)
        if t == 'Include':
            load_file(resolve(d, el.get('file')), items, seen, os.path.join(d, el.get('file')))
        elif t == 'Script':
            if el.get('file'):
                load_file(resolve(d, el.get('file')), items, seen, os.path.join(d, el.get('file')))
            elif (el.text or '').strip():
                items.append(('inline', el.text))
        else:
            if addon_toc: check_xml(el, os.path.relpath(path, os.path.dirname(os.path.abspath(addon_toc))))
            items.append(('xml', node(el)))

def load_toc(toc):
    d = os.path.dirname(toc)
    items, seen, lod, deps = [], set(), False, ''
    for line in open(toc, encoding='utf-8', errors='replace'):
        line = line.strip()
        if line.startswith('## LoadOnDemand:') and line.split(':')[1].strip() == '1': lod = True
        if line.startswith('## Dependencies:') or line.startswith('## RequiredDep'): deps = line.split(':', 1)[1].strip()
        if not line or line.startswith('#'): continue
        load_file(resolve(d, line), items, seen, os.path.join(d, line))
    return items, lod, deps

units = []
if addon_toc:
    # addon mode: one unit, paths relative to the addon folder
    src = os.path.dirname(os.path.abspath(addon_toc))
    items, lod, deps = load_toc(os.path.abspath(addon_toc))
    units.append((os.path.basename(src), lod, deps, items))
else:
  items, _, _ = load_toc(os.path.join(src, 'Interface/FrameXML/FrameXML_Vanilla.toc'))
if not addon_toc:
  units.append(('FrameXML', False, '', items))
addroot = os.path.join(src, 'Interface/AddOns')
for name in ([] if addon_toc else sorted(os.listdir(addroot))):
    d = os.path.join(addroot, name)
    toc = None
    for cand in (name + '_Vanilla.toc', name + '.toc'):
        if os.path.exists(os.path.join(d, cand)): toc = os.path.join(d, cand); break
    if not toc: continue
    items, lod, deps = load_toc(toc)
    units.append((name, lod, deps, items))

with open(out, 'w', encoding='utf-8') as f:
    f.write('-- generated by tools/mkclient.py from wow-ui-source; do not edit\nreturn {\n')
    for name, lod, deps, items in units:
        f.write('{name=%s,lod=%s,deps=%s,items={\n' % (lua_str(name), 'true' if lod else 'false', lua_str(deps)))
        for kind, val in items:
            if kind == 'lua':
                f.write('{"lua",%s},\n' % lua_str(val))
            elif kind == 'inline':
                f.write('{"inline",%s},\n' % lua_str(val))
            else:
                f.write('{"xml",%s},\n' % emit(val))
        f.write('}},\n')
    f.write('}\n')
print('units', len(units), 'items', sum(len(u[3]) for u in units))

if addon_toc:
    for w in warnings: sys.stderr.write('client warning: %s\n' % w)
