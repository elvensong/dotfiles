-- Hyprland config (Lua). Wiki: https://wiki.hypr.land/Configuring/Start/
--
-- Sections, in load order:
--   PROGRAMS · MONITORS · AUTOSTART · ENVIRONMENT · PERMISSIONS · LOOK AND FEEL
--   INPUT · PLUGINS · WINDOW AND WORKSPACE RULES · KEYBINDINGS
--
-- Plugins (loaded by `hyprpm reload` at startup):
--   virtual-desktops  https://github.com/levnikmyskin/hyprland-virtual-desktops
--   scrolloverview    https://github.com/yayuuu/hyprland-scroll-overview


------------------
---- PROGRAMS ----
------------------

local terminal = "kitty"
local menu     = "rofi -matching fuzzy -modes 'drun,run' -show drun -icon-theme 'Papirus' -show-icons"
local browser  = "qutebrowser"


------------------
---- MONITORS ----
------------------

-- See https://wiki.hypr.land/Configuring/Basics/Monitors/
local laptopMonitor           = "eDP-1"
local externalMonitor         = "HDMI-A-1"
local laptopScaleAlone        = 1
local laptopScaleWithExternal = 1.5

local function laptopOn(scale)
    hl.monitor({ output = laptopMonitor, mode = "preferred", position = "auto", scale = scale })
end

local function externalOn()
    hl.monitor({ output = externalMonitor, mode = "preferred", position = "0x0", scale = "auto" })
end

local function monitorOff(output)
    hl.monitor({ output = output, disabled = true })
end

externalOn()
laptopOn(laptopScaleAlone)
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" }) -- any other output

-- Hyprland drops disabled outputs from get_monitors(), so we cannot read the
-- laptop's state back once we turn it off -- track it ourselves.
local laptopDisabled = false

local function countExternalMonitors()
    local count = 0
    for _, monitor in ipairs(hl.get_monitors()) do
        if monitor.name ~= laptopMonitor and monitor.dpms_status then
            count = count + 1
        end
    end
    return count
end

-- Laptop panel alone: tight gaps and wide columns to claw back space.
-- Docked: the roomy defaults from LOOK AND FEEL below.
local function applyCompactMode(compact)
    hl.config({
        general   = { gaps_in = compact and 2 or 5, gaps_out = compact and 4 or 20 },
        scrolling = { column_width = compact and 0.667 or 0.5 },
    })
end

-- Runs on startup, hotplug and config reload (see AUTOSTART).
local function applyLaptopScale()
    local externalCount = countExternalMonitors()
    applyCompactMode(externalCount == 0)

    -- Two or more external monitors: the laptop panel is just noise, turn it off.
    -- Hyprland relocates its workspaces to the remaining outputs automatically.
    if externalCount >= 2 then
        if not laptopDisabled then
            laptopDisabled = true
            monitorOff(laptopMonitor)
        end
        return
    end

    local laptop      = hl.get_monitor(laptopMonitor)
    local targetScale = externalCount > 0 and laptopScaleWithExternal or laptopScaleAlone

    -- No external output: the laptop panel must be on, even if it was disabled
    -- before a config reload (flag lost) or by the SUPER+CTRL+P layout cycle.
    if laptopDisabled or (externalCount == 0 and not laptop) then
        laptopDisabled = false
        laptopOn(targetScale)
        return
    end

    -- Hyprland snaps fractional scales to integer-pixel values (e.g. 1.67 -> 1.6666667),
    -- so the tolerance must be wide enough to absorb that, or this guard never passes
    -- and applyLaptopScale re-fires forever via monitor.layout_changed.
    if laptop and math.abs(laptop.scale - targetScale) >= 0.02 then
        laptopOn(targetScale)
    end
end

-- SUPER+CTRL+P cycles: laptop only -> external only -> side by side.
-- Each step enables the target output before disabling the other, so we never
-- sit at zero screens. ponytail: assumes HDMI-A-1 is plugged in; with it unplugged,
-- "external only" goes black until the next press.
local monitorLayouts = {
    function() laptopOn(laptopScaleAlone); monitorOff(externalMonitor) end,
    function() externalOn(); monitorOff(laptopMonitor) end,
    function() externalOn(); laptopOn(laptopScaleWithExternal) end,
}
local monitorLayoutIndex = 0

