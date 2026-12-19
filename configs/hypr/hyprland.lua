--  ✿  hypr-anime  ✿
--  Rice minimalista de anime para Hyprland 0.57+ (configuración en Lua)
--  Paleta: noche #0b0b12 · sakura #ff9ec4 · lavanda #cba6f7 · cian #89dceb
--
--  Atajos principales:
--    SUPER (toque)    menú (apps, WiFi, Bluetooth, fondos, energía)
--    SUPER + Return   terminal (kitty)
--    SUPER + Space    lanzador (wofi)
--    SUPER + Escape   menú de energía
--    SUPER + W        siguiente fondo + paleta (imágenes y animados)
--    SUPER + Shift+W  elegir fondo (wofi, incluye GIF y vídeos)
--    SUPER + Alt+W    fondo al azar
--    SUPER + Shift+P  pausar/reanudar el fondo animado
--    SUPER + Q        cerrar ventana
--    SUPER + 1..0     cambiar de workspace
--    Impr Pant        captura de región
--
--  Todo lo que empieza con __HOME__ lo reemplaza install.sh por tu $HOME.

local home      = os.getenv("HOME") or "~"
local terminal  = "kitty"
local fileMgr   = "dolphin"
local launcher  = "wofi --show drun"
local scripts   = home .. "/.config/hypr/scripts"
local menu      = scripts .. "/menu.sh"
local mainMod   = "SUPER"

-- Paleta dinámica: theme-gen.py escribe ~/.config/hypr/theme.env
-- cada vez que cambias de fondo con SUPER + W.
local theme = {
    accent   = "ff9ec4",
    accent2  = "cba6f7",
    accent3  = "89dceb",
    bg       = "0b0b12",
    fg       = "f5e9f5",
    inactive = "2a2a3c",
}

do
    local file = io.open(home .. "/.config/hypr/theme.env", "r")
    if file then
        for line in file:lines() do
            local key, value = line:match("^%s*([%w_]+)%s*=%s*(%x+)%s*$")
            if key then
                theme[key] = value
            end
        end
        file:close()
    end
end

-------------------
---- MONITORES ----
-------------------

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

-------------------
---- AUTOSTART ----
-------------------

hl.on("hyprland.start", function()
    -- Sigue al reproductor MPRIS activo (para waybar y las teclas multimedia).
    hl.exec_cmd("playerctld daemon")
    hl.exec_cmd("waybar")
    -- Arranca hyprpaper o mpvpaper según el fondo guardado (fijo o animado).
    hl.exec_cmd(scripts .. "/wallpaper.sh start")
    hl.exec_cmd("mako")
    hl.exec_cmd("hypridle")
    -- Aplica el tema oscuro también a apps GTK que usan XWayland.
    hl.exec_cmd("xsettingsd -c " .. home .. "/.config/xsettingsd/xsettingsd.conf")

    -- Agente de autenticación (KDE o GNOME, el que exista).
    for _, agent in ipairs({
        "/usr/lib/polkit-kde-authentication-agent-1",
        "/usr/lib/polkit-gnome-authentication-agent-1",
    }) do
        local file = io.open(agent, "r")
        if file then
            file:close()
            hl.exec_cmd(agent)
            break
        end
    end
end)

----------------------------
---- VARIABLES DE ENTORNO ----
----------------------------

hl.env("XCURSOR_THEME", "FernBLZ")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("GDK_BACKEND", "wayland,x11")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("MOZ_ENABLE_WAYLAND", "1")

-- Modo oscuro global (GTK, Qt/KDE y apps Electron/Chromium).
hl.env("GTK_THEME", "Breeze-Dark")
hl.env("QT_QPA_PLATFORMTHEME", "kde")
hl.env("QT_STYLE_OVERRIDE", "Breeze")

-------------------
---- APARIENCIA ----
-------------------

hl.config({
    general = {
        gaps_in     = 5,
        gaps_out    = 12,
        border_size = 2,

        col = {
            active_border   = { colors = { "rgba(" .. theme.accent .. "ee)", "rgba(" .. theme.accent2 .. "ee)" }, angle = 45 },
            inactive_border = "rgba(" .. theme.inactive .. "aa)",
        },

        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding       = 12,
        rounding_power = 2,

        active_opacity   = 0.97,
        inactive_opacity = 0.90,

        shadow = {
            enabled      = true,
            range        = 10,
            render_power = 3,
            color        = 0x66000000,
        },

        blur = {
            enabled  = true,
            size     = 5,
            passes   = 2,
            vibrancy = 0.2,
        },
    },

    animations = {
        enabled = true,
    },
})

