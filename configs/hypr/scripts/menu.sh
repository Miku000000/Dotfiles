#!/usr/bin/env bash
# hypr-anime · menú principal, WiFi y Bluetooth
#
# Uso:
#   hypr-anime-menu              # menú principal (apps, WiFi, Bluetooth…)
#   hypr-anime-menu wifi         # menú de WiFi
#   hypr-anime-menu bluetooth    # menú de Bluetooth
#   hypr-anime-menu apps         # lanzador de aplicaciones (wofi drun)
#   hypr-anime-menu status       # estado actual (sin abrir ventanas)
#   hypr-anime-menu wallpaper    # pausar/reanudar el fondo animado
set -euo pipefail

NOTIFY_APP="hypr-anime"
WOFI_WIDTH=460

# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------

notify() {
    notify-send -a "$NOTIFY_APP" "$@" >/dev/null 2>&1 || true
}

wofi_menu() {
    local prompt="$1" height="${2:-420}"
    wofi --dmenu \
        --cache-file /dev/null \
        --insensitive \
        --no-custom-entry \
        --width "$WOFI_WIDTH" \
        --height "$height" \
        --prompt "$prompt"
}

# ---------------------------------------------------------------------------
# WiFi (NetworkManager / nmcli)
# ---------------------------------------------------------------------------

WIFI_LINES=()
declare -A WIFI_SEC=()
declare -A WIFI_SIG=()
WIFI_ACTIVE_SSID=""

wifi_device() {
    local out
    out="$(nmcli -t -f DEVICE,TYPE,STATE device status 2>/dev/null || true)"
    awk -F: '$2 == "wifi" && $3 != "unmanaged" { print $1; exit }' <<<"$out"
}

wifi_enabled() {
    [[ "$(nmcli radio wifi 2>/dev/null || true)" == "enabled" ]]
}

# Rellena WIFI_LINES, WIFI_SEC, WIFI_SIG y WIFI_ACTIVE_SSID.
load_wifi() {
    WIFI_LINES=()
    WIFI_SEC=()
    WIFI_SIG=()
    WIFI_ACTIVE_SSID=""

    local use sig sec ssid mark
    while IFS=$'\x1f' read -r use sig sec ssid; do
        [[ -n "$ssid" && "$ssid" != "--" ]] || continue

        use="${use//[[:space:]]/}"
        mark=" "
        if [[ "$use" == *"*"* ]]; then
            mark="*"
            WIFI_ACTIVE_SSID="$ssid"
        fi

        # nmcli puede repetir la misma red si hay varias antenas.
        if [[ -z "${WIFI_SEC[$ssid]+x}" ]]; then
            WIFI_SEC["$ssid"]="$sec"
            WIFI_SIG["$ssid"]="$sig"
            WIFI_LINES+=("$(printf '%s[%3s%%] %s' "$mark" "$sig" "$ssid")")
        fi
    done < <(
        nmcli -m multiline -f IN-USE,SIGNAL,SECURITY,SSID \
            device wifi list 2>/dev/null | awk '
            function emit() {
                if (ssid == "") return
                printf "%s%c%s%c%s%c%s\n", use, 31, sig, 31, sec, 31, ssid
                ssid = ""
            }
            /^IN-USE:/   { emit(); use = $0; sub(/^IN-USE:[[:space:]]*/, "", use); next }
            /^SIGNAL:/   { sig = $0; sub(/^SIGNAL:[[:space:]]*/, "", sig); next }
            /^SECURITY:/ { sec = $0; sub(/^SECURITY:[[:space:]]*/, "", sec); next }
            /^SSID:/     { ssid = $0; sub(/^SSID:[[:space:]]*/, "", ssid); next }
            END { emit() }
        '
    )
}

wifi_summary() {
    if ! wifi_enabled; then
        echo "apagado"
        return 0
    fi
    load_wifi
    if [[ -n "${WIFI_ACTIVE_SSID:-}" ]]; then
        echo "$WIFI_ACTIVE_SSID"
    else
        echo "sin conexión"
    fi
}

ask_password() {
    local ssid="$1"
    if command -v zenity >/dev/null 2>&1; then
        zenity --password --title="WiFi · $ssid" 2>/dev/null
    else
        wofi --dmenu --password --cache-file /dev/null \
            --width 420 --height 120 \
            --prompt "Contraseña para $ssid" </dev/null
    fi
}