local function cycleMonitorLayout()
    monitorLayoutIndex = monitorLayoutIndex % #monitorLayouts + 1
    monitorLayouts[monitorLayoutIndex]()
end

-- dir: -1 = left, 1 = right. Moves the focused window to the visible workspace
-- of the nearest monitor on that side, so it stays on the current vdesk.
local function moveWindowToMonitor(dir)
    local current = hl.get_active_monitor()
    if not current then return end
    local target
    for _, m in ipairs(hl.get_monitors()) do
        local dx = (m.x - current.x) * dir
        if dx > 0 and (not target or dx < (target.x - current.x) * dir) then
            target = m
        end
    end
    if target and target.active_workspace then
        hl.dispatch(hl.dsp.window.move({ workspace = tostring(target.active_workspace.id) }))
    end
end

-- Swap the visible workspaces of the focused and next monitor (the two halves
-- of the current vdesk); the vdesk plugin remembers the swapped layout.
local function swapWithNextMonitor()
    local monitors = hl.get_monitors()
    if #monitors < 2 then return end
    for i, m in ipairs(monitors) do
        if m.focused then
            local other = monitors[i % #monitors + 1]
            hl.dispatch(hl.dsp.workspace.swap_monitors({ monitor1 = m.name, monitor2 = other.name }))
            return
        end
    end
end


-------------------
---- AUTOSTART ----
-------------------

-- See https://wiki.hypr.land/Configuring/Basics/Autostart/
hl.on("hyprland.start", function()
    applyLaptopScale()
    hl.exec_cmd("hyprpaper")
    hl.exec_cmd("quickshell -d")
    hl.exec_cmd("systemctl --user start hyprpolkitagent")
    hl.exec_cmd("udiskie &")      -- automount USB mass storage
    hl.exec_cmd("fcitx5 -d")      -- input method for English/Vietnamese
    hl.exec_cmd("emacs --daemon") -- Emacs server
    hl.exec_cmd("hyprpm reload")  -- load plugins
    hl.exec_cmd("hypridle")       -- lock 10min, dpms off 15min, suspend 30min
    -- Clipboard history for the quickshell picker (SUPER+Y)
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
end)

-- NOTE: do NOT hook applyLaptopScale to monitor.layout_changed — the function
-- itself changes the layout (hl.monitor), which would re-fire this event and loop.
-- monitor.added/removed cover hotplug; config.reloaded covers manual reloads.
hl.on("monitor.added", applyLaptopScale)
hl.on("monitor.removed", applyLaptopScale)
hl.on("config.reloaded", applyLaptopScale)


-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Environment-variables/
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("QT_QPA_PLATFORM", "wayland")
hl.env("XMODIFIERS", "@im=fcitx")
hl.env("QT_IM_MODULE", "fcitx")
hl.env("GTK_IM_MODULE", "fcitx")
hl.env("SDL_IM_MODULE", "fcitx")


---------------------
---- PERMISSIONS ----
---------------------

-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Permissions/
-- Changes here need a Hyprland restart.
hl.permission("/usr/(bin|local/bin)/hyprpm", "plugin", "allow")


-----------------------
---- LOOK AND FEEL ----
-----------------------

-- See https://wiki.hypr.land/Configuring/Basics/Variables/
hl.config({
    general = {
        -- gaps here are the docked defaults; applyCompactMode overrides them at runtime
        gaps_in     = 5,
        gaps_out    = 20,
        border_size = 2,
        col = {
            active_border   = { colors = { "rgba(33ccffee)", "rgba(00ff99ee)" }, angle = 45 },
            inactive_border = "rgba(595959aa)",
        },
        resize_on_border = false,
        allow_tearing    = false, -- see https://wiki.hypr.land/Configuring/Advanced-and-Cool/Tearing/
        layout           = "scrolling",
    },

    decoration = {
        rounding         = 10,
        rounding_power   = 2,
        active_opacity   = 1.0,
        inactive_opacity = 1.0,
        shadow = {
            enabled      = true,
            range        = 4,
            render_power = 3,
            color        = 0xee1a1a1a,
        },
        blur = {
            enabled  = true,
            size     = 3,
            passes   = 1,
            vibrancy = 0.1696,
        },
    },

    animations = {
        enabled = true,
    },

    -- See https://wiki.hypr.land/Configuring/Layouts/Scrolling-Layout/
    scrolling = {
        fullscreen_on_one_column = true,
        column_width             = 0.5, -- docked default; applyCompactMode overrides it
        focus_fit_method         = 1,
        follow_min_visible       = 0.4,
    },

    -- See https://wiki.hypr.land/Configuring/Layouts/Dwindle-Layout/
    dwindle = {
        preserve_split = true,
    },

    -- See https://wiki.hypr.land/Configuring/Layouts/Master-Layout/
    master = {
        new_status                    = "master",
        allow_small_split             = true,
        slave_count_for_center_master = 5,
        center_master_fallback        = "left",
        orientation                   = "center",
        special_scale_factor          = 0.8,
    },

    render = {
        -- Never switch a monitor to HDR on its own (1 flips the LG into HDR for fullscreen HDR video)
        cm_auto_hdr = 0,
    },

    misc = {
        force_default_wallpaper = -1,
        disable_hyprland_logo   = false,
    },
})

-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Animations/
hl.curve("easeOutQuint",   { type = "bezier", points = { {0.23, 1},    {0.32, 1}    } })
hl.curve("easeInOutCubic", { type = "bezier", points = { {0.65, 0.05}, {0.36, 1}    } })
hl.curve("linear",         { type = "bezier", points = { {0, 0},       {1, 1}       } })
hl.curve("almostLinear",   { type = "bezier", points = { {0.5, 0.5},   {0.75, 1}    } })
hl.curve("quick",          { type = "bezier", points = { {0.15, 0},    {0.1, 1}     } })
hl.curve("easy",           { type = "spring", mass = 1, stiffness = 71.2633, dampening = 15.8273644 })

hl.animation({ leaf = "global",        enabled = true,  speed = 10,   bezier = "default" })
hl.animation({ leaf = "border",        enabled = true,  speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true,  speed = 4.79, spring = "easy" })
hl.animation({ leaf = "windowsIn",     enabled = true,  speed = 4.1,  spring = "easy",         style = "popin 87%" })
hl.animation({ leaf = "windowsOut",    enabled = true,  speed = 1.49, bezier = "linear",       style = "popin 87%" })
hl.animation({ leaf = "fadeIn",        enabled = true,  speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true,  speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true,  speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true,  speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true,  speed = 4,    bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true,  speed = 1.5,  bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true,  speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true,  speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true,  speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = true,  speed = 1.21, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true,  speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "zoomFactor",    enabled = true,  speed = 7,    bezier = "quick" })


---------------
---- INPUT ----
---------------

hl.config({
    input = {
        kb_layout    = "us",
        kb_variant   = "",
        kb_model     = "",
        kb_options   = "",
        kb_rules     = "",
        follow_mouse = 1,
        sensitivity  = 0, -- -1.0 - 1.0, 0 means no modification
        touchpad = {
            natural_scroll = false,
        },
    },
})

-- 3-finger swipe = native workspace swipe (on one monitor that is the same as switching vdesk)
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Devices/
hl.device({
    name          = "foostan-corne-mouse",
    sensitivity   = -0.9,
    accel_profile = "adaptive",
})


-----------------
---- PLUGINS ----
-----------------

-- Virtual desktops: one vdesk spans every monitor (vdesk N = workspaces
-- (N-1)*monitors+1 .. N*monitors). Binds are in KEYBINDINGS.
--
-- vdesk names live in ~/.config/hypr/vdesk-names, one "id:name" per line.
-- The quickshell rename prompt (pencil / right-click / SUPER+SHIFT+N) rewrites
-- that file, then calls reloadVdeskNames() + `hyprctl printdesk` (which makes the
-- plugin re-parse names) instead of a full `hyprctl reload`, which stalls the screen.
local function readVdeskNames()
    local file = io.open(os.getenv("HOME") .. "/.config/hypr/vdesk-names")
    if not file then return "" end
    local names = {}
    for line in file:lines() do
        if line:match("^%d+:.") then
            table.insert(names, (line:gsub(",", " ")))
        end
    end
    file:close()
    return table.concat(names, ",")
end

-- Global on purpose: called via `hyprctl dispatch 'function() reloadVdeskNames() end'`.
function reloadVdeskNames()
    hl.config({ plugin = { virtual_desktops = { names = readVdeskNames() } } })
end

hl.config({
    plugin = {
        virtual_desktops = {
            names           = readVdeskNames(),
            monitor_order   = "HDMI-A-1, DP-1, eDP-1", -- left to right; absent outputs are skipped
            notifyinit      = 0,
            cycleworkspaces = 0, -- re-pressing the current vdesk key does nothing (SUPER+SHIFT+Y swaps instead)
        },

        scrolloverview = {
            gesture_distance = 300,        -- how far is the "max" for the gesture
            scale            = 0.75,       -- preferred overview scale
            workspace_gap    = 100,
            layout           = "vertical", -- vertical, horizontal, or auto (per-monitor orientation)
            wallpaper        = 2,          -- 0: global only, 1: per-workspace only, 2: both
            blur             = true,       -- blur only the main overview wallpaper
            shadow = {
                enabled = true,
                range   = 50,
            },
        },
    },
})


-----------------------------------
---- WINDOW AND WORKSPACE RULES ----
-----------------------------------

-- See https://wiki.hypr.land/Configuring/Basics/Window-Rules/
-- and https://wiki.hypr.land/Configuring/Basics/Workspace-Rules/

-- Special workspaces (scratchpads), toggled with SUPER+<bind>.
-- `spawn` runs when opening the workspace finds no `class` window on it (first use, or after you closed it).
local specialWorkspaces = {
    { workspace = "term",    bind = "g", class = "kitty", spawn = terminal },
    { workspace = "browser", bind = "v", on_created_empty = browser .. " --target=window https://chatgpt.com" },
    -- emacsclient's frame belongs to the daemon, not the spawned pid, so the emacs-scratch rule below places it
    { workspace = "emacs",   bind = "e", class = "emacs", spawn = [[emacsclient -c -n -a '' -F '((name . "emacs-scratch"))']] },
}

for _, v in ipairs(specialWorkspaces) do
    hl.workspace_rule({ workspace = "special:" .. v.workspace, on_created_empty = v.on_created_empty, gaps_out = 60, gaps_in = 20 })
end

hl.window_rule({
    name      = "emacs-scratch",
    match     = { title = "^emacs-scratch$" },
    workspace = "special:emacs",
})

-- SSH host picker (~/bin/sshf, SUPER+O) in a floating kitty
hl.window_rule({
    name   = "sshf-float",
    match  = { class = "^sshf$" },
    float  = true,
    size   = "1100 650",
    center = true,
})

hl.window_rule({
    -- Ignore maximize requests from all apps
    name           = "suppress-maximize-events",
    match          = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    -- Fix some dragging issues with XWayland
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})

hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },
    move  = "20 monitor_h-120",
    float = true,
})

