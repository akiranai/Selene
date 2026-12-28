.pragma library
// The launcher's file search (tests: scripts/check-files.sh). fd finds, this asks and sorts.
.import "search-logic.js" as Search

// what to run for a text typed after "/". Words are taken literally ("c++" is not a pattern) and all must
// match. "~/x y" or "/etc/x" looks from that folder; a word starting with "." shows hidden files too.
function ask(query, root, home, hidden) {
    var q = String(query).trim(), base = root, path = q.replace(/^~(?=\/|$)/, home)
    if (path[0] === "/" ) {
        var cut = path.lastIndexOf("/"), dir = path.slice(0, cut) || "/"
        base = dir; q = path.slice(cut + 1)
    }
    var w = q.split(/\s+/).filter(function(x) { return x })
    var cmd = ["fd", "--fixed-strings", "--ignore-case", "--absolute-path", "--color", "never", "--max-results", "3000", "--type", "f", "--type", "d", "--type", "l"]
    if (hidden || w.some(function(x) { return x[0] === "." })) cmd.push("--hidden", "--exclude", ".git")
    if (!w.length) cmd.push("--max-depth", "1")
    for (var i = 1; i < w.length; i++) cmd.push("--and", w[i])
    return cmd.concat(["--", w[0] || "", base])
}

// fd's lines → [{ path, name, dir, folder }], best first: the name itself, then its start, a word in it,
// anywhere; then the one nearest to the top folder
function sort(lines, query, home, limit) {
    var last = String(query).trim(), out = []
    if (/^[~\/]/.test(last)) last = last.slice(last.lastIndexOf("/") + 1)
    var q = Search.fold(last), first = Search.fold(last.split(/\s+/)[0])
    lines.forEach(function(p) {
        if (!p) return
        var folder = p.length > 1 && p[p.length - 1] === "/", full = folder ? p.slice(0, -1) : p, cut = full.lastIndexOf("/")
        var name = full.slice(cut + 1), n = Search.fold(name), stem = n.replace(/\.[^.]+$/, "")
        var s = !q ? 0 : n === q || stem === q ? 5 : n.indexOf(q) === 0 ? 4 : n.indexOf(first) === 0 ? 3 : Search.words(n).some(function(w) { return w.indexOf(first) === 0 }) ? 2 : 1
        out.push({ path: full, name: name, dir: (full.slice(0, cut) || "/").replace(home, "~"), folder: folder, s: s, d: full.split("/").length })
    })
    out.sort(function(a, b) { return b.s - a.s || a.d - b.d || (b.folder - a.folder) || a.name.length - b.name.length || (a.path < b.path ? -1 : 1) })
    return out.slice(0, limit || 60)
}
