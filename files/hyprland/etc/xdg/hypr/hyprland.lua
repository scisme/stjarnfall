-- Stjärnfall's default Hyprland settings, based on Hyprland's own example.
-- To change something, make the file ~/.config/hypr/hyprland.lua with this as its first line:
--     dofile("/etc/xdg/hypr/hyprland.lua")
-- and add your own settings below it. Updates to these defaults still arrive that way.
-- Documentation: https://wiki.hypr.land/configuring/


------------------
---- MONITORS ----
------------------

stjarnfall_desktop = true -- lets a personal settings file see that the bar, dock and so on are included

-- See https://wiki.hypr.land/configuring/core/monitors/
-- The monitors and keyboard layout, shared with the login screen
dofile("/usr/share/stjarnfall/hardware.lua")


---------------------
---- MY PROGRAMS ----
---------------------

-- Set programs that you use
local terminal    = "kitty"
local fileManager = "thunar"
local menu        = "/usr/libexec/stjarnfall-shell bar popup main"


-------------------
---- AUTOSTART ----
-------------------

-- The bar, dock, notifications, wallpaper, idle lock and password prompts are user services
-- (see files/scripts/set-up-hyprland.sh). Only the clipboard history starts here.
hl.on("hyprland.start", function()
    hl.exec_cmd("wl-paste --watch cliphist store")
end)


-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

-- See https://wiki.hypr.land/configuring/core/environment-variables/

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")


-----------------------
---- LOOK AND FEEL ----
-----------------------

-- Refer to https://wiki.hypr.land/configuring/core/config-options/
hl.config({
    general = {
        gaps_in  = 5,
        gaps_out = 10,

        border_size = 2,

        -- The look follows the logo: a white star with a fading silver tail on a dark night sky
        col = {
            active_border   = { colors = {"rgba(ffffffff)", "rgba(ffffff26)"}, angle = 45 },
            inactive_border = "rgba(ffffff1f)",
        },

        -- Set to true to enable resizing windows by clicking and dragging on borders and gaps
        resize_on_border = true,

        -- Please see https://wiki.hypr.land/configuring/extra/tearing/ before you turn this on
        allow_tearing = false,

        layout = "dwindle",
    },

    decoration = {
        rounding       = 16,
        rounding_power = 2,

        -- Change transparency of focused and unfocused windows
        active_opacity   = 1.0,
        inactive_opacity = 1.0,

        shadow = {
            enabled      = true,
            range        = 4,
            render_power = 3,
            color        = 0xee1a1a1a,
        },

        blur = {
            enabled   = true,
            size      = 5,
            passes    = 3,
            vibrancy  = 0.3,
            popups    = true,
        },
    },

    animations = {
        enabled = true,
    },
})

-- Default curves and animations, see https://wiki.hypr.land/configuring/core/animations/
hl.curve("easeOutQuint",   { type = "bezier", points = { {0.23, 1},    {0.32, 1}    } })
hl.curve("easeInOutCubic", { type = "bezier", points = { {0.65, 0.05}, {0.36, 1}    } })
hl.curve("linear",         { type = "bezier", points = { {0, 0},       {1, 1}       } })
hl.curve("almostLinear",   { type = "bezier", points = { {0.5, 0.5},   {0.75, 1}    } })
hl.curve("quick",          { type = "bezier", points = { {0.15, 0},    {0.1, 1}     } })

hl.animation({ leaf = "global",        enabled = true,  speed = 10,   bezier = "default" })
hl.animation({ leaf = "border",        enabled = true,  speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "fadeIn",        enabled = true,  speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true,  speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true,  speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true,  speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true,  speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true,  speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "zoomFactor",    enabled = true,  speed = 7,    bezier = "quick" })

