#!/usr/bin/env python3
"""Symbola를 'Segoe UI Emoji' / 'Segoe UI Symbol' 이름으로 복사한다.

Windows 앱은 이 이름으로 이모지 글꼴을 찾는데, GDI+는 Wine의 글꼴 대체(Replacements)를
무시하고 실제로 설치된 이름만 찾으므로 이름을 바꾼 사본이 필요하다.

사용법: make-segoe-emoji.py <symbola.ttf> <out-dir>
"""
import sys
from fontTools.ttLib import TTFont

src, out_dir = sys.argv[1:3]
for fam, ps, fn in [('Segoe UI Emoji', 'SegoeUIEmoji', 'seguiemj.ttf'),
                    ('Segoe UI Symbol', 'SegoeUISymbol', 'seguisym.ttf')]:
    f = TTFont(src)
    n = f['name']
    for rec in list(n.names):
        if rec.nameID in (1, 4, 16, 18, 21):
            n.removeNames(nameID=rec.nameID)
    for pid, eid, lid in [(3, 1, 0x409), (1, 0, 0)]:
        n.setName(fam, 1, pid, eid, lid)
        n.setName('Regular', 2, pid, eid, lid)
        n.setName(fam, 4, pid, eid, lid)
        n.setName(ps, 6, pid, eid, lid)
    f.save(f'{out_dir}/{fn}')
    print(f'{out_dir}/{fn}')
