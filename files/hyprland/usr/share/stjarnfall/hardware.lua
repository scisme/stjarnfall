-- Monitors and keyboard, used by both the desktop and the login screen

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

-- This monitor starts at 60 Hz unless it's told otherwise
hl.monitor({
    output   = "desc:ASUSTek COMPUTER INC VG27AQL3A",
    mode     = "2560x1440@180",
    position = "auto",
    scale    = "auto",
})

-- Use the keyboard layout chosen when the system was installed. To change it for the
-- whole computer, run for example: localectl set-x11-keymap us
local function read(path)
    local file = io.open(path, "r")
    if not file then return "" end
    local text = file:read("a") or ""
    file:close()
    return "\n" .. text
end
local console, x11 = read("/etc/vconsole.conf"), read("/etc/X11/xorg.conf.d/00-keyboard.conf")
local function systemKeyboard(name)
    local value = console:match("\nXKB" .. name:upper() .. '="?([^"\n]*)') or ""
    if value ~= "" then return value end
    return x11:match('\n%s*Option%s+"Xkb' .. name .. '"%s+"([^"]*)"') or ""
end

local layout = systemKeyboard("Layout")
if layout == "" then layout = "us" end

hl.config({
    input = {
        kb_layout  = layout,
        kb_variant = systemKeyboard("Variant"),
        kb_model   = systemKeyboard("Model"),
        kb_options = systemKeyboard("Options"),
        kb_rules   = "",
    },
})
