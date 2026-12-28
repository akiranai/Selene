-- A screen that goes away (unplugged, switched off, lid shut) hands its workspaces to one that stays,
-- and Hyprland leaves them hidden there. The one you were working on is shown instead; when the screen
-- is back, the workspace it had covered comes back too.
local shown, focused = {}, nil      -- what each screen shows, the screen in use
local leaving, covered = nil, {}    -- the workspace being taken off a screen; screen gone -> what it covered

local function note(m)
    if m and m.name and m.active_workspace then shown[m.name] = m.active_workspace.id end
end
for _, m in ipairs(hl.get_monitors() or {}) do note(m); if m.focused then focused = m.name end end

local function show(id) hl.dispatch(hl.dsp.focus({ workspace = tostring(id) })) end

hl.on("workspace.active", function(ws)
    if ws and not ws.special and ws.monitor then shown[ws.monitor.name] = ws.id end
end)
-- on an unplug the events come in this order: workspaces moved, focus moved, screen removed
hl.on("workspace.move_to_monitor", function(ws)
    if not ws or not ws.monitor then return end
    for name, id in pairs(shown) do
        if id == ws.id and name ~= ws.monitor.name then leaving = { from = name, id = id, inUse = focused == name } end
    end
end)
hl.on("monitor.focused", function(m) if m then focused = m.name; note(m) end end)

hl.on("monitor.removed", function(m)
    local gone, l = m and m.name, leaving
    leaving = nil
    if not gone then return end
    shown[gone] = nil
    if not l or l.from ~= gone then return end
    hl.timer(function()
        local ws = hl.get_workspace(tostring(l.id))
        local on = ws and ws.monitor
        local now = on and on.active_workspace
        if not now or ws.windows == 0 or now.id == ws.id or now.has_fullscreen then return end
        if not l.inUse and now.windows > 0 then return end      -- you were busy on the other screen
        covered[gone] = { on = on.name, id = now.id }
        show(l.id)
    end, { timeout = 150, type = "oneshot" })
end)

hl.on("monitor.added", function(m)
    note(m)
    local c = m and covered[m.name]
    if not c then return end
    covered[m.name] = nil
    hl.timer(function()
        local on, use = hl.get_monitor(c.on), hl.get_active_workspace()
        local now = on and on.active_workspace
        if not now or now.id == c.id or now.windows > 0 then return end
        show(c.id)
        if use and use.id ~= now.id then show(use.id) end
    end, { timeout = 300, type = "oneshot" })
end)
