#!/usr/bin/env bash
# hypr-anime · cmatrix con el color de acento del tema actual.
#
# cmatrix solo acepta ocho colores con nombre; se elige el más cercano al
# acento de ~/.config/hypr/theme.env y kitty lo pinta con la paleta del fondo.
set -euo pipefail

THEME="${HOME}/.config/hypr/theme.env"
accent="f9a995"

if [[ -r "$THEME" ]]; then
    value="$(sed -n 's/^accent=//p' "$THEME" | head -n1)"
    [[ -n "$value" ]] && accent="$value"
fi

color="$(python3 - "$accent" <<'PY'
import sys

NAMED = {
    "red": 0.0,
    "yellow": 60.0,
    "green": 120.0,
    "cyan": 180.0,
    "blue": 240.0,
    "magenta": 300.0,
}

try:
    value = sys.argv[1].lstrip("#")
    r, g, b = (int(value[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
except (IndexError, ValueError):
    print("green")
    raise SystemExit

high = max(r, g, b)
low = min(r, g, b)
delta = high - low
lightness = (high + low) / 2.0

if delta == 0:
    print("white" if lightness > 0.5 else "black")
    raise SystemExit

saturation = delta / (1.0 - abs(2.0 * lightness - 1.0))
if high == r:
    hue = ((g - b) / delta) % 6.0
elif high == g:
    hue = (b - r) / delta + 2.0
else:
    hue = (r - g) / delta + 4.0
hue *= 60.0

if saturation < 0.15:
    print("white" if lightness > 0.5 else "black")
else:
    print(
        min(
            NAMED,
            key=lambda name: min(
                abs(hue - NAMED[name]), 360.0 - abs(hue - NAMED[name])
            ),
        )
    )
PY
)"

exec /usr/bin/cmatrix -C "$color" "$@"
