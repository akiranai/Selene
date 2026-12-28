#!/bin/bash
# Start a Wallpaper Engine live wallpaper on one output via linux-wallpaperengine.
# Usage: apply-live-wallpaper.sh <screen> <workshopId>
# Coexists with awww (static images on other outputs): clears awww on this output first,
# then maps the lwe layer surface last so it stacks on top. One lwe process per output,
# identified for kill by its `--screen-root <screen>` flag.
#   <screen>      Wayland output name (e.g. DP-1)
#   <workshopId>  Steam Workshop wallpaper id; lwe resolves it from the WE workshop dir.
# Persisted choices live in ~/.config/selene/selene.json (wallpapersByScreen → "we:<id>").
screen="$1"; id="$2"
[ -z "$screen" ] || [ -z "$id" ] && { echo "usage: apply-live-wallpaper.sh <screen> <id>"; exit 0; }

# Renderer missing? leave the output as-is (no error spam) - the pipeline degrades gracefully
# until `linux-wallpaperengine-git` (AUR) is installed.
command -v linux-wallpaperengine >/dev/null 2>&1 || { echo "linux-wallpaperengine not installed"; exit 0; }

J="$HOME/.config/selene/selene.json"

# master switch off → don't launch (defense in depth; apply-wallpapers.sh also gates this).
# read the raw value - `// true` would be wrong (jq's // treats `false` as empty → always true).
if [ -f "$J" ] && [ "$(jq -r '.liveWallpaperEnabled' "$J" 2>/dev/null)" = "false" ]; then
    echo "live wallpapers disabled"; exit 0
fi

# Settings resolve per-monitor first (liveWallpaperByScreen[<out>]), then the global default.
fps=30
[ -f "$J" ] && fps="$(jq -r --arg s "$screen" '.liveWallpaperByScreen[$s].fps // .liveWallpaperFps // 30' "$J" 2>/dev/null)"
case "$fps" in ''|*[!0-9]*) fps=30 ;; esac

# audio: mute by default; play scene sound only when audio is explicitly true. Need an explicit
# null check - jq's // treats `false` as empty, so `.audio // .liveWallpaperAudio` would be wrong.
audio=false
[ -f "$J" ] && audio="$(jq -r --arg s "$screen" '(.liveWallpaperByScreen[$s].audio) as $a | if $a==null then (.liveWallpaperAudio // false) else $a end' "$J" 2>/dev/null)"
# sound: muted → --silent; on → --volume 0-100
vol=15
[ -f "$J" ] && vol="$(jq -r --arg s "$screen" '.liveWallpaperByScreen[$s].volume // .liveWallpaperVolume // 15' "$J" 2>/dev/null)"
case "$vol" in ''|*[!0-9]*) vol=15 ;; esac
if [ "$audio" = "true" ]; then soundflags="--volume $vol"; else soundflags="--silent"; fi

# scaling mode (default | fill | fit | stretch); fall back to default for anything unexpected
scale="$(jq -r --arg s "$screen" '.liveWallpaperByScreen[$s].scale // .liveWallpaperScale // "default"' "$J" 2>/dev/null)"
case "$scale" in fill|fit|stretch|default) ;; *) scale="default" ;; esac

# behaviour knobs (per-screen override → global → default true). Booleans need the
# explicit null check - jq's // swallows a stored `false`.
bknob() { # $1 = per-screen key, $2 = global key → echoes true/false
    [ -f "$J" ] || { echo true; return; }
    jq -r --arg s "$screen" --arg k "$1" --arg g "$2" \
       '(.liveWallpaperByScreen[$s][$k]) as $v
        | if $v != null then $v
          else (.[$g]) as $gv | if $gv == null then true else $gv end
          end' \
       "$J" 2>/dev/null || echo true
}
behave=""
[ "$(bknob mouse liveWallpaperMouse)" = "false" ]         && behave="$behave --disable-mouse"
[ "$(bknob parallax liveWallpaperParallax)" = "false" ]   && behave="$behave --disable-parallax"
[ "$(bknob particles liveWallpaperParticles)" = "false" ] && behave="$behave --disable-particles"
# fullscreen pause: always (lwe default) | active (only the focused fullscreen window) | never
pause="$(jq -r --arg s "$screen" '.liveWallpaperByScreen[$s].pause // .liveWallpaperPause // "always"' "$J" 2>/dev/null)"
case "$pause" in
    never)  behave="$behave --no-fullscreen-pause" ;;
    active) behave="$behave --fullscreen-pause-only-active" ;;
esac

# per-wallpaper user properties (Settings ▸ Wallpapers ▸ Wallpaper properties) → --set-property
props=()
if [ -f "$J" ]; then
    while IFS= read -r kv; do
        [ -n "$kv" ] && props+=(--set-property "$kv")
    done < <(jq -r --arg id "$id" '(.liveWallpaperProps[$id] // {}) | to_entries[] | "\(.key)=\(.value)"' "$J" 2>/dev/null)
fi

# serialize the kill+launch for THIS output so two concurrent applies can't leave a duplicate
# renderer (or kill the one just launched). Per-screen lock so other outputs aren't blocked.
exec 8>"/tmp/selene-lwe-$screen.lock"
flock -w 5 8 2>/dev/null

# kill any existing renderer on this output, release awww there.
# (pattern is binary-qualified so only lwe instances match, never a stray shell.)
# SIGCONT first: the power-saver may have it SIGSTOPped (idle/lock), and a stopped
# process ignores SIGTERM - wake it so the kill actually reaps it (no orphan duplicate).
pat="linux-wallpaperengine.*screen-root $screen( |\$)"
pkill -CONT -f -- "$pat" 2>/dev/null
pkill -f -- "$pat" 2>/dev/null
# its own small picture goes underneath: seen while the renderer starts, and when it has crashed
still=""; for f in "$HOME/.local/share/Steam/steamapps/workshop/content/431960/$id"/preview.{jpg,png,jpeg,gif}; do [ -f "$f" ] && { still="$f"; break; }; done
case "$still" in *.gif)   # one frame: an animated one would keep the processor busy out of sight
    c="${XDG_CACHE_HOME:-$HOME/.cache}/selene/we-$id.png"; mkdir -p "${c%/*}"
    [ -s "$c" ] || magick "$still[0]" "$c" 2>/dev/null; [ -s "$c" ] && still="$c" || still="" ;;
esac
{ [ -n "$still" ] && awww img -o "$screen" --resize crop --transition-type none "$still" 2>/dev/null; } || awww clear -o "$screen" 2>/dev/null

# launch detached. $soundflags/$behave are unquoted on purpose - they expand to
# zero-or-more flags. Close the inherited flock fds (8 = per-output, 9 = the
# apply-wallpapers global lock) so the lock is released when THIS script exits -
# not held forever by the long-lived renderer (which would defeat serialization
# and let concurrent applies leave duplicates).
setsid nohup linux-wallpaperengine --screen-root "$screen" $soundflags $behave --fps "$fps" --scaling "$scale" \
    "${props[@]}" --bg "$id" \
    >"/tmp/selene-lwe-$screen.log" 2>&1 </dev/null 8>&- 9>&- &
disown
