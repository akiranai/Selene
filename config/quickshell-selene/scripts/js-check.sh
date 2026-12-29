#!/usr/bin/env bash
# js-check.sh <logic.js> < test code - runs a `.pragma library` file with test code appended.
# Tests call is(what, got, want). Uses Qt's own `qml` runner (always there with Quickshell).
set -u
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
{
  echo 'import QtQuick'; echo 'Item { Timer { interval: 1; running: true; onTriggered: { try { parent.run() } catch (e) { console.log("  FAIL  " + e) } Qt.quit() } }'
  echo 'function run() {'; grep -v '^\.pragma' "$1"
  cat <<'J'
var bad = 0
function is(what, got, want) {
  got = JSON.stringify(got); want = JSON.stringify(want)
  if (got === want) console.log("  ok    " + what); else { bad = 1; console.log("  FAIL  " + what + " (got " + got + ", want " + want + ")") }
}
J
  cat; echo 'console.log(bad ? "  FAIL  some checks failed" : "all good") } }'
} > "$t/check.qml"
# over once its last line is there: now and then the runner does not end by itself, and that would cost the 20 s
exec 3< <(QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORM=offscreen QT_LOGGING_RULES="*.debug=true;qt.*=false" exec timeout 20 "$(command -v qml6 || echo /usr/lib/qt6/bin/qml)" "$t/check.qml" 2>&1); runner=$!
out=""; while IFS= read -r l <&3; do
  case "$l" in "qml: "*) out+="${l#qml: }"$'\n' ;; *check.qml*) out+="$l"$'\n' ;; esac
  case "$l" in "qml: all good"|"qml:   FAIL  some checks failed") kill "$runner" 2>/dev/null; break ;; esac
done
printf '%s' "$out"
case "$out" in *FAIL*) exit 1 ;; *"all good"*) exit 0 ;; *) exit 1 ;; esac