-- Curvas y animaciones: suaves, cortas y sin exagerar.
hl.curve("anime",  { type = "bezier", points = { { 0.05, 0.9 }, { 0.1, 1.0 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })

hl.animation({ leaf = "global",       enabled = true, speed = 8,   bezier = "default" })
hl.animation({ leaf = "border",       enabled = true, speed = 5,   bezier = "anime" })
hl.animation({ leaf = "windows",      enabled = true, speed = 4.5, bezier = "anime" })
hl.animation({ leaf = "windowsIn",    enabled = true, speed = 4.5, bezier = "anime",  style = "popin 90%" })
hl.animation({ leaf = "windowsOut",   enabled = true, speed = 2.5, bezier = "linear", style = "popin 90%" })
hl.animation({ leaf = "fade",         enabled = true, speed = 3,   bezier = "anime" })
hl.animation({ leaf = "fadeIn",       enabled = true, speed = 2,   bezier = "anime" })
hl.animation({ leaf = "fadeOut",      enabled = true, speed = 2,   bezier = "anime" })
hl.animation({ leaf = "layers",       enabled = true, speed = 3,   bezier = "anime" })
hl.animation({ leaf = "layersIn",     enabled = true, speed = 3,   bezier = "anime",  style = "fade" })
hl.animation({ leaf = "layersOut",    enabled = true, speed = 2,   bezier = "linear", style = "fade" })
hl.animation({ leaf = "workspaces",   enabled = true, speed = 3.5, bezier = "anime",  style = "fade" })

hl.config({
    dwindle = {
        preserve_split = true,
    },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        middle_click_paste      = true,
        focus_on_activate       = true,
        font_family             = "MesloLGS Nerd Font",
    },
})

----------------
---- ENTRADA ----
----------------

hl.config({
    input = {
        kb_layout = "latam",
        follow_mouse = 1,
        sensitivity  = 0,
        numlock_by_default = true,

        touchpad = {
            natural_scroll      = true,
            tap_to_click        = true,
            -- false: permite usar el touchpad mientras mantienes teclas
            -- pulsadas (imprescindible para jugar con WASD + touchpad).
            disable_while_typing = false,
        },
    },
})

hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})

-- Workspaces 1..5 siempre visibles en waybar.
for i = 1, 5 do
    hl.workspace_rule({ workspace = tostring(i), persistent = true })
end

-------------------
---- ATAJOS ----
-------------------

-- Un toque de SUPER (sin combinarlo con otra tecla) abre el menú del rice.
hl.bind("Super_L", hl.dsp.exec_cmd(menu .. " main"), { release = true })

hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + Q",      hl.dsp.window.close())
hl.bind(mainMod .. " + Space",  hl.dsp.exec_cmd(launcher))
hl.bind(mainMod .. " + D",      hl.dsp.exec_cmd(launcher))
hl.bind(mainMod .. " + E",      hl.dsp.exec_cmd(fileMgr))
hl.bind(mainMod .. " + F",      hl.dsp.window.fullscreen())
hl.bind(mainMod .. " + V",      hl.dsp.window.float())
hl.bind(mainMod .. " + P",      hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J",      hl.dsp.layout("togglesplit"))
hl.bind(mainMod .. " + S",      hl.dsp.workspace.toggle_special("magic"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))

-- Enfoque, movimiento y redimensionado con flechas.
local directions = { "left", "right", "up", "down" }
for _, dir in ipairs(directions) do
    local dx = (dir == "left" and -24) or (dir == "right" and 24) or 0
    local dy = (dir == "up" and -24) or (dir == "down" and 24) or 0

    hl.bind(mainMod .. " + " .. dir,         hl.dsp.focus({ direction = dir }))
    hl.bind(mainMod .. " + SHIFT + " .. dir, hl.dsp.window.move({ direction = dir }))
    hl.bind(mainMod .. " + CTRL + " .. dir,  hl.dsp.window.resize({ x = dx, y = dy, relative = true }))
end

-- Workspaces 1..10.
for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Scroll del ratón para pasar workspaces.
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Mover y redimensionar con el ratón.
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Capturas, bloqueo y menú de energía.
hl.bind("Print",          hl.dsp.exec_cmd(scripts .. "/screenshot.sh region"))
hl.bind("SHIFT + Print",  hl.dsp.exec_cmd(scripts .. "/screenshot.sh full"))
hl.bind(mainMod .. " + SHIFT + L", hl.dsp.exec_cmd("hyprlock"))
hl.bind(mainMod .. " + Escape",    hl.dsp.exec_cmd(scripts .. "/powermenu.sh"))
hl.bind(mainMod .. " + SHIFT + R", hl.dsp.reload_config())

-- Fondos: siguiente con SUPER + W, elegir con SUPER + SHIFT + W.
hl.bind(mainMod .. " + W",         hl.dsp.exec_cmd(scripts .. "/wallpaper.sh next"))
hl.bind(mainMod .. " + SHIFT + W", hl.dsp.exec_cmd(scripts .. "/wallpaper.sh pick"))
hl.bind(mainMod .. " + ALT + W",   hl.dsp.exec_cmd(scripts .. "/wallpaper.sh random"))
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.exec_cmd(scripts .. "/wallpaper.sh toggle"))

-- Teclas multimedia.
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                  { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                  { locked = true, repeating = true })
hl.bind("XF86AudioNext",        hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause",       hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",        hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",        hl.dsp.exec_cmd("playerctl previous"),   { locked = true })

-------------------
---- REGLAS ----
-------------------

-- Evitar que las apps pidan maximizar sin permiso.
hl.window_rule({
    name  = "suppress-maximize",
    match = { class = ".*" },
    suppress_event = "maximize",
})

-- Arreglo para arrastrar ventanas de XWayland.
hl.window_rule({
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

-- Diálogos y utilidades flotantes.
hl.window_rule({
    name  = "float-utils",
    match = { class = "^(pavucontrol|nm-connection-editor|blueman-manager)$" },
    float = true,
    center = true,
})

-- Blur suave en las capas del rice.
hl.layer_rule({ name = "blur-waybar", match = { namespace = "waybar" }, blur = true })
hl.layer_rule({ name = "blur-wofi",   match = { namespace = "wofi" },   blur = true })
hl.layer_rule({ name = "blur-mako",   match = { namespace = "notifications" }, blur = true })
