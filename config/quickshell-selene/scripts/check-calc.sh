#!/usr/bin/env bash
# check-calc.sh - calc-logic.js: what is typed, what qalc is asked, which answers mean something.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
# what the installed qalc really says about some of them (left out without it)
real() {
    command -v qalc >/dev/null || return 0
    python3 - <<'P'
import json, os, subprocess
for q, want in [("7 * 6", True), ("12 kg to lb", True), ("3 kWh to J", True), ("2 weeks to days", True), ("1/3", True), ("pi", True), ("60 mph", True), ("1 lightyear to km", True), ("sqrt(16)+2", True), ("10!", True), ("20 °C to °F", True), ("80 + 15%", True), ("log(100)", True), ("2(3+4)", True), ("kWh to J", True), ("9.81 m/s^2 * 3 s", True), ("5 mod 3", True), ("today + 3 days", True), ("2pi", True), ("c", True), ("(2+3)(4+5)", True), ("cos(pi)", True), ("atan2(1,1)", True), ("$50 * 3", True), ("(2+1/4) in to mm", True), ("5 km to miles", True),
                ("hello", False), ("foo bar 3", False), ("3 apples", False), ("5/0", False), ("sin", False), ("speed of light", False), ("tea", False), ("abc", False), ("1 light year to km", False), (")))(", False), ("5 m to pieds", False)]:
    said = subprocess.run(["qalc", "-set", "prec 12", "--", q], stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=10).stdout
    print("is(%s, sense(%s, %s), %s)" % (json.dumps("qalc: " + q), json.dumps(q), json.dumps(said), json.dumps(want)))
# what a stricter look at the answer once took for nonsense, or let through
for q, want in [("100 to factors", True), ("3+4i to polar", True), ("5 W to VA", True), ("50 € + 21% to $", True), ("20 °C + 5 °C", True), ("1/2x", True), ("12 € 50", False), ("€5 to rand", False), ("hello + 5%", False)]:
    said = subprocess.run(["qalc", "-set", "prec 12", "--", q], stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=10).stdout
    print("is(%s, sense(%s, %s), %s)" % (json.dumps("qalc: " + q), json.dumps(q), json.dumps(said), json.dumps(want)))
# one number, not miles + yards + inches: what qalc really answers when told so
for q, want in [("5 km to miles", "3.10685596119 mi"), ("200 min to h", "3.33333333333 h")]:
    a = subprocess.run(["qalc", "-t", "-set", "prec 12", "-set", "conv none", "--", q], stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=10).stdout.strip()
    print("is(%s, %s, %s)" % (json.dumps("qalc, one number: " + q), json.dumps(a), json.dumps(want)))
# euros stay euros, on an English system too
a = subprocess.run(["qalc", "-t", "-set", "prec 12", "-set", "curconv off", "--", "50 € * 3"], stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=10, env={"PATH": "/usr/bin", "HOME": os.environ["HOME"], "LANG": "en_GB.UTF-8"}).stdout.strip()
print("is(%s, %s, %s)" % (json.dumps("qalc: euros stay euros"), json.dumps(a), json.dumps("€150")))
P
}
{ cat <<'J'; real; } | bash scripts/js-check.sh calc-logic.js
is("a plain sum",                 ask(" 2+3 "), "2+3")
is("a decimal comma",             ask("12,5 * 2"), "12.5 * 2")
is("thousands",                   ask("1,000,000 / 3"), "1000000 / 3")
is("thousands, English",          ask("1,250 + 1"), "1250 + 1")
is("three decimals, French",      ask("1,250 + 1", true), "1.250 + 1")
is("nought comma, English",       ask("0,125 * 8"), "0.125 * 8")
is("commas of a function stay",   ask("gcd(12, 18)") + ask("gcd(12,18)"), "gcd(12, 18)gcd(12,18)")
is("a German system",             [ask("1.250 + 1", true, true), ask("1,250 + 1", true, true), ask("12.5 * 2", true, true)], ["1250 + 1", "1.250 + 1", "12.5 * 2"])
is("one and a half, with x",      [ask("5 1/2 x 3 1/4"), ask("3 5/4")], ["(5+1/2) * (3+1/4)", "3 5/4"])
is("kelvin",                      [ask("100 C in K"), ask("300 K to C")], ["100 °C to K", "300 K to °C"])
is("in, where to is meant",       ["3 kg en lb", "100 m2 in ft2", "20 € in $", "€20 in $", "50 € + 21% in $"].map(into), ["3 kg to lb", "100 m2 to ft2", "20 € to $", "€20 to $", "50 € + 21% to $"])
is("in, where an inch is meant",  ["5 in", "3 in 1", "5 in to cm", "5 sq in to cm^2"].map(into), ["5 in", "3 in 1", "5 in to cm", "5 sq in to cm^2"])
is("the inch in French",          into(ask("27 pouces en cm")), "27 inch to cm")
is("metres and feet in French",    [into(ask("20 mètres en km")), into(ask("3 kilomètres en m")), into(ask("6 pieds en m"))], ["20 meter to km", "3 kilometer to m", "6 feet to m"])
is("a number in another base",    ["255 in hex", "0x1f in bin", "8 en oct", "5 in bin ladder"].map(into), ["255 to hex", "0x1f to bin", "8 to oct", "5 in bin ladder"])
is("x between numbers",           [ask("7 x 6"), ask("3x4"), ask("2.5X4")], ["7 * 6", "3 * 4", "2.5 * 4"])
is("x as an unknown",             [ask("2x+3=7"), ask("x^2=4")], ["2x+3=7", "x^2=4"])
is("hexadecimal",                 ask("0x1f + 1"), "0x1f + 1")
is("per cent of",                 [ask("20% of 50"), ask("15 % de 80")], ["20% * 50", "15 % * 80"])
is("kmh",                         [ask("100 kmh to mph"), ask("100 km/h to mph"), ask("90 kph in m/s")], ["100 km/h to mph", "100 km/h to mph", "90 km/h in m/s"])
is("degrees",                     [ask("20 C to F"), ask("68°f in c"), ask("-5 °C to °F")], ["20 °C to °F", "68 °F to °C", "-5 °C to °F"])
is("x more than once",            ask("3 x 4 x 5"), "3 * 4 * 5")
is("thousands and decimals",      [ask("1.234,56"), ask("1,234.56"), ask("1.000.000 / 3"), ask("1.234.567,89")], ["1234.56", "1234.56", "1000000 / 3", "1234567.89"])
is("the same in French",          [ask("1.234,56", true), ask("1.000.000 / 3", true)], ["1234.56", "1000000 / 3"])
is("one and a half",              [ask("1 1/2"), ask("2 1/4 in to mm"), ask("1 10/3")], ["(1+1/2)", "(2+1/4) in to mm", "1 10/3"])
is("in is an inch for qalc",      [into(ask("5 km in miles")), into(ask("5 km en miles")), into(ask("5 in in cm"))], ["5 km to miles", "5 km to miles", "5 in to cm"])
is("a conversion gives one number", [options("5 km to miles").join(" "), options("5 km + 3 miles").join(" "), options("5 J to ft lb").join(" ")], ["-set conv none", "", ""])
is("euros stay euros", ["50 € * 3", "3 euros * 2", "20 EUR + 1", "$50 * 3", "europium * 2"].map(function(q) { return options(q).join(" ") }), ["-set curconv off", "-set curconv off", "-set curconv off", "", ""])
is("a speed in another one",      into(ask("90 km/h in m/s")), "90 km/h to m/s")
is("numbers of a function",       into(ask("max(1.5, 2.5)")), "max(1.5; 2.5)")
is("odd input",                   [ask(""), ask(null), ask("月")], ["", "null", "月"])

