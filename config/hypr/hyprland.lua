-- This is an example Hyprland Lua config file.
-- Refer to the wiki for more information.
-- https://wiki.hypr.land/Configuring/Start/

-- Please note not all available settings / options are set here.
-- For a full list, see the wiki

-- You can (and should!!) split this configuration into multiple files
-- Create your files separately and then require them like this:
-- require("myColors")


------------------
---- MONITORS ----
------------------

-- See https://wiki.hypr.land/Configuring/Basics/Monitors/
hl.monitor({
    output   = "DP-2",
    mode     = "3440x1440@144",
    position = "0x1440",
    scale    = 1,
})
hl.monitor({
    output   = "DP-1",
    mode     = "2560x1440@143.86",
    position = "440x0",
    scale    = 1,
})
-- Fallback for any other connected output
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

-- Which screen is which: the main one (workspaces 1-10, games) first. Settings, Screens writes another
-- order to screen-order, one name per line; scripts/workspace-switch.sh reads the same file.
local screens = { "DP-2", "DP-1" }
do
    local f = io.open(os.getenv("HOME") .. "/.config/selene/screen-order")
    if f then
        local mine = {}
        for name in f:lines() do if name:match("^[%w_.-]+$") then mine[#mine + 1] = name end end
        f:close()
        if #mine > 0 then screens = mine end
    end
end

-- The layout chosen in Settings, Screens (scripts/screens.py writes it): it wins over the blocks above
do
    local mine = os.getenv("HOME") .. "/.config/selene/screens.lua"
    local f = io.open(mine)
    if f then f:close(); pcall(dofile, mine) end
end

---------------------
---- MY PROGRAMS ----
---------------------

-- Set programs that you use
local terminal    = "kitty"
local fileManager = "sh -c 'command -v luciole >/dev/null && exec luciole || exec kitty --class yazi -e yazi'"  -- Luciole (AUR luciole-git), else Yazi
local termFiles   = "kitty --class yazi -e yazi"  -- Yazi in kitty: Super+Shift+E
local menu        = "wofi --show drun"


-------------------
---- AUTOSTART ----
-------------------

-- See https://wiki.hypr.land/Configuring/Basics/Autostart/

-- XWayland primary monitor = the ultrawide. Wine/Proton games (Diablo III via Battle.net,
-- Valheim…) open on the X11 primary and only list ITS resolutions; with none set, XWayland
-- puts the other screen at 0,0 and games pick that one. The flag resets whenever outputs change
-- (hotplug, DPMS wake, XWayland restart), so re-assert it on those events too.
local function setXPrimary()
    hl.exec_cmd("bash -c 'sleep 1; xrandr --output " .. screens[1] .. " --primary'")
end
hl.on("monitor.added", setXPrimary)
hl.on("monitor.layout_changed", setXPrimary)
-- laptop: a monitor pulled out while the lid is shut must not leave every screen off
-- and the layout kept for the screens now plugged in comes back
local screensApply = "python3 ~/.config/quickshell/selene/scripts/screens.py apply"
hl.on("monitor.added", function() hl.exec_cmd(screensApply) end)
hl.on("monitor.removed", function() hl.exec_cmd("bash -c '~/.config/hypr/scripts/lid.sh check; " .. screensApply .. "'") end)
-- the workspace you were on follows you to the screen that stays
pcall(dofile, (os.getenv("XDG_CONFIG_HOME") or os.getenv("HOME") .. "/.config") .. "/hypr/unplugged.lua")

hl.on("hyprland.start", function()
    setXPrimary()
    -- Wallpaper: awww daemon (renamed from swww). hyprpaper is no longer used.
    -- Per-monitor choices live in ~/.config/selene/selene.json (wallpapersByScreen),
    -- set via Selene Control ▸ Apparence; apply-wallpapers.sh restores them at login.
    -- A "we:<id>" choice is a Wallpaper Engine live wallpaper (linux-wallpaperengine);
    -- kill any orphaned renderers so apply-wallpapers.sh can respawn them cleanly.
    hl.exec_cmd("bash -c 'pkill -x hyprpaper; pkill -f \"^[^ ]*linux-wallpaperengine \"; awww-daemon &'")
    hl.exec_cmd("bash -c '~/.config/hypr/scripts/apply-wallpapers.sh'")
    hl.exec_cmd("xdg-desktop-portal-hyprland")
    -- hypridle: drives idle-lock + lock-on-sleep via Selene's QML lock (was never autostarted →
    -- the session never auto-locked). lock_cmd/before_sleep_cmd live in hypridle.conf.
    hl.exec_cmd("hypridle")
    -- Guard the config BEFORE qs starts: restore selene.json from its .bak if it's corrupt, so
    -- Quickshell's onLoadFailed can't overwrite a bad file with defaults (wiping all settings).
    -- QSG_RENDER_LOOP=threaded: qs defaulted to the basic loop (render+animations on
    -- the main thread) → choppy "30fps" animations on the NVIDIA/dual-monitor setup.
    -- (Quickshell has its OWN built-in crash recovery — it self-restarts on crash with a <10s
    -- crash-loop guard — so no external supervisor is needed or wanted here.)
    hl.exec_cmd("bash -c '~/.config/hypr/scripts/selene-config-guard.sh; exec env QSG_RENDER_LOOP=threaded qs -c selene -n'")  -- -n: never duplicate (duplicates made qs ipc clients hang forever)
    -- SeleneSync (RGB controller, ~/.local/bin = release build of aki-rgb): spawns its
    -- embedded OpenRGB server, streams the K70/Katana natively, and feeds the bar's
    -- SyncWidget over selenesync.sock. Window closes to tray.
    hl.exec_cmd("sh -c '[ -x \"$HOME/.local/bin/selenesync\" ] && exec \"$HOME/.local/bin/selenesync\"'")
    -- XEmbed→SNI bridge: Selene's tray (SystemTray.items) is an SNI/DBus host only.
    -- Native SNI apps (Vesktop, 1Password) register fine, but Wine/Proton apps launched
    -- via Faugus (e.g. Battle.net) only emit a legacy XEmbed X11 systray icon. xembedsniproxy
    -- claims _NET_SYSTEM_TRAY_S0 and re-exposes those icons as SNI items so they show in the bar.
    hl.exec_cmd("xembedsniproxy")
    -- Input method for Japanese (Mozc); stays idle until Super+Alt+Space reaches 日本語
    hl.exec_cmd("sh -c 'command -v fcitx5 >/dev/null && exec fcitx5 -d --replace'")
    -- mako disabled: Selene's NotificationLayer (Quickshell NotificationServer) now owns
    -- org.freedesktop.Notifications. Re-enabling mako would re-claim the bus and block Selene.
    -- hl.exec_cmd("mako")
    -- Clipboard history daemon
    hl.exec_cmd("bash -c 'wl-paste --type text  --watch cliphist store'")
    hl.exec_cmd("bash -c 'wl-paste --type image --watch cliphist store'")
    -- Persist XWayland clipboard after focus leaves X11 apps (Wine, Steam, etc.)
    hl.exec_cmd("wl-clip-persist --clipboard regular")
end)


