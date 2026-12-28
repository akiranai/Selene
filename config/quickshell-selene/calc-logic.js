.pragma library
// calc-logic.js - the launcher's sums: what is typed → what qalc is asked, and whether its answer means anything.
// qalc always answers something: it takes "hello" for hour × e × litre × litre × byte. scripts/check-calc.sh.

// `comma`: a single comma before three digits is a decimal one too (French), else it parts the thousands
function ask(typed, comma) {
    var q = String(typed).trim()
    if (!/[a-z]\s*\(/i.test(q)) {                                        // in gcd(12,18) the comma parts two numbers
        q = q.replace(/\d{1,3}(?:,\d{3}){2,}(?!\d)/g, function(n) { return n.replace(/,/g, "") })
        if (!comma) q = q.replace(/(^|[^\d.,])([1-9]\d{0,2}),(\d{3})(?![\d,])/g, "$1$2$3")
        q = q.replace(/(\d),(?=\d)/g, "$1.")
    }
    return q.replace(/(^|[^\w.])(\d[\d.]*)(\s*)x(\s*)(?=[\d.])/gi, function(all, before, n, a, b) { return n === "0" && !a && !b ? all : before + n + " * " })      // 7 x 6, not 0x1f
        .replace(/%\s*(?:of|de)\s+/gi, "% * ")
        .replace(/\bkm\/?h\b|\bkph\b/gi, "km/h")
        .replace(/(\d)\s*°?\s*([CF])\s+(to|in|en)\s+°?\s*([CF])$/i, function(all, n, a, w, b) { return n + " °" + a.toUpperCase() + " to °" + b.toUpperCase() })
}

// `said`: everything qalc prints about it, not only the answer
function sense(asked, said) {
    var lines = String(said).split("\n")
    if (lines.some(function(l) { return /^error:|Did you mean|Empty expression|Division by zero/.test(l) })) return false
    var line = lines.find(function(l) { return / [=≈] /.test(l) })
    if (!line) return false
    // words it knows stay whole; others are taken apart letter by letter and multiplied: then there are more products than were typed
    return products(line.replace(/^.*\? /, "").split(/ [=≈] /)[0]) <= typed(asked)
}
function many(s, r) { return (s.match(r) || []).length }
function products(s) { return many(s, /[·×]/g) + many(s, /[a-zµ] (?=[a-zµ])/gi) }
function typed(s) {
    s = String(s).replace(/\s+(to|in|en)\s+.*$/i, "")
    return many(s, /[*×·]/g) + many(s, /[\w.)°]\s+(?=[\w.(°])/g) + many(s, /[\d)](?=[a-zµ°(])/gi) + many(s, /\)(?=\d)/g)
        + 2 * many(s, /%/g) + many(s, /\b[kMGTm]?(Wh|Ah|Nm)\b/g)          // 80 + 15% is read as 80 × (115 × percent), kWh as kilowatt·hour
}

// the answer as it is shown
function plain(answer) { return String(answer).trim().replace(/"(\d{4}-\d\d-\d\d)(?:T([\d:]+))?"/g, function(all, d, t) { return t ? d + " " + t : d }) }
