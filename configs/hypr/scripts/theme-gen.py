#!/usr/bin/env python3
# hypr-anime · genera la paleta del rice a partir del fondo de pantalla.
#
# Uso interno (lo llama wallpaper.sh):
#     ./theme-gen.py /ruta/al/fondo.jpg
#
# Escribe los archivos de tema de kitty, waybar, wofi, mako y Hyprland,
# y reescribe las líneas marcadas con "# theme:clave" de hyprlock.conf.
# Imprime en stdout las variables que necesita wallpaper.sh.

from __future__ import annotations

import os
import re
import subprocess
import sys
from pathlib import Path
from typing import Iterable

HOME = Path(os.environ.get("HOME", str(Path.home())))
CONFIG = HOME / ".config"


# ---------------------------------------------------------------------------
# Utilidades de color
# ---------------------------------------------------------------------------

def clamp(value: float, low: float, high: float) -> float:
    return max(low, min(high, value))


def rgb_to_hsl(r: int, g: int, b: int) -> tuple[float, float, float]:
    r_f, g_f, b_f = r / 255.0, g / 255.0, b / 255.0
    high = max(r_f, g_f, b_f)
    low = min(r_f, g_f, b_f)
    delta = high - low

    lightness = (high + low) / 2.0
    if delta == 0:
        return 0.0, 0.0, lightness

    saturation = delta / (1.0 - abs(2.0 * lightness - 1.0))
    if high == r_f:
        hue = ((g_f - b_f) / delta) % 6.0
    elif high == g_f:
        hue = (b_f - r_f) / delta + 2.0
    else:
        hue = (r_f - g_f) / delta + 4.0
    return hue * 60.0, saturation, lightness


def hsl_to_rgb(hue: float, saturation: float, lightness: float) -> tuple[int, int, int]:
    hue = hue % 360.0
    saturation = clamp(saturation, 0.0, 1.0)
    lightness = clamp(lightness, 0.0, 1.0)

    chroma = (1.0 - abs(2.0 * lightness - 1.0)) * saturation
    x = chroma * (1.0 - abs((hue / 60.0) % 2.0 - 1.0))
    m = lightness - chroma / 2.0

    if hue < 60:
        r_f, g_f, b_f = chroma, x, 0.0
    elif hue < 120:
        r_f, g_f, b_f = x, chroma, 0.0
    elif hue < 180:
        r_f, g_f, b_f = 0.0, chroma, x
    elif hue < 240:
        r_f, g_f, b_f = 0.0, x, chroma
    elif hue < 300:
        r_f, g_f, b_f = x, 0.0, chroma
    else:
        r_f, g_f, b_f = chroma, 0.0, x

    return (
        round((r_f + m) * 255),
        round((g_f + m) * 255),
        round((b_f + m) * 255),
    )


def hex_color(rgb: Iterable[int]) -> str:
    r, g, b = rgb
    return f"#{r:02x}{g:02x}{b:02x}"


def hex_bare(rgb: Iterable[int]) -> str:
    r, g, b = rgb
    return f"{r:02x}{g:02x}{b:02x}"


def hex_alpha(rgb: Iterable[int], alpha: int) -> str:
    r, g, b = rgb
    return f"#{r:02x}{g:02x}{b:02x}{alpha:02x}"


def rgba(rgb: Iterable[int], alpha: float) -> str:
    r, g, b = rgb
    return f"rgba({r}, {g}, {b}, {alpha:.2f})"


def hue_distance(a: float, b: float) -> float:
    distance = abs(a - b) % 360.0
    return min(distance, 360.0 - distance)


# ---------------------------------------------------------------------------
# Extraer colores del fondo con ImageMagick
# ---------------------------------------------------------------------------

HISTOGRAM_RE = re.compile(
    r"^\s*(\d+):\s*\((\d+),(\d+),(\d+)(?:,\d+)?\)"
)

