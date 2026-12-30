#!/usr/bin/env bash
# Explode the lock-screen chibi GIF into PNG frames for the QML lock. AnimatedImage/QMovie does
# not repaint its frame on a WlSessionLock surface, so the lock cycles a plain Image.source
# through these frames instead. Idempotent: re-extracts only when the source path/mtime changes,
# so a startup pre-warm makes the frames instant when the lock later engages.
# Arg: $1 = source image path.  Prints: "<frameCount> <delayMs>".
SRC="$1"
D="${XDG_RUNTIME_DIR:-/tmp}/selene-lockchibi"      # private to this user
mkdir -p -m 700 "$D"
if [ -z "$SRC" ] || [ ! -f "$SRC" ]; then echo "0 40"; exit 0; fi

M="$D/.src"
sig="$SRC $(stat -c %Y "$SRC" 2>/dev/null)"
if [ "$(cat "$M" 2>/dev/null)" != "$sig" ]; then
    rm -f "$D"/f-*.png "$M"      # the note goes with them: a failure below leaves none
    if ! (magick "$SRC" -coalesce "$D/f-%04d.png" 2>/dev/null \
          || convert "$SRC" -coalesce "$D/f-%04d.png" 2>/dev/null); then
        echo "0 40"; exit 0
    fi
    printf '%s' "$sig" > "$M"
fi

n=$(ls "$D"/f-*.png 2>/dev/null | wc -l)
d=$( (magick identify -format '%T\n' "$SRC" 2>/dev/null || identify -format '%T\n' "$SRC" 2>/dev/null) | head -1)
case "$d" in ''|*[!0-9]*) d=4 ;; esac
[ "$d" -eq 0 ] 2>/dev/null && d=4
echo "$n $((d * 10))"
