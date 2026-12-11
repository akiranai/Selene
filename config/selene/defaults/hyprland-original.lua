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
local fileManager = "dolphin"
local menu        = "wofi --show drun"


-------------------
---- AUTOSTART ----
-------------------

-- See https://wiki.hypr.land/Configuring/Basics/Autostart/

hl.on("hyprland.start", function()
    -- Wallpaper: awww daemon (renamed from swww). hyprpaper is no longer used.
    hl.exec_cmd("bash -c 'pkill hyprpaper; awww-daemon &'")
    hl.exec_cmd("bash -c 'sleep 0.5 && awww img ~/Pictures/Wallpapers/Selene/wallpaper-lunar-sea.png --outputs DP-2 --resize crop --transition-type outer --transition-duration 1.5 --transition-fps 60'")
    hl.exec_cmd("bash -c 'sleep 0.5 && awww img ~/Pictures/Wallpapers/Selene/wallpaper-lunar-sea.png --outputs DP-1 --resize crop --crop-gravity center --transition-type outer --transition-duration 1.5 --transition-fps 60'")
    -- confinecursor not yet in Lua window rule API — inject via hyprctl at startup
    hl.exec_cmd("hyprctl keyword windowrulev2 'confinecursor on, class:steam_app_0, title:World of Warcraft'")
    hl.exec_cmd("xdg-desktop-portal-hyprland")
    -- hypridle: drives idle-lock + lock-on-sleep via hyprlock (was never autostarted →
    -- the session never auto-locked). lock_cmd/before_sleep_cmd live in hypridle.conf.
    hl.exec_cmd("hypridle")
    -- hl.exec_cmd("qs -c caelestia")   -- disabled while testing Selene
    hl.exec_cmd("qs -c selene")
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
hl.env("XDG_SCREENSHOTS_DIR", (os.getenv("HOME") or "") .. "/Pictures/screenshots")
hl.env("QT_QPA_PLATFORMTHEME", "kde")
hl.env("KDE_FULL_SESSION", "true")
hl.env("KDE_SESSION_VERSION", "6")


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
-- hl.permission("/usr/(bin|local/bin)/hyprpm", "plugin", "allow")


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
            color          = "rgba(8FD0FF1A)",  -- soft cyan glow, tracks the comet body
            color_inactive = "rgba(0D0C1744)",  -- near-invisible dark halo on inactive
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

-- Default curves and animations, see https://wiki.hypr.land/Configuring/Advanced-and-Cool/Animations/
hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("easeInOutCubic", { type = "bezier", points = { { 0.65, 0.05 }, { 0.36, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1 } } })
hl.curve("quick", { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })

-- Default springs
hl.curve("easy", { type = "spring", mass = 1, stiffness = 71.2633, dampening = 15.8273644 })

hl.animation({ leaf = "global", enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "border", enabled = true, speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows", enabled = true, speed = 4.79, spring = "easy" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 4.1, spring = "easy", style = "popin 87%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.49, bezier = "linear", style = "popin 87%" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 1.46, bezier = "almostLinear" })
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
hl.animation({ leaf = "borderangle", enabled = true, speed = 13, bezier = "linear", style = "loop" })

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
        kb_layout    = "be",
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
hl.bind(mainMod .. " + M",
    hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit")) -- dwindle only

-- Minimize to special workspace / restore minimized
hl.bind(mainMod .. " + N", hl.dsp.window.move({ workspace = "special:minimized" }))
hl.bind(mainMod .. " + SHIFT + N", hl.dsp.workspace.toggle_special("minimized"))
-- SUPER+L → lock. Goes through logind (`loginctl lock-session`) so the session is
-- marked locked; hypridle's lock_cmd runs hyprlock. (Pivoted off the non-functional
-- Quickshell WlSessionLock per phase-2-audit — hyprlock actually secures the session.)
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("loginctl lock-session"))
hl.bind(mainMod .. " + F", hl.dsp.exec_cmd("bash ~/.config/hypr/scripts/focus-under-cursor.sh"))

-- Alt+Tab window cycling — locked flag bypasses game input grabs (works in fullscreen)
hl.bind("ALT + Tab", hl.dsp.exec_cmd("hyprctl dispatch cyclenext && hyprctl dispatch bringactivetotop"), { locked = true })
hl.bind("ALT + SHIFT + Tab", hl.dsp.exec_cmd("hyprctl dispatch cyclenext prev && hyprctl dispatch bringactivetotop"), { locked = true })

-- Clipboard history picker (cliphist + wofi)
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.exec_cmd(
    "bash -c 'cliphist list | wofi --dmenu --width 600 --height 500 --prompt \"Clipboard\" | cliphist decode | wl-copy'"))