-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Environment-variables/

hl.env("XCURSOR_SIZE", "24")
hl.env("XCURSOR_THEME", "Selene-cursors")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_THEME", "Selene-cursors")

-- dynamic-cursors plugin (rotate/tilt/stretch pose + shake-to-magnify). Built by hand
-- against the system headers (quickshell-selene/scripts/build-dynamic-cursors.sh) —
-- rebuild after every Hyprland upgrade. A missing file just skips. Options are pushed at shell start by Selene
-- (Effects.applyDynCursors via `hyprctl eval`), not set here.
local dynCur = (os.getenv("HOME") or "") .. "/.local/share/hyprland-plugins/dynamic-cursors.so"
local dynF = io.open(dynCur)
if dynF then dynF:close(); hl.plugin.load(dynCur) end

-- hyprimate plugin (window open/close animations). Selene's effects ship as
-- hyprimate effect packages in ~/.config/hypr/effects/<name>/effect.json (GLSL, no
-- compiled code of ours). The .so is built from github.com/JustinBacher/hyprimate
-- (see quickshell-selene/scripts/build-hyprimate.sh) — rebuild after every Hyprland upgrade. A missing
-- file just skips, and Hyprland's native popin/fade animations take over.
local HOME     = os.getenv("HOME") or ""
local hyprimate = HOME .. "/.local/share/hyprland-plugins/hyprimate.so"
local imF = io.open(hyprimate)
if imF then imF:close(); hl.plugin.load(hyprimate) end

-- Did dynamic-cursors ACTUALLY load? After a Hyprland upgrade a stale .so fails
-- hl.plugin.load silently, and pushing plugin.* keys below would flood configerrors
-- with "unknown config key". get_loaded_plugins is new in 0.56.
local dynLoaded, imLoaded = false, false
for _, p in ipairs(hl.get_loaded_plugins()) do
    if p.name == "dynamic-cursors" then dynLoaded = true end
    if p.name == "hyprimate" then imLoaded = true end
end

