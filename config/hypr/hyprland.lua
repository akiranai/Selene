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

---------------------
---- MY PROGRAMS ----
---------------------

-- Set programs that you use
local terminal    = "kitty"
local fileManager = "kitty --class yazi -e yazi"
local menu        = "wofi --show drun"


-------------------
---- AUTOSTART ----
-------------------

-- See https://wiki.hypr.land/Configuring/Basics/Autostart/

-- XWayland primary monitor = the ultrawide. Wine/Proton games (Diablo III via Battle.net,
-- Valheim…) open on the X11 primary and only list ITS resolutions; with none set, XWayland
-- puts DP-1 at 0,0 and games pick the 1440p screen. The flag resets whenever outputs change
-- (hotplug, DPMS wake, XWayland restart), so re-assert it on those events too.
local function setXPrimary()
    hl.exec_cmd("bash -c 'sleep 1; xrandr --output DP-2 --primary'")
end
hl.on("monitor.added", setXPrimary)
hl.on("monitor.layout_changed", setXPrimary)

hl.on("hyprland.start", function()
    setXPrimary()
    -- hyprimate loaded at first parse leaves its shader close effects dead (opens work);
    -- reloading it once the session is up fixes it — see the script's header.
    hl.exec_cmd("bash -c '~/.config/hypr/scripts/hyprimate-late-load.sh'")
    -- Wallpaper: awww daemon (renamed from swww). hyprpaper is no longer used.
    -- Per-monitor choices live in ~/.config/selene/selene.json (wallpapersByScreen),
    -- set via Selene Control ▸ Apparence; apply-wallpapers.sh restores them at login.
    -- A "we:<id>" choice is a Wallpaper Engine live wallpaper (linux-wallpaperengine);
    -- kill any orphaned renderers so apply-wallpapers.sh can respawn them cleanly.
    hl.exec_cmd("bash -c 'pkill hyprpaper; pkill linux-wallpaperengine; awww-daemon &'")
    hl.exec_cmd("bash -c '~/.config/hypr/scripts/apply-wallpapers.sh'")
    hl.exec_cmd("xdg-desktop-portal-hyprland")
    -- hypridle: drives idle-lock + lock-on-sleep via Selene's QML lock (was never autostarted →
    -- the session never auto-locked). lock_cmd/before_sleep_cmd live in hypridle.conf.
    hl.exec_cmd("hypridle")
    -- hl.exec_cmd("qs -c caelestia")   -- disabled while testing Selene
    -- Guard the config BEFORE qs starts: restore selene.json from its .bak if it's corrupt, so
    -- Quickshell's onLoadFailed can't overwrite a bad file with defaults (wiping all settings).
    hl.exec_cmd("bash -c '~/.config/hypr/scripts/selene-config-guard.sh'")
    -- QSG_RENDER_LOOP=threaded: qs defaulted to the basic loop (render+animations on
    -- the main thread) → choppy "30fps" animations on the NVIDIA/dual-monitor setup.
    -- (Quickshell has its OWN built-in crash recovery — it self-restarts on crash with a <10s
    -- crash-loop guard — so no external supervisor is needed or wanted here.)
    hl.exec_cmd("env QSG_RENDER_LOOP=threaded qs -c selene -n")  -- -n: never duplicate (duplicates made qs ipc clients hang forever)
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
    -- Workspace renaming via Caelestia IPC — disabled while Caelestia is not running.
    -- Re-enable (or port to Selene IPC) once Selene ships workspace support.
    -- local dp2 = { "Mondstadt","Liyue","Inazuma","Sumeru","Fontaine","Natlan","Zapolyarny","Dragonspine","Celestia","Enkanomiya" }
    -- local dp1 = { "Stormterror","Minlin","Narukami","Aaru","Meropide","Teotihuacan","Joururi","Snowfield","Firmament","Byakuyakoku" }
    -- for i, name in ipairs(dp2) do
    --     hl.exec_cmd("qs -c caelestia ipc call hypr renameWorkspace " .. i .. " " .. name)
    -- end
    -- for i, name in ipairs(dp1) do
    --     hl.exec_cmd("qs -c caelestia ipc call hypr renameWorkspace " .. (i + 10) .. " " .. name)
    -- end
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

