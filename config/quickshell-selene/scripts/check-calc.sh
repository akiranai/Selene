#!/usr/bin/env bash
# check-calc.sh - calc-logic.js: what is typed, what qalc is asked, which answers mean something.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
# what the installed qalc really says about some of them (left out without it)
real() {
    command -v qalc >/dev/null || return 0
    python3 - <<'P'
import json, subprocess
for q, want in [("7 * 6", True), ("12 kg to lb", True), ("3 kWh to J", True), ("2 weeks to days", True), ("1/3", True), ("pi", True), ("60 mph", True), ("1 lightyear to km", True), ("sqrt(16)+2", True), ("10!", True), ("20 °C to °F", True), ("80 + 15%", True), ("log(100)", True), ("2(3+4)", True), ("kWh to J", True), ("9.81 m/s^2 * 3 s", True), ("5 mod 3", True), ("today + 3 days", True), ("2pi", True), ("c", True), ("(2+3)(4+5)", True),
                ("hello", False), ("foo bar 3", False), ("3 apples", False), ("5/0", False), ("sin", False), ("speed of light", False), ("tea", False), ("abc", False), ("1 light year to km", False), (")))(", False)]:
    said = subprocess.run(["qalc", "-set", "prec 12", "--", q], stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=10).stdout
    print("is(%s, sense(%s, %s), %s)" % (json.dumps("qalc: " + q), json.dumps(q), json.dumps(said), json.dumps(want)))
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
is("x between numbers",           [ask("7 x 6"), ask("3x4"), ask("2.5X4")], ["7 * 6", "3 * 4", "2.5 * 4"])
is("x as an unknown",             [ask("2x+3=7"), ask("x^2=4")], ["2x+3=7", "x^2=4"])
is("hexadecimal",                 ask("0x1f + 1"), "0x1f + 1")
is("per cent of",                 [ask("20% of 50"), ask("15 % de 80")], ["20% * 50", "15 % * 80"])
is("kmh",                         [ask("100 kmh to mph"), ask("100 km/h to mph"), ask("90 kph in m/s")], ["100 km/h to mph", "100 km/h to mph", "90 km/h in m/s"])
is("degrees",                     [ask("20 C to F"), ask("68°f in c"), ask("-5 °C to °F")], ["20 °C to °F", "68 °F to °C", "-5 °C to °F"])
is("odd input",                   [ask(""), ask(null), ask("月")], ["", "null", "月"])

is("numbers mean something",      sense("1/3", "1 / 3 ≈ 0.333333333333"), true)
is("a constant",                  [sense("pi", "pi ≈ 3.14159265359"), sense("c", "SpeedOfLight = 299.792458 km/ms"), sense("golden", "golden = (√(5) + 1) / 2 ≈ 1.61803398875")], [true, true, true])
is("units",                       [sense("12 kg to lb", "12 kilograms ≈ 26 lb + 7.28754339496 oz"), sense("12kg to lb", "12 kilograms ≈ 26 lb"), sense("mile to km", "mile = 1.609344 km")], [true, true, true])
is("joined units",                [sense("3 kWh * 0.25 EUR", "(3 kilowatt·hours) × (0.25 EUR) = 2.7 MJ·€"), sense("20 Ah", "20 ampere·hours = 72 kC")], [true, true])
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
is("divided by nought",           sense("5/0", "warning: Division by zero.\n5 / 0 = 5 / 0"), false)
is("no answer",                   [sense("1", ""), sense("", "")], [false, false])

is("dates without quotes",        [plain("\"2026-12-26\"\n"), plain("\"2026-12-26T21:36:50\""), plain("−2")], ["2026-12-26", "2026-12-26 21:36:50", "−2"])
J