is("numbers mean something",      sense("1/3", "1 / 3 ≈ 0.333333333333"), true)
is("a constant",                  [sense("pi", "pi ≈ 3.14159265359"), sense("c", "SpeedOfLight = 299.792458 km/ms"), sense("golden", "golden = (√(5) + 1) / 2 ≈ 1.61803398875")], [true, true, true])
is("units",                       [sense("12 kg to lb", "12 kilograms ≈ 26 lb + 7.28754339496 oz"), sense("12kg to lb", "12 kilograms ≈ 26 lb"), sense("mile to km", "mile = 1.609344 km")], [true, true, true])
is("joined units",                [sense("3 kWh * 0.25 EUR", "(3 kilowatt·hours) × (0.25 EUR) = 2.7 MJ·€"), sense("20 Ah", "20 ampere·hours = 72 kC")], [true, true])
is("in another unit",             [sense("5 W to VA", "5 watts = 5 A·V"), sense("100 to factors", "100 = 2² × 5²"), sense("€5 to rand", "EUR × 5 ≈ £4.66 × rand()")], [true, true, false])
is("a price in two pieces",       sense("12 € 50", "(12 euros) × 50 = €600"), false)
var asks = "Please select interpretation of percentage addition.\n\n0 = Add percentage multiplied by 1/100\n(100 + 10% = 100 + (10 × 0.01) = 100.1)\n\n1 = Add percentage of original value (default)\n(100 + 10% = 100 × 110% = 110)\n\nPercentage interpretation: "
is("what it asks first is no answer", [sense("50 € + 21% to $", asks + "It has been 93 days since the exchange rates last were updated.\nDo you wish to update the exchange rates now? (50 EUR) × (121 × percent) ≈ $68.8369"), sense("hello + 5%", asks + "(hour × e liter·liter·bytes) × (105 × percent) ≈ 2.85419591988 B·h·L²")], [true, false])
is("hours and minutes",           sense("3 h 20 min + 45 min", "((3 hours) + (20 minutes)) + (45 minutes) = 4 h + 5 min"), true)
is("per cent",                    sense("15% * 80", "(15 × percent) × 80 = 12"), true)
is("money, with old rates",       sense("100 usd to eur", "It has been 89 days since the exchange rates last were updated.\nDo you wish to update the exchange rates now? 100 USD ≈ €87.8889"), true)
is("half typed",                  sense("2+", "warning: Misplaced operator(s) \"+\" ignored\n2 = 2"), true)
is("an equation",                 sense("x^2=4", "warning: Unknown variables (e.g. x, y, z) are by default assumed real. Assumptions can be changed using the \"assume\" command.\n(x²) = 4\nx = 2 or x = −2"), true)
is("functions",                   [sense("sqrt(pi)", "sqrt(pi) ≈ 1.77245385091"), sense("sin(30 deg)", "sin(30 degrees) = 0.5")], [true, true])
is("words are no sum",            [sense("hello", "warning: Did you mean \"hecto\" (instead of \"hello\")?\nhour × e liter·liter·bytes ≈ 2.71828182846 B·h·L²"), sense("tea", "tonne × e ares ≈ 2.71828182846 a·t"), sense("abc", "attobarn × SpeedOfLight = 0.0299792458 pm³/s")], [false, false, false])
is("nor with a number",           [sense("foo bar 3", "femtobyte·byte·bar × 3 = 3 femtobar·B²"), sense("3 apples", "error: \"p\" is not a valid variable/function/unit.\n3 are·picoliters × e seconds ≈ 815.484548538 fs·m⁵")], [false, false])
is("a function without its number", sense("sin", "error: You need at least 1 argument (Angle) in function sin().\nsin() = sin()"), false)
is("nothing between brackets",    sense("(", "warning: Empty expression in parentheses interpreted as zero.\n0 = 0"), false)
is("divided by nought",           [sense("5/0", "warning: Division by zero.\n5 / 0 = 5 / 0"), sense("5/0", "avertissement: Division par zéro.\n5 / 0 = 5 / 0")], [false, false])
is("angles",                      [sense("cos(pi)", "cos(pi radians) = −1"), sense("atan2(1,1)", "atan2(1, 1) = π / 4 ≈ 0.785398163397")], [true, true])
is("money before its number",     sense("$50 * 3", "(USD × 50) × 3 ≈ £113.0933"), true)
is("a unit it does not know",     sense("5 m to pieds", "5 meters ≈ 5.85498315243(eπ ds·m) / s"), false)
is("no answer",                   [sense("1", ""), sense("", "")], [false, false])

is("dates without quotes",        [plain("\"2026-12-26\"\n"), plain("\"2026-12-26T21:36:50\""), plain("−2")], ["2026-12-26", "2026-12-26 21:36:50", "−2"])
J