wifi_connect() {
    local ssid="$1" sec="${WIFI_SEC[$1]:-}" pass

    notify "WiFi" "Conectando a $ssid…"

    # Primero intenta con un perfil guardado (sin pedir contraseña).
    if nmcli --wait 20 device wifi connect "$ssid" >/dev/null 2>&1; then
        notify "WiFi" "Conectado a $ssid"
        return 0
    fi

    # Red abierta: no hay contraseña que pedir.
    if [[ -z "$sec" || "$sec" == "--" ]]; then
        notify "WiFi" "No se pudo conectar a $ssid"
        return 1
    fi

    pass="$(ask_password "$ssid")" || return 1
    if [[ -z "$pass" ]]; then
        return 1
    fi

    if nmcli --wait 30 device wifi connect "$ssid" password "$pass" >/dev/null 2>&1; then
        notify "WiFi" "Conectado a $ssid"
        return 0
    fi

    notify "WiFi" "No se pudo conectar a $ssid
Comprueba la contraseña e inténtalo de nuevo."
    return 1
}

wifi_network_action() {
    local ssid="$1" action profile
    local dev
    dev="$(wifi_device || true)"

    if [[ "$ssid" == "$WIFI_ACTIVE_SSID" ]]; then
        if ! action="$(printf '%s\n' \
                "󰖪  Desconectar" \
                "󰧽  Olvidar red" \
                "← Volver" \
                | wofi_menu "WiFi · $ssid" 230)"; then
            return 1
        fi

        case "$action" in
            *Desconectar)
                if [[ -n "$dev" ]] && nmcli device disconnect "$dev" >/dev/null 2>&1; then
                    notify "WiFi" "Desconectado de $ssid"
                    return 0
                fi
                notify "WiFi" "No se pudo desconectar de $ssid"
                return 1
                ;;
            *Olvidar)
                profile="$(nmcli -g GENERAL.CONNECTION device show "$dev" 2>/dev/null | head -n1 || true)"
                if [[ -n "$profile" && "$profile" != "--" ]]; then
                    nmcli connection delete id "$profile" >/dev/null 2>&1 || true
                fi
                notify "WiFi" "Red olvidada: $ssid"
                return 0
                ;;
            *)
                return 1
                ;;
        esac
    fi

    wifi_connect "$ssid"
}

menu_wifi() {
    local choice dev ssid options=()

    if command -v systemctl >/dev/null 2>&1 \
        && ! systemctl is-active --quiet NetworkManager 2>/dev/null; then
        notify "WiFi" "NetworkManager no está activo.
Actívalo con: sudo systemctl enable --now NetworkManager"
        return 0
    fi

    while :; do
        if ! wifi_enabled; then
            if ! choice="$(printf '%s\n' "󰤨  Activar WiFi" "← Volver" \
                    | wofi_menu "WiFi · apagado" 200)"; then
                return 0
            fi
            if [[ "$choice" == *"Activar WiFi"* ]]; then
                nmcli radio wifi on >/dev/null 2>&1 || true
                notify "WiFi" "WiFi activado"
                continue
            fi
            return 0
        fi

        dev="$(wifi_device || true)"
        if [[ -z "$dev" ]]; then
            notify "WiFi" "No se encontró una tarjeta WiFi."
            return 0
        fi

        load_wifi
        ssid="$WIFI_ACTIVE_SSID"

        options=("${WIFI_LINES[@]}")
        options+=("󰁯  Actualizar redes")
        if [[ -n "$ssid" ]]; then
            options+=("󰖪  Desconectar de $ssid")
        fi
        options+=("󰐥  Apagar WiFi")
        options+=("← Volver")

        if ! choice="$(printf '%s\n' "${options[@]}" \
                | wofi_menu "WiFi · ${ssid:-sin conexión}" 470)"; then
            return 0
        fi

        if [[ "$choice" == *"] "* ]]; then
            # Las redes se muestran como "[ 70%] SSID": quita el prefijo.
            if wifi_network_action "${choice#*] }"; then
                return 0
            fi
            continue
        fi

        case "$choice" in
            *"Actualizar redes")
                notify "WiFi" "Actualizando redes…"
                nmcli device wifi rescan >/dev/null 2>&1 || true
                sleep 2
                continue
                ;;
            *"Desconectar de "*)
                if nmcli device disconnect "$dev" >/dev/null 2>&1; then
                    notify "WiFi" "Desconectado de $ssid"
                fi
                return 0
                ;;
            *"Apagar WiFi")
                nmcli radio wifi off >/dev/null 2>&1 || true
                notify "WiFi" "WiFi apagado"
                return 0
                ;;
            *)
                return 0
                ;;
        esac
    done
}