-- hyprimate plugin (window open/close animations). Selene's lunar effects ship as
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
-- The effect choice + durations come from selene.json (Réglages ▸ Mouvement) at parse
-- time, so they apply at login before the shell runs; Effects.qml pushes live
-- changes and the palette (effect_parameters) through `hyprctl eval` afterwards.
-- An effect of "none" disables that event → Hyprland's native popin/fade.
if imLoaded then
    local fx = { open = "void", close = "void", openMs = 900, closeMs = 900 }
    pcall(function()
        local f = io.open(HOME .. "/.config/selene/selene.json")
        if not f then return end
        local j = f:read("a"); f:close()
        fx.open    = j:match('"fxOpenEffect"%s*:%s*"([%w_]+)"') or fx.open
        fx.close   = j:match('"fxCloseEffect"%s*:%s*"([%w_]+)"') or fx.close
        fx.openMs  = tonumber(j:match('"fxOpenMs"%s*:%s*([%d.]+)')) or fx.openMs
        fx.closeMs = tonumber(j:match('"fxCloseMs"%s*:%s*([%d.]+)')) or fx.closeMs
    end)
    -- hyprimate's own built-in styles, chosen per event (window.open/close.style is a
    -- Selene patch to hyprimate); a Selene package or "none" clears the event's style.
    local BUILTIN = { liquid = true, paper = true, cloth = true, swarm = true,
                      bubble = true, smoke = true, burn = true, construction = true }
    local function pkg(name)
        local path = HOME .. "/.config/hypr/effects/" .. name .. "/effect.json"
        local f = io.open(path)
        if f then f:close(); return path end
        return nil
    end
    local function event(name, ms)
        if BUILTIN[name] then
            return { enabled = true, effect = "", style = name, options = { [name] = { duration = ms } } }
        end
        local path = pkg(name)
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
hl.env("EDITOR", "zeditor --wait")  -- git commit, crontab -e, Yazi… open Zed and wait for the file to close
hl.env("VISUAL", "zeditor --wait")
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
        enabled = true,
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

-- Workspace ownership: DP-2 gets 1-10, DP-1 gets 11-20.
-- Rules set the default monitor for newly-created workspaces.
-- switchWorkspaceOnMonitor also does an explicit workspace.move, so existing
-- workspaces get corrected on first use even if they started on the wrong monitor.
for i = 1, 10 do
    hl.workspace_rule({ workspace = tostring(i),      monitor = "DP-2" })
    hl.workspace_rule({ workspace = tostring(i + 10), monitor = "DP-1" })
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
        kb_layout    = "be,us",  -- Belgian AZERTY, US QWERTY; Super+Alt+Space cycles them (+ 日本語)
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
hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit")) -- dwindle only

-- Minimize to special workspace / restore minimized
hl.bind(mainMod .. " + N", hl.dsp.window.move({ workspace = "special:minimized" }))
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
-- NOTE: the overlays DO declare GlobalShortcut { name: "...Toggle" } and Quickshell
-- registers them (hyprctl globalshortcuts lists them), BUT `hl.dsp.global(...)` /
-- `hyprctl dispatch global quickshell:*` does NOT trigger them on this Hyprland 0.55 +
-- Quickshell build — verified empirically (the overlay did not toggle). So we drive
-- them through the IPC path instead, which IS proven working (same path the moon-click
-- and dock icons use). Replaces the old dead caelestia Tab/expo bind.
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
hl.bind(mainMod .. " + SHIFT + C", hl.dsp.exec_cmd("timeout 3 qs ipc -c selene call prisme pick"))   -- Prisme colour eyedropper
hl.bind(mainMod .. " + SHIFT + R", hl.dsp.exec_cmd("bash " .. os.getenv("HOME") .. "/.config/quickshell/selene/scripts/record.sh"))  -- screen recording toggle (wf-recorder)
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

