#!/usr/bin/env bash
# hypr-anime · desinstalador
# Uso: ./uninstall.sh [--yes] [--keep-packages] [--purge]
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
STATE_DIR="$SCRIPT_DIR/.state"

ASSUME_YES=0
KEEP_PACKAGES=0
PURGE=0

usage() {
    cat <<EOF
Uso: ./uninstall.sh [opciones]

  -y, --yes         No pedir confirmación.
  --keep-packages   No eliminar los paquetes instalados.
  --purge           Eliminar también la carpeta del proyecto.
  -h, --help        Muestra esta ayuda.
EOF
}

while (($#)); do
    case "$1" in
        -y|--yes)       ASSUME_YES=1 ;;
        --keep-packages) KEEP_PACKAGES=1 ;;
        --purge)        PURGE=1 ;;
        -h|--help)      usage; exit 0 ;;
        *) echo "Opción desconocida: $1" >&2; usage; exit 1 ;;
    esac
    shift
done

if [[ ! -d "$STATE_DIR" ]]; then
    cat <<EOF
No hay ninguna instalación de hypr-anime registrada en:
  $STATE_DIR

Si quieres borrar las configuraciones a mano:
  rm -rf ~/.config/{hypr,waybar,wofi,kitty,mako,cava}
EOF
    exit 1
fi

if ((ASSUME_YES == 0)); then
    cat <<EOF
Se va a desinstalar hypr-anime:

  · Restaurar las configuraciones anteriores (si existían).
  · Eliminar las configuraciones instaladas.
$( ((KEEP_PACKAGES == 0)) && echo "  · Eliminar los paquetes que instaló este script." )
$( ((PURGE == 1)) && echo "  · Eliminar la carpeta del proyecto: $SCRIPT_DIR" )

EOF
    read -r -p "¿Continuar? [s/N] " answer
    [[ "$answer" =~ ^[sSyY]$ ]] || { echo "Cancelado."; exit 0; }
fi

# Detener los procesos del rice si están corriendo.
pkill -x waybar          2>/dev/null || true
pkill -x hyprpaper       2>/dev/null || true
pkill -CONT -x mpvpaper 2>/dev/null || true
pkill -x mpvpaper        2>/dev/null || true
pkill -x mpvpaper-holder 2>/dev/null || true
pkill -x mako       2>/dev/null || true
pkill -x hypridle   2>/dev/null || true
pkill -x xsettingsd 2>/dev/null || true
pkill -x playerctld 2>/dev/null || true

# Restaurar copias de seguridad.
if [[ -s "$STATE_DIR/backups.tsv" ]]; then
    while IFS=$'\t' read -r target backup; do
        [[ -n "${target:-}" ]] || continue
        rm -rf -- "$target"
        if [[ -n "${backup:-}" && -e "$backup" ]]; then
            mkdir -p -- "$(dirname -- "$target")"
            cp -a -- "$backup" "$target"
            echo "↺ Restaurado: $target"
        fi
    done < "$STATE_DIR/backups.tsv"
fi

# Eliminar todo lo que creó el instalador.
if [[ -s "$STATE_DIR/created.txt" ]]; then
    while IFS= read -r path; do
        [[ -n "${path:-}" ]] || continue
        rm -rf -- "$path"
        echo "✗ Eliminado: $path"
    done < "$STATE_DIR/created.txt"
fi

# Revertir el modo oscuro aplicado a apps Flatpak.
if command -v flatpak >/dev/null 2>&1 && [[ -s "$STATE_DIR/flatpak-overrides.txt" ]]; then
    while IFS= read -r app; do
        [[ -n "${app:-}" ]] || continue
        flatpak override --user --unset-env=GTK_THEME "$app" >/dev/null 2>&1 || true
    done < "$STATE_DIR/flatpak-overrides.txt"
fi

# Colores generados para Powerlevel10k.
rm -f -- "$HOME/.config/zsh/p10k-colors.zsh"
rmdir -- "$HOME/.config/zsh" 2>/dev/null || true

# Fotograma y copias ligeras temporales de fondos animados.
rm -rf -- "${XDG_CACHE_HOME:-$HOME/.cache}/hypr-anime/optimized"
rm -f -- "${XDG_CACHE_HOME:-$HOME/.cache}/hypr-anime/wallpaper-preview.jpg"
rmdir -- "${XDG_CACHE_HOME:-$HOME/.cache}/hypr-anime" 2>/dev/null || true

# Archivos instalados fuera de $HOME (hook de suspensión de la huella).
if [[ -s "$STATE_DIR/system-files.txt" ]]; then
    mapfile -t system_files < <(grep -v '^[[:space:]]*$' "$STATE_DIR/system-files.txt")
    if ((${#system_files[@]})); then
        echo "✿ Eliminando archivos del sistema (requiere sudo):"
        printf '  %s\n' "${system_files[@]}"
        sudo rm -f -- "${system_files[@]}" \
            || echo "⚠ No se pudieron eliminar todos los archivos del sistema." >&2
    fi
fi

# Paquetes instalados por hypr-anime.
if ((KEEP_PACKAGES == 0)) && [[ -s "$STATE_DIR/packages-added.txt" ]]; then
    mapfile -t packages < <(grep -v '^[[:space:]]*$' "$STATE_DIR/packages-added.txt")
    installed=()
    for pkg in "${packages[@]}"; do
        pacman -Qq "$pkg" >/dev/null 2>&1 && installed+=("$pkg")
    done

    if ((${#installed[@]})); then
        echo "✿ Eliminando paquetes: ${installed[*]}"
        sudo pacman -Rns --noconfirm "${installed[@]}" \
            || echo "⚠ No se pudieron eliminar todos los paquetes. Revísalos a mano." >&2
    fi
elif ((KEEP_PACKAGES == 1)); then
    echo "✿ Conservando los paquetes (--keep-packages)."
fi

rm -rf -- "$STATE_DIR"

echo
echo "✿ hypr-anime desinstalado."

if ((PURGE == 1)); then
    cd /
    rm -rf -- "$SCRIPT_DIR"
    echo "✿ Carpeta del proyecto eliminada: $SCRIPT_DIR"
else
    echo "  Carpeta del proyecto conservada en: $SCRIPT_DIR"
    echo "  Usa --purge para eliminarla también."
fi
