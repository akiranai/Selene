#!/usr/bin/env bash
# aurora-map.sh LOW HIGH - the colours of a filmed northern light, turned into those of a palette, as a value for CSS "filter".
# An app skin can only play a finished film. The one for Zen is made in the built-in colours (its foot #6ff2dc, low #2fb4c8,
# high #5a4bd8, top #9a3fc4); this works out the colour matrix that carries them to LOW and HIGH, with stars and black left
# as they are. Prints  url("data:image/svg+xml,...#m")  or, for the built-in colours, none.
set -u
[[ "${1:-}" =~ ^#[0-9a-fA-F]{6}$ && "${2:-}" =~ ^#[0-9a-fA-F]{6}$ ]] || { echo "usage: aurora-map.sh '#LOW' '#HIGH'" >&2; exit 2; }
jq -nr --arg low "${1,,}" --arg high "${2,,}" '
  def rgb: .[1:] | [.[0:2], .[2:4], .[4:6]] | map(explode | map(if . > 96 then . - 87 else . - 48 end) | (.[0] * 16 + .[1]) / 255);
  def hsl: (max) as $x | (min) as $n | ($x - $n) as $d | (($x + $n) / 2) as $l | . as $c
    | { l: $l, s: (if $d == 0 then 0 else $d / (1 - ((2 * $l - 1) | fabs)) end),
        h: (if $d == 0 then 0 elif $x == $c[0] then 60 * (($c[1] - $c[2]) / $d) elif $x == $c[1] then 60 * (($c[2] - $c[0]) / $d + 2) else 60 * (($c[0] - $c[1]) / $d + 4) end | if . < 0 then . + 360 else . end) };
  def unhsl: . as $q | ((1 - ((2 * $q.l - 1) | fabs)) * $q.s) as $c | [0, 8, 4] | map((. + $q.h / 30) as $k | ($k - 12 * (($k / 12) | floor)) as $k | $q.l - ($c / 2) * ([-1, ([$k - 3, 9 - $k, 1] | min)] | max));
  if $low == "#2fb4c8" and $high == "#5a4bd8" then "none" else
    ($low | rgb) as $lo | ($high | rgb) as $hi | ($lo | hsl).h as $from | ($hi | hsl) as $h
    | ((($h.h - $from + 540) | . - 360 * ((. / 360) | floor)) - 180) as $way                       # the top goes on in the direction from low to high
    | (($h | .h = ($h.h + (if $way >= 0 then 395 else 325 end)) | .h |= . - 360 * ((. / 360) | floor)) | unhsl) as $top
    | [($lo | map(. + (1 - .) * 0.38)), $lo, $hi, $top, ("#e6ecff" | rgb), [0, 0, 0]] as $to
    | [[0.0523, -1.543, -0.6717, 0.7973, 1.1237, 0.2414], [0.709, 0.6807, -1.3373, -0.5346, 0.3998, 0.0824],  # least squares over the six colours of the film, worked out once
       [-0.3622, 0.495, 1.8786, -0.1424, -0.5634, -1.3057], [0.0122, 0.1227, -0.208, 0.2237, -0.0999, 0.9493]] as $fit
    | [range(3) as $c | (range(3) as $i | ([range(6) as $k | $fit[$i][$k] * $to[$k][$c]] | add)), 0, ([range(6) as $k | $fit[3][$k] * $to[$k][$c]] | add) | (. * 1000 | round) / 1000] as $m
    | "url(\"data:image/svg+xml,<svg xmlns=\u0027http://www.w3.org/2000/svg\u0027><filter id=\u0027m\u0027 x=\u00270\u0027 y=\u00270\u0027 width=\u00271\u0027 height=\u00271\u0027 color-interpolation-filters=\u0027sRGB\u0027><feColorMatrix values=\u0027\($m | map(tostring) | join(" ")) 0 0 0 1 0\u0027/></filter></svg>#m\")"
  end'
