# ✿ hypr-anime

Rice **minimalista de anime** para Hyprland: barra compacta, esquinas redondeadas,
blur suave y una paleta que se adapta a los colores del fondo.

```
noche    #0b0b12      sakura   #ff9ec4
superficie #1a1a2e    lavanda  #cba6f7
texto    #f5e9f5      cian     #89dceb
```

> Estos son los colores por defecto. Al cambiar de fondo con `SUPER + W`,
> el rice genera una paleta nueva a partir de la imagen.

## Requisitos

- Arch Linux / CachyOS (usa `pacman`).
- Hyprland **0.57 o superior** (esta versión usa configuración en Lua).
- ImageMagick para extraer los colores del fondo (lo instala el script).
- `mpvpaper` + `mpv` y `ffmpeg` para los fondos animados (GIF y vídeo; los
  instala el script y los optimiza automáticamente para tu pantalla).
- NetworkManager y BlueZ para los menús de WiFi y Bluetooth (también los instala).
- `brightnessctl` para el brillo en waybar y en las teclas del teclado (lo instala el script).
- Tema `Breeze-Dark` (GTK/Qt), `plasma-integration`, `xsettingsd` y
  `playerctl` para el modo oscuro global y los controles multimedia (los
  instala el script).
- `zsh` con Powerlevel10k y `fastfetch` para la terminal (los instala el script).
- `kwallet` (opcional) para el llavero del sistema que usa ZapFast; el
  instalador activa `ksecretd` si está presente.
- Lector de huellas compatible con `libfprint` (opcional) para desbloquear con
  huella; el script instala `fprintd`.
- Ganas de reiniciar sesión una vez. 🙂

## Instalar

```bash
cd ~/Documentos/hypr-anime
./install.sh
```

El script:

1. Instala los paquetes que falten (`waybar`, `wofi`, `hyprpaper`, `mpvpaper`,
   `kitty`, `cava`, `cmatrix`, `lavat`, `zsh`, `fastfetch`, `mako`, `hyprlock`,
   `hypridle`, utilidades de captura, etc.).
2. Copia las configuraciones a `~/.config/`.
3. Hace copia de seguridad de cualquier configuración previa.
4. Verifica que Hyprland entienda el `hyprland.lua`.

Opciones:

```bash
./install.sh --no-packages   # solo copia los archivos, sin instalar paquetes
./install.sh --force         # vuelve a copiar los archivos
```

Después cierra sesión y elige **Hyprland** en tu gestor de sesiones.

## Atajos

| Atajo | Acción |
| --- | --- |
| `SUPER` (toque) | menú rápido: apps, WiFi, Bluetooth, fondos y energía |
| `SUPER + Return` | kitty |
| `SUPER + Space` / `SUPER + D` | wofi (lanzador) |
| `SUPER + Q` | cerrar ventana |
| `SUPER + E` | Dolphin |
| `SUPER + F` | pantalla completa |
| `SUPER + V` | flotante |
| `SUPER + Escape` | menú de energía |
| `SUPER + W` | siguiente fondo (colores automáticos) |
| `SUPER + Shift + W` | elegir fondo con wofi (imágenes, GIF y vídeos) |
| `SUPER + Alt + W` | fondo al azar |
| `SUPER + Shift + P` | pausar/reanudar el fondo animado |
| `SUPER + Shift + L` | bloquear |
| `SUPER + 1..0` | cambiar de workspace |
| `SUPER + Shift + 1..0` | mover ventana a workspace |
| `SUPER + flechas` | enfocar ventana |
| `SUPER + Shift + flechas` | mover ventana |
| `SUPER + Ctrl + flechas` | redimensionar |
| `SUPER + S` | scratchpad |
| `Impr Pant` | captura de región |
| `Shift + Impr Pant` | captura completa |

Las teclas multimedia (volumen, brillo, reproducción) también están configuradas.

## 󰀻 Menú rápido, WiFi y Bluetooth

Un toque de `SUPER` —sin combinarlo con otra tecla— abre el menú del rice:

- **Aplicaciones:** lanzador wofi con todos tus programas.
- **WiFi:** redes disponibles, conectar/desconectar, olvidar, activar o apagar.
- **Bluetooth:** dispositivos conocidos, conectar/desconectar, buscar, olvidar,
  activar o apagar.
- **Fondos:** elige un fondo y regenera la paleta.
- **Fondos animados:** elige un GIF o vídeo de la colección.
- **Energía:** bloquear, suspender, reiniciar o apagar.

