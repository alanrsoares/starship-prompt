# starship-prompt — layout/theme switcher + ribbon helpers
# https://github.com (local): ~/dev/starship-prompt
#
# Sourced from ~/.zshrc after `starship init zsh`.

# Resolve repo root from this file's location when sourced.
typeset -g STARSHIP_PROMPT_HOME="${${(%):-%x}:A:h:h}"
if [[ ! -d "$STARSHIP_PROMPT_HOME/presets" ]]; then
  STARSHIP_PROMPT_HOME="${HOME}/dev/starship-prompt"
fi
export STARSHIP_PROMPT_HOME

# Starship sets STARSHIP_CMD_STATUS in precmd but does not export it; ribbon
# custom modules need it in the environment when their `when`/`command` run.
prompt_starship_export_status() {
  export STARSHIP_CMD_STATUS STARSHIP_PIPE_STATUS
}
# Avoid duplicate hooks if this file is re-sourced
precmd_functions=(${precmd_functions:#prompt_starship_export_status})
precmd_functions+=(prompt_starship_export_status)

# Assemble ~/.config/starship.toml from layout + optional ribbon + shared palettes.
set-prompt() {
  local preset_dir="$STARSHIP_PROMPT_HOME/presets"
  local config_file="${STARSHIP_CONFIG:-$HOME/.config/starship.toml}"
  local layout="$1"
  local theme="$2"

  local current_theme="catppuccin_mocha"
  if [[ -f "$config_file" ]]; then
    local detected
    detected=$(sed -n 's/^palette = "\(.*\)"/\1/p' "$config_file" | head -n1)
    [[ -n "$detected" ]] && current_theme="$detected"
  fi

  if [[ -z "$layout" ]]; then
    if command -v fzf >/dev/null 2>&1; then
      layout=$(printf "slanted\t(Seamless Powerline Ribbon)\nframed\t(2-Line Framed with Connector Bar)\npills\t(Modern Rounded Capsules)\narrows\t(Classic Powerline Arrows)\nlean\t(Sub-millisecond Minimalist Text)" | \
        fzf --prompt="Select Prompt Layout ❯ " --delimiter='\t' --with-nth=1,2 | awk '{print $1}')
      [[ -z "$layout" ]] && return 0
    else
      layout="slanted"
    fi
  fi

  # Legacy alias
  if [[ "$layout" == "catppuccin" ]]; then
    layout="slanted"
    theme="catppuccin_mocha"
  fi

  local layout_file="$preset_dir/${layout}.toml"
  if [[ ! -f "$layout_file" ]]; then
    echo "Usage: set-prompt [layout] [theme]"
    echo "Layouts: slanted | framed | pills | arrows | lean"
    echo "Themes:  catppuccin_mocha | catppuccin_latte | catppuccin_frappe | catppuccin_macchiato | tokyonight | dracula | nord | gruvbox | p10k_rainbow"
    return 1
  fi

  local target_theme="${theme:-$current_theme}"

  {
    cat "$layout_file"
    printf '\n'
    case "$layout" in
      slanted|framed) cat "$preset_dir/_ribbon.toml"; printf '\n' ;;
    esac
    cat "$preset_dir/_palettes.toml"
  } > "$config_file"

  sed -i '' "s/^palette = .*/palette = \"${target_theme}\"/" "$config_file"
  echo "✨ Starship layout: \033[1;36m${layout}\033[0m | theme: \033[1;35m${target_theme}\033[0m"
}

set-theme() {
  local config_file="${STARSHIP_CONFIG:-$HOME/.config/starship.toml}"
  local theme="$1"

  if [[ ! -f "$config_file" ]]; then
    echo "Error: Starship config not found at $config_file"
    return 1
  fi

  if [[ -z "$theme" ]]; then
    if command -v fzf >/dev/null 2>&1; then
      theme=$(printf "catppuccin_mocha\t(Authentic Mocha Dark - Matches Ghostty)\ncatppuccin_latte\t(Catppuccin Light Theme)\ncatppuccin_frappe\t(Catppuccin Medium Dark)\ncatppuccin_macchiato\t(Catppuccin Macchiato Dark)\ntokyonight\t(Tokyo Night Dark)\ndracula\t(Dracula Classic Dark)\nnord\t(Nord Arctic Blue)\ngruvbox\t(Gruvbox Warm Retro Dark)\np10k_rainbow\t(Powerline10k Vivid Rainbow)" | \
        fzf --prompt="Select Color Theme ❯ " --delimiter='\t' --with-nth=1,2 | awk '{print $1}')
      [[ -z "$theme" ]] && return 0
    else
      theme="catppuccin_mocha"
    fi
  fi

  if [[ -n "$(sed -n "/^\[palettes\.${theme}\]/p" "$config_file")" ]]; then
    sed -i '' "s/^palette = .*/palette = \"${theme}\"/" "$config_file"
    echo "🎨 Starship color theme switched to: \033[1;35m${theme}\033[0m"
  else
    echo "Error: Theme '$theme' not found in available palettes."
    echo "Available themes:"
    sed -n 's/^\[palettes\.\(.*\)\]/  - \1/p' "$config_file"
  fi
}
alias set-palette="set-theme"