-- Smooth movement without overshoot. Damping below 31 adds bounce
hl.curve("glide", { type = "spring", mass = 1, stiffness = 240, damping = 32 })
hl.animation({ leaf = "windows",    enabled = true, speed = 5, spring = "glide" })
hl.animation({ leaf = "windowsIn",  enabled = true, speed = 5, spring = "glide", style = "popin 85%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2, bezier = "easeOutQuint", style = "popin 80%" })
hl.animation({ leaf = "layersIn",   enabled = true, speed = 5, spring = "glide", style = "popin 85%" })
hl.animation({ leaf = "layersOut",  enabled = true, speed = 2, bezier = "easeOutQuint", style = "popin 90%" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 5, spring = "glide", style = "slidevert" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 5, spring = "glide", style = "slidevert" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 5, spring = "glide", style = "slidevert" })

-- See https://wiki.hypr.land/configuring/layouts/dwindle-layout/ for more
hl.config({
    dwindle = {
        preserve_split = true, -- You probably want this
    },
})

-- See https://wiki.hypr.land/configuring/layouts/master-layout/ for more
hl.config({
    master = {
        new_status = "master",
    },
})

-- See https://wiki.hypr.land/configuring/layouts/scrolling-layout/ for more
hl.config({
    scrolling = {
        fullscreen_on_one_column = true,
    },
})

----------------
----  MISC  ----
----------------

hl.config({
    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
    },
})


----------------
---- LAYERS ----
----------------

hl.config({
    layers = {
        allow_new_top_layers_over_existing_fullscreen = true, -- Set to false to make newly mapped top layers render below existing covering fullscreen window
    },
})


---------------
---- INPUT ----
---------------

hl.config({
    input = {
        follow_mouse = 1,

        sensitivity = 0, -- -1.0 - 1.0, 0 means no modification.

        touchpad = {
            natural_scroll = false,
        },
    },
})

hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace"
})


---------------------
---- KEYBINDINGS ----
---------------------

local mainMod = "SUPER" -- Sets "Windows" key as main modifier

-- Example binds, see https://wiki.hypr.land/configuring/core/binds/ for more
hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + C", hl.dsp.window.close())
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + V", function() toggle_floating() end)
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + Space", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("loginctl lock-session"))
hl.bind(mainMod .. " + N", hl.dsp.exec_cmd("/usr/libexec/stjarnfall-shell bar popup notifications"))
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen())
hl.bind(mainMod .. " + SHIFT + E", hl.dsp.exec_cmd("/usr/libexec/stjarnfall-shell bar popup power"))
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.exec_cmd("/usr/libexec/stjarnfall-shell clipboard toggle"))

-- Screenshots and recordings: Print opens the choices, and Print again takes an area. Shift+Print takes the whole screen
hl.bind("Print", hl.dsp.exec_cmd("/usr/libexec/stjarnfall-shell bar capture"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("/usr/libexec/stjarnfall-capture picture screen"))
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))    -- dwindle only

-- Move focus with mainMod + arrow keys. Up and down are with the workspaces, further below
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))

-- Switch workspaces with mainMod + [0-9]
-- Move active window to a workspace with mainMod + SHIFT + [0-9]
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key,             hl.dsp.focus({ workspace = i}))
    hl.bind(mainMod .. " + SHIFT + " .. key,     hl.dsp.window.move({ workspace = i }))
end

-- Example special workspace (scratchpad)
hl.bind(mainMod .. " + S",         hl.dsp.workspace.toggle_special("magic"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Laptop multimedia keys for volume and LCD brightness
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("/usr/libexec/stjarnfall-shell bar brightness $(brightnessctl -m -e4 -n2 set 5%+ | cut -d, -f4 | tr -d %)"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("/usr/libexec/stjarnfall-shell bar brightness $(brightnessctl -m -e4 -n2 set 5%- | cut -d, -f4 | tr -d %)"), { locked = true, repeating = true })

-- Requires playerctl
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })


--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- See https://wiki.hypr.land/configuring/core/rules/

-- Example window rules that are useful

hl.window_rule({
    -- Ignore maximize requests from all apps. You'll probably like this.
    name  = "suppress-maximize-events",
    match = { class = ".*" },

    suppress_event = "maximize",
})

-- Don't lock or turn the screen off during fullscreen games and videos
hl.window_rule({
    name  = "stay-awake-in-fullscreen",
    match = { class = ".*" },

    idle_inhibit = "fullscreen",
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

-- Hyprland-run windowrule
hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },

    move  = "20 monitor_h-120",
    float = true,
})

---------------------------
---- PANELS AND POPUPS ----
---------------------------

-- Blur behind the popups, the notch and the dock, which are see-through
hl.layer_rule({
    name         = "blur-panels",
    match        = { namespace = "^(stjarnfall-(popup|bar|workspaces)|dock)$" },
    blur         = true,
    ignore_alpha = 0.1,
})
-- The popups slide out from under the bar and dock by themselves
hl.layer_rule({
    name    = "popups-slide-themselves",
    match   = { namespace = "^stjarnfall-popup$" },
    no_anim = true,
})