-- hyprimate: only Selene's open/close effects — no movement or workspace animation.
-- The choice + durations come from selene.json (Settings ▸ Windows) at parse time, so
-- they apply at login before the shell runs; Effects.qml pushes live changes and the
-- palette (effect_parameters) through `hyprctl eval` afterwards. fxWay: season | each
-- (another one every time) | one (fxOpenEffect, fxCloseEffect) | none. An effect of
-- "none" disables that event → Hyprland's native popin/fade.
if imLoaded then
    local fx = { way = "season", open = "void", close = "void", openMs = 1000, closeMs = 1250, south = false }
    local function pkg(name)
        local path = HOME .. "/.config/hypr/effects/" .. name .. "/effect.json"
        local f = io.open(path)
        if f then f:close(); return path end
        return nil
    end
    pcall(function()
        local f = io.open(HOME .. "/.config/selene/selene.json")
        if not f then return end
        local j = f:read("a"); f:close()
        fx.way     = j:match('"fxWay"%s*:%s*"([%w_]+)"') or fx.way
        fx.open    = j:match('"fxOpenEffect"%s*:%s*"([%w_]+)"') or fx.open
        fx.close   = j:match('"fxCloseEffect"%s*:%s*"([%w_]+)"') or fx.close
        fx.openMs  = tonumber(j:match('"fxOpenMs"%s*:%s*([%d.]+)')) or fx.openMs
        fx.closeMs = tonumber(j:match('"fxCloseMs"%s*:%s*([%d.]+)')) or fx.closeMs
        fx.south   = (tonumber(j:match('"weatherLat"%s*:%s*(-?[%d.]+)')) or 0) < 0
        if j:match('"animations"%s*:%s*false') then fx.way = "none" end
    end)
    pcall(function()
        -- a folder for every look, as in Effects.qml (fxLooks)
        local all = { "void", "blossom", "butterflies-dance", "butterflies-spiral", "butterflies-flight", "aurora-crown", "aurora-wave",
                      "starlight", "stardust", "leaves-ring", "leaves-gust", "fireflies-circle", "fireflies-strands" }
        local function look(name)       -- "leaves" -> one of its looks
            local t = {}
            for _, l in ipairs(all) do if l == name or l:match("^(%w+)%-") == name then t[#t + 1] = l end end
            return #t > 0 and t[os.time() % #t + 1] or name
        end
        if fx.way == "season" then      -- the same as seasonOf() in paint-logic.js
            local n = (math.floor((tonumber(os.date("%m")) + 9) % 12 / 3) + (fx.south and 2 or 0)) % 4
            fx.open = look(({ "blossom", "fireflies", "leaves", "aurora" })[n + 1]); fx.close = fx.open
        elseif fx.way == "each" then
            local t = os.time(); fx.open = all[t % #all + 1]; fx.close = all[(t // 7 + 3) % #all + 1]
        elseif fx.way == "none" then fx.open = "none"; fx.close = "none"
        else fx.open = look(fx.open); fx.close = look(fx.close) end
    end)
    local function event(name, ms)
        local path = name ~= "none" and (pkg(name) or pkg("void")) or nil      -- a name from an older Selene
        return { enabled = path ~= nil, effect = path or "", style = "", effect_duration = ms }
    end
    hl.config({ plugin = { hyprimate = {
        window = {
            movement = { enabled = false },
            open     = event(fx.open,  fx.openMs),
            close    = event(fx.close, fx.closeMs),
        },
        workspace = { enabled = false },
    } } })
end

-- Selene's cursor-pose knobs, applied at CONFIG PARSE time from selene.json.
-- The plugin's `mode` option is parse-cached (its VariantValue string→enum map
-- reloads only on the config.reloaded event), so pushing it live via `hyprctl eval`
-- never lands — Selene runs `hyprctl reload` when the mode changes, and this block
-- makes the reload pick up the chosen values. Live knobs (lengths/limits/shake)
-- are still eval-pushed instantly by Effects.applyDynCursors.
local okDyn, errDyn = pcall(function()
    local f = io.open((os.getenv("HOME") or "") .. "/.config/selene/selene.json")
    if not f then return end
    local j = f:read("a"); f:close()
    local function num(k, d) return tonumber(j:match('"' .. k .. '"%s*:%s*([%d%.]+)')) or d end
    local function str(k, d) return j:match('"' .. k .. '"%s*:%s*"([%w_]+)"') or d end
    local function boolv(k, d) local v = j:match('"' .. k .. '"%s*:%s*(%a+)'); if v == nil then return d end; return v == "true" end
    if dynLoaded then
        hl.config({ plugin = { dynamic_cursors = {
            enabled = true,
            mode    = str("cursorDynMode", "rotate"),
            rotate  = { length = num("cursorRotateLength", 20) },
            tilt    = { full = num("cursorTiltFull", 60), limit = num("cursorTiltLimit", 5000) },
            stretch = { limit = num("cursorStretchLimit", 3000) },
            shake   = { enabled = boolv("cursorShake", true), ipc = true },
            hyprcursor = { nearest = 0 },
        } } })
    end
    -- pointer size from Settings — overrides the static 24 env set above so
    -- XWayland/legacy apps launched this session pick it up
    local csize = math.floor(num("cursorSize", 24))
    hl.env("XCURSOR_SIZE", tostring(csize))
    hl.env("HYPRCURSOR_SIZE", tostring(csize))
end)
if not okDyn then print("selene dynamic-cursors knobs failed: " .. tostring(errDyn)) end
-- portable: derive from $HOME so the config is shareable (no hardcoded user path)
local shotDir = (os.getenv("HOME") or "") .. "/Pictures/screenshots"
hl.env("XDG_SCREENSHOTS_DIR", shotDir)
hl.env("HYPRSHOT_DIR", shotDir)  -- hyprshot uses this, not XDG_SCREENSHOTS_DIR
local zed = io.open("/usr/bin/zeditor")          -- without Zed, programs keep their own default editor
if zed then
    zed:close()
    hl.env("EDITOR", "zeditor --wait")  -- git commit, crontab -e, Yazi… open Zed and wait for the file to close
    hl.env("VISUAL", "zeditor --wait")
end
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")  -- no KDE apps since 2026-12-06; plain Fusion via qt6ct
-- Japanese input (fcitx5 + Mozc). Wayland GTK/Qt/Firefox/kitty talk to fcitx5 through the
-- compositor (text-input-v3), so GTK_IM_MODULE / QT_IM_MODULE stay UNSET (setting them makes
-- the candidate window flicker). XMODIFIERS covers XWayland apps; QT_IM_MODULES gives Qt 6
-- the fcitx module as a fallback. Switching: Super+Alt+Space (scripts/keyboard-layout.sh).
hl.env("XMODIFIERS", "@im=fcitx")
hl.env("QT_IM_MODULES", "wayland;fcitx")


-----------------------
----- PERMISSIONS -----
-----------------------

-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Permissions/
-- Please note permission changes here require a Hyprland restart and are not applied on-the-fly
-- for security reasons

-- hl.config({
--   ecosystem = {
--     enforce_permissions = true,
--   },
-- })

-- hl.permission("/usr/(bin|local/bin)/grim", "screencopy", "allow")
-- hl.permission("/usr/(lib|libexec|lib64)/xdg-desktop-portal-hyprland", "screencopy", "allow")


-----------------------
---- LOOK AND FEEL ----
-----------------------

-- Refer to https://wiki.hypr.land/Configuring/Basics/Variables/
hl.config({
    general = {
        gaps_in          = 5,
        gaps_out         = 20,

        border_size      = 2,

        col              = {
            -- Comet border (Selene palette): white-hot head → starlight → cyan comet body
            -- → crystal → astral lavender → nebula/indigo deep-space trail, looping back via
            -- a faint astral. Tokens: moonstone/starlight/cyan/crystal/astral/nebula/indigo.
            active_border   = {
                colors = {
                    "rgba(F5EDE4FF)",   -- moonstone — white-hot comet head
                    "rgba(BFE3FFee)",   -- starlight
                    "rgba(8FD0FFcc)",   -- cyan — comet body (the energy glow)
                    "rgba(5B8FE699)",   -- crystal
                    "rgba(5A4A9C66)",   -- astral — lavender body
                    "rgba(3A2F6E33)",   -- nebula — violet trail
                    "rgba(141D4411)",   -- indigo — fading into deep space
                    "rgba(5A4A9C2E)",   -- faint astral — soft wrap back to the head
                },
                angle = 45
            },
            inactive_border = "rgba(141D44aa)",   -- indigo, theme-aligned
        },

        -- Set to true to enable resizing windows by clicking and dragging on borders and gaps
        resize_on_border = false,

        -- Tearing enabled globally; individual windows opt in via `immediate = true` window rule
        allow_tearing    = true,

        layout           = "dwindle",
    },

    decoration = {
        rounding         = 10,
        rounding_power   = 2,

        active_opacity   = 0.92,
        inactive_opacity = 0.85,

        shadow           = {
            enabled        = true,
            range          = 15,
            render_power   = 2,
            -- Comet gradient glow (0.56): the same stops as active_border, alphas scaled
            -- way down so it stays a halo. Glides via the shadowangle animation below.
            color          = {
                colors = {
                    "rgba(F5EDE422)",   -- moonstone — comet head
                    "rgba(BFE3FF1E)",   -- starlight
                    "rgba(8FD0FF1A)",   -- cyan — the old static glow, now the body
                    "rgba(5B8FE614)",   -- crystal
                    "rgba(5A4A9C0D)",   -- astral
                    "rgba(3A2F6E07)",   -- nebula
                    "rgba(141D4402)",   -- indigo — fading tail
                    "rgba(5A4A9C06)",   -- faint astral — wrap back to the head
                },
                angle = 45
            },
            color_inactive = "rgba(0D0C1744)",  -- near-invisible dark halo on inactive
        },

        -- 0.56: subtle blur on fast window moves/resizes (default samples)
        motion_blur      = {
            enabled = true,
        },

        blur             = {
            enabled    = true,
            size       = 8,
            passes     = 3,
            vibrancy   = 0.18,
            noise      = 0.012,
            contrast   = 0.9,
            brightness = 0.85,
            popups     = true,
            special    = true,
        },
    },

    animations = {
        -- Selene's "Animations" switch (selene.json); Effects.qml pushes changes live
        enabled = (function()
            local f = io.open((os.getenv("HOME") or "") .. "/.config/selene/selene.json"); if not f then return true end
            local j = f:read("a"); f:close(); return j:match('"animations"%s*:%s*false') == nil
        end)(),
    },
})

-- Hyprland 0.57 window looks chosen in Réglages ▸ Apparence (selene.json), applied at parse;
-- Selene runs `hyprctl reload` when they change. blurStyle = decoration.blur.variant
-- (kawase is the classic blur); windowGlow swaps the shadow-faked comet halo for 0.57's native
-- glow (same comet stops); windowWobble = native jelly windows while dragging.
local okLook, errLook = pcall(function()
    local f = io.open((os.getenv("HOME") or "") .. "/.config/selene/selene.json")
    if not f then return end
    local j = f:read("a"); f:close()
    local function str(k, d) return j:match('"' .. k .. '"%s*:%s*"([%w_]+)"') or d end
    local function boolv(k, d) local v = j:match('"' .. k .. '"%s*:%s*(%a+)'); if v == nil then return d end; return v == "true" end
    hl.config({ decoration = {
        blur   = { variant = str("blurStyle", "kawase") },
        wobble = { enabled = boolv("windowWobble", false) },
    } })
    if boolv("windowGlow", false) then
        hl.config({ decoration = {
            glow = {
                enabled = true, range = 18, render_power = 3,
                color = { colors = {
                    "rgba(F5EDE466)",   -- moonstone — comet head
                    "rgba(BFE3FF55)",   -- starlight
                    "rgba(8FD0FF4D)",   -- cyan — comet body
                    "rgba(5B8FE638)",   -- crystal
                    "rgba(5A4A9C26)",   -- astral
                    "rgba(3A2F6E14)",   -- nebula
                    "rgba(141D4408)",   -- indigo — fading tail
                    "rgba(5A4A9C12)",   -- faint astral — wrap back to the head
                }, angle = 45 },
                color_inactive = "rgba(00000000)",
            },
            -- the native glow carries the halo now; the shadow goes back to a plain soft shadow
            shadow = { color = "rgba(0D0C1766)" },
        } })
    end
end)
if not okLook then print("selene window look failed: " .. tostring(errLook)) end

-- Default curves and animations, see https://wiki.hypr.land/Configuring/Advanced-and-Cool/Animations/
hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("easeInOutCubic", { type = "bezier", points = { { 0.65, 0.05 }, { 0.36, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1 } } })
hl.curve("quick", { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })

-- Default springs
hl.curve("easy", { type = "spring", mass = 1, stiffness = 71.2633, damping = 15.8273644 })  -- 0.57 renamed dampening→damping

hl.animation({ leaf = "global", enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "border", enabled = true, speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows", enabled = true, speed = 4.79, spring = "easy" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 4.1, spring = "easy", style = "popin 87%" })
-- Close: hyprimate builds its close effect on Hyprland's native fadeout (and the
-- "none" choice IS the native popin/fade), so windowsOut/fadeOut stay enabled.
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3.5, bezier = "easeOutQuint", style = "popin 80%" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 3.0, bezier = "almostLinear" })
hl.animation({ leaf = "fade", enabled = true, speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers", enabled = true, speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 4, bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 1.5, bezier = "linear", style = "fade" })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesIn", enabled = true, speed = 1.21, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "zoomFactor", enabled = true, speed = 7, bezier = "quick" })
hl.animation({ leaf = "borderangle", enabled = true, speed = 50, bezier = "linear", style = "loop" })   -- a comet glides (~5s/lap), it doesn't spin
hl.animation({ leaf = "shadowangle", enabled = true, speed = 50, bezier = "linear", style = "loop" })   -- shadow gradient glides in step with the border

