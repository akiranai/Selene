#!/usr/bin/env bash
# check-drives.sh - drives.sh with stand-ins for lsblk, udisksctl, fuser: nothing real is mounted or removed.
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT; bad=0; mkdir "$t/bin"; export PATH="$t/bin:$PATH" T="$t"
cat > "$t/list" <<'J'
{"blockdevices":[
 {"path":"/dev/sda","size":100,"rm":false,"hotplug":false,"tran":"sata","type":"disk","fstype":null,"mountpoints":[null],"model":"Inside"},
 {"path":"/dev/sdb","size":64,"rm":true,"hotplug":true,"tran":"usb","type":"disk","fstype":null,"mountpoints":[null],"model":" My  Stick ","serial":"9","children":[
   {"path":"/dev/sdb1","label":"PHOTOS \"A\"","size":60,"type":"part","fstype":"exfat","mountpoints":["/run/media/me/My Photos"]},{"path":"/dev/sdb2","label":null,"size":4,"type":"part","fstype":"vfat","mountpoints":[null]}]},
 {"path":"/dev/sdc","size":500,"rm":false,"hotplug":true,"tran":"usb","type":"disk","fstype":null,"mountpoints":[null],"model":"System on USB","children":[{"path":"/dev/sdc1","size":500,"type":"part","fstype":"ext4","mountpoints":["/"]}]},
 {"path":"/dev/sdd","size":0,"rm":true,"hotplug":true,"tran":"usb","type":"disk","fstype":null,"mountpoints":[null],"model":"Empty reader"},
 {"path":"/dev/sde","size":8,"rm":true,"hotplug":true,"tran":"usb","type":"disk","fstype":"crypto_LUKS","mountpoints":[null],"model":"Secret"}]}
J
cat > "$t/bin/lsblk" <<'F'
#!/bin/sh
case "$*" in -Jbo*) cat "$T/list";; "-no MOUNTPOINT /dev/sdb1") echo "/run/media/me/My Photos";; "-no MOUNTPOINT /dev/sdb2") cat "$T/m2" 2>/dev/null;;
 "-lnpo PATH,MOUNTPOINT"*) printf '/dev/sdb\n/dev/sdb1 /run/media/me/My Photos\n/dev/sdb2\n';; "-lnpo PATH,TYPE"*) printf '/dev/sdb disk\n';; "-dno TRAN"*) echo usb;; esac
F
cat > "$t/bin/udisksctl" <<'F'
#!/bin/sh
echo "$*" >> "$T/did"
case "$1" in mount) echo /run/media/me/two > "$T/m2";; unmount) [ -e "$T/busy" ] && { echo "Error unmounting /dev/sdb1: GDBus.Error:org.freedesktop.UDisks2.Error.DeviceBusy: target is busy" >&2; exit 1; };; monitor) sleep .3; echo x; echo y; sleep .2; sed -i 's/"model":"Secret"/"model":"Other"/' "$T/list"; echo z; sleep .8;; esac; exit 0
F
printf '#!/bin/sh\n[ -e "$T/busy" ] && echo " %s"\n' "$$" > "$t/bin/fuser"; chmod +x "$t"/bin/*; : > "$t/did"
ok() { if [ "$2" = "$3" ]; then echo "  ok    $1"; else echo "  FAIL  $1 (got $2, want $3)"; bad=1; fi; }
d() { bash "$here/drives.sh" "$@"; }
d watch > "$t/out"
ok "only what can be pulled out, never the system"  "$(head -1 "$t/out" | jq -c '[.[].disk]')" '["/dev/sdb","/dev/sde"]'
ok "names, odd labels and folders with spaces"      "$(head -1 "$t/out" | jq -c '.[0]|[.name,.parts[0].label,.parts[0].at,(.parts|length)]')" '["My Stick","PHOTOS \"A\"","/run/media/me/My Photos",2]'
ok "an encrypted one is said to be locked"          "$(head -1 "$t/out" | jq -c '[.[].locked]')" '[false,true]'
ok "one line per real change"                       "$(wc -l < "$t/out")" 2
: > "$t/did"
ok "open: already mounted"                          "$(d open /dev/sdb1; wc -l < "$t/did")" $'/run/media/me/My Photos\n0'
ok "open: mounted first"                            "$(d open /dev/sdb2)" /run/media/me/two
ok "an inside drive is refused"                     "$(d open /dev/sda1 2>/dev/null; echo $?; d remove /dev/sdc 2>/dev/null; echo $?)" $'1\n1'
: > "$t/busy"; : > "$t/did"
ok "in use: says by what, and leaves the power on"  "$(d remove /dev/sdb 2>&1; grep -c power-off "$t/did")" $'busy:'"$(cat /proc/$$/comm)"$'\n0'
rm "$t/busy"; : > "$t/did"
ok "removed: unmounted, then powered off"           "$(d remove /dev/sdb; cut -d' ' -f1 "$t/did" | paste -sd' ')" $'ok\nunmount power-off'
printf '#!/bin/sh\nexec sleep 60\n' > "$t/bin/udisksctl"; export SELENE_DRIVES_WAIT=0.3
# on a busy PC both take their time: wait for what is meant to happen, not for a number of seconds
bash -c 'bash "$1" watch > /dev/null & echo $! > "$T/w"; for i in $(seq 80); do pgrep -P $! -x sleep > "$T/m" && break; sleep 0.1; done' _ "$here/drives.sh"; w=$(cat "$t/w"); m=$(cat "$t/m")
left() { for p in $w $m; do kill -0 "$p" 2>/dev/null && echo alive; done; }
for _ in $(seq 80); do [ -z "$(left)" ] && break; sleep 0.1; done
ok "the shell is gone: so are the watcher and udisks'" "$(left; [ -n "$m" ] && echo seen)" seen
exit $bad
