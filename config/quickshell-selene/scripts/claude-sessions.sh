#!/usr/bin/env bash
# claude-sessions.sh [folder] [seconds] - prints the Claude sessions running on this PC as one JSON line,
# at the start and at every change. Claude keeps one small file per session with its name and whether it
# works, waits or rests. Only those .json files are read, never the keys beside them. Builtins only: a
# look costs no new process. Ends with the shell that started it.
shopt -s nullglob
dir="${1:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}/sessions}"; every="${2:-2}"; parent=$PPID; last=none
exec {nap}<> <(:)
while [ -d "/proc/$parent" ]; do
    out=""
    for f in "$dir"/*.json; do
        s=""; { s=$(<"$f"); } 2>/dev/null
        [[ $s =~ ^\{.*\}$ && $s =~ \"pid\":([0-9]+) ]] || continue; pid=${BASH_REMATCH[1]}
        st=""; { read -r st < "/proc/$pid/stat"; } 2>/dev/null || continue
        # the same number, but is it still the same program?
        if [[ $s =~ \"procStart\":\"([0-9]+)\" ]]; then read -ra a <<< "${st##*) }"; [ "${a[19]}" = "${BASH_REMATCH[1]}" ] || continue; fi
        out+="${out:+,}$s"
    done
    [ "$out" = "$last" ] || { printf '[%s]\n' "$out" || exit 0; last=$out; }
    read -rt "$every" -u "$nap"
done