-- Workspace ownership: the main screen gets 1-10, the second 11-20, a third 21-30 (see `screens` at the top).
-- Rules set the default monitor for newly-created workspaces.
-- switchWorkspaceOnMonitor also does an explicit workspace.move, so existing
-- workspaces get corrected on first use even if they started on the wrong monitor.
for n, name in ipairs(screens) do
    for i = 1, 10 do hl.workspace_rule({ workspace = tostring(i + 10 * (n - 1)), monitor = name }) end
end

-- Ref https://wiki.hypr.land/Configuring/Basics/Workspace-Rules/
-- "Smart gaps" / "No gaps when only"
-- uncomment all if you wish to use that.
-- hl.workspace_rule({ workspace = "w[tv1]", gaps_out = 0, gaps_in = 0 })
-- hl.workspace_rule({ workspace = "f[1]",   gaps_out = 0, gaps_in = 0 })
-- hl.window_rule({
--     name  = "no-gaps-wtv1",
--     match = { float = false, workspace = "w[tv1]" },
--     border_size = 0,
--     rounding    = 0,
-- })
-- hl.window_rule({
--     name  = "no-gaps-f1",
--     match = { float = false, workspace = "f[1]" },
--     border_size = 0,
--     rounding    = 0,
-- })

-- See https://wiki.hypr.land/Configuring/Layouts/Dwindle-Layout/ for more
hl.config({
    dwindle = {
        preserve_split = true, -- You probably want this
    },
})

-- See https://wiki.hypr.land/Configuring/Layouts/Master-Layout/ for more
hl.config({
    master = {
        new_status = "master",
    },
})

-- See https://wiki.hypr.land/Configuring/Layouts/Scrolling-Layout/ for more
hl.config({
    scrolling = {
        fullscreen_on_one_column = true,
    },
})