-- ── Selene overlay summons ───────────────────────────────────────────────────
-- NOTE: the overlays DO declare GlobalShortcut { name: "...Toggle" } and Quickshell
-- registers them (hyprctl globalshortcuts lists them), BUT `hl.dsp.global(...)` /
-- `hyprctl dispatch global quickshell:*` does NOT trigger them on this Hyprland 0.55 +
-- Quickshell build — verified empirically (the overlay did not toggle). So we drive
-- them through the IPC path instead, which IS proven working (same path the moon-click
-- and dock icons use). Replaces the old dead caelestia Tab/expo bind.
hl.bind(mainMod .. " + SPACE", hl.dsp.exec_cmd("qs ipc -c selene call launcher toggle"))
hl.bind(mainMod .. " + Tab",   hl.dsp.exec_cmd("qs ipc -c selene call switcher toggle"))
hl.bind(mainMod .. " + grave", hl.dsp.exec_cmd("qs ipc -c selene call console toggle"))
hl.bind(mainMod .. " + K",     hl.dsp.exec_cmd("qs ipc -c selene call console toggle"))  -- §4.3 spec binding
hl.bind(mainMod .. " + A",     hl.dsp.exec_cmd("qs ipc -c selene call calendar toggle")) -- Almanach Lunaire (SUPER+C is kill-window)
hl.bind(mainMod .. " + W",     hl.dsp.exec_cmd("qs ipc -c selene call overview toggle"))  -- §4.7 Workspace overview
hl.bind(mainMod .. " + comma", hl.dsp.exec_cmd("qs ipc -c selene call settings toggle"))  -- §4.15 Selene Control
hl.bind(mainMod .. " + H",     hl.dsp.exec_cmd("qs ipc -c selene call shortcuts toggle"))  -- Carte des Raccourcis (cheat sheet)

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
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("bash -c 'brightnessctl -e4 -n2 set 5%+; PCT=$(brightnessctl | grep -oP \"(?<=\\()\\d+(?=%)\"); qs ipc -c selene call osd brightness $PCT'"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("bash -c 'brightnessctl -e4 -n2 set 5%-; PCT=$(brightnessctl | grep -oP \"(?<=\\()\\d+(?=%)\"); qs ipc -c selene call osd brightness $PCT'"), { locked = true, repeating = true })

-- Screenshots (grimblast)
hl.bind("Print", hl.dsp.exec_cmd("grimblast --notify copysave area"))
hl.bind(mainMod .. " + Print", hl.dsp.exec_cmd("grimblast --notify copysave screen"))
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.exec_cmd("grimblast --notify copysave area"))

-- Requires playerctl
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })

-- Corrected Volume control using wpctl (PipeWire)
-- Media Control keys (requires 'playerctl' installed)
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioStop", hl.dsp.exec_cmd("playerctl stop"), { locked = true })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })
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
hl.layer_rule({ name = "selene-blur-barbg", match = { namespace = "^selene:barbg$" }, blur = true })
hl.layer_rule({ name = "selene-blur-switcher",  match = { namespace = "^selene:switcher$" },  blur = true })
hl.layer_rule({ name = "selene-blur-console",   match = { namespace = "^selene:console$" },   blur = true })
-- selene:launcher: frosted-glass disc. The disc fill is translucent (Theme.discFrostAlpha
-- ~0.62) so blur shows the blurred desktop through it. ignore_alpha 0.5 sits BETWEEN the
-- scrim (Theme.launcherScrim ~0.45, stays sharp → no whole-screen frost) and the disc
-- (~0.62, frosts). When tuning from the settings UI keep: scrim alpha < 0.5 < disc alpha.
-- selene:launcher: full blur now (window-selector style backdrop — scrim is opaque enough
-- that the whole surface frosts the desktop, matching the switcher/console/power-menu).
hl.layer_rule({ name = "selene-blur-launcher",  match = { namespace = "^selene:launcher$" },  blur = true })
-- selene:notif reserves a full-height strip on the right for toasts but is transparent when
-- empty. Without ignore_alpha, blur frosted the whole empty rectangle (a blurred box on the
-- right). ignore_alpha 0.5 keeps the empty strip sharp; toast cards (bg 0.92) still frost.
hl.layer_rule({ name = "selene-blur-notif",     match = { namespace = "^selene:notif$" },     blur = true, ignore_alpha = 0.5 })
-- selene:popover: full-screen click-away surface is transparent; only the card (bg ~0.94)
-- frosts. ignore_alpha 0.5 keeps the transparent area sharp (no whole-screen frost).
hl.layer_rule({ name = "selene-blur-popover",   match = { namespace = "^selene:popover$" },   blur = true, ignore_alpha = 0.5 })
-- selene:journal: slide-from-right history panel. Click-away area is transparent; only the
-- panel (bg ~0.86) frosts. ignore_alpha 0.5 keeps the rest of the screen sharp.
hl.layer_rule({ name = "selene-blur-journal",   match = { namespace = "^selene:journal$" },   blur = true, ignore_alpha = 0.5 })
-- selene:calendar: full-screen scrim+starfield (SpaceBackdrop) → full blur like the console.
hl.layer_rule({ name = "selene-blur-calendar",  match = { namespace = "^selene:calendar$" },  blur = true })
hl.layer_rule({ name = "selene-blur-overview",  match = { namespace = "^selene:overview$" },  blur = true })
hl.layer_rule({ name = "selene-blur-settings",  match = { namespace = "^selene:settings$" },  blur = true })
hl.layer_rule({ name = "selene-blur-shortcuts", match = { namespace = "^selene:shortcuts$" }, blur = true })
hl.layer_rule({ name = "selene-blur-lock",      match = { namespace = "^selene:lock$" },      blur = true })

-- Game/fullscreen quiet rules land in Phase 3 (after CometBorderOverlay + AuraEffects).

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
