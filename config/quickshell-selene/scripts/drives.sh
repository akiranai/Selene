#!/usr/bin/env bash
# drives.sh watch          - the removable drives as one JSON line, at the start and at every change
#           open <device>  - mounts a partition when it is not, prints where
#           remove <disk>  - unmounts everything on it, locks it, cuts its power: then it may be pulled out
# Only drives that can be pulled out (USB, memory cards), never one that holds the system. Everything goes
# through udisks, so no password is needed for them. Inside drives are Lunaris' business.
list() {
    lsblk -Jbo PATH,LABEL,SIZE,RM,HOTPLUG,TRAN,TYPE,FSTYPE,MOUNTPOINTS,MODEL,SERIAL 2>/dev/null | jq -c '
      def all: ., (.children // [] | .[] | all);
      def mounts: [all | .mountpoints // [] | .[] | select(. != null)];
      [ .blockdevices[] | select(.type == "disk" or .type == "rom") | select(.tran == "usb" or .hotplug or .rm) | select((.size // 0) > 0)
        | select([mounts[] | select(. == "/" or . == "/home" or . == "[SWAP]" or startswith("/boot") or startswith("/efi") or startswith("/usr") or startswith("/var"))] | length == 0)
        | { disk: .path, name: ((.model // "") | gsub("\\s+"; " ") | ltrimstr(" ") | rtrimstr(" ")), size: .size, serial: (.serial // ""),
            parts: [ all | select(.fstype != null and .fstype != "swap" and .fstype != "crypto_LUKS") | { dev: .path, label: (.label // ""), size: .size, at: ([.mountpoints // [] | .[] | select(. != null)][0] // "") } ],
            locked: ([all | select(.fstype == "crypto_LUKS" and ((.children // []) | length == 0))] | length > 0) } ]'
}
ours() { list | jq -e --arg d "$1" --arg k "$2" 'any(.[]; if $k == "disk" then .disk == $d else any(.parts[]; .dev == $d) end)' >/dev/null; }
say() { sed -E 's/^Error [a-z]+ [^:]*: *(GDBus\.Error:[A-Za-z0-9_.]+: *)?//' | tail -n 1 | cut -c1-200; }
case "${1:-}" in
watch)
    last=""; show() { local n; n=$(list); [ -n "$n" ] && [ "$n" != "$last" ] && { last=$n; printf '%s\n' "$n" || exit 0; }; }
    show
    # udisks tells about plugging, unplugging and mounting; a burst of its lines is one change.
    # Nothing may happen for days, so look now and then whether the shell that asked is still there.
    # The shell's end kills this script outright, no trap runs then: the kernel stops the monitor with it.
    parent=$PPID; exec {mon}< <(exec setpriv --pdeathsig TERM udisksctl monitor 2>/dev/null); m=$!
    trap 'kill "$m" 2>/dev/null' EXIT; trap exit TERM INT HUP
    while :; do
        read -rt "${SELENE_DRIVES_WAIT:-20}" -u "$mon" _; r=$?
        if [ $r = 0 ]; then while read -rt 0.4 -u "$mon" _; do :; done; show
        elif [ $r -gt 128 ]; then [ -d "/proc/$parent" ] || exit 0
        else exit 0; fi
    done ;;
open)
    ours "${2:-}" part || { echo "not a removable drive" >&2; exit 1; }
    at=$(lsblk -no MOUNTPOINT "$2" | grep -m1 .) && { echo "$at"; exit 0; }
    out=$(udisksctl mount --no-user-interaction -b "$2" 2>&1) || { say <<< "$out" >&2; exit 1; }
    lsblk -no MOUNTPOINT "$2" | grep -m1 . ;;
remove)
    ours "${2:-}" disk || { echo "not a removable drive" >&2; exit 1; }
    sync -f "$2" 2>/dev/null
    while read -r dev at; do
        [ -n "$at" ] || continue
        out=$(udisksctl unmount --no-user-interaction -b "$dev" 2>&1) && continue
        who=$(fuser -m "$at" 2>/dev/null | tr -s ' ' '\n' | grep -E '^[0-9]+$' | while read -r p; do cat "/proc/$p/comm" 2>/dev/null; done | sort -u | head -4 | paste -sd, | sed 's/,/, /g')
        [ -n "$who" ] && echo "busy:$who" >&2 || say <<< "$out" >&2
        exit 1
    done < <(lsblk -lnpo PATH,MOUNTPOINT "$2")
    lsblk -lnpo PATH,TYPE "$2" | while read -r dev type; do [ "$type" = crypt ] && udisksctl lock --no-user-interaction -b "/dev/$(lsblk -no PKNAME "$dev" | head -1)" >/dev/null 2>&1; done
    if [ "$(lsblk -dno TRAN "$2")" = usb ]; then out=$(udisksctl power-off --no-user-interaction -b "$2" 2>&1); else out=$(eject "$2" 2>&1); fi || { say <<< "$out" >&2; exit 1; }
    echo ok ;;
*) sed -n '2,6p' "$0" >&2; exit 2 ;;
esac