También puedes abrir cada menú desde una terminal:

```bash
hypr-anime-menu              # menú principal
hypr-anime-menu wifi         # solo WiFi
hypr-anime-menu bluetooth    # solo Bluetooth
hypr-anime-menu apps         # lanzador de aplicaciones
hypr-anime-menu status       # ver el estado actual
```

La contraseña del WiFi se pide en un diálogo de **zenity**. Si un dispositivo
Bluetooth nuevo necesita un código de emparejamiento, usa `bluetoothctl` en una
terminal; el menú funciona directamente con los dispositivos ya emparejados.

En waybar también puedes hacer clic en el icono de **WiFi** o **Bluetooth** para
abrir su menú. Si los servicios no están activos:

```bash
sudo systemctl enable --now NetworkManager
sudo systemctl enable --now bluetooth
```

## 🕒 Reloj y calendario

Waybar muestra la fecha y la hora (`mié 09 dic · 20:45`). Al hacer **clic en el
reloj** se abre un calendario del mes completo; usa las flechas del diálogo para
pasar al mes anterior o siguiente. Si tienes `yad` instalado se muestran también
los números de semana; si no, se usa `zenity` (ya incluido para el WiFi).

Al pasar el ratón por el reloj, el tooltip también muestra el calendario del mes
con el día actual resaltado.

## 🎵 Controles de reproducción en Waybar

Waybar muestra los controles **anterior · play/pausa · siguiente** cuando hay
un reproductor MPRIS activo (VLC, Haruna, un navegador, mpv con MPRIS...).
Los botones solo aparecen mientras hay reproducción o un reproductor abierto:

- Clic en `󰒮`: pista anterior.
- Clic en `󰐊` / `󰏤`: reproducir o pausar.
- Clic en `󰒭`: pista siguiente.

Al pasar el ratón por encima se muestra el estado y la canción actual. Las
teclas multimedia del teclado (`XF86AudioPlay`, `XF86AudioNext`, etc.) siguen
funcionando igual. `playerctld` se inicia con Hyprland para seguir siempre al
reproductor activo. El script que alimenta los botones está en
`~/.config/waybar/media.sh`.

## 🌙 Modo oscuro global

El instalador configura el modo oscuro para todas las aplicaciones, no solo
para las del rice:

- **GTK 3 / GTK 4 y libadwaita:** tema `Breeze-Dark` y
  `gtk-application-prefer-dark-theme=true` en
  `~/.config/gtk-3.0/settings.ini` y `~/.config/gtk-4.0/settings.ini`, además
  de `color-scheme=prefer-dark` y `gtk-theme=Breeze-Dark` en `gsettings`.
- **Qt / KDE (Dolphin, Haruna, VLC...):** variables
  `QT_QPA_PLATFORMTHEME=kde` y `QT_STYLE_OVERRIDE=Breeze` en Hyprland, y
  `~/.config/kdeglobals` con colores oscuros (`MkosBigSurDark`).
- **Electron / Chromium (VS Code, Brave, Discord...):** heredan
  `GTK_THEME=Breeze-Dark`; además se instalan
  `~/.config/code-flags.conf` y `~/.config/brave-flags.conf` con
  `--force-dark-mode`.
- **Firefox / Zen y apps GTK varias:** usan el tema oscuro de GTK por defecto.
- **XWayland:** `xsettingsd` se inicia con la sesión usando
  `~/.config/xsettingsd/xsettingsd.conf`.
- **Flatpak:** el instalador aplica `GTK_THEME=Adwaita:dark` a las apps
  Flatpak instaladas.

Las variables de Hyprland se aplican al iniciar sesión: cierra sesión una vez
(o vuelve a abrir las apps que ya estuvieran abiertas) para que todas tomen el
modo oscuro.

## 🗂️ Apps en segundo plano

Waybar incluye el módulo `tray`, así que las aplicaciones que se quedan en la
bandeja aparecen como iconos junto a la batería, aunque hayas cerrado su
ventana. Es el caso de **Steam** (si mantiene su icono al cerrar), Discord,
Telegram y otras apps con soporte de bandeja.

- **Clic izquierdo:** abre o restaura la aplicación.
- **Clic derecho:** muestra el menú de la aplicación.
- El icono desaparece cuando la app se cierra por completo.

Solo pueden aparecer las apps que exponen un icono de bandeja
(StatusNotifier/AppIndicator); las que no tienen esa función no se pueden
mostrar con este módulo. Si Steam no aparece, revisa en sus ajustes que esté
activado el icono de bandeja y vuelve a abrirlo con Waybar ya iniciado.

