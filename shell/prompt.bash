#!/usr/bin/env bash
# starship-prompt — layout/theme switcher, assemble helper, configure wizard for Bash
# Sourced from ~/.bashrc after `starship init bash`.

if [ -z "${STARSHIP_PROMPT_HOME:-}" ]; then
  STARSHIP_PROMPT_HOME="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
  export STARSHIP_PROMPT_HOME
fi

[[ ":$PATH:" != *":$STARSHIP_PROMPT_HOME/bin:"* ]] && export PATH="$STARSHIP_PROMPT_HOME/bin:$PATH"

prompt_starship_precmd() {
  local last_status=$?
  export STARSHIP_CMD_STATUS=$last_status
  export STARSHIP_PROMPT_PIPE_STATUS="${PIPESTATUS[*]}"
  if [ -x "$STARSHIP_PROMPT_HOME/bin/ribbon" ]; then
    eval "$("$STARSHIP_PROMPT_HOME/bin/ribbon" env 2>/dev/null)"
  fi
  return $last_status
}
starship_precmd_user_func="prompt_starship_precmd"

_prompt_config_path() {
  printf '%s' "${STARSHIP_CONFIG:-$HOME/.config/starship.toml}"
}

_prompt_presets() {
  printf '%s' "$STARSHIP_PROMPT_HOME/presets"
}

# $1 = file, $2 = theme. awk + mv, not `sed -i`: BSD sed (macOS) needs a suffix arg.
_prompt_set_palette() {
  local tmp="$1.palette.$$"
  awk -v t="$2" '!done && /^palette = / { print "palette = \"" t "\""; done = 1; next } { print }' "$1" > "$tmp" \
    && mv "$tmp" "$1"
}

_prompt_layout_catalog() {
  printf '%s\n' \
    'slanted	Seamless Powerline Ribbon' \
    'framed	2-Line Framed with Connector Bar' \
    'pills	Modern Rounded Capsules' \
    'arrows	Classic Powerline Arrows' \
    'lean	Sub-millisecond Minimalist Text'
}

_prompt_theme_catalog() {
  printf '%s\n' \
    'catppuccin_mocha	Authentic Mocha Dark — matches Ghostty' \
    'catppuccin_latte	Catppuccin Light' \
    'catppuccin_frappe	Catppuccin Medium Dark' \
    'catppuccin_macchiato	Catppuccin Macchiato Dark' \
    'tokyonight	Tokyo Night Dark' \
    'dracula	Dracula Classic Dark' \
    'nord	Nord Arctic Blue' \
    'gruvbox	Gruvbox Warm Retro Dark' \
    'p10k_rainbow	Powerline10k Vivid Rainbow'
}

prompt_assemble() {
  local layout="$1" theme="$2" outfile="$3"
  shift 3
  local preset_dir layout_file
  preset_dir="$(_prompt_presets)"
  layout_file="$preset_dir/${layout}.toml"

  case "$layout" in
    "" | _* | */*) layout_file="" ;;
  esac
  if [ -z "$layout_file" ] || [ ! -f "$layout_file" ]; then
    echo "Unknown layout: ${layout:-<empty>}" >&2
    return 1
  fi
  if [ -z "$theme" ]; then
    echo "Theme is required" >&2
    return 1
  fi
  if ! grep -Fxq "[palettes.$theme]" "$preset_dir/_palettes.toml"; then
    echo "Unknown theme: $theme" >&2
    return 1
  fi

  local parts=("$preset_dir/_shared.toml" "$layout_file")
  if [ "$layout" = "slanted" ] || [ "$layout" = "framed" ]; then
    parts+=("$preset_dir/_modules.toml" "$preset_dir/_ribbon.toml")
  fi
  parts+=("$preset_dir/_profiles.toml" "$preset_dir/_palettes.toml")

  local tmp="${outfile}.tmp.$$"
  local first=1
  for f in "${parts[@]}"; do
    [ -f "$f" ] || continue
    [ "$first" -eq 1 ] || printf '\n' >> "$tmp"
    cat "$f" >> "$tmp"
    first=0
  done

  if [ "$layout" = "slanted" ] || [ "$layout" = "framed" ]; then
    local rail gen_toml
    if ! rail=$("$STARSHIP_PROMPT_HOME/bin/ribbon" gen_rail) \
      || ! gen_toml=$("$STARSHIP_PROMPT_HOME/bin/ribbon" gen_toml); then
      echo "ribbon generator failed" >&2
      rm -f "$tmp"
      return 1
    fi
    # Pure-bash substitution: the rail is multi-line and ends each line with a
    # literal `\`. sed/awk would eat those backslashes (and break the ribbon).
    local assembled
    assembled=$(cat "$tmp")
    assembled="${assembled//__RIGHT_RIBBON__/"$rail"}"
    printf '%s\n\n%s\n' "$assembled" "$gen_toml" > "$tmp"
  fi

  _prompt_set_palette "$tmp" "$theme"

  for mod in "$@"; do
    if [ -n "$mod" ]; then
      awk -v m="$mod" '
        $0 ~ "^\\[" m "\\]$" { print; print "disabled = true"; in_sec = 1; next }
        /^\[/ { in_sec = 0; print; next }
        in_sec && /^disabled[ \t]*=/ { next }
        { print }
      ' "$tmp" > "$tmp.d" && mv "$tmp.d" "$tmp"
    fi
  done

  "$STARSHIP_PROMPT_HOME/bin/set-icon" --apply "$tmp"

  mkdir -p "$(dirname "$outfile")"
  mv "$tmp" "$outfile"
}

set-prompt() {
  local config="$(_prompt_config_path)"
  local layout="${1:-}" theme="${2:-}"

  if [ -z "$layout" ]; then
    if command -v fzf >/dev/null 2>&1; then
      layout=$(_prompt_layout_catalog | fzf --prompt="Select Layout > " --delimiter=$'\t' --with-nth=1,2 | awk -F'\t' '{print $1}')
      [ -n "$layout" ] || { echo "Cancelled."; return 0; }
    else
      layout="slanted"
    fi
  fi

  if [ -z "$theme" ]; then
    if [ -f "$config" ]; then
      theme=$(awk -F'"' '/^palette = / {print $2}' "$config")
    fi
    [ -n "$theme" ] || theme="catppuccin_mocha"
  fi

  [ -f "$config" ] && cp "$config" "$config.bak"
  prompt_assemble "$layout" "$theme" "$config" || return 1
  printf '✨ Starship layout: %s | %s\n' "$layout" "$theme"
}

set-theme() {
  local config="$(_prompt_config_path)"
  local theme="${1:-}"

  if [ -z "$theme" ]; then
    if command -v fzf >/dev/null 2>&1; then
      theme=$(_prompt_theme_catalog | fzf --prompt="Select Theme > " --delimiter=$'\t' --with-nth=1,2 | awk -F'\t' '{print $1}')
      [ -n "$theme" ] || { echo "Cancelled."; return 0; }
    else
      theme="catppuccin_mocha"
    fi
  fi

  if [ ! -f "$config" ]; then
    echo "Starship config not found at $config. Run set-prompt first." >&2
    return 1
  fi
  if ! grep -Fxq "[palettes.$theme]" "$config"; then
    echo "Unknown theme: $theme" >&2
    return 1
  fi
  cp "$config" "$config.bak"
  _prompt_set_palette "$config" "$theme" || return 1
  printf '🎨 Starship color theme switched to: %s\n' "$theme"
}
alias set-palette="set-theme"
