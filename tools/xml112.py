#!/usr/bin/env python3
"""Make a 1.12 addon's XML frames run on the 1.14 client (used for DPSMate).

  * Script bodies (<OnClick>...</OnClick>) of 1.12 read the globals this / event / arg1..arg9; 1.14
    passes self and named parameters instead. Each body is run through pfUI's pfScript wrapper
    (pfUI_Compat114.WrapScript), which sets those globals while it runs.
  * <Backdrop> elements are gone on 1.14 (backdrops come from BackdropTemplate). Each one becomes a
    SetBackdrop call at the start of its frame's OnLoad (pfUI's compatibility layer gives every frame
    SetBackdrop). A frame that inherits a template with a backdrop and has an OnLoad of its own (which
    replaces the template's) gets the template's backdrop call too.

  * An EditBox's bytes (its text limit) moves from its FontString to the EditBox, where 1.14 reads it.

usage: xml112.py file.xml...   (rewrites the files; idempotent)"""
import re, sys
import xml.etree.ElementTree as ET

NS = 'http://www.blizzard.com/wow/ui/'
XSI = 'http://www.w3.org/2001/XMLSchema-instance'
ET.register_namespace('', NS)
ET.register_namespace('xsi', XSI)
Q = lambda tag: '{%s}%s' % (NS, tag)
MARK = 'pfUI_Compat114.WrapScript('

# the named parameters 1.14 gives each script handler (beyond self)
PARAMS = {
    'OnClick': 'button, down', 'PreClick': 'button, down', 'PostClick': 'button, down',
    'OnUpdate': 'elapsed', 'OnEvent': 'event, ...',
    'OnMouseDown': 'button', 'OnMouseUp': 'button', 'OnMouseWheel': 'delta',
    'OnValueChanged': 'value, userInput', 'OnDragStart': 'button', 'OnDragStop': '',
    'OnTextChanged': 'userInput', 'OnChar': 'text', 'OnKeyDown': 'key', 'OnKeyUp': 'key',
    'OnHyperlinkClick': 'link, text, button', 'OnHyperlinkEnter': 'link, text',
    'OnHyperlinkLeave': '', 'OnEnter': 'motion', 'OnLeave': 'motion',
    'OnSizeChanged': 'width, height', 'OnVerticalScroll': 'offset', 'OnHorizontalScroll': 'offset',
    'OnScrollRangeChanged': 'xrange, yrange', 'OnShow': '', 'OnHide': '', 'OnLoad': '',
    'OnEnterPressed': '', 'OnEscapePressed': '', 'OnTabPressed': '', 'OnSpacePressed': '',
    'OnEditFocusGained': '', 'OnEditFocusLost': '', 'OnReceiveDrag': '', 'OnColorSelect': 'r, g, b',
}
CASE = {k.lower(): k for k in PARAMS}

def num(e, attr, default=0):
    v = e.get(attr) if e is not None else None
    return v if v is not None else default

def backdrop_lua(bd):
    """Lua that applies a <Backdrop> element to self"""
    parts = []
    if bd.get('bgFile'): parts.append('bgFile = [[%s]]' % bd.get('bgFile'))
    if bd.get('edgeFile'): parts.append('edgeFile = [[%s]]' % bd.get('edgeFile'))
    parts.append('tile = %s' % ('true' if bd.get('tile') == 'true' else 'false'))
    ts = bd.find(Q('TileSize'))
    es = bd.find(Q('EdgeSize'))
    def size(el):
        if el is None: return None
        v = el.find(Q('AbsValue'))
        if v is not None: return v.get('val')
        return el.get('val') or (el.text or '').strip() or None
    if size(ts): parts.append('tileSize = %s' % size(ts))
    if size(es): parts.append('edgeSize = %s' % size(es))
    ins = bd.find(Q('BackgroundInsets'))
    if ins is not None:
        a = ins.find(Q('AbsInset'))
        src = a if a is not None else ins
        parts.append('insets = { left = %s, right = %s, top = %s, bottom = %s }' % tuple(
            num(src, k) for k in ('left', 'right', 'top', 'bottom')))
    lua = ['self:SetBackdrop({ %s })' % ', '.join(parts)]
    for tag, fn in (('Color', 'SetBackdropColor'), ('BorderColor', 'SetBackdropBorderColor')):
        c = bd.find(Q(tag))
        if c is not None:
            lua.append('self:%s(%s, %s, %s, %s)' % (fn, num(c, 'r', 1), num(c, 'g', 1), num(c, 'b', 1), num(c, 'a', 1)))
    return '; '.join(lua)

