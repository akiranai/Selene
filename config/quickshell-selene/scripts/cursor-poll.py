#!/usr/bin/env python3
# cursor-poll.py <hz> - stream the global cursor position at <hz> as "x, y" lines.
# Replaces the `while hyprctl cursorpos` spawn-loop: one persistent process talking
# to Hyprland's request socket directly, so high rates (up to 144 Hz) cost no forks.
# Exits when the socket goes away (compositor gone), mirroring the old loop.
import os
import socket
import sys
import time

hz = max(1.0, min(144.0, float(sys.argv[1]) if len(sys.argv) > 1 else 20.0))
period = 1.0 / hz
sock_path = os.path.join(
    os.environ.get("XDG_RUNTIME_DIR", "/run/user/" + str(os.getuid())),
    "hypr",
    os.environ["HYPRLAND_INSTANCE_SIGNATURE"],
    ".socket.sock",
)

last = ""
while True:
    t0 = time.monotonic()
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
            s.settimeout(1.0)
            s.connect(sock_path)
            s.sendall(b"/cursorpos")
            reply = s.recv(64).decode().strip()
    except OSError:
        sys.exit(0)
    if reply and reply != last:          # only emit on change - quiet when idle
        last = reply
        print(reply, flush=True)
    time.sleep(max(0.0, period - (time.monotonic() - t0)))
