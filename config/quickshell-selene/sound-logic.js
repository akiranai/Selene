.pragma library
// One line of cava (figures 0..100 with ; between them) as levels 0..1, or null when it is not one.
// Its very first line begins with a window title (ESC ] 0;cava BEL), and an error text is no line of figures either.
// Nothing that is not a number may get through: Qt crashes on an opacity that is not one.
function levels(line) {
    var out = String(line).replace(/\x1b\][^\x07]*\x07/g, "").split(";").filter(function(p) { return p.trim() !== "" })
                          .map(function(p) { return Math.max(0, Math.min(1, Number(p) / 100)) })
    return out.length && out.every(function(v) { return isFinite(v) }) ? out : null
}
