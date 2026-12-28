#!/usr/bin/env bash
# check-rebind.sh - the shortcut editor (rebind.py) on a small file in a throwaway home, with a stand-in for hyprctl
# whose `configerrors` is what luac says about that file.
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
command -v luac >/dev/null || { echo "  (luac is missing: skipped)"; exit 0; }
export HOME="$t" XDG_STATE_HOME="$t/state" PATH="$t/bin:$PATH"; mkdir -p "$t/bin" "$t/.config/hypr"; f="$t/.config/hypr/hyprland.lua"
printf '#!/bin/sh\n[ "$1" = configerrors ] && { [ -e "%s/refuse" ] && [ "$(cat "%s")" != "$(cat "%s/start")" ] && echo "refused"; luac -p "%s" 2>&1; }\nexit 0\n' "$t" "$f" "$t" "$f" > "$t/bin/hyprctl"; chmod +x "$t/bin/hyprctl"
cat > "$f" <<'L'
hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("echo ')' -- not the end"),
    { locked = true, repeating = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("mic"),
    { locked = true, repeating = true })
L
cp "$f" "$t/start"; bad=0
ok() { if eval "$2"; then echo "  ok    $1"; else echo "  FAIL  $1"; bad=1; fi; }
rb() { python3 "$here/rebind.py" "$@"; }
rb --line 4 --delete > "$t/o"
ok "a binding on two lines goes as a whole" 'grep -q "\"ok\": true" "$t/o" && luac -p "$f" && [ "$(grep -c "^-- " "$f")" = 2 ]'
rb --line 2 --delete >/dev/null
ok "brackets inside text are not counted"   'luac -p "$f" && [ "$(grep -c "^-- " "$f")" = 4 ]'
rb --line 1 --combo "SUPER + W" >/dev/null
ok "a new key"                              'grep -q "mainMod .. \" + W\"" "$f"'
rb --add --combo "SUPER + X" --exec 'echo "hi"' >/dev/null
ok "a new binding"                          'luac -p "$f" && grep -q "echo .\"hi" "$f"'
rb --reset >/dev/null
ok "reset puts everything back"             'cmp -s "$f" "$t/start"'
: > "$t/refuse"; rb --line 1 --combo "SUPER + E" > "$t/o"
ok "a change Hyprland refuses is taken back, and said" 'cmp -s "$f" "$t/start" && grep -q "\"ok\": false" "$t/o"'
exit $bad
