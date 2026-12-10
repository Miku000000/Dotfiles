#!/usr/bin/env bash
# hypr-anime · menú de energía con wofi
set -euo pipefail

options=$'󰌾  Bloquear\n󰍃  Cerrar sesión\n󰤄  Suspender\n󰜉  Reiniciar\n󰐥  Apagar'

choice="$(printf '%s\n' "$options" \
    | wofi --dmenu --prompt "Sistema" --width 260 --height 330 --cache-file /dev/null)" || exit 0

case "$choice" in
    *Bloquear)        hyprlock ;;
    *"Cerrar sesión") hyprctl dispatch 'hl.dsp.exit()' ;;
    *Suspender)       systemctl suspend ;;
    *Reiniciar)       systemctl reboot ;;
    *Apagar)          systemctl poweroff ;;
esac
