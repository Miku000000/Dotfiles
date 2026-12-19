#!/usr/bin/env bash
# hypr-anime · instalador
# Uso: ./install.sh [--force] [--no-packages]
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_SRC="$SCRIPT_DIR/configs"
STATE_DIR="$SCRIPT_DIR/.state"
STAMP="$(date +%Y%m%d-%H%M%S)"

FORCE=0
SKIP_PACKAGES=0

usage() {
    cat <<EOF
Uso: ./install.sh [opciones]

  --force         Reinstala los archivos aunque ya exista una instalación.
  --no-packages   No instala paquetes (solo copia las configuraciones).
  -h, --help      Muestra esta ayuda.
EOF
}

while (($#)); do
    case "$1" in
        --force)       FORCE=1 ;;
        --no-packages) SKIP_PACKAGES=1 ;;
        -h|--help)     usage; exit 0 ;;
        *) echo "Opción desconocida: $1" >&2; usage; exit 1 ;;
    esac
    shift
done

if [[ $EUID -eq 0 ]]; then
    echo "Ejecuta este script como tu usuario normal, sin sudo." >&2
    exit 1
fi

if ! command -v pacman >/dev/null 2>&1; then
    echo "Este instalador está pensado para Arch Linux / CachyOS (pacman)." >&2
    exit 1
fi

if [[ -d "$STATE_DIR" ]]; then
    if ((FORCE == 0)); then
        cat <<EOF
Ya existe una instalación registrada en:
  $STATE_DIR

Si quieres volver a copiar los archivos, usa:
  ./install.sh --force

Para eliminar todo, usa:
  ./uninstall.sh
EOF
        exit 1
    fi
else
    mkdir -p "$STATE_DIR"
    : > "$STATE_DIR/created.txt"
    : > "$STATE_DIR/backups.tsv"
    : > "$STATE_DIR/packages-added.txt"
    : > "$STATE_DIR/system-files.txt"
fi

touch "$STATE_DIR/created.txt" "$STATE_DIR/backups.tsv" \
    "$STATE_DIR/packages-added.txt" "$STATE_DIR/system-files.txt"

# ---------------------------------------------------------------------------
# 1. Paquetes
# ---------------------------------------------------------------------------
PACKAGES=(
    hyprland
    xdg-desktop-portal-hyprland
    waybar
    wofi
    hyprpaper
    mpvpaper
    ffmpeg
    hyprlock
    hypridle
    mako
    kitty
    cava
    cmatrix
    lavat
    zsh
    fastfetch
    grim
    slurp
    wl-clipboard
    imagemagick
    libnotify
    zenity
    networkmanager
    bluez
    bluez-utils
    playerctl
    brightnessctl
    fprintd
    ttf-meslo-nerd
    noto-fonts-cjk
    qt6-wayland
    qt5-wayland
    breeze
    breeze-gtk
    breeze-icons
    plasma-integration
    xsettingsd
)