## 🔑 Llavero del sistema (ZapFast)

Algunas apps como **ZapFast** guardan su clave de cifrado en el llavero del
sistema (`org.freedesktop.secrets`). En Hyprland nadie arranca ese servicio por
defecto, por eso aparece:

> Platform failure: zbus error: org.freedesktop.DBus.Error.ServiceUnknown:
> The name is not activatable

El instalador añade
`~/.local/share/dbus-1/services/org.freedesktop.secrets.service`, que activa
`ksecretd` (paquete `kwallet`) en cuanto una app pide el llavero. Así el error
desaparece y ZapFast pide desbloquear la cartera `kdewallet` la primera vez.

Si tu cartera no se desbloquea automáticamente es porque SDDM inicia sesión con
huella (`pam_fprintd`) y PAM no puede pasarle la contraseña a KWallet. Tienes
tres opciones:

- Escribe la contraseña de la cartera en el diálogo que aparece al abrir
  ZapFast (una vez por sesión).
- Entra a SDDM con contraseña en lugar de huella: `pam_kwallet5` desbloquea la
  cartera sola.
- Pon una contraseña vacía a `kdewallet` desde **KWalletManager** si prefieres
  que se abra sin preguntar (menos seguro).

Para comprobar que el servicio está disponible:

```bash
busctl --user list | grep org.freedesktop.secrets
```

Si no aparece, instala `kwallet` y vuelve a ejecutar `./install.sh`.

## 🔒 Huella digital y brillo

La pantalla de bloqueo acepta **contraseña y huella digital en paralelo**. La
huella se lee con `fprintd` directamente por D-Bus, así que no hay que tocar los
archivos de PAM: el bloque `auth { fingerprint { enabled = true } }` de
`~/.config/hypr/hyprlock.conf` es suficiente.

Antes de usarla, registra tu huella una sola vez (el sensor pide deslizar el dedo
varias veces):

```bash
fprintd-enroll            # registrar la huella
fprintd-list "$USER"      # ver las huellas registradas
fprintd-verify            # probar el sensor
```

Mientras la pantalla está bloqueada verás el mensaje
«Huella o contraseña para desbloquear»; también funciona escribir la contraseña
de siempre. Si tu equipo no tiene lector de huellas, cambia `enabled = true` por
`enabled = false` en ese bloque y el bloqueo seguirá funcionando con contraseña.

Si la huella deja de responder tras suspender el equipo, el instalador coloca
`/usr/lib/systemd/system-sleep/hypr-anime-fprint`: al despertar reinicia
`fprintd`, que a veces se queda con el lector ocupado porque hyprlock empezó a
leer justo cuando el equipo entraba en suspensión. También conviene dejar
`retry_delay` en `1000` (el valor por defecto del rice) para dar tiempo al
sensor entre intentos.

El **brillo** aparece en waybar como un porcentaje con icono:

- Clic en el icono: brillo al 50 %.
- Rueda del ratón sobre el icono: sube o baja de 5 % en 5 %.
- Teclas de brillo del teclado (`XF86MonBrightnessUp` / `Down`): también
  configuradas en `hyprland.lua`.

## 🐚 Zsh y fastfetch

El instalador también copia tu configuración actual de terminal:

- `configs/zsh/.zshrc` → `~/.zshrc`
- `configs/zsh/.zshenv` → `~/.zshenv`
- `configs/zsh/.p10k.zsh` → `~/.p10k.zsh` (prompt Powerlevel10k)
- `configs/fastfetch/config.jsonc` y `logo.jpg` → `~/.config/fastfetch/`

La configuración de zsh mantiene Powerlevel10k, Homebrew (si está instalado),
nvm, Flutter, Kilo y Composer. Si ya tenías tus propios `.zshrc`, `.zshenv` o
`.p10k.zsh`, el instalador guarda una copia de seguridad antes de reemplazarlos.

**Powerlevel10k usa los colores del escritorio.** Al cambiar de fondo, el rice
genera `~/.config/zsh/p10k-colors.zsh` con los acentos, fondos y colores de
estado de la paleta, y las terminales abiertas recargan el prompt solas en
cuanto termina el siguiente comando. El prompt, el icono del sistema, la
carpeta, Git y los segmentos de la derecha pasan a usar los mismos colores que
waybar, wofi y el resto del rice.

`fastfetch` se ejecuta automáticamente al abrir una terminal interactiva. Para
aplicarlo ahora mismo, recarga la shell:

```bash
exec zsh
```

Y si quieres lanzarlo a mano en cualquier momento:

```bash
fastfetch
```

Si zsh no es tu shell por defecto:

```bash
chsh -s /usr/bin/zsh
```

Para cambiar el prompt, ejecuta `p10k configure`. Para cambiar el logo de
fastfetch, reemplaza `~/.config/fastfetch/logo.jpg` o edita la ruta `source` en
`~/.config/fastfetch/config.jsonc`.

## 🎨 Cambiar el fondo y los colores

El rice extrae la paleta del fondo con **ImageMagick** y la aplica a kitty,
waybar, wofi, mako, cava, los bordes de Hyprland y la pantalla de bloqueo. Todo
se actualiza en caliente, sin cerrar sesión.

```bash
hypr-anime-wallpaper            # siguiente fondo
hypr-anime-wallpaper prev       # fondo anterior
hypr-anime-wallpaper random     # uno al azar
hypr-anime-wallpaper pick       # elegir con wofi
hypr-anime-wallpaper animated   # elegir un fondo animado con wofi
hypr-anime-wallpaper list       # ver los fondos disponibles
hypr-anime-wallpaper ~/foto.jpg # usar una imagen concreta
hypr-anime-wallpaper toggle     # pausar/reanudar el fondo animado
hypr-anime-wallpaper pause      # pausar el fondo animado
hypr-anime-wallpaper resume     # reanudar el fondo animado
hypr-anime-wallpaper status     # ver el fondo y si está pausado
```

También puedes copiar tus imágenes a `~/.config/hypr/wallpapers/` y usar
`SUPER + W` para recorrerlas. El fondo elegido se guarda en
`~/.config/hypr/wallpapers/current` y se mantiene entre reinicios.

### Fondos animados

Los **GIF** y vídeos (**MP4, WebM, MKV, MOV, M4V, AVI, OGV y FLV**) se pueden
mezclar con las imágenes fijas en `~/.config/hypr/wallpapers/`:

- `SUPER + Shift + W` y `hypr-anime-wallpaper pick` los muestran junto al resto.
- El menú rápido (`SUPER`) tiene una opción **Fondos animados** que ejecuta
  `hypr-anime-wallpaper animated`.
- `hypr-anime-wallpaper /ruta/video.mp4` también funciona directamente.

Los fondos animados se reproducen en bucle con **mpvpaper** (se detiene
`hyprpaper` mientras están activos) y se pausan automáticamente cuando una
ventana está a pantalla completa. Al elegir de nuevo una imagen fija, se detiene
`mpvpaper` y vuelve `hyprpaper`. Al iniciar sesión, `wallpaper.sh start`
arranca automáticamente el motor que corresponda al fondo guardado.

Para evitar sobrecalentamientos, la primera vez que eliges un fondo animado se
crea en caché una copia ligera (resolución de tu pantalla y 30 fps como máximo)
en `${XDG_CACHE_HOME:-~/.cache}/hypr-anime/optimized/`; los siguientes usos son
instantáneos. Si el archivo original cambia o cambias de resolución, se regenera
solo. Se puede ajustar con:

```bash
HYPR_ANIME_WALLPAPER_FPS=24 hypr-anime-wallpaper animated  # bajar a 24 fps
HYPR_ANIME_WALLPAPER_OPTIMIZE=0 hypr-anime-wallpaper start  # usar el original
```

También puedes pausar o reanudar el fondo animado cuando quieras:

- `SUPER + Shift + P` (atajo global).
- Clic en el icono `󰏤` / `󰐊` que aparece en waybar solo con fondos animados.
- Menú rápido (`SUPER`) → **Pausar/Reanudar fondo animado**.
- Terminal: `hypr-anime-wallpaper toggle` (o `pause` / `resume`).

La pausa manual congela el fotograma actual sin consumo de CPU y se mantiene
aunque entres o salgas de pantalla completa; se conserva hasta que la
reanudes. `hypr-anime-wallpaper status` indica si está reproduciendo o pausado.

La paleta y la pantalla de bloqueo se generan a partir de un fotograma del
fondo animado guardado en
`${XDG_CACHE_HOME:-~/.cache}/hypr-anime/wallpaper-preview.jpg`; `hyprlock`
siempre usa ese fotograma fijo mediante el enlace
`~/.config/hypr/wallpapers/.lock-current`.

Los archivos generados son:

