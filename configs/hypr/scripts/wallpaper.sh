#!/usr/bin/env bash
# hypr-anime · cambia el fondo de pantalla y regenera los colores del rice.
#
# Uso:
#   hypr-anime-wallpaper              # siguiente fondo (imagen o animado)
#   hypr-anime-wallpaper next|prev    # navegar por la colección
#   hypr-anime-wallpaper random       # uno al azar
#   hypr-anime-wallpaper pick         # elegir con wofi (imágenes y animados)
#   hypr-anime-wallpaper animated     # elegir un fondo animado (gif/vídeo)
#   hypr-anime-wallpaper /ruta/foto   # usar un archivo concreto
#   hypr-anime-wallpaper list         # listar fondos disponibles
#   hypr-anime-wallpaper start        # inicia el motor del fondo actual
#   hypr-anime-wallpaper toggle       # pausar/reanudar el fondo animado
#   hypr-anime-wallpaper pause|resume # pausar o reanudar el fondo animado
#   hypr-anime-wallpaper status       # estado del fondo actual
#
# Fondos animados: GIF, MP4, WebM, MKV, MOV, M4V, AVI, OGV y FLV.
# Se reproducen con mpvpaper; las imágenes fijas siguen usando hyprpaper.
# mpvpaper se pausa solo en pantalla completa y también se puede pausar a mano.
#
# Opciones:
#   --no-reload   genera el tema pero no recarga las apps en marcha.
set -euo pipefail

HOME_DIR="${HOME:?}"
WALL_DIR="${HYPR_ANIME_WALLPAPER_DIR:-$HOME_DIR/.config/hypr/wallpapers}"
CURRENT_LINK="$WALL_DIR/current"
LOCK_LINK="$WALL_DIR/.lock-current"
STATE_FILE="$HOME_DIR/.config/hypr/.current-wallpaper"
THEME_GEN="$HOME_DIR/.config/hypr/scripts/theme-gen.py"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME_DIR/.cache}/hypr-anime"
PREVIEW_FILE="$CACHE_DIR/wallpaper-preview.jpg"
OPT_CACHE_DIR="$CACHE_DIR/optimized"
# Los fondos animados se reproducen desde una copia ligera (resolución de la
# pantalla y 30 fps) para no decodificar 4K a 60 fps todo el tiempo.
WALL_FPS="${HYPR_ANIME_WALLPAPER_FPS:-30}"
OPTIMIZE_ANIMATED="${HYPR_ANIME_WALLPAPER_OPTIMIZE:-1}"
OPT_VERSION="2"
MPVPAPER_OPTS="${HYPR_ANIME_MPV_OPTIONS:-no-audio --loop-file=inf --panscan=1.0 --hwdec=auto-safe --load-scripts=no --ytdl=no --osc=no --osd-level=0}"

if ! [[ "$WALL_FPS" =~ ^[0-9]+$ ]] || ((WALL_FPS < 1 || WALL_FPS > 60)); then
    WALL_FPS=30
fi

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
  hypr-anime-wallpaper animated     # elegir un fondo animado con wofi
  hypr-anime-wallpaper list         # listar fondos disponibles
  hypr-anime-wallpaper /ruta/foto   # usar un archivo concreto
  hypr-anime-wallpaper start        # iniciar el fondo actual (autostart)
  hypr-anime-wallpaper toggle       # pausar/reanudar fondo animado
  hypr-anime-wallpaper pause        # pausar el fondo animado
  hypr-anime-wallpaper resume       # reanudar el fondo animado
  hypr-anime-wallpaper status       # mostrar el estado del fondo

Fondos animados: GIF, MP4, WebM, MKV, MOV, M4V, AVI, OGV y FLV.
Los fondos animados usan mpvpaper; el resto usa hyprpaper.
Se pausan automáticamente en pantalla completa o con SUPER + Shift + P.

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

is_animated() {
    case "${1,,}" in
        *.gif|*.mp4|*.webm|*.mkv|*.mov|*.m4v|*.avi|*.ogv|*.flv) return 0 ;;
        *) return 1 ;;
    esac
}

