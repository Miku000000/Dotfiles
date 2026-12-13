#!/usr/bin/env bash
# hypr-anime · lavat con el degradado del tema actual.
#
# Usa el modo truecolor de lavat con accent -> accent2. Si le pasas -c o -k,
# respeta tus colores y no fuerza el modo degradado.
set -euo pipefail

THEME="${HOME}/.config/hypr/theme.env"
accent="f9a995"
accent2="d963a1"

if [[ -r "$THEME" ]]; then
    value="$(sed -n 's/^accent=//p' "$THEME" | head -n1)"
    [[ -n "$value" ]] && accent="$value"
    value="$(sed -n 's/^accent2=//p' "$THEME" | head -n1)"
    [[ -n "$value" ]] && accent2="$value"
fi

gradient=1
for arg in "$@"; do
    case "$arg" in
        -g) gradient=1 ;;
        -c|-k|-c?*|-k?*) gradient=0 ;;
    esac
done

if ((gradient)); then
    exec /usr/bin/lavat -g -c "$accent" -k "$accent2" "$@"
fi

exec /usr/bin/lavat "$@"
