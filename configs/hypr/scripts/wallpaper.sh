#!/usr/bin/env bash
# hypr-anime · cambia el fondo de pantalla y regenera los colores del rice.
#
# Uso:
#   hypr-anime-wallpaper              # siguiente fondo
#   hypr-anime-wallpaper next|prev    # navegar por la colección
#   hypr-anime-wallpaper random       # uno al azar
#   hypr-anime-wallpaper pick         # elegir con wofi
#   hypr-anime-wallpaper /ruta/foto   # usar un archivo concreto
#   hypr-anime-wallpaper list         # listar fondos disponibles
#
# Opciones:
#   --no-reload   genera el tema pero no recarga las apps en marcha.
set -euo pipefail

HOME_DIR="${HOME:?}"
WALL_DIR="${HYPR_ANIME_WALLPAPER_DIR:-$HOME_DIR/.config/hypr/wallpapers}"
CURRENT_LINK="$WALL_DIR/current"
STATE_FILE="$HOME_DIR/.config/hypr/.current-wallpaper"
THEME_GEN="$HOME_DIR/.config/hypr/scripts/theme-gen.py"

RELOAD=1
ARGS=()

for arg in "$@"; do
    case "$arg" in
        --no-reload) RELOAD=0 ;;
        -h|--help)
            cat <<'EOF'
hypr-anime · cambia el fondo de pantalla y regenera los colores del rice.

Uso:
  hypr-anime-wallpaper              # siguiente fondo
  hypr-anime-wallpaper next|prev    # navegar por la colección
  hypr-anime-wallpaper random       # uno al azar
  hypr-anime-wallpaper pick         # elegir con wofi
  hypr-anime-wallpaper list         # listar fondos disponibles
  hypr-anime-wallpaper /ruta/foto   # usar un archivo concreto

Opciones:
  --no-reload   genera el tema pero no recarga las apps en marcha.
EOF
            exit 0
            ;;
        *) ARGS+=("$arg") ;;
    esac
done

if ((${#ARGS[@]})); then
    action="${ARGS[0]}"
else
    action="next"
fi

if [[ ! -d "$WALL_DIR" ]]; then
    echo "✿ No existe la carpeta de fondos: $WALL_DIR" >&2
    exit 1
fi

if [[ ! -f "$THEME_GEN" ]]; then
    echo "✿ Falta el generador de temas: $THEME_GEN" >&2
    exit 1
fi

mapfile -t WALLS < <(
    find "$WALL_DIR" -maxdepth 1 -type f \
        \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \
           -o -iname '*.webp' -o -iname '*.bmp' \) \
        | sort
)

if ((${#WALLS[@]} == 0)); then
    echo "✿ No hay fondos en $WALL_DIR" >&2
    exit 1
fi

index_of() {
    local needle="$1" i
    for i in "${!WALLS[@]}"; do
        if [[ "${WALLS[$i]}" == "$needle" ]]; then
            printf '%s\n' "$i"
            return 0
        fi
    done
    return 1
}

current_path() {
    if [[ -f "$STATE_FILE" ]]; then
        local saved
        saved="$(<"$STATE_FILE")"
        if [[ -f "$saved" ]]; then
            printf '%s\n' "$saved"
            return 0
        fi
    fi
    if [[ -L "$CURRENT_LINK" ]]; then
        readlink -f "$CURRENT_LINK"
        return 0
    fi
    return 1
}

case "$action" in
    list)
        for wall in "${WALLS[@]}"; do
            printf '%s\n' "$(basename "$wall")"
        done
        exit 0
        ;;
    pick)
        NAMES=()
        for wall in "${WALLS[@]}"; do
            NAMES+=("$(basename "$wall")")
        done
        choice="$(printf '%s\n' "${NAMES[@]}" \
            | wofi --dmenu --prompt "Fondo" --width 460 --height 420 \
                    --cache-file /dev/null)" || exit 0
        [[ -n "$choice" ]] || exit 0
        for wall in "${WALLS[@]}"; do
            if [[ "$(basename "$wall")" == "$choice" ]]; then
                selected="$wall"
                break
            fi
        done
        [[ -n "${selected:-}" ]] || exit 0
        ;;
    next|prev|random)
        current="$(current_path || true)"
        current_index=-1
        if [[ -n "$current" ]]; then
            current_index="$(index_of "$current" || true)"
        fi
        count="${#WALLS[@]}"

        case "$action" in
            next)
                if [[ "$current_index" =~ ^-?[0-9]+$ ]] && ((current_index >= 0)); then
                    selected="${WALLS[$(((current_index + 1) % count))]}"
                else
                    selected="${WALLS[0]}"
                fi
                ;;
            prev)
                if [[ "$current_index" =~ ^-?[0-9]+$ ]] && ((current_index >= 0)); then
                    selected="${WALLS[$(((current_index - 1 + count) % count))]}"
                else
                    selected="${WALLS[$((count - 1))]}"
                fi
                ;;
            random)
                selected="${WALLS[$((RANDOM % count))]}"
                if ((count > 1)) && [[ -n "$current" && "$selected" == "$current" ]]; then
                    selected="${WALLS[$(((RANDOM % count)))]}"
                fi
                ;;
        esac
        ;;
    *)
        if [[ -f "$action" ]]; then
            selected="$(realpath -- "$action")"
        else
            echo "✿ No es un archivo válido: $action" >&2
            exit 1
        fi
        ;;