find_mpvpaper() {
    local candidate
    if candidate="$(command -v mpvpaper 2>/dev/null)" && [[ -x "$candidate" ]]; then
        printf '%s\n' "$candidate"
        return 0
    fi
    if [[ -x "$HOME_DIR/.local/bin/mpvpaper" ]]; then
        printf '%s\n' "$HOME_DIR/.local/bin/mpvpaper"
        return 0
    fi
    return 1
}

mapfile -t WALLS < <(
    find "$WALL_DIR" -maxdepth 1 -type f \
        \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \
           -o -iname '*.webp' -o -iname '*.bmp' \
           -o -iname '*.gif' -o -iname '*.mp4' -o -iname '*.webm' \
           -o -iname '*.mkv' -o -iname '*.mov' -o -iname '*.m4v' \
           -o -iname '*.avi' -o -iname '*.ogv' -o -iname '*.flv' \) \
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

# Extrae un fotograma del fondo animado para la paleta y la pantalla de bloqueo.
make_animated_preview() {
    local src="$1"
    local tmp="$CACHE_DIR/.preview-$$.jpg"
    local ext="${src,,}"
    ext="${ext##*.}"
    local ok=0

    mkdir -p "$CACHE_DIR"
    rm -f -- "$tmp"

    if [[ "$ext" == "gif" ]] && command -v magick >/dev/null 2>&1; then
        if magick "${src}[0]" -resize '1920x1080^' \
                -gravity center -extent 1920x1080 -quality 88 "$tmp" \
                >/dev/null 2>&1 && [[ -s "$tmp" ]]; then
            ok=1
        fi
    fi

    if ((ok == 0)) && command -v ffmpeg >/dev/null 2>&1; then
        if ffmpeg -y -loglevel error -ss 1 -i "$src" -frames:v 1 \
                -vf 'scale=1920:1080:force_original_aspect_ratio=increase,crop=1920:1080' \
                -q:v 2 "$tmp" >/dev/null 2>&1 && [[ -s "$tmp" ]]; then
            ok=1
        elif ffmpeg -y -loglevel error -i "$src" -frames:v 1 \
                -vf 'scale=1920:1080:force_original_aspect_ratio=increase,crop=1920:1080' \
                -q:v 2 "$tmp" >/dev/null 2>&1 && [[ -s "$tmp" ]]; then
            ok=1
        fi
    fi

    if ((ok == 0)) && command -v magick >/dev/null 2>&1; then
        if magick "${src}[0]" -resize '1920x1080^' \
                -gravity center -extent 1920x1080 -quality 88 "$tmp" \
                >/dev/null 2>&1 && [[ -s "$tmp" ]]; then
            ok=1
        fi
    fi

    if ((ok == 1)); then
        mv -f -- "$tmp" "$PREVIEW_FILE"
        return 0
    fi

    rm -f -- "$tmp"
    return 1
}

# Resolución objetivo para la copia ligera: la pantalla activa, con un máximo
# de 1920x1080. En un portátil 1366x768 evita decodificar y escalar 4K.
wallpaper_target_size() {
    local w="" h="" mw mh
    if command -v hyprctl >/dev/null 2>&1 \
        && [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] \
        && command -v python3 >/dev/null 2>&1; then
        while IFS=$'\t' read -r mw mh; do
            [[ "$mw" =~ ^[0-9]+$ && "$mh" =~ ^[0-9]+$ ]] || continue
            if [[ -z "$w" ]] || ((mw > w)); then w="$mw"; fi
            if [[ -z "$h" ]] || ((mh > h)); then h="$mh"; fi
        done < <(
            hyprctl monitors -j 2>/dev/null | python3 -c '
import json, sys
try:
    for m in json.load(sys.stdin):
        if m.get("name") and not m.get("disabled"):
            print("%d\t%d" % (int(m.get("width", 0)), int(m.get("height", 0))))
except Exception:
    pass
' 2>/dev/null || true
        )
    fi

    if [[ -z "$w" || -z "$h" ]]; then
        w=1920
        h=1080
    fi
    if ((w > 1920)); then w=1920; fi
    if ((h > 1080)); then h=1080; fi
    if ((w < 640)); then w=1920; fi
    if ((h < 360)); then h=1080; fi
    w=$((w - w % 2))
    h=$((h - h % 2))
    printf '%s %s\n' "$w" "$h"
}

