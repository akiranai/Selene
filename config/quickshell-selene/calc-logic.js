.pragma library
// calc-logic.js - the launcher's sums: what is typed → what qalc is asked, and whether its answer means anything.
// qalc always answers something: it takes "hello" for hour × e × litre × litre × byte. scripts/check-calc.sh.

// `comma`: a single comma before three digits is a decimal one too (French), else it parts the thousands. `point`: there a single point does (1.250 in German)
function ask(typed, comma, point) {
    var q = String(typed).trim()
    if (!/[a-z]\s*\(|[a-z]{2}\d+\s*\(/i.test(q)) {                       // in gcd(12,18) the comma parts two numbers, in atan2(1,2) too
        // a sign that stands twice, or before the other one, can only part the thousands: 1.000.000, 1.234,56, 1,234.56
        q = q.replace(/\d{1,3}(?:(?:,\d{3})+(?=\.\d)|(?:\.\d{3})+(?=,\d)|(?:,\d{3}){2,}(?!\d)|(?:\.\d{3}){2,}(?!\d))/g, function(n) { return n.replace(/[.,]/g, "") })
        if (!comma) q = q.replace(/(^|[^\d.,])([1-9]\d{0,2}),(\d{3})(?![\d,])/g, "$1$2$3")
        if (point) q = q.replace(/(^|[^\w.,])([1-9]\d{0,2})\.(\d{3})(?![\d.,])/g, "$1$2$3")
        q = q.replace(/(^|[-+*\/(\s\d]),(?=\d)/g, "$1.").replace(/(\d),$/, "$1")
    }
    return times(q)
        // 1 1/2 is one and a half; qalc reads 11/2
        .replace(/(^|[^\w.,\s]|[^\d\s]\s+)(\d+) (\d{1,2}\/\d{1,3})(?![\d.,\/])/g, function(all, before, n, part) { var p = part.split("/"); return +p[0] < +p[1] ? before + "(" + n + "+" + part + ")" : all })
        .replace(/%\s*(?:of|de)\s+/gi, "% * ")
        .replace(/\bkm\/?h\b|\bkph\b/gi, "km/h")
        .replace(/\bpouces?\b/gi, "inch")                                  // its own is the one of the kings of France, 2.707 cm
        .replace(/m[èé]tres?(?![a-zà-ÿ])/gi, "meter").replace(/\bpieds?(?![a-zà-ÿ])/gi, "feet")      // mètres, kilomètres, pieds: qalc knows neither
        .replace(/(\d)\s*°?\s*([CFK])\s+(to|in|en)\s+°?\s*([CFK])$/i, function(all, n, a, w, b) { return n + " " + degrees(a) + " to " + degrees(b) })
}
function degrees(c) { c = c.toUpperCase(); return c === "K" ? c : "°" + c }

// 7 x 6, not 0x1f; once more for 3 x 4 x 5, whose 4 belongs to both
function times(q) {
    var t = q.replace(/(^|[^\w.])(\d[\d.]*)(\s*)x(\s*)(?=[\d.])/gi, function(all, before, n, a, b) { return n === "0" && !a && !b ? all : before + n + " * " })
    return t === q ? q : times(t)
}

// 5 km in miles, 5 km en miles: qalc only knows "to", its "in" is an inch. And where the comma is the decimal sign, max(1.5, 2.5) was
// 1,525: the semicolon parts them on every system
function into(q) {
    if (/[a-z]\w*\s*\(/i.test(q)) q = q.replace(/,\s+/g, "; ")
    // 255 in hex: a number base has no unit in front of it
    q = q.replace(/^(\d\S*)\s+(?:in|en)\s+(?=(?:hex(?:a(?:decimal)?)?|bin(?:ary)?|oct(?:al)?)$)/i, "$1 to ")
    return q.replace(/^(.*\S)\s+(?:in|en)\s+(?!(?:to|in|en|an?|une?|per|par)\b)(?=[a-zµ°$€£¥]\S*(?:\s+[a-zµ]\S*)*$)/i, function(all, what) {
        // in front of it stands 5 km or 5 m2, or a sum with 5 € or €5
        return /^\D*\d.*([a-zµ]\^?[23]|[a-zµ°²³])$|\d\s*[$€£¥]|(^|[^a-z])[$€£¥]\s*\d/i.test(what) && !/\b(?:sq|square|cu|cubic)$/i.test(what) ? what + " to " : all })
}

// what qalc is told beside the sum: into one unit it gives one number (5 km to miles is not miles + yards + inches). Not into two,
// as in to ft lb: then it would answer 5 J in lb·ft²/s², which now gets no answer at all
// And a sum in euros is answered in euros: qalc turns money into the system's own, pounds on an English one (a "to" still wins)
function options(q) {
    return (/(\sto\s|->|→)\s*[a-zà-ÿ]+$/i.test(q) ? ["-set", "conv none"] : [])
        .concat(/€|(^|[^a-z])(eur|euros?)(?![a-z])/i.test(q) ? ["-set", "curconv off"] : [])
}

// `said`: everything qalc prints about it, not only the answer
function sense(asked, said) {
    var lines = String(said).split("\n")
    // it says so in the language of the system: "Did you mean … (instead of …)?", and 5 / 0 = 5 / 0
    if (lines.some(function(l) { return /^(error|erreur|Fehler|fout|fel|ошибка|错误|錯誤) ?:|Did you mean|\)\?$|Empty expression|Division by zero| \/ 0$/.test(l) })) return false
    // before the answer to 80 + 15%, 20 °C + 5 °C or 1/2x it asks once how that is meant, with examples and an empty line behind them
    var line = String(said).trim().split("\n\n").pop().split("\n").find(function(l) { return / [=≈] /.test(l) })
    if (!line) return false
    line = line.replace(/^[^=≈]*[?:] /, "")
    // words it knows stay whole; others are taken apart letter by letter and multiplied: then there are more products than were typed.
    // The same goes for the unit it is wanted in: 5 m to pieds. But 100 to factors is 2² × 5²
    var to = /\sto\s+(\S.*)$/i.exec(asked), end = line.split(/ [=≈] /).pop().replace(/·rad\b/g, "")
    if (to && !/^(base|optimal|best|mixed|polar)\b/i.test(to[1]) && products(end.replace(/ × (?=\d)/g, " ")) > typed(to[1]) && (spelt(end) !== spelt(to[1]) || /\(/.test(end))) return false
    return products(line.split(/ [=≈] /)[0].replace(/ radians\b/g, "")) <= typed(asked)       // it adds the radians to cos(pi) itself
}
function spelt(s) { return s.replace(/[^a-z]/gi, "").split("").sort().join("") }         // A·V is the VA one asked for
function many(s, r) { return (s.match(r) || []).length }
function products(s) { return many(s, /[·×]/g) + many(s, /[a-zµ] (?=[a-zµ])/gi) }
function typed(s) {
    s = String(s).replace(/\s+(to|in|en)\s+.*$/i, "")
    return many(s, /[*×·]/g) + many(s, /[\w.)°]\s+(?=[\w.(°])/g) + many(s, /[\d)](?=[a-zµ°(])/gi) + many(s, /\)(?=\d)/g)
        + 2 * many(s, /%/g) + many(s, /\b[kMGTm]?(Wh|Ah|Nm)\b/g)          // 80 + 15% is read as 80 × (115 × percent), kWh as kilowatt·hour
        + many(s, /(^|[^\w\s.])\s*[$€£¥]\s*(?=\d)/g)                     // $50 as dollar × 50, but not 12 € 50
}

// the answer as it is shown
function plain(answer) { return String(answer).trim().replace(/"(\d{4}-\d\d-\d\d)(?:T([\d:]+))?"/g, function(all, d, t) { return t ? d + " " + t : d }) }