esac

[[ -f "$selected" ]] || { echo "✿ Fondo no encontrado: $selected" >&2; exit 1; }

# Enlace estable: hyprpaper e hyprlock siempre leen "current".
ln -sfn "$selected" "$CURRENT_LINK"
printf '%s\n' "$selected" > "$STATE_FILE"

# Genera todos los archivos de tema y captura el acento para Hyprland.
eval "$(python3 "$THEME_GEN" "$selected")"

if ((RELOAD)); then
    # Fondo en caliente (si hyprpaper está corriendo).
    if command -v hyprctl >/dev/null 2>&1 \
        && [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
        mapfile -t MONITORS < <(
            hyprctl monitors -j 2>/dev/null \
                | python3 -c 'import json,sys; [print(m.get("name","")) for m in json.load(sys.stdin) if m.get("name")]' \
                    2>/dev/null || true
        )

        wallpaper_ok=0
        for monitor in "${MONITORS[@]}"; do
            if hyprctl hyprpaper wallpaper "$monitor,$selected" >/dev/null 2>&1; then
                wallpaper_ok=1
            fi
        done

        # Sin monitores detectados o sin IPC: reinicia hyprpaper, que lee
        # el enlace "current" actualizado.
        if ((wallpaper_ok == 0)); then
            pkill -x hyprpaper 2>/dev/null || true
            sleep 0.2
            setsid hyprpaper >/dev/null 2>&1 &
            disown 2>/dev/null || true
        fi

        # Bordes de Hyprland con el acento del nuevo fondo.
        # En configuración Lua (0.57+) se aplica con hl.config vía eval.
        hyprctl eval "hl.config({ general = { col = {
            active_border = { colors = {\"rgba(${ACCENT}ee)\", \"rgba(${ACCENT2}ee)\"}, angle = 45 },
            inactive_border = \"rgba(${INACTIVE}aa)\"
        } } })" >/dev/null 2>&1 || true
    fi

    # Recargar las apps que ya están abiertas.
    pkill -SIGUSR1 -x kitty 2>/dev/null || true
    pkill -SIGUSR2 -x waybar 2>/dev/null || true
    pkill -SIGUSR1 -x cava 2>/dev/null || true
    if command -v makoctl >/dev/null 2>&1; then
        makoctl reload >/dev/null 2>&1 || true
    fi

    if command -v notify-send >/dev/null 2>&1; then
        notify-send -a "hypr-anime" -i "$selected" \
            "✿ Fondo actualizado" "$(basename "$selected")" 2>/dev/null || true
    fi
fi

echo "✿ Fondo: $selected"
echo "  acento: #$ACCENT · secundario: #$ACCENT2 · terciario: #$ACCENT3"