-----------------
---- CURSOR  ----
-----------------

hl.config({
    cursor = {
        no_hardware_cursors = 0,
    },
})


----------------
----  MISC  ----
----------------

hl.config({
    misc = {
        force_default_wallpaper = -1,
        disable_hyprland_logo   = true,
        background_color        = "rgb(0D0C17)",
        col                     = {
            splash = "rgb(B0AEFF)",
        },
        vrr = 2,  -- FreeSync/VRR for fullscreen windows only
        -- Any keypress wakes dpms'd-off screens (default false!). Without this, a stray
        -- dpms-off (e.g. a mistyped dispatcher — it happened) strands you at black
        -- screens with no way back but a TTY or reboot.
        key_press_enables_dpms = true,
        -- if the session-lock client dies (e.g. quickshell restarted while locked),
        -- let a fresh `lock lock` take over instead of stranding the red fallback screen
        allow_session_lock_restore = true,
    },
})

hl.config({
    render = {
        direct_scanout = true,  -- bypass compositor for fullscreen windows (KDE default)
    },
})

hl.config({
    xwayland = {
        force_zero_scaling = true,  -- prevent XWayland extra scaling pass (fixes blurry text in Wine)
    },
})


---------------
---- INPUT ----
---------------

hl.config({
    input = {
        kb_layout    = "us",  -- yours here; several with commas: Super+Alt+Space cycles them
        kb_variant   = "",
        kb_model     = "",
        kb_options   = "",
        kb_rules     = "",

        follow_mouse  = 0,

        sensitivity  = 0, -- -1.0 - 1.0, 0 means no modification.

        touchpad     = {
            natural_scroll = false,
        },
    },
})

hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace"
})

-- Example per-device config
-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Devices/ for more
hl.device({
    name        = "epic-mouse-v1",
    sensitivity = -0.5,
})


---------------------
---- KEYBINDINGS ----
---------------------

local mainMod = "SUPER" -- Sets "Windows" key as main modifier

-- Example binds, see https://wiki.hypr.land/Configuring/Basics/Binds/ for more
hl.bind(mainMod .. " + Q", hl.dsp.exec_cmd(terminal))
local closeWindowBind = hl.bind(mainMod .. " + C", hl.dsp.window.close())
-- closeWindowBind:set_enabled(false)
-- SUPER+M retired (was: exit compositor) — reclaimed for Astrolabe (see Selene bind cluster
-- below). Exit/logout is available via the radial PowerMenu. Uncomment to restore the default.
-- hl.bind(mainMod .. " + M",
--     hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + SHIFT + E", hl.dsp.exec_cmd(termFiles))
hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit")) -- dwindle only

-- Minimize to special workspace / restore minimized. Without follow = false the hidden space opens along with the window, which then stays in view
hl.bind(mainMod .. " + N", hl.dsp.window.move({ workspace = "special:minimized", follow = false }))
hl.bind(mainMod .. " + SHIFT + N", hl.dsp.workspace.toggle_special("minimized"))
-- SUPER+L → lock. Goes through logind (`loginctl lock-session`) so the session is marked
-- locked; hypridle's lock_cmd then engages the Selene QML lock (overlays/LockScreen.qml) via
-- `qs ipc -c selene call lock lock`. Unlock is PAM-only — there is no password-less escape.
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("loginctl lock-session"))
hl.bind(mainMod .. " + F", hl.dsp.exec_cmd("bash ~/.config/hypr/scripts/focus-under-cursor.sh"))

-- Alt+Tab window cycling — locked flag bypasses game input grabs (works in fullscreen).
-- exec_cmd because a bind takes ONE dispatcher and this needs two; 0.56's hyprctl
-- dispatch takes Lua dispatchers, the legacy "dispatch cyclenext" syntax is gone.
hl.bind("ALT + Tab", hl.dsp.exec_cmd("hyprctl dispatch 'hl.dsp.window.cycle_next()' && hyprctl dispatch 'hl.dsp.window.bring_to_top()'"), { locked = true })
hl.bind("ALT + SHIFT + Tab", hl.dsp.exec_cmd("hyprctl dispatch 'hl.dsp.window.cycle_next({ next = false })' && hyprctl dispatch 'hl.dsp.window.bring_to_top()'"), { locked = true })

-- Clipboard history — cosmic Quickshell surface (replaces the wofi picker)
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call clipboard toggle"))