- `~/.config/kitty/current-theme.conf`
- `~/.config/waybar/colors.css`
- `~/.config/wofi/colors.css`
- `~/.config/mako/theme.conf`
- `~/.config/cava/themes/hypr-anime` (visualizador de audio)
- `~/.config/hypr/theme.env` (bordes de Hyprland)
- `~/.config/zsh/p10k-colors.zsh` (colores de Powerlevel10k)
- Colores de `~/.config/hypr/hyprlock.conf` (líneas `# theme:...`)

Para ver el visualizador de audio con la paleta actual:

```bash
cava
```

`cava` usa sensibilidad fija (`autosens = 0`). Si se activa `autosens`, en
silencio va subiendo la ganancia hasta amplificar el ruido residual del monitor
y las barras se mueven solas aunque no haya sonido. Puedes ajustar la
sensibilidad con las flechas arriba/abajo mientras cava está abierto.

Los visualizadores de terminal también toman los colores del tema:

```bash
cmatrix   # lluvia de caracteres con el acento del tema
lavat     # lámpara de lava con el degradado acento -> acento2
```

Ambos leen `~/.config/hypr/theme.env` al arrancar, así que no hace falta
regenerar nada tras cambiar de fondo. `cmatrix` solo admite ocho colores con
nombre, por eso usa el más cercano al acento; `lavat` usa truecolor con el
degradado completo. Si pasas `-c` o `-k` a `lavat`, se respetan tus colores.

## Estructura

```
hypr-anime/
├── install.sh
├── uninstall.sh
├── configs/
│   ├── hypr/
│   │   ├── hyprland.lua      # config principal (Lua)
│   │   ├── hyprpaper.conf    # fondo fijo (los animados usan mpvpaper)
│   │   ├── hyprlock.conf     # pantalla de bloqueo
│   │   ├── hypridle.conf     # apagado automático
│   │   ├── scripts/          # fondos fijos/animados, paleta, menú y capturas
│   │   └── wallpapers/       # fondos (current = activo; .lock-current = bloqueo)
│   ├── waybar/               # barra superior y controles multimedia (media.sh)
│   ├── wofi/                 # lanzador
│   ├── kitty/                # terminal
│   ├── zsh/                  # .zshrc, .zshenv y prompt p10k
│   ├── fastfetch/            # resumen del sistema y logo
│   ├── dbus/                 # activación del llavero (Secret Service)
│   ├── mako/                 # notificaciones
│   ├── cava/                 # visualizador de audio y su tema generado
│   ├── gtk-3.0/              # ajustes GTK 3 en modo oscuro
│   ├── gtk-4.0/              # ajustes GTK 4 en modo oscuro
│   ├── kde/                  # kdeglobals oscuro para Qt/KDE
│   ├── xsettingsd/           # tema oscuro para apps XWayland
│   ├── dark/                 # flags de modo oscuro para Electron/Chromium
│   └── system/system-sleep/  # reinicia fprintd al volver de suspensión
└── .state/                   # generado por install.sh (no editar)
```

## Personalizar

- **Colores:** los genera automáticamente `hypr-anime-wallpaper` a partir del
  fondo. Los valores por defecto (sin fondo) están en
  `configs/hypr/hyprland.lua` y en los estilos de waybar/wofi/kitty/mako/cava.
- **Fondos:** añade imágenes, GIF o vídeos a `~/.config/hypr/wallpapers/` y pulsa
  `SUPER + W`, o usa `hypr-anime-wallpaper /ruta/foto.jpg`. También puedes
  guardarlos en `configs/hypr/wallpapers/` antes de instalar. Para elegir solo
  animados usa `SUPER` → **Fondos animados** o `hypr-anime-wallpaper animated`.
- **Teclado:** el layout está en `latam`; cámbialo en `hyprland.lua`
  (`input.kb_layout`).
- Después de editar los archivos instalados, recarga con `SUPER + Shift + R` o
  `hyprctl reload`.

## Desinstalar

```bash
cd ~/Documentos/hypr-anime
./uninstall.sh
```

Elimina las configuraciones, restaura las copias de seguridad y quita los
paquetes que instaló el script. En este equipo Hyprland ya estaba instalado, así
que el desinstalador no lo elimina; solo borra lo que añadió este rice.

```bash
./uninstall.sh -y                # sin confirmación
./uninstall.sh --keep-packages   # conserva los paquetes
./uninstall.sh --purge           # borra también esta carpeta
```

Las copias de seguridad quedan guardadas en `.state/backups/` hasta que
desinstalas; el desinstalador las restaura automáticamente.
