#!/usr/bin/env bash
# clip.sh - clipboard entries that are pictures.
#   pin <id>        keeps the picture of that cliphist entry, prints its path
#   copy <path>     puts a kept picture back on the clipboard
#   drop <path>     forgets it
set -u
umask 077
D="${XDG_DATA_HOME:-$HOME/.local/share}/selene/clipboard"
mine() { case "$1" in "$D"/*) [[ "$1" != *..* ]] ;; *) false ;; esac; }
case "${1:-}" in
  pin)
    [[ "${2:-}" =~ ^[0-9]+$ ]] || exit 2
    mkdir -p "$D"; f="$(mktemp "$D/new-XXXXXX")"
    if ! cliphist decode "$2" > "$f" || [ ! -s "$f" ]; then rm -f "$f"; exit 1; fi
    case "$(file -b --mime-type "$f")" in image/*) ;; *) rm -f "$f"; exit 1 ;; esac
    to="$D/$(sha256sum "$f" | cut -c1-24)"; mv -f "$f" "$to"; echo "$to" ;;
  copy) mine "${2:-}" && [ -f "$2" ] && wl-copy -t "$(file -b --mime-type "$2")" < "$2" ;;
  drop) mine "${2:-}" && rm -f "$2" ;;
  *) sed -n '2,6p' "$0"; exit 2 ;;
esac