hl.window_rule({
    name         = "jetbrains-dialog-focus",
    match        = { class = "^(jetbrains-.*)$", float = 1, title = "^$" }, -- IntelliJ "Find in files" dialog
    stay_focused = true,
    dim_around   = true,
    -- no confine_pointer: it makes the dialog impossible to resize with the mouse
})

hl.window_rule({
    name  = "jetbrains-dialog-float",
    match = { class = "^(jetbrains-idea.*)$", title = "^(Merge.*)$" },
    float = true,
})

hl.window_rule({
    name  = "printscreen-edit-window-float",
    match = { title = "^(satty.*)$" },
    float = true,
})


---------------------
---- KEYBINDINGS ----
---------------------

-- See https://wiki.hypr.land/Configuring/Basics/Binds/
local mainMod = "SUPER"

-- Make every global bind also work inside submaps (e.g. the scroll overview),
-- unless it sets submap_universal itself. Binds declared inside
-- hl.define_submap stay local to that submap, so the overview's plain
-- h/j/k/l/return/escape keys don't leak into normal use.
-- Must stay above the first hl.bind / hl.define_submap.
local insideSubmap = false
local rawDefineSubmap = hl.define_submap
hl.define_submap = function(...)
    insideSubmap = true
    local result = rawDefineSubmap(...)
    insideSubmap = false
    return result
