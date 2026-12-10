#!/usr/bin/env bash
# hypr-anime · capturas de pantalla (región o pantalla completa)
set -euo pipefail

mode="${1:-region}"
dir="$HOME/Imágenes/Capturas de pantalla"
mkdir -p "$dir"
file="$dir/$(date +%Y%m%d-%H%M%S).png"

case "$mode" in
    full)
        grim - | tee "$file" | wl-copy
        ;;
    *)
        geometry="$(slurp)" || exit 0
        grim -g "$geometry" - | tee "$file" | wl-copy
        ;;
esac

notify-send "✿ Captura guardada" "$(basename "$file")" 2>/dev/null || true