# ---------------------------------------------------------------------------
# Bluetooth (bluez / bluetoothctl)
# ---------------------------------------------------------------------------

bt_powered() {
    local out
    out="$(bluetoothctl show 2>/dev/null || true)"
    awk -F': ' '/Powered:/ { gsub(/[[:space:]]/, "", $2); print $2; exit }' <<<"$out"
}

bluetooth_summary() {
    if [[ "$(bt_powered)" != "yes" ]]; then
        echo "apagado"
        return 0
    fi

    local names
    names="$(bluetoothctl devices Connected 2>/dev/null \
        | sed 's/^Device [^ ]* //' \
        | paste -sd ', ' - || true)"
    if [[ -n "$names" ]]; then
        echo "conectado · $names"
    else
        echo "encendido"
    fi
}

bt_connect() {
    local mac="$1" name="$2" out
    notify "Bluetooth" "Conectando con $name…"

    out="$(timeout 25 bluetoothctl connect "$mac" 2>&1 || true)"
    if grep -q "Connection successful" <<<"$out"; then
        notify "Bluetooth" "Conectado a $name"
        return 0
    fi

    # Algunos dispositivos necesitan emparejarse antes de conectar.
    timeout 25 bluetoothctl pair "$mac" >/dev/null 2>&1 || true
    out="$(timeout 25 bluetoothctl connect "$mac" 2>&1 || true)"
    if grep -q "Connection successful" <<<"$out"; then
        notify "Bluetooth" "Conectado a $name"
        return 0
    fi

    notify "Bluetooth" "No se pudo conectar con $name
Prueba desde una terminal con: bluetoothctl"
    return 1
}

bt_device_action() {
    local mac="$1" name="$2" info connected paired action
    info="$(bluetoothctl info "$mac" 2>/dev/null || true)"
    connected="$(awk -F': ' '/Connected:/ { print $2; exit }' <<<"$info")"
    paired="$(awk -F': ' '/Paired:/ { print $2; exit }' <<<"$info")"

    local options=()
    if [[ "$connected" == "yes" ]]; then
        options+=("󰂲  Desconectar")
    else
        options+=("󰂱  Conectar")
    fi
    if [[ "$paired" == "yes" ]]; then
        options+=("󰧽  Olvidar")
    fi
    options+=("← Volver")

    if ! action="$(printf '%s\n' "${options[@]}" \
            | wofi_menu "Bluetooth · $name" 240)"; then
        return 1
    fi

    case "$action" in
        *Desconectar)
            notify "Bluetooth" "Desconectando $name…"
            if bluetoothctl disconnect "$mac" >/dev/null 2>&1; then
                notify "Bluetooth" "Desconectado de $name"
                return 0
            fi
            notify "Bluetooth" "No se pudo desconectar de $name"
            return 1
            ;;
        *Conectar)
            bt_connect "$mac" "$name"
            return $?
            ;;
        *Olvidar)
            if zenity --question --title="Bluetooth" \
                    --text="¿Olvidar «$name»?" \
                    --ok-label="Olvidar" --cancel-label="Cancelar" 2>/dev/null; then
                bluetoothctl remove "$mac" >/dev/null 2>&1 || true
                notify "Bluetooth" "Dispositivo olvidado: $name"
                return 0
            fi
            return 1
            ;;
        *)
            return 1
            ;;
    esac
}

