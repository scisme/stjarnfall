-- Hyprland as the login screen shows it: no shortcuts, only the wallpaper and the login itself
dofile("/usr/share/stjarnfall/hardware.lua")

hl.config({
    decoration = { blur = { enabled = true, size = 5, passes = 3, vibrancy = 0.3 } },
    misc       = { force_default_wallpaper = 0, disable_hyprland_logo = true, disable_splash_rendering = true, disable_watchdog_warning = true, disable_hyprland_guiutils_check = true },
    ecosystem  = { no_update_news = true, no_donation_nag = true },
})
hl.layer_rule({
    name         = "blur-login",
    match        = { namespace = "^stjarnfall-login$" },
    blur         = true,
    ignore_alpha = 0.1,
    no_anim      = true,
})
hl.on("hyprland.start", function()
    hl.exec_cmd("hyprpaper")
    hl.exec_cmd("/usr/libexec/stjarnfall-greeter ui")
end)
