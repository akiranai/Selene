-- Minimal Hyprland that hosts the Selene login screen under greetd (see install-greeter.sh).
-- greetd runs: start-hyprland -- -c /usr/share/selene-greeter/hyprland-greeter.lua
-- The greeter quits after handing the session to greetd; this compositor then exits too.
hl.config({
    misc        = { disable_hyprland_logo = true, disable_splash_rendering = true },
    decoration  = { blur = { enabled = false }, shadow = { enabled = false } },
    animations  = { enabled = false },
    cursor      = { inactive_timeout = 0 },
})
hl.env("XCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland")
hl.on("hyprland.start", function()
    hl.exec_cmd("sh -c 'qs -p /usr/share/selene-greeter/quickshell-selene/greeter.qml; hyprctl dispatch \"hl.dsp.exit()\"'")
end)