menu_bluetooth() {
    local choice power line mac name rest mark options=() connected_macs

    if command -v systemctl >/dev/null 2>&1 \
        && ! systemctl is-active --quiet bluetooth 2>/dev/null; then
        notify "Bluetooth" "El servicio Bluetooth no está activo.
Actívalo con: sudo systemctl enable --now bluetooth"
        return 0
    fi

    while :; do
        power="$(bt_powered)"

        if [[ "$power" != "yes" ]]; then
            if ! choice="$(printf '%s\n' "󰂯  Activar Bluetooth" "← Volver" \
                    | wofi_menu "Bluetooth · apagado" 200)"; then
                return 0
            fi
            if [[ "$choice" == *"Activar Bluetooth"* ]]; then
                bluetoothctl power on >/dev/null 2>&1 || true
                notify "Bluetooth" "Bluetooth activado"
                continue
            fi
            return 0
        fi

        connected_macs="$(bluetoothctl devices Connected 2>/dev/null | awk '{ print $2 }' || true)"
        options=()

        while IFS= read -r line; do
            [[ "$line" == Device\ * ]] || continue
            rest="${line#Device }"
            mac="${rest%% *}"
            name="${rest#"$mac"}"
            name="${name# }"
            [[ -n "$name" ]] || name="$mac"

            mark=" "
            if grep -Fxq -- "$mac" <<<"$connected_macs"; then
                mark="*"
            fi
            options+=("$(printf '%s %s  %s' "$mark" "$mac" "$name")")
        done < <(bluetoothctl devices 2>/dev/null)

        options+=("󰂰  Buscar dispositivos")
        options+=("󰐥  Apagar Bluetooth")
        options+=("← Volver")

        if ! choice="$(printf '%s\n' "${options[@]}" \
                | wofi_menu "Bluetooth · encendido" 440)"; then
            return 0
        fi

        # Línea de dispositivo: "* MAC  Nombre" o "  MAC  Nombre".
        if [[ "$choice" =~ ^[*[:space:]]+([0-9A-Fa-f:]{17})[[:space:]]{2} ]]; then
            mac="${BASH_REMATCH[1]}"
            name="${choice#*"$mac"  }"
            if bt_device_action "$mac" "$name"; then
                return 0
            fi
            continue
        fi

        case "$choice" in
            *"Buscar dispositivos")
                notify "Bluetooth" "Buscando dispositivos durante 8 segundos…"
                timeout 12 bluetoothctl --timeout 8 scan on >/dev/null 2>&1 || true
                bluetoothctl scan off >/dev/null 2>&1 || true
                continue
                ;;
            *"Apagar Bluetooth")
                bluetoothctl power off >/dev/null 2>&1 || true
                notify "Bluetooth" "Bluetooth apagado"
                return 0
                ;;
            *)
                return 0
                ;;
        esac
    done
}

# ---------------------------------------------------------------------------
# Menú principal
# ---------------------------------------------------------------------------

menu_main() {
    local choice wall_script="$HOME/.config/hypr/scripts/wallpaper.sh"
    local toggle_item=""
    if "$wall_script" is-animated >/dev/null 2>&1; then
        if "$wall_script" paused >/dev/null 2>&1; then
            toggle_item="󰐊  Reanudar fondo animado"
        else
            toggle_item="󰏤  Pausar fondo animado"
        fi
    fi

    local options=(
        "󰀻  Aplicaciones"
        "󰤨  WiFi · $(wifi_summary)"
        "󰂯  Bluetooth · $(bluetooth_summary)"
        "󰋜  Fondos"
        "󰕧  Fondos animados"
    )
    if [[ -n "$toggle_item" ]]; then
        options+=("$toggle_item")
    fi
    options+=("󰐥  Energía")

    if ! choice="$(printf '%s\n' "${options[@]}" \
            | wofi_menu "hypr-anime" 420)"; then
        return 0
    fi

    # Se compara por el icono inicial para que un SSID o un dispositivo
    # llamado "Aplicaciones" no dispare la opción equivocada.
    case "$choice" in
        "󰀻"*) wofi --show drun >/dev/null 2>&1 || true ;;
        "󰤨"*) menu_wifi ;;
        "󰂯"*) menu_bluetooth ;;
        "󰋜"*) "$wall_script" pick ;;
        "󰕧"*) "$wall_script" animated ;;
        "󰏤"*|"󰐊"*) "$wall_script" toggle ;;
        "󰐥"*) "$HOME/.config/hypr/scripts/powermenu.sh" ;;
    esac
}

usage() {
    cat <<'EOF'
hypr-anime · menú de aplicaciones, WiFi y Bluetooth.

Uso:
  hypr-anime-menu              menú principal (se abre al tocar SUPER)
  hypr-anime-menu wifi         menú de redes WiFi
  hypr-anime-menu bluetooth    menú de dispositivos Bluetooth
  hypr-anime-menu apps         lanzador de aplicaciones
  hypr-anime-menu wallpaper    pausar/reanudar el fondo animado
  hypr-anime-menu status       muestra el estado actual

Requiere NetworkManager (nmcli) y BlueZ (bluetoothctl).
EOF
}

main() {
    case "${1:-main}" in
        main|menu)       menu_main ;;
        wifi|red)        menu_wifi ;;
        bluetooth|bt)    menu_bluetooth ;;
        apps|drun)       wofi --show drun ;;
        wallpaper|fondo) "$HOME/.config/hypr/scripts/wallpaper.sh" toggle ;;
        status)
            printf 'WiFi:      %s\n' "$(wifi_summary)"
            printf 'Bluetooth: %s\n' "$(bluetooth_summary)"
            ;;
        -h|--help|help)  usage ;;
        *)
            usage >&2
            exit 1
            ;;
    esac
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main "$@"
fi
