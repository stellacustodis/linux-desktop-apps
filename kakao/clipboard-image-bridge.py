#!/usr/bin/python3
"""클립보드 이미지를 Wine 앱이 붙여넣을 수 있게 BMP 형식도 함께 제공한다.

GNOME 스크린샷·브라우저 등은 이미지를 image/png로만 복사한다. Wine은 image/png를
'PNG'라는 사설 형식으로만 들여오고 표준 비트맵(CF_DIB)은 만들지 않아서, 카카오톡처럼
CF_DIB를 찾는 Windows 앱에서는 붙여넣기가 되지 않는다. Wine은 image/bmp는 CF_DIB로
변환하므로, 이미지가 복사될 때마다 같은 이미지를 BMP를 포함한 모든 형식으로 다시 올린다.

Wine이 보는 X 클립보드를 감시해야 하므로 GDK X11 백엔드로 실행한다.
"""
import os
os.environ['GDK_BACKEND'] = 'x11'

import gi
gi.require_version('Gtk', '3.0')
gi.require_version('Gdk', '3.0')
from gi.repository import Gtk, Gdk

BMP = Gdk.Atom.intern('image/bmp', False)

clipboard = Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD)


def on_image(cb, pixbuf):
    if pixbuf is not None:
        # set_image는 PNG·BMP·JPEG 등 GdkPixbuf가 쓸 수 있는 형식을 모두 제공한다
        cb.set_image(pixbuf)


def on_targets(cb, atoms, n_atoms):
    if not atoms or BMP in atoms:
        return  # 이미지가 아니거나 이미 BMP가 있음 (우리가 올린 것 포함)
    if Gtk.targets_include_image(atoms, True):
        cb.request_image(on_image)


def on_owner_change(cb, event):
    cb.request_targets(on_targets)


clipboard.connect('owner-change', on_owner_change)
Gtk.main()