probe_video_info() {
    local src="$1" key value width="" height="" avg="" rate="" candidate num den
    PROBE_W=0
    PROBE_H=0
    PROBE_FPS_NUM=0
    PROBE_FPS_DEN=1

    command -v ffprobe >/dev/null 2>&1 || return 1
    while IFS='=' read -r key value; do
        case "$key" in
            width)          width="$value" ;;
            height)         height="$value" ;;
            avg_frame_rate) avg="$value" ;;
            r_frame_rate)   rate="$value" ;;
        esac
    done < <(
        ffprobe -v error -select_streams v:0 \
            -show_entries stream=width,height,avg_frame_rate,r_frame_rate \
            -of default=noprint_wrappers=1:nokey=0 "$src" 2>/dev/null || true
    )

    [[ "$width" =~ ^[0-9]+$ && "$height" =~ ^[0-9]+$ ]] || return 1
    PROBE_W="$width"
    PROBE_H="$height"

    for candidate in "$avg" "$rate"; do
        if [[ "$candidate" == */* ]]; then
            num="${candidate%%/*}"
            den="${candidate#*/}"
        elif [[ "$candidate" =~ ^[0-9]+$ ]]; then
            num="$candidate"
            den=1
        else
            continue
        fi
        if [[ "$num" =~ ^[0-9]+$ && "$den" =~ ^[0-9]+$ ]] \
            && ((num > 0 && den > 0)); then
            PROBE_FPS_NUM="$num"
            PROBE_FPS_DEN="$den"
            break
        fi
    done

    ((PROBE_FPS_NUM > 0 && PROBE_FPS_DEN > 0))
}

# Crea (una sola vez por vídeo y resolución) una versión ligera del fondo
# animado en caché: resolución de la pantalla y como máximo WALL_FPS.
# Así mpvpaper no decodifica vídeos 4K a 60 fps durante horas.
optimize_video_for_playback() {
    local src="$1"

    if [[ "$OPTIMIZE_ANIMATED" != "1" ]] \
        || ! command -v ffmpeg >/dev/null 2>&1 \
        || ! command -v ffprobe >/dev/null 2>&1; then
        printf '%s\n' "$src"
        return 0
    fi

    local target_w target_h
    read -r target_w target_h < <(wallpaper_target_size)

    if ! probe_video_info "$src"; then
        printf '%s\n' "$src"
        return 0
    fi

    # Ya es lo bastante ligero: no hace falta recodificar.
    if ((PROBE_W <= target_w && PROBE_H <= target_h
        && PROBE_FPS_NUM <= WALL_FPS * PROBE_FPS_DEN)); then
        printf '%s\n' "$src"
        return 0
    fi

    local real size mtime src_id variant cache_file
    real="$(realpath -- "$src" 2>/dev/null || printf '%s' "$src")"
    size="$(stat -c '%s' -- "$real" 2>/dev/null || printf '0')"
    mtime="$(stat -c '%Y' -- "$real" 2>/dev/null || printf '0')"
    src_id="$(printf '%s' "$real" | sha256sum | cut -c1-16)"
    variant="$(printf '%s|%s|%s|%s|%s|%s|%s' \
        "$size" "$mtime" "$target_w" "$target_h" "$WALL_FPS" "$OPT_VERSION" \
        | sha256sum | cut -c1-16)"
    cache_file="$OPT_CACHE_DIR/${src_id}-${variant}.mp4"

    if [[ -s "$cache_file" ]]; then
        printf '%s\n' "$cache_file"
        return 0
    fi

    mkdir -p "$OPT_CACHE_DIR"
    local tmp="$OPT_CACHE_DIR/.tmp-${src_id}-$$.mp4"
    rm -f -- "$tmp"

    notify_wallpaper "✿ Optimizando fondo animado" \
        "Preparando versión ligera ${target_w}x${target_h} a ${WALL_FPS} fps (solo la primera vez)…"
    echo "✿ Optimizando fondo animado a ${target_w}x${target_h}@${WALL_FPS} fps (solo la primera vez)…" >&2

    local ok=0 dev
    for dev in /dev/dri/renderD128 /dev/dri/renderD129 /dev/dri/renderD130; do
        [[ -r "$dev" && -w "$dev" ]] || continue
        if ffmpeg -y -loglevel error -vaapi_device "$dev" \
                -hwaccel vaapi -hwaccel_output_format vaapi \
                -i "$src" -an \
                -vf "fps=${WALL_FPS},scale_vaapi=w=${target_w}:h=${target_h}:force_original_aspect_ratio=increase:force_divisible_by=2:format=nv12" \
                -c:v h264_vaapi -qp 22 -movflags +faststart "$tmp" \
                >/dev/null 2>&1 && [[ -s "$tmp" ]]; then
            ok=1
            break
        fi
        rm -f -- "$tmp"
    done

    if ((ok == 0)); then
        if ffmpeg -y -loglevel error -i "$src" -an \
                -vf "fps=${WALL_FPS},scale=${target_w}:${target_h}:force_original_aspect_ratio=increase:force_divisible_by=2:flags=lanczos,crop=${target_w}:${target_h}" \
                -c:v libx264 -preset veryfast -crf 23 -pix_fmt yuv420p \
                -movflags +faststart "$tmp" \
                >/dev/null 2>&1 && [[ -s "$tmp" ]]; then
            ok=1
        fi
    fi

    if ((ok == 1)); then
        mv -f -- "$tmp" "$cache_file"
        find "$OPT_CACHE_DIR" -maxdepth 1 -type f \
            -name "${src_id}-*.mp4" ! -name "${src_id}-${variant}.mp4" \
            -delete 2>/dev/null || true
        printf '%s\n' "$cache_file"
        return 0
    fi

    rm -f -- "$tmp"
    echo "⚠ No se pudo optimizar $(basename "$src"); se usará el archivo original." >&2
    printf '%s\n' "$src"
    return 0
}