# Paleta de emergencia si ImageMagick no está disponible o no puede leer
# la imagen: mantiene el look por defecto del rice.
DEFAULT_COLORS: list[tuple[int, int, int, int]] = [
    (5200, 11, 11, 18),
    (2600, 255, 158, 196),
    (1900, 203, 166, 247),
    (1500, 137, 220, 235),
    (900, 137, 180, 250),
    (700, 255, 209, 102),
    (650, 139, 213, 160),
    (500, 245, 233, 245),
]


def extract_colors(path: Path) -> list[tuple[int, int, int, int]]:
    command = [
        "magick", str(path),
        "-resize", "180x180^",
        "-gravity", "center",
        "-extent", "180x180",
        "-colors", "24",
        "-depth", "8",
        "-format", "%c",
        "histogram:info:-",
    ]
    try:
        result = subprocess.run(
            command, check=True, capture_output=True, text=True
        )
    except FileNotFoundError:
        print(
            "✿ ImageMagick no está instalado; uso la paleta por defecto.",
            file=sys.stderr,
        )
        return DEFAULT_COLORS
    except subprocess.CalledProcessError as error:
        print(
            "✿ No se pudo leer el fondo; uso la paleta por defecto."
            f" ({error.stderr.strip()})",
            file=sys.stderr,
        )
        return DEFAULT_COLORS

    colors: list[tuple[int, int, int, int]] = []
    for line in result.stdout.splitlines():
        match = HISTOGRAM_RE.match(line)
        if match:
            count, r, g, b = (int(value) for value in match.groups())
            if count > 0:
                colors.append((count, r, g, b))

    if not colors:
        print(
            "✿ ImageMagick no devolvió colores; uso la paleta por defecto.",
            file=sys.stderr,
        )
        return DEFAULT_COLORS
    return colors


def make_accent(hue: float, saturation: float, lightness: float) -> tuple[int, int, int]:
    return hsl_to_rgb(
        hue,
        clamp(saturation, 0.55, 0.92),
        clamp(lightness, 0.62, 0.78),
    )


def make_ansi(hue: float, saturation: float, lightness: float) -> tuple[int, int, int]:
    return hsl_to_rgb(
        hue,
        clamp(saturation, 0.50, 0.85),
        lightness,
    )


def choose_accents(
    colors: list[tuple[int, int, int, int]], total: int, bg_hue: float
) -> tuple[tuple[int, int, int], tuple[int, int, int], tuple[int, int, int]]:
    candidates: list[tuple[float, float, float, float]] = []
    for count, r, g, b in colors:
        hue, saturation, lightness = rgb_to_hsl(r, g, b)
        if saturation < 0.22 or lightness < 0.20 or lightness > 0.86:
            continue
        score = (
            (count / total)
            * (0.35 + saturation)
            * (1.0 - abs(lightness - 0.62))
        )
        candidates.append((score, hue, saturation, lightness))

    candidates.sort(reverse=True)

    def take(minimum_distance: float, taken: list[tuple[float, float, float, float]]):
        for candidate in candidates:
            _, hue, saturation, lightness = candidate
            if all(
                hue_distance(hue, other[1]) >= minimum_distance
                for other in taken
            ):
                return candidate
        return None

    taken: list[tuple[float, float, float, float]] = []

    first = take(0.0, taken)
    if first is None:
        accent1 = make_accent(bg_hue + 330.0, 0.70, 0.72)
    else:
        taken.append(first)
        accent1 = make_accent(first[1], max(first[2], 0.45), first[3])

    second = take(40.0, taken)
    if second is None:
        accent2 = make_accent(
            rgb_to_hsl(*accent1)[0] + 55.0, 0.62, 0.72
        )
    else:
        taken.append(second)
        accent2 = make_accent(second[1], max(second[2], 0.45), second[3])

    third = take(40.0, taken)
    if third is None:
        accent3 = make_accent(
            rgb_to_hsl(*accent1)[0] - 65.0, 0.60, 0.72
        )
    else:
        accent3 = make_accent(third[1], max(third[2], 0.45), third[3])

    return accent1, accent2, accent3


