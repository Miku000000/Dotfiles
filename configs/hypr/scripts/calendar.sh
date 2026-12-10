#!/usr/bin/env bash
# ✿ hypr-anime · calendario mensual del reloj de waybar
# Se abre al hacer clic en la hora/fecha. Permite navegar mes a mes.
set -euo pipefail

mes="$(date '+%B %Y')"
mes="${mes^}"

# Evita abrir una segunda ventana si el calendario ya está abierto.
if pgrep -f '[y]ad --calendar|[z]enity --calendar' >/dev/null 2>&1; then
    exit 0
fi

# yad es opcional; si está, muestra el mes con números de semana.
if command -v yad >/dev/null 2>&1; then
    exec yad --calendar \
        --title="Calendario" \
        --text="$mes" \
        --week-numbers \
        --date-format='%A %d de %B de %Y' \
        --width=380 --height=320 \
        --center
fi

# zenity viene con el rice (se usa para el WiFi).
if command -v zenity >/dev/null 2>&1; then
    exec zenity --calendar \
        --title="Calendario" \
        --text="<b>$mes</b>" \
        --date-format='%A %d de %B de %Y' \
        --width=380 --height=320
fi

# Último recurso: el mes actual en una terminal con la paleta del escritorio.
if command -v kitty >/dev/null 2>&1; then
    exec kitty --class hypr-anime-calendar -T "Calendario" \
        -e sh -c 'cal -m; printf "\nPulsa Enter para cerrar"; read -r _'
fi

if command -v notify-send >/dev/null 2>&1; then
    notify-send -a hypr-anime "Calendario" "$(cal -m)"
else
    cal -m
fi