mpvpaper_running() {
    pgrep -x mpvpaper >/dev/null 2>&1
}

# Pausa manual: el proceso queda congelado con SIGSTOP y conserva el último
# fotograma. Es independiente de la pausa automática de mpvpaper en fullscreen.
mpvpaper_paused() {
    local pid state
    while IFS= read -r pid; do
        [[ -n "$pid" ]] || continue
        state="$(awk '{print $3}' "/proc/$pid/stat" 2>/dev/null || true)"
        if [[ "$state" == "T" || "$state" == "t" ]]; then
            return 0
        fi
    done < <(pgrep -x mpvpaper 2>/dev/null || true)
    return 1
}

notify_wallpaper() {
    if command -v notify-send >/dev/null 2>&1; then
        notify-send -a "hypr-anime" "$1" "$2" >/dev/null 2>&1 || true
    fi
}

stop_mpvpaper() {
    # Un proceso pausado con SIGSTOP no atiende SIGTERM hasta reanudarse.
    pkill -CONT -x mpvpaper 2>/dev/null || true
    pkill -x mpvpaper 2>/dev/null || true
    pkill -x mpvpaper-holder 2>/dev/null || true
}

stop_hyprpaper() {
    pkill -x hyprpaper 2>/dev/null || true
}

start_animated() {
    local file="$1" mpvpaper play_file
    if ! mpvpaper="$(find_mpvpaper)"; then
        echo "✿ Falta mpvpaper para fondos animados. Instálalo con: sudo pacman -S mpvpaper" >&2
        return 1
    fi

    # Versión ligera en caché (resolución de pantalla y 30 fps) para evitar
    # sobrecalentamiento por decodificar 4K a 60 fps de forma continua.
    play_file="$(optimize_video_for_playback "$file")"

    # hyprpaper en la capa de fondo tapa a mpvpaper; se detiene uno u otro.
    stop_hyprpaper
    stop_mpvpaper
    sleep 0.25

    setsid "$mpvpaper" -f -p -a full \
        -o "$MPVPAPER_OPTS" ALL "$play_file" >/dev/null 2>&1 &
    disown 2>/dev/null || true
    sleep 0.35

    if ! pgrep -x mpvpaper >/dev/null 2>&1; then
        echo "⚠ No se pudo iniciar mpvpaper para: $(basename "$file")" >&2
        return 1
    fi
    return 0
}

