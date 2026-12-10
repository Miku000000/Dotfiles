# hypr-anime · configuración de zsh
# install.sh la copia a ~/.zshrc (con copia de seguridad de la anterior).

# Powerlevel10k instant prompt. Debe quedar al principio de ~/.zshrc.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# Recarga Powerlevel10k cuando cambia la paleta generada del fondo.
_p10k_colors_file="${XDG_CONFIG_HOME:-$HOME/.config}/zsh/p10k-colors.zsh"
_p10k_colors_mtime=""
zmodload -F zsh/stat b:zstat 2>/dev/null || true
if [[ -r "$_p10k_colors_file" ]]; then
  zstat -A _p10k_colors_mtime +mtime -- "$_p10k_colors_file" 2>/dev/null || true
fi
_p10k_watch_colors() {
  [[ -r "$_p10k_colors_file" ]] || return 0
  local mtime
  zstat -A mtime +mtime -- "$_p10k_colors_file" 2>/dev/null || return 0
  [[ "$mtime" == "$_p10k_colors_mtime" ]] && return 0
  _p10k_colors_mtime="$mtime"
  (( $+functions[_hypr_p10k_apply_colors] )) && _hypr_p10k_apply_colors
}
autoload -Uz add-zsh-hook
add-zsh-hook precmd _p10k_watch_colors

# CachyOS trae su configuración base (prompt, plugins y alias).
# En Arch puro puede no existir; en ese caso simplemente se omite.
[[ -f /usr/share/cachyos-zsh-config/cachyos-config.zsh ]] && \
  source /usr/share/cachyos-zsh-config/cachyos-config.zsh

# Powerlevel10k: CachyOS ya lo carga, pero en Arch puro lo cargamos aquí.
if ! (( $+functions[prompt_powerlevel9k_setup] )) \
    && [[ -f /usr/share/zsh-theme-powerlevel10k/powerlevel10k.zsh-theme ]]; then
  source /usr/share/zsh-theme-powerlevel10k/powerlevel10k.zsh-theme
fi

# Para personalizar el prompt: `p10k configure` o edita ~/.p10k.zsh.
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh

# Homebrew (si está instalado en la ruta estándar de Linuxbrew).
if [[ -x /home/linuxbrew/.linuxbrew/bin/brew ]]; then
  eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
fi

export PATH="$HOME/.kilo/bin:$PATH"
export PATH="$HOME/.config/composer/vendor/bin:$PATH"

export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"  # This loads nvm
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion

# Utilidades locales (pipx, uv, etc.).
[[ -f "$HOME/.local/bin/env" ]] && . "$HOME/.local/bin/env"

# Muestra fastfetch al abrir una terminal interactiva.
if [[ -o interactive ]] && [[ -t 1 ]] && command -v fastfetch >/dev/null 2>&1; then
  fastfetch
fi
