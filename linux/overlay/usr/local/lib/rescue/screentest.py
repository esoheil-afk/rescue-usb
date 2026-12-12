#!/usr/bin/env python3
"""Monitor and keyboard test, like Monitor Test and AquaKeyTest.

  screentest.py screen     full-screen colours for dead or stuck pixels, backlight bleed and
                           gradients; any key or click goes to the next one, Esc quits
  screentest.py keyboard   press every key: each one lights up on a keyboard drawing; Esc twice quits
"""
import sys

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, Gtk  # noqa: E402

SCREENS = [
    ("solid", (0, 0, 0), "Black: look for bright (stuck) pixels and light bleeding at the edges"),
    ("solid", (1, 1, 1), "White: look for dark (dead) pixels and uneven brightness"),
    ("solid", (1, 0, 0), "Red"),
    ("solid", (0, 1, 0), "Green"),
    ("solid", (0, 0, 1), "Blue"),
    ("solid", (0.5, 0.5, 0.5), "Grey: look for blotches and tinted areas"),
    ("gradient", None, "Gradient: should be smooth, without bands"),
    ("grid", None, "Grid: lines should be straight and sharp to the edges"),
]

ROWS = [
    "Escape F1 F2 F3 F4 F5 F6 F7 F8 F9 F10 F11 F12 Print Scroll_Lock Pause",
    "grave 1 2 3 4 5 6 7 8 9 0 minus equal BackSpace Insert Home Prior",
    "Tab q w e r t y u i o p bracketleft bracketright backslash Delete End Next",
    "Caps_Lock a s d f g h j k l semicolon apostrophe Return",
    "Shift_L z x c v b n m comma period slash Shift_R Up",
    "Control_L Super_L Alt_L space Alt_R Menu Control_R Left Down Right",
]
LABELS = {"grave": "`", "minus": "-", "equal": "=", "BackSpace": "Bksp", "bracketleft": "[",
          "bracketright": "]", "backslash": "\\", "semicolon": ";", "apostrophe": "'", "comma": ",",
          "period": ".", "slash": "/", "Prior": "PgUp", "Next": "PgDn", "Caps_Lock": "Caps",
          "Shift_L": "Shift", "Shift_R": "Shift", "Control_L": "Ctrl", "Control_R": "Ctrl",
          "Super_L": "Win", "Alt_L": "Alt", "Alt_R": "AltGr", "space": "Space", "Scroll_Lock": "ScrLk",
          "Escape": "Esc", "Return": "Enter", "Print": "PrtSc", "Insert": "Ins", "Delete": "Del"}


class Screen(Gtk.Window):
    def __init__(self):
        super().__init__(title="Monitor test")
        self.i = 0
        self.area = Gtk.DrawingArea()
        self.area.connect("draw", self.draw)
        self.add(self.area)
        self.connect("key-press-event", self.key)
        self.connect("button-press-event", lambda *_: self.next())
        self.add_events(Gdk.EventMask.BUTTON_PRESS_MASK)
        # Size to the whole monitor as well, in case the window manager ignores fullscreen.
        geo = Gdk.Display.get_default().get_monitor(0).get_geometry()
        self.set_decorated(False)
        self.set_default_size(geo.width, geo.height)
        self.move(geo.x, geo.y)
        self.fullscreen()

    def key(self, _w, ev):
        if ev.keyval == Gdk.KEY_Escape:
            Gtk.main_quit()
        else:
            self.next()

    def next(self):
        self.i += 1
        if self.i >= len(SCREENS):
            Gtk.main_quit()
        self.area.queue_draw()

    def draw(self, w, cr):
        kind, rgb, text = SCREENS[self.i]
        wd, ht = w.get_allocated_width(), w.get_allocated_height()
        if kind == "solid":
            cr.set_source_rgb(*rgb)
            cr.paint()
        elif kind == "gradient":
            for x in range(wd):
                v = x / max(wd - 1, 1)
                cr.set_source_rgb(v, v, v)
                cr.rectangle(x, 0, 1, ht / 2)
                cr.fill()
                cr.set_source_rgb(v, v * 0.6, 1 - v)
                cr.rectangle(x, ht / 2, 1, ht / 2)
                cr.fill()
        else:
            cr.set_source_rgb(0, 0, 0)
            cr.paint()
            cr.set_source_rgb(1, 1, 1)
            cr.set_line_width(1)
            for x in range(0, wd, 40):
                cr.move_to(x + 0.5, 0)
                cr.line_to(x + 0.5, ht)
            for y in range(0, ht, 40):
                cr.move_to(0, y + 0.5)
                cr.line_to(wd, y + 0.5)
            cr.stroke()
        # caption for 3 s of each screen would hide pixels; show it small in a corner
        cr.set_source_rgb(0.5, 0.5, 0.5)
        cr.select_font_face("Sans")
        cr.set_font_size(14)
        cr.move_to(12, ht - 14)
        cr.show_text(f"{self.i + 1}/{len(SCREENS)}  {text}   (any key: next, Esc: quit)")


class Keys(Gtk.Window):
    def __init__(self):
        super().__init__(title="Keyboard test: press every key (Esc twice to quit)")
        self.set_default_size(1100, 420)
        self.pressed = set()
        self.esc = 0
        self.last = Gtk.Label(label="Press keys...")
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6, margin=12)
        self.buttons = {}
        for row in ROWS:
            hb = Gtk.Box(spacing=4)
            for k in row.split():
                b = Gtk.Label(label=LABELS.get(k, k.upper() if len(k) == 1 else k))
                b.set_size_request(70 if len(LABELS.get(k, k)) > 3 else 46, 40)
                frame = Gtk.EventBox()
                frame.add(b)
                frame.get_style_context().add_class("key")
                hb.pack_start(frame, k == "space", True, 0)
                self.buttons[k] = frame
            box.pack_start(hb, False, False, 0)
        box.pack_start(self.last, False, False, 8)
        self.add(box)
        css = Gtk.CssProvider()
        css.load_from_data(b".key{background:#333;color:#ddd;border-radius:4px}"
                           b".hit{background:#1e8e5a;color:#fff}")
        Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), css,
                                                 Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
        self.connect("key-press-event", self.key)
        self.connect("destroy", Gtk.main_quit)

    def key(self, _w, ev):
        name = Gdk.keyval_name(Gdk.keyval_to_lower(ev.keyval)) or str(ev.keyval)
        self.esc = self.esc + 1 if name == "Escape" else 0
        if self.esc >= 2:
            Gtk.main_quit()
        self.pressed.add(name)
        if name in self.buttons:
            self.buttons[name].get_style_context().add_class("hit")
        total = len(self.buttons)
        done = len(self.pressed & set(self.buttons))
        self.last.set_text(f"Last key: {name} (code {ev.hardware_keycode})    {done} of {total} keys on the drawing tested")
        return True


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "screen"
    win = Screen() if mode == "screen" else Keys()
    win.show_all()
    Gtk.main()


if __name__ == "__main__":
    main()