--------------------------------------
---- OWN WORKSPACES AND SWITCHING ----
--------------------------------------

-- Games, and anything else that opens in full screen, get a workspace of their own.
-- When they close, you go back to where you were. Making a window full screen later,
-- such as a video in Firefox, doesn't move it.
local own = { new = {}, home = {} }
-- Games share a workspace called "game". It has a high number, so that it lies below all the others: Hyprland slides a
-- workspace without a number in from above
own.game_id = 99

function own.is_game(w)
    local class = w.class or ""
    if w.content_type == "game" or class:find("^steam_app_") or class:find("^gamescope")
        or class:lower():find("%.exe$") then
        return true
    end
    -- Steam marks every game it starts, also native Linux ones
    local file = io.open("/proc/" .. tostring(w.pid) .. "/environ", "rb")
    if not file then return false end
    local env = file:read("a") or ""
    file:close()
    return env:find("SteamAppId=%d") ~= nil
end

function own.check(w)
    if not w or not w.workspace or w.workspace.special then return end
    if (w.fullscreen or 0) < 2 or own.home[w.address] then return end
    local game = own.is_game(w)
    if not (game or own.new[w.address]) then return end
    if not game and w.workspace.windows < 2 then return end -- already alone
    own.home[w.address] = w.workspace.id
    hl.dispatch(hl.dsp.window.move({ workspace = game and own.game_id or "emptynm", window = "address:" .. w.address }))
    if game then hl.dispatch(hl.dsp.workspace.rename({ workspace = own.game_id, name = "game" })) end
    -- Also when another window had the focus, such as the launcher
    hl.dispatch(hl.dsp.focus({ window = "address:" .. w.address }))
end

function own.opened(w)
    local address = w.address
    own.new[address] = true
    hl.timer(function() own.new[address] = nil end, { timeout = 10000, type = "oneshot" })
    own.check(w)
    -- The assistant's language model makes room in the graphics memory for a game
    if own.is_game(w) then hl.exec_cmd("systemctl --user --no-block stop stjarnfall-assistant.service") end
end

function own.closed(w)
    local home = own.home[w.address]
    own.home[w.address] = nil
    if not home then return end
    hl.timer(function()
        local now = hl.get_active_workspace()
        if now and now.is_empty then hl.dispatch(hl.dsp.focus({ workspace = home })) end
    end, { timeout = 200, type = "oneshot" })
end

hl.on("window.open", function(w) own.opened(w) end)
hl.on("window.fullscreen", function(w) own.check(w) end)
hl.on("window.close", function(w) own.closed(w) end)

-- The workspaces in use lie above each other, in the same order as the dots on the left edge. This is the one above (-1)
-- or below (1), or nil. Below the last one there is an empty one, when that is asked for
function own.row(by, empty_too)
    local now = hl.get_active_workspace()
    if not now then return nil end
    local list = {}
    for _, w in ipairs(hl.get_workspaces()) do
        if not w.special and w.monitor and now.monitor and w.monitor.name == now.monitor.name then
            table.insert(list, w)
        end
    end
    local function place(w) return (w.id and w.id >= 1) and w.id or math.huge end
    table.sort(list, function(a, b)
        if place(a) ~= place(b) then return place(a) < place(b) end
        return a.name < b.name
    end)
    for i, w in ipairs(list) do
        if w.name == now.name then
            local to = list[i + by]
            if to then return place(to) == math.huge and "name:" .. to.name or to.id end
            if by > 0 and empty_too and now.windows > 0 and place(now) < own.game_id then return now.id + 1 end
            return nil
        end
    end
end
function own.go(by, empty_too)
    local to = own.row(by, empty_too)
    if to then hl.dispatch(hl.dsp.focus({ workspace = to })) end
end

-- Super+Up and Super+Down go to the window above or below, and from the outermost one to the next workspace
function own.up_or_down(by)
    local me = hl.get_active_window()
    if me and not me.floating and (me.fullscreen or 0) < 2 then
        for _, w in ipairs(hl.get_windows()) do
            if w.address ~= me.address and not w.floating and w.workspace and w.workspace.name == me.workspace.name
                and w.at.x < me.at.x + me.size.x and me.at.x < w.at.x + w.size.x and (w.at.y - me.at.y) * by > 20 then
                hl.dispatch(hl.dsp.focus({ direction = by > 0 and "down" or "up" }))
                return
            end
        end
    end
    own.go(by, true)
