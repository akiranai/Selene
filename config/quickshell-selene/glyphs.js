// The glyph picker's set, also searched by the launcher: {g: glyph, n: English name, f: French name, w: more words to find it by};
// a glyph that is an emoji too has only words here, its names are in emoji.js
.pragma library
.import "emoji.js" as Emoji
.import "search-logic.js" as Search
var list = [
    {g:"★",n:"full star",f:"étoile pleine",w:"black cosmic favorite favori"}, {g:"☆",n:"empty star",f:"étoile vide",w:"outline white contour favori"}, {g:"✦",n:"four-pointed star",f:"étoile à quatre branches",w:"sparkle etincelle"},
    {g:"✧",n:"empty four-pointed star",f:"étoile à quatre branches vide",w:"sparkle outline etincelle contour"}, {g:"☾",n:"waning crescent",f:"dernier croissant de lune",w:"moon left selene luna gauche"}, {g:"☽",n:"waxing crescent",f:"premier croissant de lune",w:"moon right selene luna droite"},
    {g:"🌙",n:"crescent moon selene"}, {g:"🌑",n:"new moon dark"}, {g:"🌕",n:"full moon"}, {g:"🌛",n:"first quarter moon face"},
    {g:"🌜",n:"last quarter moon face"}, {g:"⭐",n:"star emoji"}, {g:"🌟",n:"glowing star"}, {g:"💫",n:"dizzy stars"},
    {g:"✨",n:"sparkles magic"}, {g:"☄️",n:"comet"}, {g:"🪐",n:"planet saturn ringed"}, {g:"🌌",n:"milky way galaxy nebula"},
    {g:"🔮",n:"crystal ball fortune"}, {g:"☀️",n:"sun"}, {g:"☁️",n:"cloud"}, {g:"❄️",n:"snowflake cold"}, {g:"⚡",n:"lightning bolt zap"},
    {g:"🌈",n:"rainbow"}, {g:"🔥",n:"fire flame hot"}, {g:"💧",n:"droplet water"}, {g:"🌊",n:"wave ocean"},
    {g:"♥",n:"heart"}, {g:"♡",n:"empty heart",f:"cœur vide",w:"outline love amour contour"}, {g:"❤️",n:"red heart love"}, {g:"🧡",n:"orange heart"}, {g:"💛",n:"yellow heart"},
    {g:"💚",n:"green heart"}, {g:"💙",n:"blue heart"}, {g:"💜",n:"purple heart"}, {g:"🤍",n:"white heart"}, {g:"🖤",n:"black heart"},
    {g:"💔",n:"broken heart"}, {g:"💕",n:"two hearts"}, {g:"😀",n:"grin happy smile"}, {g:"😄",n:"smile happy"}, {g:"😊",n:"blush smile"},
    {g:"🙂",n:"slight smile"}, {g:"😉",n:"wink"}, {g:"😍",n:"heart eyes love"}, {g:"🥰",n:"smiling hearts love"}, {g:"😎",n:"cool sunglasses"},
    {g:"🤔",n:"thinking hmm"}, {g:"😢",n:"cry sad tear"}, {g:"😭",n:"sob cry loud"}, {g:"😤",n:"huff angry steam"}, {g:"😡",n:"angry rage mad"},
    {g:"🥺",n:"pleading puppy eyes"}, {g:"😴",n:"sleep zzz"}, {g:"🤯",n:"mind blown exploding"}, {g:"🥳",n:"party celebrate"}, {g:"😈",n:"devil smirk"},
    {g:"💀",n:"skull death dead"}, {g:"👻",n:"ghost boo"}, {g:"👍",n:"thumbs up good yes"}, {g:"👎",n:"thumbs down bad no"}, {g:"👌",n:"ok perfect"},
    {g:"✌️",n:"peace victory"}, {g:"🙏",n:"pray thanks please"}, {g:"👏",n:"clap applause"}, {g:"🙌",n:"raise hands praise"}, {g:"💪",n:"muscle strong flex"},
    {g:"🫶",n:"heart hands love"}, {g:"🤝",n:"handshake deal"}, {g:"👋",n:"wave hello bye"}, {g:"🐱",n:"cat face"}, {g:"🦊",n:"fox"}, {g:"🐺",n:"wolf"},
    {g:"🐉",n:"dragon"}, {g:"🦋",n:"butterfly"}, {g:"🕊️",n:"dove bird peace"}, {g:"☕",n:"coffee tea hot"}, {g:"🍵",n:"green tea matcha"},
    {g:"🍰",n:"cake dessert"}, {g:"🍜",n:"ramen noodles"}, {g:"💻",n:"laptop computer"}, {g:"⌨️",n:"keyboard"}, {g:"🎮",n:"game controller"},
    {g:"🎧",n:"headphones music"}, {g:"💎",n:"gem diamond crystal vision"}, {g:"🗝️",n:"key old"}, {g:"📜",n:"scroll parchment"}, {g:"⚙️",n:"gear settings cog"},
    {g:"✅",n:"check done yes tick"}, {g:"❌",n:"cross no wrong x"}, {g:"⚠️",n:"warning caution"}, {g:"💡",n:"idea lightbulb"},
    {g:"→",n:"arrow right",f:"flèche droite"}, {g:"←",n:"arrow left",f:"flèche gauche"}, {g:"↑",n:"arrow up",f:"flèche haut"}, {g:"↓",n:"arrow down",f:"flèche bas"}, {g:"↔",n:"arrow leftright"},
    {g:"↺",n:"arrow turning left",f:"flèche tournant à gauche",w:"refresh ccw loop undo annuler rotation"}, {g:"↻",n:"arrow turning right",f:"flèche tournant à droite",w:"refresh cw reload redo recharger rotation"}, {g:"➜",n:"thick arrow right",f:"flèche épaisse droite",w:"heavy"}, {g:"▶",n:"play triangle right"}, {g:"◀",n:"triangle left"},
    {g:"∞",n:"infinity",f:"infini"}, {g:"±",n:"plus or minus",f:"plus ou moins"}, {g:"×",n:"times",f:"fois",w:"multiply multiplier croix"}, {g:"÷",n:"divided by",f:"divisé par",w:"divide division"}, {g:"≈",n:"almost equal",f:"presque égal",w:"approx environ"},
    {g:"≠",n:"not equal",f:"différent de",w:"unequal pas egal"}, {g:"≤",n:"less or equal",f:"inférieur ou égal",w:"smaller plus petit"}, {g:"≥",n:"greater or equal",f:"supérieur ou égal",w:"bigger plus grand"}, {g:"°",n:"degree",f:"degré",w:"temperature"}, {g:"π",n:"pi",f:"pi",w:"math"},
    {g:"Σ",n:"sigma",f:"sigma",w:"sum somme"}, {g:"√",n:"square root",f:"racine carrée",w:"math"}, {g:"∆",n:"delta",f:"delta",w:"change triangle difference"}, {g:"©",n:"copyright"}, {g:"®",n:"registered"},
    {g:"™",n:"trademark"}, {g:"§",n:"section",f:"paragraphe",w:"law loi"}, {g:"•",n:"bullet",f:"puce",w:"dot point"}, {g:"…",n:"ellipsis",f:"points de suspension",w:"dots"}, {g:"€",n:"euro",f:"euro",w:"currency money monnaie argent"},
    {g:"$",n:"dollar",f:"dollar",w:"currency money monnaie argent"}, {g:"¥",n:"yen",f:"yen",w:"yuan currency money monnaie argent"}, {g:"№",n:"number sign",f:"numéro",w:"numero nombre"}
]

// everything the pickers offer: Selene's own glyphs, then every emoji (emoji.js, French and English)
// → { g, n, f, k: words to search, c: group (-1 = glyph), t: with a skin tone }
var all = (function() {
    var at = {}, own = []
    Emoji.list.forEach(function(e) { at[e.g.replace(/\ufe0f/g, "")] = e })
    list.forEach(function(x) {
        var e = at[x.g.replace(/\ufe0f/g, "")], k = " " + Search.words(Search.fold([x.n, x.f || "", x.w || ""].join(" "))).join(" ")
        if (e) e.k += k; else own.push({ g: x.g, n: x.n, f: x.f, k: k, c: -1 })
    })
    return own.concat(Emoji.list)
})()
function find(query, limit) { return Search.quick(query, all, limit) }
function named(e, french) { return french ? e.f : e.n }