-- Cross-monitor workspaces (DP-2 owns ws 1-10, DP-1 owns 11-20).
-- SUPER+O      → focus the OTHER monitor (monitor="+1" cycles between the two).
-- SUPER+SHIFT+O → swap the two monitors' active workspaces (what's on DP-1 ↔ DP-2).
hl.bind(mainMod .. " + O", hl.dsp.focus({ monitor = "+1" }))
hl.bind(mainMod .. " + SHIFT + O", hl.dsp.workspace.swap_monitors({ monitor1 = "DP-1", monitor2 = "DP-2" }))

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
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
    { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("bash -c 'brightnessctl -e4 -n2 set 5%+; PCT=$(brightnessctl | grep -oP \"(?<=\\()\\d+(?=%)\"); timeout 3 qs ipc -c selene call osd showBrightness $PCT'"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("bash -c 'brightnessctl -e4 -n2 set 5%-; PCT=$(brightnessctl | grep -oP \"(?<=\\()\\d+(?=%)\"); timeout 3 qs ipc -c selene call osd showBrightness $PCT'"), { locked = true, repeating = true })

-- Screenshots (hyprshot — saves to HYPRSHOT_DIR + copies to clipboard + notifies by default)
hl.bind("Print", hl.dsp.exec_cmd("hyprshot -m region --freeze -o " .. shotDir))
hl.bind(mainMod .. " + Print", hl.dsp.exec_cmd("hyprshot -m output -o " .. shotDir))
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.exec_cmd("hyprshot -m region --freeze -o " .. shotDir))
-- capture a frozen region and open it in swappy for markup/annotation (quick binds above stay as-is)
hl.bind(mainMod .. " + SHIFT + A", hl.dsp.exec_cmd("bash -c 'hyprshot -m region --freeze --raw | swappy -f -'"))

-- Media keys (requires playerctl) — each bound ONCE (the set was duplicated → double-firing:
-- play-pause toggled twice = no-op, next/prev skipped 2 tracks).
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioStop",  hl.dsp.exec_cmd("playerctl stop"),       { locked = true })
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })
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

-- Zen: full window opacity, so web pages never show the desktop through them (the global
-- 0.92/0.85 opacity + blur made pages without their own background unreadable). Zen's own
-- translucent chrome (Transparent Zen mod) keeps its glass: Hyprland still honours the alpha
-- Zen draws itself — this only drops the extra whole-window fade.
hl.window_rule({
    name    = "zen-opaque-pages",
    match   = { class = "^zen$" },
    opacity = "1.0 override 1.0 override",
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
-- Games open alone on the first empty workspace (1–10 are bound to DP-2, so: the ultrawide)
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
-- selene:journal: slide-from-right history panel. Click-away area is transparent; only the
-- panel (bg ~0.86) frosts. ignore_alpha 0.5 keeps the rest of the screen sharp.
hl.layer_rule({ name = "selene-blur-journal",   match = { namespace = "^selene:journal$" },   blur = true, ignore_alpha = 0.5 })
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
-- Since 0.57 most Selene surfaces request blur THEMSELVES through ext-background-effect
-- (Quickshell BackgroundEffect.blurRegion): the bar strip, status popover card, shortcuts
-- sheet, power menu and polkit panel — exact shapes, no rules needed here. Toasts (dynamic)
-- and the journal (slides via a transform) keep their ignore_alpha rules above.
-- NOTE on same-layer stacking: the `order` layerrule is accepted but INERT on 0.55.
-- Same-layer z-order follows Quickshell's window DECLARATION order in shell.qml —
-- the cursor trail is declared late there so it renders above the menus.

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
