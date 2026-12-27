#!/usr/bin/python3 -I
"""Native messaging host: hands Firefox the current Omarchy theme, then every one after it.

Firefox starts one of these per running profile, so the browser and each web app
follow the theme on their own, with nothing shared between them. omarchy-theme-set
renders default/themed/firefox.json.tpl into the theme and then renames that theme
into place, and that rename is the event this waits for.
"""
import ctypes
import json
import os
import select
import struct
import sys

CURRENT = os.path.expanduser("~/.local/state/omarchy/current")
THEME = os.path.join(CURRENT, "theme", "firefox.json")

IN_MOVED_TO = 0x00000080
IN_NONBLOCK = os.O_NONBLOCK


def send_theme():
    # A theme with no palette renders no file. Firefox keeps the colors it has.
    try:
        with open(THEME, encoding="utf-8") as file:
            message = json.dumps(json.load(file)).encode()
    except (OSError, ValueError):
        return

    sys.stdout.buffer.write(struct.pack("=I", len(message)) + message)
    sys.stdout.buffer.flush()


def renamed_into(events):
    """The names in a buffer of inotify_event structs."""
    offset = 0
    while offset < len(events):
        length = struct.unpack_from("iIII", events, offset)[3]
        offset += 16
        yield events[offset : offset + length].rstrip(b"\0")
        offset += length


def main():
    os.makedirs(CURRENT, exist_ok=True)
    libc = ctypes.CDLL(None, use_errno=True)
    watch = libc.inotify_init1(IN_NONBLOCK)
    if watch < 0 or libc.inotify_add_watch(watch, os.fsencode(CURRENT), IN_MOVED_TO) < 0:
        sys.exit(f"cannot watch {CURRENT}: {os.strerror(ctypes.get_errno())}")

    # Watching first, so a switch between the two is sent twice rather than missed.
    send_theme()

    while True:
        ready, _, _ = select.select([sys.stdin.fileno(), watch], [], [])

        # The extension never writes. Its end closing means Firefox is gone.
        if sys.stdin.fileno() in ready and not os.read(sys.stdin.fileno(), 4096):
            return

        if watch in ready and b"theme" in renamed_into(os.read(watch, 65536)):
            send_theme()


try:
    main()
except (BrokenPipeError, KeyboardInterrupt):
    pass