end
hl.bind("SUPER + up",   function() own.up_or_down(-1) end)
hl.bind("SUPER + down", function() own.up_or_down(1) end)
for key, by in pairs({ up = -1, down = 1 }) do -- takes the window along
    hl.bind("SUPER + CTRL + " .. key, function()
        local to = own.row(by, true)
        if to and hl.get_active_window() then hl.dispatch(hl.dsp.window.move({ workspace = to })) end
    end)
end
hl.bind("CTRL + left",  function() own.go(-1) end)
hl.bind("CTRL + right", function() own.go(1) end)

-- Super+Tab works like Alt+Tab, but for workspaces: hold Super, tap Tab to pick one, let go to switch.
-- Super+W opens pictures of the workspaces on the left edge and leaves them open, to click or drag windows in them
hl.bind("SUPER + Tab",         hl.dsp.global("quickshell:overviewNext"))
hl.bind("SUPER + SHIFT + Tab", hl.dsp.global("quickshell:overviewPrevious"))
for _, key in ipairs({ "Super_L", "Super_R" }) do
    hl.bind("SUPER + " .. key, hl.dsp.global("quickshell:overviewLetGo"),
        { release = true, transparent = true, ignore_mods = true, non_consuming = true })
end
hl.bind("SUPER + W", hl.dsp.exec_cmd("/usr/libexec/stjarnfall-shell toggle"))

---------------------------------
---- FLOATING WINDOWS ----
---------------------------------

-- Floating windows are loose from the grid. One that is nearly as large as the screen gets a handier size,
-- in the middle. Used by Super+V
function toggle_floating()
    local window = hl.get_active_window()
    if not window then return end
    hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
    window = hl.get_active_window()
    local screen = hl.get_active_monitor()
    if not window or not window.floating or not screen then return end
    local width, height = screen.width / screen.scale, screen.height / screen.scale
    if window.size.x > width * 0.8 or window.size.y > height * 0.8 then
        hl.dispatch(hl.dsp.window.resize({ x = math.floor(width * 0.6), y = math.floor(height * 0.65) }))
        hl.dispatch(hl.dsp.window.center())
    end
end

-- From files/scripts/build-hyprland-plugins.sh. The image may lack one if it doesn't fit this Hyprland
for _, name in ipairs({ "confined-floats", "hyprglass" }) do
    local plugin = "/usr/lib64/hyprland/plugins/" .. name .. ".so"
    local file = io.open(plugin, "rb")
    if file then
        file:close()
        hl.plugin.load(plugin)
    end
end

-- The notch and the dock are dark glass that bends what is behind its edge. Without the plugin they have the normal blur
if hl.plugin.hyprglass then
    local glass = hl.plugin.hyprglass
    glass.config({ enabled = false, default_theme = "dark", layers = { enabled = true } }) -- not on windows
    glass.preset("notch", {
        blur_strength        = 0.7,
        refraction_strength  = 1.2,
        chromatic_aberration = 0.5,
        edge_thickness_px    = 24,
        edge_height          = 50,
        fresnel_reflection   = 0.3,
        fresnel_strength     = 0.4,
        specular_strength    = 0.5,
        bevel_strength       = 0, -- the notch draws its own line along the edge
        tint_color           = 0x0a0a1400,
        -- Darker where something bright is behind it, so that the text stays readable
        adaptive_mode        = "local",
        adaptive_contrast    = 5,
    })
    -- Only as far as they are drawn, without the soft shadows of icons
    for _, name in ipairs({ "stjarnfall-bar", "stjarnfall-workspaces", "dock" }) do
        glass.layer(name, { preset = "notch", mask_mode = "contour", mask_threshold = 0.4 })
    end
end

-- Floating windows can't be dragged off the screen or under the bar and dock. Not for games
if hl.plugin.confined_floats then
    hl.window_rule({
        name  = "keep-floating-windows-on-screen",
        match = { class = "negative:^(steam_app_.*|gamescope|.*\\.exe)$" },
        ["confined-floats:confine"] = true,
    })
end

---------------------------------
---- SETTINGS FROM THE NOTCH ----
---------------------------------

-- Written by /usr/libexec/stjarnfall-settings. A mistake in it can't stop the rest
local chosen = (os.getenv("XDG_CONFIG_HOME") or os.getenv("HOME") .. "/.config") .. "/stjarnfall/hyprland.lua"
local file = io.open(chosen, "rb")
if file then
    file:close()
    pcall(dofile, chosen)
end