-- ── Selene overlay summons ───────────────────────────────────────────────────
-- Over Quickshell's IPC. Its GlobalShortcut is not used: dispatching to it did nothing here, and Quickshell
-- crashed taking the shortcuts down when the shell closed.
hl.bind(mainMod .. " + SPACE", hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call launcher toggle"))
hl.bind(mainMod .. " + ALT + SPACE", hl.dsp.exec_cmd("bash " .. os.getenv("HOME") .. "/.config/hypr/scripts/keyboard-layout.sh"))  -- keyboard: Belgian → US → 日本語
hl.bind(mainMod .. " + Tab",   hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call switcher toggle"))
hl.bind(mainMod .. " + grave", hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call console toggle"))
hl.bind(mainMod .. " + K",     hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call console toggle"))  -- §4.3 spec binding
hl.bind(mainMod .. " + A",     hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call calendar toggle")) -- Almanach Lunaire (SUPER+C is kill-window)
hl.bind(mainMod .. " + W",     hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call overview toggle"))  -- §4.7 Workspace overview
hl.bind(mainMod .. " + comma", hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call settings toggle"))  -- §4.15 Selene Control
hl.bind(mainMod .. " + H",     hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call shortcuts toggle"))  -- Carte des Raccourcis (cheat sheet)
hl.bind(mainMod .. " + M",     hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call astrolabe toggle")) -- Astrolabe (moniteur système)
hl.bind(mainMod .. " + Y",     hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call skychart toggle"))  -- Voûte céleste (sky chart; SUPER+S kept for scratchpad)
hl.bind(mainMod .. " + T",     hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call meteore toggle"))   -- Météore (T = temps; SUPER+W kept for workspace overview)
hl.bind(mainMod .. " + G",     hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call vision toggle"))    -- Vision palette picker (G; SUPER+V kept for float)
hl.bind(mainMod .. " + period", hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call sigils toggle"))   -- Sigils glyph/emoji picker
hl.bind(mainMod .. " + semicolon", hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call sigils toggle"))   -- the same key on Belgian and French keyboards, where "." needs Shift
hl.bind(mainMod .. " + SHIFT + C", hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call prisme pick"))   -- Prisme colour eyedropper
hl.bind(mainMod .. " + SHIFT + R", hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call record toggle || bash " .. os.getenv("HOME") .. "/.config/quickshell/selene/scripts/record.sh"))  -- screen recording toggle (gpu-screen-recorder)
hl.bind(mainMod .. " + ALT + R", hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call replay save"))   -- save the last seconds of a game (Settings, System)
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call notebook toggle"))   -- to-dos and notes
hl.bind(mainMod .. " + CTRL + R", hl.dsp.exec_cmd("bash " .. os.getenv("HOME") .. "/.config/quickshell/selene/scripts/selene-reload.sh"))  -- safe shell restart (kills strays, relaunches ONE instance)

-- Keybind cheatsheet overlay (dead — caelestia no longer running; left for later)
-- hl.bind(mainMod .. " + K", hl.dsp.exec_cmd("qs -c caelestia ipc call drawers toggle keybinds"))

-- Move focus with mainMod + arrow keys
hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }))

-- Switch workspaces with mainMod + [0-9], per monitor.
-- Script reads cursor Y position to determine which monitor to target (DP-1: y<1440, DP-2: y>=1440).
-- Key codes used so binds fire on Belgian AZERTY (unshifted number row produces &, é, " etc.)
for i = 1, 10 do
    local keycode = 9 + i
    hl.bind(mainMod .. " + code:" .. keycode,
        hl.dsp.exec_cmd("bash ~/.config/hypr/scripts/workspace-switch.sh " .. i))
    hl.bind(mainMod .. " + SHIFT + code:" .. keycode,
        hl.dsp.exec_cmd("bash ~/.config/hypr/scripts/workspace-switch.sh " .. i .. " move"))
end

-- Example special workspace (scratchpad)
hl.bind(mainMod .. " + S", hl.dsp.workspace.toggle_special("magic"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))

-- Cross-monitor workspaces (the main screen owns ws 1-10, the second 11-20).
-- SUPER+O      → focus the OTHER monitor (monitor="+1" cycles between the two).
-- SUPER+SHIFT+O → swap the two monitors' active workspaces (what is on one ↔ on the other).
hl.bind(mainMod .. " + O", hl.dsp.focus({ monitor = "+1" }))
if screens[2] and screens[2] ~= screens[1] then
    hl.bind(mainMod .. " + SHIFT + O", hl.dsp.workspace.swap_monitors({ monitor1 = screens[2], monitor2 = screens[1] }))
end

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Laptop multimedia keys for volume and LCD brightness
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"),
    { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),
    { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),
    { locked = true, repeating = true })
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call audio next"), { locked = true })   -- sound: next output (speakers, headphones…)
-- a short notice of which way Caps Lock went (the key still does its work)
hl.bind("Caps_Lock", hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call osd caps"), { locked = true, non_consuming = true, release = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
    { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("bash -c 'PCT=$(timeout 3 qs ipc -c selene call brightness step 5) && timeout 3 qs ipc -c selene call osd showBrightness $PCT || brightnessctl -n1 set 5%+'"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("bash -c 'PCT=$(timeout 3 qs ipc -c selene call brightness step -5) && timeout 3 qs ipc -c selene call osd showBrightness $PCT || brightnessctl -n1 set 5%-'"), { locked = true, repeating = true })
-- Laptop lid: with a monitor plugged in the panel just switches off; without one logind suspends.
-- (no such switch on a desktop: the binds never fire)
hl.bind("switch:on:Lid Switch",  hl.dsp.exec_cmd("bash -c '~/.config/hypr/scripts/lid.sh closed'"), { locked = true })
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("bash -c '~/.config/hypr/scripts/lid.sh open'"),   { locked = true })

-- Screenshots: Selene's capture tool (right-click in it: film, text, QR code, colour); hyprshot when
-- the shell is not running
hl.bind("Print", hl.dsp.exec_cmd("bash -c '[ \"$(timeout 3 qs ipc -c selene call capture open picture)\" = ok ] || hyprshot -m region --freeze -o " .. shotDir .. "'"))
hl.bind(mainMod .. " + Print", hl.dsp.exec_cmd("hyprshot -m output -o " .. shotDir))
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.exec_cmd("bash -c '[ \"$(timeout 3 qs ipc -c selene call capture open picture)\" = ok ] || hyprshot -m region --freeze -o " .. shotDir .. "'"))
-- capture an area and draw on it
hl.bind(mainMod .. " + SHIFT + A", hl.dsp.exec_cmd("bash -c '[ \"$(timeout 3 qs ipc -c selene call capture edit)\" = ok ] || hyprshot -m region --freeze --raw | swappy -f -'"))

-- Media keys (requires playerctl) — each bound ONCE (the set was duplicated → double-firing:
-- play-pause toggled twice = no-op, next/prev skipped 2 tracks).
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("bash -c '[ \"$(timeout 3 qs ipc -c selene call media toggle)\" = ok ] || playerctl play-pause'"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("bash -c '[ \"$(timeout 3 qs ipc -c selene call media toggle)\" = ok ] || playerctl play-pause'"), { locked = true })
hl.bind("XF86AudioStop",  hl.dsp.exec_cmd("bash -c '[ \"$(timeout 3 qs ipc -c selene call media stop)\" = ok ] || playerctl stop'"),       { locked = true })
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("bash -c '[ \"$(timeout 3 qs ipc -c selene call media skip)\" = ok ] || playerctl next'"),       { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("bash -c '[ \"$(timeout 3 qs ipc -c selene call media back)\" = ok ] || playerctl previous'"),   { locked = true })
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- See https://wiki.hypr.land/Configuring/Basics/Window-Rules/
-- and https://wiki.hypr.land/Configuring/Basics/Workspace-Rules/

-- Example window rules that are useful

local suppressMaximizeRule = hl.window_rule({
    -- Ignore maximize requests from all apps. You'll probably like this.
    name           = "suppress-maximize-events",
    match          = { class = ".*" },

    suppress_event = "maximize",
})
-- suppressMaximizeRule:set_enabled(false)

hl.window_rule({
    -- Fix some dragging issues with XWayland
    name     = "fix-xwayland-drags",
    match    = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },

    no_focus = true,
})

-- Steam's top menus (Steam / View / Friends / Games / Help) are separate untitled floating
-- XWayland windows: hovering from one to the next closes one and opens another, which
-- replayed the hyprimate open/close effect on every hover. no_anim also opts a window out
-- of hyprimate (local patch 0009).
hl.window_rule({
    name     = "steam-menus-no-anim",
    match    = {
        class    = "^steam$",
        title    = "^$",
        xwayland = true,
        float    = true,
    },
    no_anim  = true,
})

-- Layer rules also return a handle.
-- local overlayLayerRule = hl.layer_rule({
--     name  = "no-anim-overlay",
--     match = { namespace = "^my-overlay$" },
--     no_anim = true,
-- })
-- overlayLayerRule:set_enabled(false)

-- Blur mako notification toasts (glass effect)
hl.layer_rule({
    name  = "mako-glass",
    match = { namespace = "^notifications$" },
    blur  = true,
    -- ignorezero = true,
})

-- Wofi launcher glass effect
hl.layer_rule({
    name  = "wofi-glass",
    match = { namespace = "^wofi$" },
    blur  = true,
})

-- Keybinds float overlay — blur enabled here; BackgroundEffect.blurRegion in
-- KeybindsWindow.qml (kde-blur protocol) restricts it to the popup rect only
hl.layer_rule({
    name  = "keybinds-glass",
    match = { namespace = "^caelestia-keybinds$" },
    blur  = true,
})


-- Caelestia bar / panels glass effect: Hyprland layer blur always blurs the
-- entire layer surface (full screen), so blur = true is not usable here.
-- Semi-transparency is handled by Item opacity (0.65) in ContentWindow.qml.

-- Apps that are glass themselves: they draw their own dark, see-through pane (web pages stay solid), so the fade of the other
-- windows (0.92/0.85) would only dim their words. xray: the glass shows the wallpaper, never a white page of a window behind it.
hl.window_rule({
    name    = "glass-apps",
    match   = { class = "^(zen|firefox|vesktop|lunaris|moonport|selenesync|galaxy-flash)$" },
    opacity = "1.0 override 1.0 override",
    xray    = true,
})

-- World of Warcraft — force fullscreen, strip all compositor overhead, enable tearing.
-- Faugus wraps WoW as a Steam app so class is steam_app_0; title discriminates from Battle.net.
hl.window_rule({
    name        = "wow-fullscreen",
    match       = { class = "steam_app_0", title = "World of Warcraft" },
    fullscreen  = true,
    opaque      = true,
    immediate   = true,
    rounding    = 0,
    border_size = 0,
})

-- App popups float instead of tiling into half/all of the screen.
-- Steam: every secondary window (friends list, chats, settings, properties…) floats at its own
-- requested size; only the main client, Big Picture and untitled helpers stay as they are.
hl.window_rule({
    name  = "steam-popups-float",
    match = { class = "^steam$", title = "negative:^(|Steam|Steam Big Picture Mode)$" },
    float = true,
})
hl.window_rule({
    name   = "steam-friends-size",
    match  = { class = "^steam$", title = "^Friends List$" },
    size   = "420 800",
    center = true,
})
-- Battle.net (Proton, class steam_app_<shortcut id>): its secondary windows are titled
-- "Battle.net - …" (friends = "Battle.net - Chats and Groups"); games have their own titles.
hl.window_rule({
    name   = "battlenet-popups-float",
    match  = { class = "^steam_app_\\d+$", title = "^Battle\\.net - .+$" },
    float  = true,
    size   = "420 800",
    center = true,
})
-- Moonport (Tauri): Tauri can't ask for a floating size itself.
hl.window_rule({
    name   = "moonport-float",
    match  = { class = "^moonport$" },
    float  = true,
    size   = "1100 720",
    center = true,
})
-- Games open alone on the first empty workspace (1–10 belong to the main screen)
-- and focus follows. A window is a game if Steam launched its process (SteamAppId in its
-- environment — covers native AND Proton games, no per-game list) or it has a Proton
-- steam_app_<id> class (Faugus/WoW). Steam itself has no SteamAppId; Battle.net does (it's
-- launched from Steam), so launcher windows and untitled Wine helpers are excluded by title.
local function isGameWindow(w)
    local title = w.title or ""
    if title == "" or title:match("^Battle%.net") then return false end
    if (w.class or ""):match("^steam_app_%d+$") then return true end
    local f = w.pid and io.open("/proc/" .. w.pid .. "/environ", "rb")
    if not f then return false end
    local env = "\0" .. (f:read("a") or ""); f:close()
    return env:find("\0SteamAppId=", 1, true) ~= nil
end
hl.on("window.open", function(w)
    if not w or not isGameWindow(w) then return end
    local target = "empty"
    -- a second window from the same game process joins its first window's workspace
    for _, o in ipairs(hl.get_windows()) do
        if o.pid == w.pid and o.address ~= w.address and o.workspace then
            target = tostring(o.workspace.id); break
        end
    end
    if w.workspace and tostring(w.workspace.id) == target then return end
    hl.dispatch(hl.dsp.window.move({ workspace = target, window = "address:" .. w.address }))
end)
-- WoW: keep the pointer inside the game window (native confine_pointer rule since 0.57;
-- replaces the old `hyprctl keyword windowrulev2 confinecursor` hack, dead since 0.56).
hl.window_rule({
    name            = "wow-confine-pointer",
    match           = { class = "^steam_app_0$", title = "^World of Warcraft$" },
    confine_pointer = true,
})
-- Telegram's media viewer asks for fullscreen; keep it a centred floating window instead
-- (Super+F still fullscreens it on demand).
hl.window_rule({
    name           = "telegram-media-viewer",
    match          = { class = "^org\\.telegram\\.desktop$", title = "^Media viewer$" },
    float          = true,
    size           = "monitor_w*0.75 monitor_h*0.85",
    center         = true,
    suppress_event = "fullscreen",
})

-- Hyprland-run windowrule
hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },

    move  = "20 monitor_h-120",
    float = true,
})


-- ══════════════════════════════════════════════════════════════════
-- Selene shell — Phase 1 additions
-- Run manually: qs -c selene
-- ══════════════════════════════════════════════════════════════════

-- Layer blur for Selene overlay namespaces.
-- We do NOT add a blanket "quickshell" rule here — that would also
-- blur caelestia's full-screen layer surfaces (known to cause issues).
-- The bar/dock get their translucency from panelBg rgba; overlays below
-- get compositor blur once their namespaces become active in Phase 2+.
-- selene:bar blur STILL omitted: that surface is taller than the visible strip (the moon
-- pendant hangs below), so blurring it frosts the transparent moon zone → halo bubble.
-- hl.layer_rule({ name = "selene-blur-bar", match = { namespace = "^selene:bar$" }, blur = true })
-- Frosted bar comes from a SEPARATE backdrop surface (selene:barbg) that is exactly the
-- 30px strip — no transparent zone, so it can be fully blurred with no bubble. The Bar
-- content surface (moon/clusters) stays transparent + unblurred on top.
-- selene:switcher blur disabled (transparent over shared nebula — see selene:backdrop;
-- blurring it frosted the crisp nebula behind the arcanum cards into mush)
-- hl.layer_rule({ name = "selene-blur-switcher", ... }) — disabled (see selene:backdrop)
-- Carousel surfaces are now transparent over the shared selene:backdrop nebula window, so
-- compositor blur would blur the nebula (and its shooting stars). Blur disabled for them.
-- hl.layer_rule({ name = "selene-blur-console", ... }) — disabled (see selene:backdrop)
-- selene:launcher: frosted-glass disc. The disc fill is translucent (Theme.discFrostAlpha
-- ~0.62) so blur shows the blurred desktop through it. ignore_alpha 0.5 sits BETWEEN the
-- scrim (Theme.launcherScrim ~0.45, stays sharp → no whole-screen frost) and the disc
-- (~0.62, frosts). When tuning from the settings UI keep: scrim alpha < 0.5 < disc alpha.
-- selene:launcher: full blur now (window-selector style backdrop — scrim is opaque enough
-- that the whole surface frosts the desktop, matching the switcher/console/power-menu).
-- selene:launcher blur disabled (transparent over shared nebula — see selene:backdrop)
-- selene:notif reserves a full-height strip on the right for toasts but is transparent when
-- empty. Without ignore_alpha, blur frosted the whole empty rectangle (a blurred box on the
-- right). ignore_alpha 0.5 keeps the empty strip sharp; toast cards (bg 0.92) still frost.
hl.layer_rule({ name = "selene-blur-notif",     match = { namespace = "^selene:notif$" },     blur = true, ignore_alpha = 0.5 })
-- selene:popover: full-screen click-away surface is transparent; only the card (bg ~0.94)
-- frosts. ignore_alpha 0.5 keeps the transparent area sharp (no whole-screen frost).
-- Carousel surfaces below: blur disabled (transparent over the shared selene:backdrop
-- nebula). selene:shortcuts keeps blur — it is NOT a carousel surface and draws its own
-- opaque backdrop.
-- hl.layer_rule selene:calendar  — disabled
-- hl.layer_rule selene:overview  — disabled
-- hl.layer_rule selene:settings  — disabled
-- hl.layer_rule selene:astrolabe — disabled
-- hl.layer_rule selene:skychart  — disabled
-- hl.layer_rule selene:meteore   — disabled
hl.layer_rule({ name = "selene-blur-lock",      match = { namespace = "^selene:lock$" },      blur = true })
-- The night that parts after unlocking (LockDawn.qml). Hyprland does not draw what lies behind a lock, so without
-- above_lock it was not ready when the lock let go, and the desktop flashed. Empty until the password was right, no input.
hl.layer_rule({ name = "selene-lockdawn", match = { namespace = "^selene:lockdawn$" }, above_lock = 1, no_anim = true })
-- Since 0.57 most Selene surfaces request blur THEMSELVES through ext-background-effect
-- (Quickshell BackgroundEffect.blurRegion): the bar strip, status popover card, shortcuts
-- sheet, power menu and polkit panel — exact shapes, no rules needed here. Toasts keep
-- their ignore_alpha rule above. The notification journal has no blur: its night ends softly.
-- Stacking on one layer: the window that appeared last lies on top, unless `order` says otherwise (it does since 0.57):
-- a lower number lies higher. So the cursor's trail and the arrows of the menus are always above the menus, and need no
-- new window at every opening: making one holds all pictures for some 40 ms, right in the middle of the clock's drawing.
hl.layer_rule({ name = "selene-arrows", match = { namespace = "^selene:carouselnav$" }, order = -3 })
hl.layer_rule({ name = "selene-trail",  match = { namespace = "^selene:cursortrail$" }, order = -5 })
-- The night behind the notification journal lies under the bar, whose twig and blossoms hang over it.
hl.layer_rule({ name = "selene-journalnight", match = { namespace = "^selene:journalnight$" }, order = 5 })

-- Game/fullscreen quiet rules land in Phase 3 (after CometBorderOverlay).

-------------------------------
---- SHORTCUT-CAPTURE SUBMAP ---
-------------------------------
-- Empty submap: while active, no global bind matches, so every key reaches the focused
-- surface. Selene Control enters it (hl.dsp.submap("selene-capture")) during shortcut
-- key-capture so even already-bound combos can be captured, then resets on confirm/cancel/
-- close. Safety: SUPER+Escape force-exits the submap if the panel ever fails to reset it.
hl.define_submap("selene-capture", function()
    hl.bind(mainMod .. " + Escape", hl.dsp.submap("reset"))
end)

hl.window_rule({ name = "lunaris-mini", match = { title = "^Lunaris mini$" }, float = true, pin = true, no_initial_focus = true, size = "420 110" })
hl.window_rule({ name = "lunaris-mini-moon", match = { title = "^Lunaris mini moon$" }, float = true, pin = true, no_initial_focus = true, size = "200 156" })

-- The options kept in Settings, Windows and mouse (scripts/hypr-options.py writes them): they win over
-- everything above. Keep this last.
do
    local mine = os.getenv("HOME") .. "/.config/selene/hypr.lua"
    local f = io.open(mine)
    if f then f:close(); pcall(dofile, mine) end
end