start_static() {
    local file="$1"

    stop_mpvpaper

    if command -v hyprctl >/dev/null 2>&1 \
        && [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] \
        && pgrep -x hyprpaper >/dev/null 2>&1; then
        mapfile -t MONITORS < <(
            hyprctl monitors -j 2>/dev/null \
                | python3 -c 'import json,sys; [print(m.get("name","")) for m in json.load(sys.stdin) if m.get("name")]' \
                    2>/dev/null || true
        )

        local wallpaper_ok=0 monitor
        for monitor in "${MONITORS[@]}"; do
            if hyprctl hyprpaper wallpaper "$monitor,$file" >/dev/null 2>&1; then
                wallpaper_ok=1
            fi
        done
        if ((wallpaper_ok)); then
            return 0
        fi
    fi

    if ! command -v hyprpaper >/dev/null 2>&1; then
        echo "✿ Falta hyprpaper para fondos fijos. Instálalo con: sudo pacman -S hyprpaper" >&2
        return 1
    fi

    # Sin IPC o con hyprpaper detenido: reinicia leyendo "current".
    stop_hyprpaper
    sleep 0.2
    setsid hyprpaper >/dev/null 2>&1 &
    disown 2>/dev/null || true
    return 0
}

case "$action" in
    is-animated)
        current="$(current_path || true)"
        [[ -n "$current" ]] && is_animated "$current"
        exit $?
        ;;
    paused)
        mpvpaper_paused
        exit $?
        ;;
    status)
        current="$(current_path || true)"
        if [[ -n "$current" ]] && is_animated "$current"; then
            if ! mpvpaper_running; then
                echo "Fondo animado: detenido ($(basename "$current"))"
            elif mpvpaper_paused; then
                echo "Fondo animado: pausado ($(basename "$current"))"
            else
                echo "Fondo animado: reproduciendo ($(basename "$current"))"
            fi
        elif [[ -n "$current" ]]; then
            echo "Fondo fijo: $(basename "$current")"
        else
            echo "Sin fondo activo"
        fi
        exit 0
        ;;
    pause|resume|toggle)
        current="$(current_path || true)"
        if [[ -z "$current" || ! -f "$current" ]] || ! is_animated "$current"; then
            echo "✿ El fondo actual no es animado." >&2
            notify_wallpaper "✿ Fondo animado" "El fondo actual no es animado."
            exit 1
        fi
        if ! mpvpaper_running; then
            echo "✿ mpvpaper no está en ejecución." >&2
            notify_wallpaper "✿ Fondo animado" "mpvpaper no está en ejecución."
            exit 1
        fi

        want_pause=1
        case "$action" in
            pause)  want_pause=1 ;;
            resume) want_pause=0 ;;
            toggle)
                if mpvpaper_paused; then
                    want_pause=0
                fi
                ;;
        esac

        if ((want_pause)); then
            pkill -STOP -x mpvpaper 2>/dev/null || true
            sleep 0.15
            echo "✿ Fondo animado pausado"
            notify_wallpaper "✿ Fondo animado" \
                "Pausado · SUPER + Shift + P o el icono de waybar para reanudar"
        else
            pkill -CONT -x mpvpaper 2>/dev/null || true
            sleep 0.15
            echo "✿ Fondo animado reanudado"
            notify_wallpaper "✿ Fondo animado" "Reproduciendo de nuevo"
        fi
        exit 0
        ;;
    bar)
        current="$(current_path || true)"
        if [[ -z "$current" ]] || ! is_animated "$current" || ! mpvpaper_running; then
            exit 0
        fi
        if mpvpaper_paused; then
            printf '󰐊\nFondo animado pausado · clic para reanudar\npaused\n'
        else
            printf '󰏤\nFondo animado · clic para pausar (se pausa en pantalla completa)\nplaying\n'
        fi
        exit 0
        ;;
    start)
        current="$(current_path || true)"
        if [[ -z "$current" || ! -f "$current" ]]; then
            current="$WALL_DIR/anime-moon.jpg"
            if [[ -f "$current" ]]; then
                ln -sfn "$current" "$CURRENT_LINK"
                printf '%s\n' "$current" > "$STATE_FILE"
            fi
        fi
        if [[ -z "$current" || ! -f "$current" ]]; then
            echo "✿ No hay ningún fondo para iniciar en $WALL_DIR" >&2
            exit 1
        fi
        if is_animated "$current"; then
            if make_animated_preview "$current"; then
                ln -sfn "$PREVIEW_FILE" "$LOCK_LINK"
            fi
            start_animated "$current"
        else
            ln -sfn "$current" "$LOCK_LINK"
            start_static "$current"
        fi
        exit 0
        ;;
    list)
        for wall in "${WALLS[@]}"; do
            printf '%s\n' "$(basename "$wall")"
        done
        exit 0
        ;;
    pick|animated|pick-animated)
        PROMPT="Fondo"
        if [[ "$action" == "animated" || "$action" == "pick-animated" ]]; then
            PROMPT="Fondo animado"
            PICK_WALLS=()
            for wall in "${WALLS[@]}"; do
                if is_animated "$wall"; then
                    PICK_WALLS+=("$wall")
                fi
            done
            if ((${#PICK_WALLS[@]} == 0)); then
                echo "✿ No hay fondos animados (GIF o vídeo) en $WALL_DIR" >&2
                if command -v notify-send >/dev/null 2>&1; then
                    notify-send -a "hypr-anime" \
                        "✿ Fondos animados" \
                        "Añade un GIF o vídeo a ~/.config/hypr/wallpapers/" \
                        >/dev/null 2>&1 || true
                fi
                exit 1
            fi
        else
            PICK_WALLS=("${WALLS[@]}")
        fi

        NAMES=()
        for wall in "${PICK_WALLS[@]}"; do
            NAMES+=("$(basename "$wall")")
        done
        choice="$(printf '%s\n' "${NAMES[@]}" \
            | wofi --dmenu --prompt "$PROMPT" --width 460 --height 420 \
                    --cache-file /dev/null)" || exit 0
        [[ -n "$choice" ]] || exit 0
        for wall in "${PICK_WALLS[@]}"; do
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

if ((RELOAD)) && is_animated "$selected"; then
    if ! find_mpvpaper >/dev/null 2>&1; then
        echo "✿ Falta mpvpaper para fondos animados. Instálalo con: sudo pacman -S mpvpaper" >&2
        exit 1
    fi
fi

# Enlace estable: hyprpaper, mpvpaper y hyprlock siempre leen "current".
ln -sfn "$selected" "$CURRENT_LINK"
printf '%s\n' "$selected" > "$STATE_FILE"

# La paleta y hyprlock usan un fotograma fijo para los fondos animados.
THEME_IMAGE="$selected"
NOTIFY_ICON="$selected"
LOCK_TARGET="$selected"

if is_animated "$selected"; then
    if make_animated_preview "$selected"; then
        THEME_IMAGE="$PREVIEW_FILE"
        NOTIFY_ICON="$PREVIEW_FILE"
        LOCK_TARGET="$PREVIEW_FILE"
    else
        echo "⚠ No se pudo extraer un fotograma de $(basename "$selected"); uso el fondo por defecto." >&2
        fallback="$WALL_DIR/anime-moon.jpg"
        if [[ -f "$fallback" ]]; then
            THEME_IMAGE="$fallback"
            NOTIFY_ICON="$fallback"
            LOCK_TARGET="$fallback"
        fi
    fi
fi

ln -sfn "$LOCK_TARGET" "$LOCK_LINK"

# Genera todos los archivos de tema y captura el acento para Hyprland.
eval "$(python3 "$THEME_GEN" "$THEME_IMAGE")"

if ((RELOAD)); then
    # Fondo en caliente: mpvpaper para animados, hyprpaper para fijos.
    if is_animated "$selected"; then
        start_animated "$selected" || true
    else
        start_static "$selected" || true
    fi

    if command -v hyprctl >/dev/null 2>&1 \
        && [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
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
        if is_animated "$selected"; then
            kind="animado"
        else
            kind="fijo"
        fi
        notify-send -a "hypr-anime" -i "$NOTIFY_ICON" \
            "✿ Fondo actualizado ($kind)" "$(basename "$selected")" 2>/dev/null || true
    fi
fi

echo "✿ Fondo: $selected"
if is_animated "$selected"; then
    echo "  tipo: animado (mpvpaper)"
fi
echo "  acento: #$ACCENT · secundario: #$ACCENT2 · terciario: #$ACCENT3"