def wrap(name, body):
    params = PARAMS.get(name, '...')
    args = 'self' + (', ' + params if params else '')
    fnparams = args
    return '\n%s"%s", function() %s\nend)(%s)\n' % (MARK, name, body.strip('\n'), args)

def scripts_of(el):
    s = el.find(Q('Scripts'))
    return s

def process(path, templates):
    tree = ET.parse(path)
    root = tree.getroot()
    changed = False

    # templates' backdrops (virtual frames), by name, for frames that inherit them
    for el in root.iter():
        bd = el.find(Q('Backdrop'))
        if el.get('virtual') == 'true' and el.get('name') and bd is not None:
            templates[el.get('name')] = backdrop_lua(bd)

    for el in list(root.iter()):
        bd = el.find(Q('Backdrop'))
        code = None
        if bd is not None:
            code = backdrop_lua(bd)
            el.remove(bd)
            changed = True
        sc = scripts_of(el)
        # the backdrop of an inherited template, when this frame's own OnLoad replaces the template's
        inherited = None
        if code is None and el.get('inherits') and sc is not None and sc.find(Q('OnLoad')) is not None:
            for t in [x.strip() for x in el.get('inherits').split(',')]:
                if t in templates:
                    inherited = templates[t]
        code = code or inherited
        if code:
            if sc is None:
                sc = ET.SubElement(el, Q('Scripts'))
            onload = sc.find(Q('OnLoad'))
            if onload is None:
                onload = ET.SubElement(sc, Q('OnLoad'))
                onload.text = ''
                # (a new OnLoad must not replace the one the frame inherits)
                onload.set('inherit', 'prepend')
            if 'SetBackdrop' not in (onload.text or ''):
                onload.text = '\n' + code + '\n' + (onload.text or '')
            changed = True

    # an edit box's byte limit: 1.12 read it from its FontString, 1.14 from the EditBox ("Set bytes
    # attribute on EditBox element instead of child FontString")
    for eb in root.iter(Q('EditBox')):
        fs = eb.find(Q('FontString'))
        if fs is not None and fs.get('bytes') is not None:
            if eb.get('bytes') is None: eb.set('bytes', fs.get('bytes'))
            del fs.attrib['bytes']
            changed = True

    # script bodies through pfScript
    for sc in root.iter(Q('Scripts')):
        for h in list(sc):
            tag = h.tag.split('}')[-1]
            if tag.lower() in CASE and tag != CASE[tag.lower()]:
                h.tag = Q(CASE[tag.lower()]); tag = CASE[tag.lower()]; changed = True
            body = h.text or ''
            if not body.strip() or MARK in body or h.get('function') or h.get('method'):
                continue
            # the backdrop line stays outside the wrapper (it uses self only)
            lines = body.split('\n')
            head = []
            while lines and (not lines[0].strip() or lines[0].lstrip().startswith('self:SetBackdrop')):
                head.append(lines.pop(0))
            rest = '\n'.join(lines)
            if not rest.strip():
                continue
            h.text = '\n'.join(head) + wrap(tag, rest)
            changed = True

    if changed:
        tree.write(path, encoding='utf-8', xml_declaration=False)
    return changed

if __name__ == '__main__':
    templates = {}
    files = sys.argv[1:]
    # templates first (two passes: a template may be used in another file)
    for f in files:
        for el in ET.parse(f).getroot().iter():
            bd = el.find(Q('Backdrop'))
            if el.get('virtual') == 'true' and el.get('name') and bd is not None:
                templates[el.get('name')] = backdrop_lua(bd)
    n = sum(1 for f in files if process(f, templates))
    print('%d file(s) rewritten, %d backdrop template(s)' % (n, len(templates)))
