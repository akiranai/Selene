-- Minimal Hyprland that hosts the Selene login screen under greetd (see install-greeter.sh).
-- greetd runs: start-hyprland -- -c /usr/share/selene-greeter/hyprland-greeter.lua
-- The greeter quits after handing the session to greetd; this compositor then exits too.
hl.config({
    misc        = { disable_hyprland_logo = true, disable_splash_rendering = true },
    decoration  = { blur = { enabled = false }, shadow = { enabled = false } },
    animations  = { enabled = false },
    cursor      = { inactive_timeout = 0 },
    ecosystem   = { no_update_news = true, no_donation_nag = true },
    input       = { kb_layout = "us", kb_variant = "" },   -- install-greeter.sh puts your own layout here
})
hl.env("XCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland")
hl.env("SELENE_GREETER_SESSION", "start-hyprland")          -- and the way you start Hyprland here
hl.on("hyprland.start", function()
    hl.exec_cmd("sh -c 'qs -p /usr/share/selene-greeter/quickshell-selene/greeter.qml; hyprctl dispatch \"hl.dsp.exit()\"'")
end)
