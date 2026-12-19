#!/usr/bin/env bash
# hypr-anime · controles de reproducción (MPRIS) para waybar.
# Uso: media.sh prev|play|next
# Salida en formato i3blocks: texto, tooltip y clase CSS.
set -u

mode="${1:-play}"

# playerctld aparece como reproductor en algunos casos; no lo tratamos como tal.
player=""
status=""

if command -v playerctl >/dev/null 2>&1; then
    while IFS= read -r name; do
        [[ -n "$name" && "$name" != "playerctld" ]] || continue
        state="$(playerctl --player="$name" status 2>/dev/null || true)"
        [[ -n "$state" ]] || continue
        if [[ "$state" == "Playing" ]]; then
            player="$name"
            status="$state"
            break
        fi
        if [[ -z "$player" ]]; then
            player="$name"
            status="$state"
        fi
    done < <(playerctl -l 2>/dev/null || true)
fi

# Sin reproductor: salida vacía para que Waybar oculte los controles.
if [[ -z "$player" ]]; then
    exit 0
fi

artist="$(playerctl --player="$player" metadata artist 2>/dev/null || true)"
title="$(playerctl --player="$player" metadata title 2>/dev/null || true)"
if [[ -n "$artist" && -n "$title" ]]; then
    meta="$artist — $title"
elif [[ -n "$title" ]]; then
    meta="$title"
else
    meta="$artist"
fi

escape_pango() {
    local text="$1"
    text="${text//&/&amp;}"
    text="${text//</&lt;}"
    text="${text//>/&gt;}"
    printf '%s' "$text"
}

case "$mode" in
    prev)
        text="󰒮"
        class="prev"
        tooltip="Pista anterior"
        ;;
    next)
        text="󰒭"
        class="next"
        tooltip="Pista siguiente"
        ;;
    *)
        if [[ "$status" == "Playing" ]]; then
            text="󰏤"
            class="playing"
            tooltip="Pausar"
        else
            text="󰐊"
            class="paused"
            tooltip="Reproducir"
        fi
        ;;
esac

if [[ -n "$meta" ]]; then
    tooltip="$tooltip · $meta"
fi

printf '%s\n%s\n%s\n' "$text" "$(escape_pango "$tooltip")" "$class"
