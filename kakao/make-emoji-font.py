#!/usr/bin/env python3
"""나눔고딕에 Symbola 이모지 글리프를 합친 글꼴을 만든다 (Wine 카카오톡용).

Wine GDI는 U+10000 이상 문자(😊 등)를 대체 글꼴(font link)로 넘기지 못한다.
대신 선택된 글꼴 자체에 글리프가 있으면 정상으로 그리므로, 본문 글꼴에 직접 넣는다.

사용법: make-emoji-font.py <base.ttf> <symbola.ttf> <out.ttf>
"""
import sys
from fontTools.ttLib import TTFont, newTable
from fontTools.ttLib.scaleUpem import scale_upem
from fontTools.ttLib.tables._c_m_a_p import CmapSubtable
from fontTools.ttLib.tables import ttProgram

base_path, sym_path, out_path = sys.argv[1:4]
base = TTFont(base_path)
sym = TTFont(sym_path)

upem = base['head'].unitsPerEm
if sym['head'].unitsPerEm != upem:
    scale_upem(sym, upem)

base_cmap = base.getBestCmap()
sym_cmap = sym.getBestCmap()
# 본문 글꼴에 없는 문자만 가져온다 (한글·영문 모양은 그대로 유지)
wanted = {cp: g for cp, g in sym_cmap.items() if cp not in base_cmap}

bglyf, bhmtx = base['glyf'], base['hmtx']
sglyf, shmtx = sym['glyf'], sym['hmtx']
order = base.getGlyphOrder()
existing = set(order)
renamed = {}

def copy_glyph(name):
    if name in renamed:
        return renamed[name]
    new = 'sym.' + name
    while new in existing:
        new += '_'
    renamed[name] = new
    g = sglyf[name]
    if g.isComposite():
        for comp in g.components:
            comp.glyphName = copy_glyph(comp.glyphName)
    # Symbola 힌팅 명령은 Symbola의 fpgm을 전제하므로 제거
    if hasattr(g, 'program'):
        g.program = ttProgram.Program()
        g.program.fromBytecode(b'')
    bglyf.glyphs[new] = g
    bhmtx.metrics[new] = shmtx.metrics[name]
    order.append(new)
    existing.add(new)
    return new

mapping = dict(base_cmap)
for cp, g in wanted.items():
    mapping[cp] = copy_glyph(g)
bglyf.glyphOrder = order
base.setGlyphOrder(order)

# U+10000 이상을 담으려면 format 12 서브테이블이 필요
cmap = base['cmap']
bmp = {cp: g for cp, g in mapping.items() if cp <= 0xFFFF}
for t in cmap.tables:
    if t.isUnicode() and t.format in (4, 6):
        t.cmap = dict(bmp)
cmap.tables = [t for t in cmap.tables if not (t.platformID == 3 and t.platEncID == 10)]
t12 = CmapSubtable.newSubtable(12)
t12.platformID, t12.platEncID, t12.language = 3, 10, 0
t12.cmap = dict(mapping)
cmap.tables.append(t12)

# 글리프 수에 묶인 보조 테이블은 버린다
for tag in ('hdmx', 'LTSH', 'VDMX', 'EBDT', 'EBLC', 'EBSC', 'GPOS', 'GSUB', 'kern'):
    if tag in base:
        del base[tag]
if base['post'].formatType == 2.0:
    base['post'].extraNames = []
    base['post'].mapping = {}

# 시스템 나눔고딕보다 새 버전으로 표시해 Wine이 이쪽을 고르게 한다
base['head'].fontRevision = base['head'].fontRevision + 100
for rec in base['name'].names:
    if rec.nameID == 5:
        rec.string = 'Version %.3f emoji' % base['head'].fontRevision

base.save(out_path)
print(f'{out_path}: +{len(wanted)} chars, {len(order)} glyphs')