end

local rawBind = hl.bind
hl.bind = function(keys, action, opts)
    if not insideSubmap then
        opts = opts or {}
        if opts.submap_universal == nil then
            opts.submap_universal = true
        end
    end
    return rawBind(keys, action, opts)
end

-- Apps and shell
hl.bind(mainMod .. " + Return",    hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + Backspace", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + O",         hl.dsp.exec_cmd("kitty --class sshf -e $HOME/bin/sshf"))
hl.bind(mainMod .. " + CTRL + L",  hl.dsp.exec_cmd("hyprlock"))
hl.bind(mainMod .. " + SHIFT + N", hl.dsp.exec_cmd("quickshell ipc call workspace-rename open"))
hl.bind(mainMod .. " + M",         hl.dsp.exec_cmd("quickshell ipc call notifications toggle"))
hl.bind(mainMod .. " + Y",         hl.dsp.exec_cmd("quickshell ipc call clipboard toggle"))

-- Screenshots and color picker
hl.bind("Print",                   hl.dsp.exec_cmd('grim -g "$(slurp)" - | satty -f -')) -- region -> annotate in satty
hl.bind("SHIFT + Print",           hl.dsp.exec_cmd([[grim -o "$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name')"]])) -- focused monitor -> file (by output name, so scaling can't skew it)
hl.bind(mainMod .. " + CTRL + Print", hl.dsp.exec_cmd("hyprpicker -a"))

-- Windows
hl.bind(mainMod .. " + Q",          hl.dsp.window.close())
hl.bind(mainMod .. " + ALT + I",    hl.dsp.window.float())
hl.bind(mainMod .. " + CTRL + I",   hl.dsp.window.pin())
hl.bind(mainMod .. " + N",          hl.dsp.group.toggle())
hl.bind(mainMod .. " + A",          hl.dsp.focus({ last = true }))
hl.bind(mainMod .. " + mouse:272",  hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273",  hl.dsp.window.resize(), { mouse = true })

-- Focus with SUPER + arrows or h/j/k/l
for _, d in ipairs({ { "left", "h" }, { "right", "l" }, { "up", "k" }, { "down", "j" } }) do
    hl.bind(mainMod .. " + " .. d[1], hl.dsp.focus({ direction = d[1] }))
    hl.bind(mainMod .. " + " .. d[2], hl.dsp.focus({ direction = d[1] }))
end

-- Scrolling layout
hl.bind(mainMod .. " + ALT + H",   hl.dsp.layout("colresize -conf"))
hl.bind(mainMod .. " + ALT + L",   hl.dsp.layout("colresize +conf"))
hl.bind(mainMod .. " + ALT + F",   hl.dsp.layout("fit all"))    -- squeeze all columns into view
hl.bind(mainMod .. " + SHIFT + H", hl.dsp.layout("swapcol l"))  -- swap column with left neighbour
hl.bind(mainMod .. " + SHIFT + L", hl.dsp.layout("swapcol r"))  -- swap column with right neighbour
hl.bind(mainMod .. " + SHIFT + I", hl.dsp.layout("promote"))

-- Virtual desktops: SUPER+<key> or SUPER+<n> switches, SUPER+SHIFT+<key> moves the window there
local vdeskKeys = { "x", "c", "d", "r", "s", "t", "w", "f", "p" }
for i, key in ipairs(vdeskKeys) do
    local id = tostring(i)
    hl.bind(mainMod .. " + " .. key,         function() hl.plugin.virtual_desktops.vdesk(id) end)
    hl.bind(mainMod .. " + " .. id,          function() hl.plugin.virtual_desktops.vdesk(id) end)
    hl.bind(mainMod .. " + SHIFT + " .. key, function() hl.plugin.virtual_desktops.movetodesk(id) end)
end
hl.bind(mainMod .. " + mouse_down", function() hl.plugin.virtual_desktops.cyclevdesks() end)
hl.bind(mainMod .. " + mouse_up",   function() hl.plugin.virtual_desktops.backcyclevdesks() end)

-- ALT+<n>: jump straight to raw workspace n (bypasses vdesks)
for i = 1, 10 do
    hl.bind("ALT + " .. i % 10, hl.dsp.focus({ workspace = i }))
end

-- Monitors (within the current vdesk)
hl.bind(mainMod .. " + comma",          hl.dsp.focus({ monitor = "l" }))
hl.bind(mainMod .. " + period",         hl.dsp.focus({ monitor = "r" }))
hl.bind(mainMod .. " + SHIFT + comma",  function() moveWindowToMonitor(-1) end)
hl.bind(mainMod .. " + SHIFT + period", function() moveWindowToMonitor(1) end)
hl.bind(mainMod .. " + SHIFT + Y",      swapWithNextMonitor)
hl.bind(mainMod .. " + CTRL + P",       cycleMonitorLayout)

-- Special workspaces: SUPER+<bind> toggles (spawning its app if missing), SUPER+SHIFT+<bind> moves the window there
local function hasClassWindow(workspace, class)
    for _, w in ipairs(hl.get_windows({ workspace = workspace })) do
        if w.class == class then
            return true
        end
    end
    return false
end

for _, v in ipairs(specialWorkspaces) do
    local name = "special:" .. v.workspace
    hl.bind(mainMod .. " + " .. v.bind, function()
        local active = hl.get_active_special_workspace()
        local opening = not (active and active.name == name)
        if opening and v.spawn and not hasClassWindow(name, v.class) then
            hl.exec_cmd(v.spawn, { workspace = name })
        end
        hl.dispatch(hl.dsp.workspace.toggle_special({ workspace = v.workspace }))
    end)
    hl.bind(mainMod .. " + SHIFT + " .. v.bind, hl.dsp.window.move({ workspace = name }))
end

-- Scroll overview: SUPER+Delete toggles it; keys below only apply while it is open
hl.bind(mainMod .. " + Delete", function() hl.plugin.scrolloverview.overview("toggle all") end)

-- Select the clicked/highlighted window (or just the workspace), then close the overview.
local function overviewSelectAndClose()
    hl.plugin.scrolloverview.overview("select")
    hl.plugin.scrolloverview.window("select")
    hl.plugin.scrolloverview.overview("off")
end

hl.define_submap("scrolloverview", function()
    hl.bind("h",         hl.plugin.scrolloverview.navigate("left"))
    hl.bind("l",         hl.plugin.scrolloverview.navigate("right"))
    hl.bind("k",         hl.plugin.scrolloverview.navigate("up"))
    hl.bind("j",         hl.plugin.scrolloverview.navigate("down"))
    hl.bind("return",    overviewSelectAndClose, { mouse = true })
    hl.bind("escape",    hl.plugin.scrolloverview.overview("off"))
    hl.bind("mouse:272", overviewSelectAndClose, { mouse = true })
    hl.bind("mouse:274", hl.plugin.scrolloverview.window("close"), { mouse = true })
end)

-- Key lock indicator (quickshell bar/KeyLocks.qml). Every key here still reaches the app.
local passThrough = { non_consuming = true, ignore_mods = true }
-- Caps Lock: re-read the state on release, once it has settled
hl.bind("Caps_Lock", hl.dsp.exec_cmd("quickshell ipc call keylocks refreshCaps"),
    { non_consuming = true, ignore_mods = true, release = true })
-- Caps Word lives in the Charybdis firmware, which sends F24 (keycode 202) whenever it toggles.
-- It ends on the next key that isn't a letter, digit, -, _, Backspace or Delete, so the capsword
-- submap hides the pill on those keys.
local function capsWord(on)
    return function()
        hl.exec_cmd("quickshell ipc call keylocks capsWord " .. tostring(on))
        hl.dispatch(hl.dsp.submap(on and "capsword" or "reset"))
    end
end
hl.bind("code:202", capsWord(true), { submap_universal = false })
hl.define_submap("capsword", function()
    hl.bind("code:202", capsWord(false))
    for _, key in ipairs({ "space", "Return", "Tab", "Escape", "comma", "period", "slash", "semicolon",
        "apostrophe", "grave", "backslash", "equal", "bracketleft", "bracketright",
        "Left", "Right", "Up", "Down", "Home", "End" }) do
        hl.bind(key, capsWord(false), passThrough)
    end
end)

-- Media and brightness keys (work on the lock screen too)
local mediaOpts = { locked = true, repeating = true }
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), mediaOpts)
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      mediaOpts)
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     mediaOpts)
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   mediaOpts)
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                  mediaOpts)
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                  mediaOpts)
hl.bind("XF86AudioNext",         hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause",        hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",         hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",         hl.dsp.exec_cmd("playerctl previous"),   { locked = true })
