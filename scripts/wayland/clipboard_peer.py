#!/usr/bin/env python3
"""A foreign Wayland clipboard client, for testing WaylandClipboard (E17-S1-T8).

Usage:
  clipboard_peer.py copy TEXT SECONDS   offer TEXT as the clipboard, serve it for SECONDS, then exit
  clipboard_peer.py paste SECONDS       read the clipboard, print it to stdout, exit (empty output when none)

It uses GTK 4 through PyGObject, which GNOME ships. It is a test helper, not part of the app.
"""
import sys

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Gdk", "4.0")
from gi.repository import Gdk, GLib, Gtk  # noqa: E402


def main() -> int:
    if len(sys.argv) < 3:
        print(__doc__, file=sys.stderr)
        return 2
    mode = sys.argv[1]
    Gtk.init()
    display = Gdk.Display.get_default()
    if display is None:
        print("no display", file=sys.stderr)
        return 1
    clipboard = display.get_clipboard()
    loop = GLib.MainLoop()

    if mode == "copy":
        text = sys.argv[2]
        seconds = int(sys.argv[3])
        # Mutter only takes a selection from a focused surface, so present a window first and set the clipboard once
        # it is mapped.
        window = Gtk.Window(title="clipboard peer")
        window.set_default_size(120, 80)
        window.present()

        # Wait until the window is active (the compositor may take a moment), then offer the text.
        waited = {"ticks": 0}

        def offer_when_active() -> bool:
            waited["ticks"] += 1
            if not window.is_active() and waited["ticks"] < 50:
                return True
            provider = Gdk.ContentProvider.new_for_bytes(
                "text/plain;charset=utf-8", GLib.Bytes.new(text.encode("utf-8")))
            clipboard.set_content(provider)
            print(f"offered after {waited['ticks']} ticks; window active={window.is_active()}",
                  file=sys.stderr, flush=True)
            return False

        GLib.timeout_add(100, offer_when_active)
        GLib.timeout_add_seconds(seconds, loop.quit)
        loop.run()
        return 0

    if mode == "paste":
        seconds = int(sys.argv[2])
        result = {"text": ""}

        def done(source, res):
            try:
                result["text"] = source.read_text_finish(res) or ""
            except GLib.Error as error:
                print(error.message, file=sys.stderr)
            loop.quit()

        def start_read() -> bool:
            # Give the display a moment to deliver the seat's current selection before reading it.
            clipboard.read_text_async(None, done)
            return False

        GLib.timeout_add(1000, start_read)
        GLib.timeout_add_seconds(seconds, loop.quit)
        loop.run()
        sys.stdout.write(result["text"])
        sys.stdout.flush()
        return 0

    print(f"unknown mode {mode}", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main())
