#!/usr/bin/env bash
# ram-hunt-driver.sh - RAM-growth attribution: run each activity loop from the
# SAME shell session (no reload between phases - we want cumulative attribution
# per activity with probes bracketing each phase). ~18 min total.
set -u
S="$(cd "$(dirname "$0")" && pwd)"
PROBE="$S/ram-probe.sh"
IPC() { timeout 3 qs ipc -c selene call "$@" >/dev/null 2>&1; }

"$PROBE" "driver-start"

# ── phase 1: idle 4 min ────────────────────────────────────────────────
for i in 1 2 3 4; do sleep 60; "$PROBE" "idle-${i}min"; done

# ── phase 2: carousel - 60 swaps ──────────────────────────────────────
IPC overview toggle; sleep 1.5
for i in $(seq 60); do
    IPC carousel next; sleep 1.7
    [ $((i % 20)) -eq 0 ] && "$PROBE" "carousel-${i}swaps"
done
sleep 3; IPC launcher toggle; sleep 0.5; IPC launcher toggle   # land somewhere known, then close
sleep 2; "$PROBE" "carousel-done"

# ── phase 3: switcher - 40 open/close ─────────────────────────────────
for i in $(seq 40); do
    IPC switcher toggle; sleep 0.9
    IPC switcher toggle; sleep 0.6
    [ $((i % 20)) -eq 0 ] && "$PROBE" "switcher-${i}x"
done
sleep 2; "$PROBE" "switcher-done"

# ── phase 4: surfaces - open/close each 8× ────────────────────────────
for s in launcher calendar console overview power astrolabe skychart meteore settings clipboard vision journal; do
    for i in $(seq 8); do IPC "$s" toggle; sleep 0.7; IPC "$s" toggle; sleep 0.5; done
    "$PROBE" "surf-${s}-8x"
done
sleep 2; "$PROBE" "surfaces-done"

# ── phase 5: notifications - 50 toasts ────────────────────────────────
for i in $(seq 50); do
    notify-send -a "ram-hunt" "Probe $i" "attribution toast $i" 2>/dev/null
    sleep 0.4
done
sleep 20; "$PROBE" "notifications-done"   # let toasts expire first

"$PROBE" "driver-end"
echo "RAM hunt driver finished"
