#!/usr/bin/env bash
# check-night-kit.sh - the painted night for other programs: is the baked shader the one of its sources, are colours and pictures whole?
set -u; cd "$(dirname "$0")/.." || exit 1; bad=0; t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
ok() { if [ "$2" = "$3" ]; then echo "  ok    $1"; else echo "  FAIL  $1 (got $2, want $3)"; bad=1; fi; }
mkdir -p "$t/scripts" "$t/shaders" "$t/conf/selene"; cp scripts/night-kit.sh "$t/scripts/"; cp shaders/moon-gate.frag shaders/night-pieces.glsl "$t/shaders/"
bash "$t/scripts/night-kit.sh" bake >/dev/null 2>&1
ok "night-pieces.frag.qsb is up to date (else: night-kit.sh bake)" "$(cmp -s "$t/shaders/night-pieces.frag.qsb" shaders/night-pieces.frag.qsb && echo yes || echo no)" yes
echo '{}' > "$t/conf/selene/selene.json"; export XDG_CONFIG_HOME="$t/conf"
ok "nine colours, the built-in night" "$(bash scripts/night-kit.sh colours | jq -c '[.top, .haze, .light, .warm, .["aurora-low"], length]')" '["#05071c","#4a55c8","#e6ecff","#ffe2a8","#2fb4c8",9]'
echo '{"paletteTokens": {"crystal": "#e65b5b"}}' > "$t/conf/selene/selene.json"
ok "another palette, another night" "$(bash scripts/night-kit.sh colours | jq '.middle != "#3a55b8"')" true
bash scripts/night-kit.sh; n="$t/conf/selene/night"
ok "all pieces are there" "$(cd "$n" 2>/dev/null && for f in *.webp; do [ -s "$f" ] && printf '%s ' "${f%.webp}"; done)" "aurora-1 aurora-2 aurora-3 branch clouds-high lilies-left lilies-right moon path-1 path-2 path-3 petal-1 petal-2 petal-3 shore-left shore-right sky "
ok "each has its place and its variable" "$(jq '.pieces | length' "$n/night.json" 2>/dev/null) $(grep -c '^  --night-[a-z0-9-]*: url("data:image/webp;base64,[A-Za-z0-9+/=]*");$' "$n/night.css" 2>/dev/null)" "17 17"
ok "the glass is there: dark, blue, its light on the right" "$(magick "$n/glass.jpg" -resize 2x1! -depth 8 txt:- 2>/dev/null | sed -n 's/^\([01]\),0: (\([0-9]*\),[0-9]*,\([0-9]*\).*/\1 \2 \3/p' | awk '{ r[$1] = $2; b[$1] = $3 } END { print (r[1] > r[0] && b[0] > 2 * r[0] && b[1] < 110) ? "yes" : "no" }')" yes
ok "the filmed northern light: built-in colours need no map" "$(bash scripts/aurora-map.sh '#2fb4c8' '#5a4bd8')" none
ok "a map has 20 numbers, and odd colours get none" "$(bash scripts/aurora-map.sh '#ff9a4a' '#c02858' | sed "s/.*values='\([^']*\)'.*/\1/" | wc -w) $(bash scripts/aurora-map.sh red '#c02858' 2>/dev/null | wc -c)" "20 0"
ok "nothing else is left lying about" "$(find "$n" -mindepth 1 -name '.new*' | wc -l)" 0
[ $bad = 0 ] && echo "all good"; exit $bad