def ansi_for_hue(
    colors: list[tuple[int, int, int, int]],
    total: int,
    target_hue: float,
) -> tuple[int, int, int]:
    best_hue = target_hue
    best_saturation = 0.62
    best_distance = 999.0

    for count, r, g, b in colors:
        hue, saturation, lightness = rgb_to_hsl(r, g, b)
        if saturation < 0.18 or lightness < 0.28 or lightness > 0.86:
            continue
        distance = hue_distance(hue, target_hue)
        if distance < best_distance and count / total > 0.002:
            best_distance = distance
            best_hue = hue
            best_saturation = saturation

    if best_distance > 55.0:
        best_hue = target_hue

    return make_ansi(best_hue, max(best_saturation, 0.55), 0.70)


# ---------------------------------------------------------------------------
# Escribir los archivos de tema
# ---------------------------------------------------------------------------

def write_file(path: Path, content: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")


def build_palette(colors: list[tuple[int, int, int, int]]) -> dict[str, object]:
    total = sum(count for count, *_ in colors)
    dominant_count, dr, dg, db = max(colors, key=lambda item: item[0])
    del dominant_count

    bg_hue, bg_saturation, _ = rgb_to_hsl(dr, dg, db)

    background = hsl_to_rgb(bg_hue, clamp(bg_saturation, 0.18, 0.38), 0.065)
    surface = hsl_to_rgb(bg_hue, clamp(bg_saturation, 0.16, 0.34), 0.115)
    surface_alt = hsl_to_rgb(bg_hue, clamp(bg_saturation, 0.14, 0.30), 0.170)
    inactive = hsl_to_rgb(bg_hue, clamp(bg_saturation, 0.14, 0.26), 0.250)
    foreground = hsl_to_rgb(bg_hue, 0.10, 0.93)
    foreground_dim = hsl_to_rgb(bg_hue, 0.10, 0.66)
    foreground_muted = hsl_to_rgb(bg_hue, 0.08, 0.80)

    accent1, accent2, accent3 = choose_accents(colors, total, bg_hue)

    warn = hsl_to_rgb(45.0, 0.82, 0.70)
    error = hsl_to_rgb(352.0, 0.72, 0.68)
    success = hsl_to_rgb(140.0, 0.55, 0.68)

    ansi = {
        "red": ansi_for_hue(colors, total, 352.0),
        "green": ansi_for_hue(colors, total, 135.0),
        "yellow": ansi_for_hue(colors, total, 45.0),
        "blue": ansi_for_hue(colors, total, 215.0),
        "magenta": ansi_for_hue(colors, total, 298.0),
        "cyan": ansi_for_hue(colors, total, 182.0),
    }
    ansi_bright = {
        key: hsl_to_rgb(
            rgb_to_hsl(*value)[0],
            rgb_to_hsl(*value)[1],
            min(0.82, rgb_to_hsl(*value)[2] + 0.10),
        )
        for key, value in ansi.items()
    }

    return {
        "background": background,
        "surface": surface,
        "surface_alt": surface_alt,
        "inactive": inactive,
        "foreground": foreground,
        "foreground_dim": foreground_dim,
        "foreground_muted": foreground_muted,
        "accent": accent1,
        "accent2": accent2,
        "accent3": accent3,
        "warn": warn,
        "error": error,
        "success": success,
        "ansi": ansi,
        "ansi_bright": ansi_bright,
    }


def write_kitty(palette: dict[str, object], image: Path) -> None:
    ansi = palette["ansi"]
    bright = palette["ansi_bright"]
    lines = [
        f"# hypr-anime · tema generado desde {image.name}",
        "# Se regenera al cambiar de fondo (SUPER + W).",
        "",
        f"foreground            {hex_color(palette['foreground'])}",
        f"background            {hex_color(palette['background'])}",
        f"selection_foreground  {hex_color(palette['background'])}",
        f"selection_background  {hex_color(palette['accent'])}",
        f"cursor                {hex_color(palette['accent'])}",
        f"cursor_text_color     {hex_color(palette['background'])}",
        f"url_color             {hex_color(palette['accent3'])}",
        "",
        f"color0  {hex_color(palette['surface'])}",
        f"color8  {hex_color(palette['inactive'])}",
        f"color1  {hex_color(ansi['red'])}",
        f"color9  {hex_color(bright['red'])}",
        f"color2  {hex_color(ansi['green'])}",
        f"color10 {hex_color(bright['green'])}",
        f"color3  {hex_color(ansi['yellow'])}",
        f"color11 {hex_color(bright['yellow'])}",
        f"color4  {hex_color(ansi['blue'])}",
        f"color12 {hex_color(bright['blue'])}",
        f"color5  {hex_color(ansi['magenta'])}",
        f"color13 {hex_color(bright['magenta'])}",
        f"color6  {hex_color(ansi['cyan'])}",
        f"color14 {hex_color(bright['cyan'])}",
        f"color7  {hex_color(palette['foreground_muted'])}",
        f"color15 {hex_color(palette['foreground'])}",
        "",
    ]
    write_file(CONFIG / "kitty" / "current-theme.conf", "\n".join(lines))


def write_waybar(palette: dict[str, object], image: Path) -> None:
    accent = palette["accent"]
    accent2 = palette["accent2"]
    background = palette["background"]
    surface = palette["surface"]
    lines = [
        f"/* hypr-anime · colores generados desde {image.name} */",
        "",
        f"@define-color bg {hex_color(background)};",
        f"@define-color bar_bg {rgba(background, 0.78)};",
        f"@define-color bar_border {rgba(accent, 0.22)};",
        f"@define-color surface {hex_color(surface)};",
        f"@define-color surface_alpha {rgba(surface, 0.92)};",
        f"@define-color fg {hex_color(palette['foreground'])};",
        f"@define-color fg_dim {hex_color(palette['foreground_dim'])};",
        f"@define-color fg_muted {hex_color(palette['foreground_muted'])};",
        f"@define-color accent {hex_color(accent)};",
        f"@define-color accent_soft {rgba(accent, 0.16)};",
        f"@define-color accent_border {rgba(accent, 0.42)};",
        f"@define-color accent2 {hex_color(accent2)};",
        f"@define-color accent2_soft {rgba(accent2, 0.16)};",
        f"@define-color accent2_border {rgba(accent2, 0.35)};",
        f"@define-color warn {hex_color(palette['warn'])};",
        f"@define-color error {hex_color(palette['error'])};",
        f"@define-color tooltip_bg {rgba(background, 0.96)};",
        "",
    ]
    write_file(CONFIG / "waybar" / "colors.css", "\n".join(lines))


def mix_hsl(
    start: tuple[int, int, int], end: tuple[int, int, int], amount: float
) -> tuple[int, int, int]:
    start_hue, start_saturation, start_lightness = rgb_to_hsl(*start)
    end_hue, end_saturation, end_lightness = rgb_to_hsl(*end)
    hue_delta = ((end_hue - start_hue + 180.0) % 360.0) - 180.0
    return hsl_to_rgb(
        start_hue + hue_delta * amount,
        start_saturation + (end_saturation - start_saturation) * amount,
        start_lightness + (end_lightness - start_lightness) * amount,
    )


def write_cava(palette: dict[str, object], image: Path) -> None:
    stops = [palette["accent"], palette["accent2"], palette["accent3"]]
    gradient: list[tuple[int, int, int]] = []
    for index in range(8):
        position = index / 7.0 * (len(stops) - 1)
        segment = min(int(position), len(stops) - 2)
        gradient.append(
            mix_hsl(stops[segment], stops[segment + 1], position - segment)
        )

    lines = [
        f"# hypr-anime · colores generados desde {image.name}",
        "# Se regenera al cambiar de fondo (SUPER + W).",
        "",
        "[color]",
        f"background = '{hex_color(palette['background'])}'",
        f"foreground = '{hex_color(palette['foreground'])}'",
        "",
        "gradient = 1",
    ]
    for index, color in enumerate(gradient, start=1):
        lines.append(f"gradient_color_{index} = '{hex_color(color)}'")
    lines.append("")

    write_file(CONFIG / "cava" / "themes" / "hypr-anime", "\n".join(lines))


def write_wofi(palette: dict[str, object], image: Path) -> None:
    accent = palette["accent"]
    accent2 = palette["accent2"]
    background = palette["background"]
    surface = palette["surface"]
    lines = [
        f"/* hypr-anime · colores generados desde {image.name} */",
        "",
        f"@define-color bg {rgba(background, 0.88)};",
        f"@define-color surface {rgba(surface, 0.92)};",
        f"@define-color fg {hex_color(palette['foreground'])};",
        f"@define-color fg_dim {hex_color(palette['foreground_dim'])};",
        f"@define-color accent {hex_color(accent)};",
        f"@define-color accent_soft {rgba(accent, 0.18)};",
        f"@define-color accent_border {rgba(accent, 0.42)};",
        f"@define-color accent2 {hex_color(accent2)};",
        f"@define-color accent2_border {rgba(accent2, 0.35)};",
        "",
    ]
    write_file(CONFIG / "wofi" / "colors.css", "\n".join(lines))


def write_mako(palette: dict[str, object], image: Path) -> None:
    lines = [
        f"# hypr-anime · colores generados desde {image.name}",
        "",
        f"background-color={hex_alpha(palette['background'], 0xEE)}",
        f"text-color={hex_color(palette['foreground'])}",
        f"border-color={hex_color(palette['accent'])}",
        f"progress-color=over {hex_alpha(palette['accent2'], 0x55)}",
        "",
    ]
    write_file(CONFIG / "mako" / "theme.conf", "\n".join(lines))


def write_hypr_theme(palette: dict[str, object], image: Path) -> None:
    keys = {
        "bg": palette["background"],
        "surface": palette["surface"],
        "fg": palette["foreground"],
        "fg_dim": palette["foreground_dim"],
        "accent": palette["accent"],
        "accent2": palette["accent2"],
        "accent3": palette["accent3"],
        "inactive": palette["inactive"],
        "warn": palette["warn"],
        "error": palette["error"],
    }
    lines = [
        f"# hypr-anime · tema generado desde {image.name}",
        "# Lo lee hyprland.lua al iniciar y wallpaper.sh en caliente.",
    ]
    for key, value in keys.items():
        lines.append(f"{key}={hex_bare(value)}")
    lines.append("")
    write_file(CONFIG / "hypr" / "theme.env", "\n".join(lines))


def write_p10k(palette: dict[str, object], image: Path) -> None:
    def color(key: str) -> str:
        return hex_color(palette[key])

    bg = color("background")
    surface = color("surface")
    inactive = color("inactive")
    fg = color("foreground")
    fg_dim = color("foreground_dim")
    accent = color("accent")
    accent2 = color("accent2")
    accent3 = color("accent3")
    warn = color("warn")
    error = color("error")
    success = color("success")

    lines = [
        f"# hypr-anime · colores de Powerlevel10k generados desde {image.name}",
        "# No editar a mano: se regenera al cambiar de fondo.",
        "",
        f"typeset -g P10K_BG='{bg}'",
        f"typeset -g P10K_SURFACE='{surface}'",
        f"typeset -g P10K_INACTIVE='{inactive}'",
        f"typeset -g P10K_FG='{fg}'",
        f"typeset -g P10K_FG_DIM='{fg_dim}'",
        f"typeset -g P10K_ACCENT='{accent}'",
        f"typeset -g P10K_ACCENT2='{accent2}'",
        f"typeset -g P10K_ACCENT3='{accent3}'",
        f"typeset -g P10K_WARN='{warn}'",
        f"typeset -g P10K_ERROR='{error}'",
        f"typeset -g P10K_SUCCESS='{success}'",
        "",
        "# Traducción de los índices ANSI que usa el prompt a la paleta del fondo.",
        "typeset -gA P10K_MAP=(",
        '  "0" "$P10K_BG"',
        '  "1" "$P10K_ERROR"',
        '  "2" "$P10K_SUCCESS"',
        '  "3" "$P10K_WARN"',
        '  "4" "$P10K_ACCENT"',
        '  "5" "$P10K_ACCENT3"',
        '  "6" "$P10K_ACCENT2"',
        '  "7" "$P10K_FG"',
        '  "8" "$P10K_INACTIVE"',
        '  "67" "$P10K_SUCCESS"',
        '  "76" "$P10K_SUCCESS"',
        '  "196" "$P10K_ERROR"',
        '  "208" "$P10K_ACCENT2"',
        '  "232" "$P10K_BG"',
        '  "240" "$P10K_INACTIVE"',
        '  "244" "$P10K_INACTIVE"',
        '  "250" "$P10K_FG_DIM"',
        '  "254" "$P10K_FG"',
        '  "255" "$P10K_FG"',
        ")",
        "",
        "# Marco y separadores del prompt.",
        'typeset -g POWERLEVEL9K_MULTILINE_FIRST_PROMPT_PREFIX="%F{${P10K_INACTIVE}}╭─"',
        'typeset -g POWERLEVEL9K_MULTILINE_NEWLINE_PROMPT_PREFIX="%F{${P10K_INACTIVE}}├─"',
        'typeset -g POWERLEVEL9K_MULTILINE_LAST_PROMPT_PREFIX="%F{${P10K_INACTIVE}}╰─"',
        'typeset -g POWERLEVEL9K_MULTILINE_FIRST_PROMPT_SUFFIX="%F{${P10K_INACTIVE}}─╮"',
        'typeset -g POWERLEVEL9K_MULTILINE_NEWLINE_PROMPT_SUFFIX="%F{${P10K_INACTIVE}}─┤"',
        'typeset -g POWERLEVEL9K_MULTILINE_LAST_PROMPT_SUFFIX="%F{${P10K_INACTIVE}}─╯"',
        'typeset -g POWERLEVEL9K_MULTILINE_FIRST_PROMPT_GAP_FOREGROUND="$P10K_INACTIVE"',
        "",
        "# Prompt izquierdo.",
        'typeset -g POWERLEVEL9K_OS_ICON_BACKGROUND="$P10K_ACCENT2"',
        'typeset -g POWERLEVEL9K_OS_ICON_FOREGROUND="$P10K_BG"',
        'typeset -g POWERLEVEL9K_DIR_BACKGROUND="$P10K_ACCENT"',
        'typeset -g POWERLEVEL9K_DIR_FOREGROUND="$P10K_BG"',
        'typeset -g POWERLEVEL9K_DIR_SHORTENED_FOREGROUND="$P10K_BG"',
        'typeset -g POWERLEVEL9K_DIR_ANCHOR_FOREGROUND="$P10K_BG"',
        'typeset -g POWERLEVEL9K_VCS_CLEAN_BACKGROUND="$P10K_SUCCESS"',
        'typeset -g POWERLEVEL9K_VCS_MODIFIED_BACKGROUND="$P10K_WARN"',
        'typeset -g POWERLEVEL9K_VCS_UNTRACKED_BACKGROUND="$P10K_ACCENT3"',
        'typeset -g POWERLEVEL9K_VCS_CONFLICTED_BACKGROUND="$P10K_ERROR"',
        'typeset -g POWERLEVEL9K_VCS_LOADING_BACKGROUND="$P10K_INACTIVE"',
        "",
        "# Estado y contexto.",
        'typeset -g POWERLEVEL9K_STATUS_OK_BACKGROUND="$P10K_BG"',
        'typeset -g POWERLEVEL9K_STATUS_OK_FOREGROUND="$P10K_SUCCESS"',
        'typeset -g POWERLEVEL9K_STATUS_ERROR_BACKGROUND="$P10K_ERROR"',
        'typeset -g POWERLEVEL9K_STATUS_ERROR_FOREGROUND="$P10K_BG"',
        'typeset -g POWERLEVEL9K_STATUS_ERROR_SIGNAL_BACKGROUND="$P10K_ERROR"',
        'typeset -g POWERLEVEL9K_STATUS_ERROR_SIGNAL_FOREGROUND="$P10K_BG"',
        'typeset -g POWERLEVEL9K_STATUS_ERROR_PIPE_BACKGROUND="$P10K_ERROR"',
        'typeset -g POWERLEVEL9K_STATUS_ERROR_PIPE_FOREGROUND="$P10K_BG"',
        'typeset -g POWERLEVEL9K_CONTEXT_BACKGROUND="$P10K_SURFACE"',
        'typeset -g POWERLEVEL9K_CONTEXT_FOREGROUND="$P10K_ACCENT2"',
        'typeset -g POWERLEVEL9K_CONTEXT_ROOT_BACKGROUND="$P10K_ERROR"',
        'typeset -g POWERLEVEL9K_CONTEXT_ROOT_FOREGROUND="$P10K_BG"',
        'typeset -g POWERLEVEL9K_CONTEXT_REMOTE_BACKGROUND="$P10K_ACCENT3"',
        'typeset -g POWERLEVEL9K_CONTEXT_REMOTE_FOREGROUND="$P10K_BG"',
        'typeset -g POWERLEVEL9K_CONTEXT_REMOTE_SUDO_BACKGROUND="$P10K_ACCENT3"',
        'typeset -g POWERLEVEL9K_CONTEXT_REMOTE_SUDO_FOREGROUND="$P10K_BG"',
        "",
    ]
    write_file(CONFIG / "zsh" / "p10k-colors.zsh", "\n".join(lines))


def rewrite_hyprlock(palette: dict[str, object]) -> None:
    path = CONFIG / "hypr" / "hyprlock.conf"
    if not path.exists():
        return

    values = {
        "bg": (palette["background"], "0.65"),
        "surface": (palette["surface"], "0.85"),
        "fg": (palette["foreground"], "1.0"),
        "fg_dim": (palette["foreground_dim"], "1.0"),
        "accent": (palette["accent"], "1.0"),
        "accent2": (palette["accent2"], "1.0"),
    }
    pattern = re.compile(r"^(\s*[\w_]+\s*=\s*).*?(\s*#\s*theme:(\w+)\s*)$")

    output: list[str] = []
    for line in path.read_text(encoding="utf-8").splitlines():
        match = pattern.match(line)
        if not match:
            output.append(line)
            continue
        key = match.group(3)
        if key not in values:
            output.append(line)
            continue
        rgb, alpha = values[key]
        output.append(f"{match.group(1)}rgba({rgb[0]},{rgb[1]},{rgb[2]},{alpha}){match.group(2)}")

    path.write_text("\n".join(output) + "\n", encoding="utf-8")


# ---------------------------------------------------------------------------
# main
# ---------------------------------------------------------------------------

def main() -> None:
    if len(sys.argv) != 2:
        sys.exit("Uso: theme-gen.py /ruta/al/fondo.jpg")

    image = Path(sys.argv[1]).expanduser().resolve()
    if not image.is_file():
        sys.exit(f"✿ No existe el fondo: {image}")

    colors = extract_colors(image)
    palette = build_palette(colors)

    write_kitty(palette, image)
    write_waybar(palette, image)
    write_wofi(palette, image)
    write_cava(palette, image)
    write_mako(palette, image)
    write_hypr_theme(palette, image)
    write_p10k(palette, image)
    rewrite_hyprlock(palette)

    print(f"ACCENT={hex_bare(palette['accent'])}")
    print(f"ACCENT2={hex_bare(palette['accent2'])}")
    print(f"ACCENT3={hex_bare(palette['accent3'])}")
    print(f"BG={hex_bare(palette['background'])}")
    print(f"FG={hex_bare(palette['foreground'])}")
    print(f"INACTIVE={hex_bare(palette['inactive'])}")


if __name__ == "__main__":
    main()
