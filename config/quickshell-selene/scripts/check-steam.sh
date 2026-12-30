#!/usr/bin/env bash
# check-steam.sh - steam-shortcut-entries.py in a throwaway home with one shortcut and a stand-in systemctl.
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT; bad=0
c="$t/.local/share/Steam/userdata/7/config"; mkdir -p "$t/bin" "$c"; u="$t/.config/systemd/user"; e="$t/.local/share/applications/selene-steam-4000000001.desktop"
printf '#!/bin/sh\necho "$@" >> "%s/asked"\n' "$t" | tee "$t/bin/systemctl" > "$t/bin/update-desktop-database"; chmod +x "$t"/bin/*
python3 -c 'import struct, sys
open(sys.argv[1], "wb").write(b"\0shortcuts\0\0000\0\2appid\0" + struct.pack("<I", 4000000001) + b"\1AppName\0My game\0\1icon\0\0\x08\x08\x08")' "$c/shortcuts.vdf"
st() { env -i HOME="$t" PATH="$t/bin:/usr/bin:/bin" python3 "$here/steam-shortcut-entries.py" "$@" > /dev/null 2>&1; }
ok() { if eval "$2"; then echo "  ok    $1"; else echo "  FAIL  $1"; bad=1; fi; }
st --install
ok "a shortcut becomes an entry, and its folder is watched" 'grep -q "^Name=My game$" "$e" && grep -q "^PathChanged=$c$" "$u/selene-steam-entries.path"'
mkdir -p "$t/.local/share/Steam/userdata/8/config"; : > "$t/asked"; st --again
ok "a new account is watched too"                           'grep -q "userdata/8/config$" "$u/selene-steam-entries.path" && grep -q "restart selene-steam-entries.path" "$t/asked"'
: > "$t/asked"; st --again
ok "nothing new, nothing restarted"                         '! grep -q restart "$t/asked"'
st --uninstall; st --again                                  # the service was still waiting its two seconds
ok "taken away, it stays away"                              '[ ! -e "$e" ] && [ -z "$(ls "$u")" ]'
[ $bad = 0 ] && echo "steam: all good"; exit $bad
