#!/usr/bin/env bash
# check-sound.sh - sound-logic.js: only figures may become levels. One "not a number" as an opacity crashes the whole shell.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
bash scripts/js-check.sh sound-logic.js <<'J'
var title = "\x1b]0;cava\x07"
is("a line of cava",            levels("0;50;100;25;"),        [0, 0.5, 1, 0.25])
is("its first line has a title", levels(title + "0;0;40;"),     [0, 0, 0.4])
is("only the title",            levels(title),                 null)
is("an error text",             levels("Audio thread exited unexpectedly."), null)
is("a text among figures",      levels("0;12;oops;7;"),        null)
is("half a title",              levels("\x1b]0;cava 0;1;"),    null)
is("an empty line",             [levels(""), levels(";;;"), levels(undefined)], [null, null, null])
is("too big, too small",        levels("250;-3;"),             [1, 0])
is("silence is a line too",     levels("0;0;0;"),              [0, 0, 0])
J