if ((SKIP_PACKAGES == 0)); then
    missing=()
    for pkg in "${PACKAGES[@]}"; do
        pacman -Qq "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
    done

    if ((${#missing[@]})); then
        echo "✿ Instalando paquetes: ${missing[*]}"
        sudo pacman -S --needed --noconfirm "${missing[@]}"
        printf '%s\n' "${missing[@]}" >> "$STATE_DIR/packages-added.txt"
        sort -u -o "$STATE_DIR/packages-added.txt" "$STATE_DIR/packages-added.txt"
    else
        echo "✿ Todos los paquetes necesarios ya están instalados."
    fi
else
    echo "✿ Omitiendo paquetes (--no-packages)."
fi

# ---------------------------------------------------------------------------
# 2. Configuraciones (con copia de seguridad de lo que ya exista)
# ---------------------------------------------------------------------------
mkdir -p "$HOME/.config"

# Recuerda el fondo actual para no perderlo al reinstalar.
PREV_WALLPAPER=""
if [[ -L "$HOME/.config/hypr/wallpapers/current" ]]; then
    PREV_WALLPAPER="$(readlink -f -- "$HOME/.config/hypr/wallpapers/current" 2>/dev/null || true)"
fi

# Guarda una copia temporal de los fondos del usuario antes de reemplazar hypr.
HYPR_WALLS_PRESERVE=""
if [[ -d "$HOME/.config/hypr/wallpapers" ]]; then
    HYPR_WALLS_PRESERVE="$(mktemp -d "$STATE_DIR/wallpapers-XXXXXX")"
    cp -a -- "$HOME/.config/hypr/wallpapers/." "$HYPR_WALLS_PRESERVE/"
fi

install_dir() {
    local src="$1" dest="$2" name="$3" mode="${4:-reemplazar}"
    local backup="$STATE_DIR/backups/${name}-${STAMP}"
    local existing=""

    if [[ -e "$dest" ]]; then
        # Si el directorio lo creó una instalación anterior, no lo respaldamos.
        if ! grep -Fxq -- "$dest" "$STATE_DIR/created.txt"; then
            existing="$(awk -F '\t' -v target="$dest" '$1 == target { print $2; exit }' "$STATE_DIR/backups.tsv")"
            if [[ -z "$existing" || ! -e "$existing" ]]; then
                mkdir -p "$STATE_DIR/backups"
                cp -a -- "$dest" "$backup"
                printf '%s\t%s\n' "$dest" "$backup" >> "$STATE_DIR/backups.tsv"
                echo "↺ Copia de seguridad: $dest -> $backup"
            fi
        fi
    else
        existing="$(awk -F '\t' -v target="$dest" '$1 == target { print $2; exit }' "$STATE_DIR/backups.tsv")"
        if [[ -z "$existing" ]] && ! grep -Fxq -- "$dest" "$STATE_DIR/created.txt"; then
            printf '%s\n' "$dest" >> "$STATE_DIR/created.txt"
        fi
    fi

    if [[ "$mode" == "en-sitio" ]]; then
        # Copia sobre el directorio existente: Hyprland vigila su config y
        # no debe desaparecer ni un instante durante la instalación.
        mkdir -p -- "$dest"
        cp -a -- "$src/." "$dest/"
    else
        # Copia primero a un directorio temporal y luego reemplaza.
        local tmp="${dest}.hypr-anime-nuevo.$$"
        rm -rf -- "$tmp"
        cp -a -- "$src" "$tmp"
        rm -rf -- "$dest"
        mv -- "$tmp" "$dest"
    fi
    echo "✿ Instalado: $dest"
}

install_file() {
    local src="$1" dest="$2" name="$3"
    local backup="$STATE_DIR/backups/${name}-${STAMP}"
    local existing=""

    if [[ -e "$dest" || -L "$dest" ]]; then
        if ! grep -Fxq -- "$dest" "$STATE_DIR/created.txt"; then
            existing="$(awk -F '\t' -v target="$dest" '$1 == target { print $2; exit }' "$STATE_DIR/backups.tsv")"
            if [[ -z "$existing" || ! -e "$existing" ]]; then
                mkdir -p "$STATE_DIR/backups"
                cp -a -- "$dest" "$backup"
                printf '%s\t%s\n' "$dest" "$backup" >> "$STATE_DIR/backups.tsv"
                echo "↺ Copia de seguridad: $dest -> $backup"
            fi
        fi
    else
        existing="$(awk -F '\t' -v target="$dest" '$1 == target { print $2; exit }' "$STATE_DIR/backups.tsv")"
        if [[ -z "$existing" ]] && ! grep -Fxq -- "$dest" "$STATE_DIR/created.txt"; then
            printf '%s\n' "$dest" >> "$STATE_DIR/created.txt"
        fi
    fi

    mkdir -p -- "$(dirname -- "$dest")"
    cp -a -- "$src" "$dest"
    echo "✿ Instalado: $dest"
}

install_system_file() {
    local src="$1" dest="$2"

    if [[ -e "$dest" ]] && cmp -s -- "$src" "$dest"; then
        echo "✿ Ya instalado: $dest"
        return 0
    fi

    echo "✿ Instalando en el sistema (requiere sudo): $dest"
    sudo install -Dm755 -- "$src" "$dest"
    if ! grep -Fxq -- "$dest" "$STATE_DIR/system-files.txt"; then
        printf '%s\n' "$dest" >> "$STATE_DIR/system-files.txt"
    fi
}

install_dir "$CONFIG_SRC/hypr"   "$HOME/.config/hypr"   "hypr" "en-sitio"

# Conserva los fondos que el usuario haya añadido a ~/.config/hypr/wallpapers.
if [[ -n "${HYPR_WALLS_PRESERVE:-}" ]]; then
    mkdir -p "$HOME/.config/hypr/wallpapers"
    cp -an -- "$HYPR_WALLS_PRESERVE/." "$HOME/.config/hypr/wallpapers/"
    rm -rf -- "$HYPR_WALLS_PRESERVE"
fi

install_dir "$CONFIG_SRC/waybar" "$HOME/.config/waybar" "waybar"
install_dir "$CONFIG_SRC/wofi"   "$HOME/.config/wofi"   "wofi"
install_dir "$CONFIG_SRC/kitty"  "$HOME/.config/kitty"  "kitty"
install_dir "$CONFIG_SRC/mako"   "$HOME/.config/mako"   "mako"
install_dir "$CONFIG_SRC/fastfetch" "$HOME/.config/fastfetch" "fastfetch"

# Modo oscuro global: GTK, Qt/KDE, XWayland y Electron/Chromium.
install_file "$CONFIG_SRC/gtk-3.0/settings.ini" \
    "$HOME/.config/gtk-3.0/settings.ini" "gtk-3.0"
install_file "$CONFIG_SRC/gtk-4.0/settings.ini" \
    "$HOME/.config/gtk-4.0/settings.ini" "gtk-4.0"
install_file "$CONFIG_SRC/kde/kdeglobals" \
    "$HOME/.config/kdeglobals" "kdeglobals"
install_file "$CONFIG_SRC/xsettingsd/xsettingsd.conf" \
    "$HOME/.config/xsettingsd/xsettingsd.conf" "xsettingsd"
install_file "$CONFIG_SRC/dark/code-flags.conf" \
    "$HOME/.config/code-flags.conf" "code-flags"
install_file "$CONFIG_SRC/dark/brave-flags.conf" \
    "$HOME/.config/brave-flags.conf" "brave-flags"

if command -v gsettings >/dev/null 2>&1; then
    gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' >/dev/null 2>&1 || true
    gsettings set org.gnome.desktop.interface gtk-theme 'Breeze-Dark' >/dev/null 2>&1 || true
fi

# Las apps Flatpak usan el tema oscuro de su propio runtime.
if command -v flatpak >/dev/null 2>&1; then
    touch "$STATE_DIR/flatpak-overrides.txt"
    while IFS=$'\t' read -r app _; do
        [[ -n "${app:-}" ]] || continue
        if ! flatpak override --user --show "$app" 2>/dev/null | grep -q '^GTK_THEME='; then
            if flatpak override --user --env=GTK_THEME=Adwaita:dark "$app" >/dev/null 2>&1; then
                printf '%s\n' "$app" >> "$STATE_DIR/flatpak-overrides.txt"
            fi
        fi
    done < <(flatpak list --app --columns=application,name 2>/dev/null || true)
fi

# cava solo aporta el config y el tema generado; conserva shaders y temas
# que ya tenga el usuario en ~/.config/cava.
install_file "$CONFIG_SRC/cava/config" "$HOME/.config/cava/config" "cava"
install_file "$CONFIG_SRC/cava/themes/hypr-anime" \
    "$HOME/.config/cava/themes/hypr-anime" "cava-theme"

# Al volver de suspensión, libera el lector para que hyprlock pueda reintentar
# la huella (fprintd se queda "busy" si la lectura coincide con el suspend).
if command -v fprintd-list >/dev/null 2>&1; then
    install_system_file "$CONFIG_SRC/system/system-sleep/hypr-anime-fprint" \
        "/usr/lib/systemd/system-sleep/hypr-anime-fprint"
fi

install_file "$CONFIG_SRC/zsh/.zshrc"  "$HOME/.zshrc"  "zshrc"
install_file "$CONFIG_SRC/zsh/.zshenv" "$HOME/.zshenv" "zshenv"
install_file "$CONFIG_SRC/zsh/.p10k.zsh" "$HOME/.p10k.zsh" "p10k"

# Llavero del sistema (Secret Service) para ZapFast y apps que guardan claves.
if command -v ksecretd >/dev/null 2>&1; then
    install_file "$CONFIG_SRC/dbus/org.freedesktop.secrets.service" \
        "${XDG_DATA_HOME:-$HOME/.local/share}/dbus-1/services/org.freedesktop.secrets.service" \
        "dbus-secrets"

    # Que el bus de la sesión actual vea el servicio sin cerrar sesión.
    if command -v busctl >/dev/null 2>&1 && [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
        busctl --user call org.freedesktop.DBus /org/freedesktop/DBus \
            org.freedesktop.DBus ReloadConfig >/dev/null 2>&1 || true
    fi
else
    echo "⚠ Falta ksecretd (paquete kwallet): ZapFast necesita el llavero del sistema." >&2
fi

# Comandos del rice disponibles desde cualquier terminal.
install_command() {
    local name="$1" src="$2"
    local target="$HOME/.local/bin/$name"
    local backup="$STATE_DIR/backups/${name}-${STAMP}"
    local existing=""

    mkdir -p "$HOME/.local/bin"
    if [[ -L "$target" ]] \
        && [[ "$(readlink -f -- "$target" 2>/dev/null || true)" == "$src" ]]; then
        # Ya es nuestro enlace: no lo copiamos como si fuera del usuario.
        existing="$(awk -F '\t' -v dest="$target" '$1 == dest { print $2; exit }' "$STATE_DIR/backups.tsv")"
        if [[ -z "$existing" ]]; then
            printf '%s\n' "$target" >> "$STATE_DIR/created.txt"
        fi
    elif [[ -e "$target" || -L "$target" ]]; then
        existing="$(awk -F '\t' -v dest="$target" '$1 == dest { print $2; exit }' "$STATE_DIR/backups.tsv")"
        if [[ -z "$existing" || ! -e "$existing" ]]; then
            mkdir -p "$STATE_DIR/backups"
            cp -a -- "$target" "$backup"
            printf '%s\t%s\n' "$target" "$backup" >> "$STATE_DIR/backups.tsv"
            echo "↺ Copia de seguridad: $target -> $backup"
        fi
    else
        existing="$(awk -F '\t' -v dest="$target" '$1 == dest { print $2; exit }' "$STATE_DIR/backups.tsv")"
        if [[ -z "$existing" ]]; then
            printf '%s\n' "$target" >> "$STATE_DIR/created.txt"
        fi
    fi

    ln -sfn "$src" "$target"
    echo "✿ Instalado: $target"
}

install_command hypr-anime-wallpaper "$HOME/.config/hypr/scripts/wallpaper.sh"
install_command hypr-anime-menu "$HOME/.config/hypr/scripts/menu.sh"
install_command cmatrix "$HOME/.config/hypr/scripts/cmatrix.sh"
install_command lavat "$HOME/.config/hypr/scripts/lavat.sh"

case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) echo "⚠ Añade ~/.local/bin a tu PATH para usar hypr-anime-wallpaper y hypr-anime-menu." >&2 ;;
esac

if [[ "${SHELL:-}" != */zsh ]]; then
    echo "⚠ zsh no es tu shell por defecto. Cámbialo con: chsh -s /usr/bin/zsh" >&2
fi

if command -v systemctl >/dev/null 2>&1; then
    if ! systemctl is-active --quiet NetworkManager 2>/dev/null; then
        echo "⚠ NetworkManager no está activo. Actívalo con: sudo systemctl enable --now NetworkManager" >&2
    fi
    if ! systemctl is-active --quiet bluetooth 2>/dev/null; then
        echo "⚠ BlueZ no está activo. Actívalo con: sudo systemctl enable --now bluetooth" >&2
    fi
fi

# Enlace estable que usan hyprpaper e hyprlock para el fondo actual.
if [[ -n "${PREV_WALLPAPER:-}" && -f "$PREV_WALLPAPER" ]]; then
    ln -sfn "$PREV_WALLPAPER" "$HOME/.config/hypr/wallpapers/current"
else
    ln -sfn "$HOME/.config/hypr/wallpapers/anime-moon.jpg" \
        "$HOME/.config/hypr/wallpapers/current"
fi
if [[ -n "$PREV_WALLPAPER" ]]; then
    printf '%s\n' "$PREV_WALLPAPER" > "$HOME/.config/hypr/.current-wallpaper"
fi


# Rutas absolutas dentro de los archivos de Hyprland y wofi.
sed -i "s|__HOME__|$HOME|g" \
    "$HOME/.config/hypr/hyprpaper.conf" \
    "$HOME/.config/hypr/hyprlock.conf" \
    "$HOME/.config/wofi/style.css" \
    "$HOME/.config/fastfetch/config.jsonc"
chmod +x "$HOME/.config/hypr/scripts/"*.sh "$HOME/.config/hypr/scripts/"*.py
printf 'hypr-anime %s\n' "$STAMP" > "$HOME/.config/hypr/.hypr-anime"

# Genera la primera paleta a partir del fondo actual (sin recargar apps).
if command -v python3 >/dev/null 2>&1; then
    if ! "$HOME/.config/hypr/scripts/wallpaper.sh" --no-reload \
            "$HOME/.config/hypr/wallpapers/current" >/dev/null; then
        echo "⚠ No se pudo generar la paleta del fondo." >&2
    fi
fi

sort -u -o "$STATE_DIR/created.txt" "$STATE_DIR/created.txt"

# ---------------------------------------------------------------------------
# 3. Comprobar que Hyprland entiende la configuración
# ---------------------------------------------------------------------------
if command -v hyprland >/dev/null 2>&1; then
    if ! hyprland --verify-config -c "$HOME/.config/hypr/hyprland.lua" >/dev/null 2>&1; then
        echo "⚠ La configuración no pasó la verificación de Hyprland:" >&2
        hyprland --verify-config -c "$HOME/.config/hypr/hyprland.lua" 2>&1 | tail -20 >&2
    fi
fi

cat > "$STATE_DIR/install-info" <<EOF
fecha=$STAMP
usuario=$USER
home=$HOME
proyecto=$SCRIPT_DIR
EOF

# ---------------------------------------------------------------------------
# 4. Resumen
# ---------------------------------------------------------------------------
cat <<EOF

✿ hypr-anime instalado correctamente.

  Cierra sesión y elige la sesión "Hyprland" en tu gestor de sesiones
  (en SDDM aparece como "Hyprland").

  Atajos:
    SUPER (toque)     menú (apps, WiFi, Bluetooth, fondos, energía)
    SUPER + Return    terminal (kitty)
    SUPER + Space     lanzador (wofi)
    SUPER + W         siguiente fondo + paleta automática
    SUPER + Shift + W elegir fondo con wofi (imágenes, GIF y vídeos)
    SUPER + Alt + W   fondo al azar
    SUPER + Shift + P pausar/reanudar el fondo animado
    SUPER + Escape    menú de energía
    SUPER + Q         cerrar ventana
    SUPER + 1..0      cambiar de workspace
    Impr Pant         captura de región
    Shift + Impr Pant captura de pantalla completa

  Comando de fondos:
    hypr-anime-wallpaper [next|prev|random|pick|list|/ruta/foto]
    hypr-anime-wallpaper animated   # elegir GIF o vídeo animado con wofi
    hypr-anime-wallpaper start      # inicia hyprpaper o mpvpaper al entrar
    hypr-anime-wallpaper toggle     # pausar/reanudar fondo animado
    hypr-anime-wallpaper status     # ver el fondo y si está pausado

  Menú de apps, WiFi y Bluetooth:
    hypr-anime-menu
    hypr-anime-menu wifi
    hypr-anime-menu bluetooth
    hypr-anime-menu status

  Modo oscuro global:
    Activado para GTK, Qt/KDE, Electron/Chromium y Flatpak.
    Cierra sesión (o reinicia las apps abiertas) para aplicar las variables.

  Controles de reproducción en waybar:
    Aparecen cuando hay un reproductor MPRIS activo (VLC, Haruna,
    navegador, etc.); clic en anterior, play/pausa y siguiente.

  Terminal y sistema:
    zsh                      # shell con prompt powerlevel10k
    fastfetch                # resumen del sistema con tu logo
    chsh -s /usr/bin/zsh     # solo si zsh no es tu shell por defecto

  Visualizadores con la paleta del fondo:
    cava                     # audio con degradado acento 1 -> 2 -> 3
    cmatrix                  # lluvia de caracteres con el acento del tema
    lavat                    # lámpara de lava con degradado acento -> acento2

  Huella digital (pantalla de bloqueo):
    fprintd-enroll           # registra tu huella (solo la primera vez)
    fprintd-list "$USER"     # ver huellas registradas

  Brillo:
    teclas de brillo del teclado o rueda del ratón sobre el icono de waybar

  Desinstalar todo cuando quieras:
    $SCRIPT_DIR/uninstall.sh

EOF
