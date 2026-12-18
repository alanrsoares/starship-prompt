# starship-prompt — layout/theme switcher, assemble helper, configure wizard
# Sourced from ~/.zshrc after `starship init zsh`.

typeset -g STARSHIP_PROMPT_HOME="${${(%):-%x}:A:h:h}"
[[ -d "$STARSHIP_PROMPT_HOME/presets" ]] || print -u2 "starship-prompt: no presets/ under $STARSHIP_PROMPT_HOME"
export STARSHIP_PROMPT_HOME
# Presets call bare `ribbon` (shared with bash/PowerShell).
[[ ":$PATH:" != *":$STARSHIP_PROMPT_HOME/bin:"* ]] && export PATH="$STARSHIP_PROMPT_HOME/bin:$PATH"

# Starship sets STARSHIP_CMD_STATUS in precmd but does not export it.
# STARSHIP_PIPE_STATUS is a zsh array — export a scalar copy for bin/ribbon.
# `ribbon env` sets the RIBBON_* flags read by the right-ribbon env_var caps
# (one fork per prompt instead of one per cap).
prompt_starship_export_status() {
  export STARSHIP_CMD_STATUS
  export STARSHIP_PROMPT_PIPE_STATUS="${STARSHIP_PIPE_STATUS[*]}"
  eval "$("$STARSHIP_PROMPT_HOME/bin/ribbon" env 2>/dev/null)"
}
typeset -ga precmd_functions
precmd_functions=(${precmd_functions:#prompt_starship_export_status})
precmd_functions+=(prompt_starship_export_status)

# --- Width awareness ----------------------------------------------------------
# Hide the right ribbon when the terminal is narrower than
# $STARSHIP_PROMPT_MIN_COLS (default 100); restore it when wide again.
# Re-evaluated every prompt and on window resize.
typeset -g _prompt_rprompt_saved=""
_prompt_fit_width() {
  local min="${STARSHIP_PROMPT_MIN_COLS:-100}"
  [[ "$min" == <-> ]] || min=100
  [[ -z "$_prompt_rprompt_saved" && -n "$RPROMPT" ]] && _prompt_rprompt_saved="$RPROMPT"
  if (( COLUMNS < min )); then RPROMPT=""; else RPROMPT="$_prompt_rprompt_saved"; fi
}
precmd_functions=(${precmd_functions:#_prompt_fit_width} _prompt_fit_width)
# Install once per shell, chaining to a TRAPWINCH defined before this file.
# Re-sourcing must not touch it: another plugin may have wrapped ours since.
if (( ! ${+_prompt_winch_installed} )); then
  typeset -g _prompt_winch_installed=1
  [[ -n "${functions[TRAPWINCH]-}" ]] && functions -c TRAPWINCH _prompt_user_winch
  TRAPWINCH() {
    (( $+functions[_prompt_user_winch] )) && _prompt_user_winch "$@"
    _prompt_fit_width
    zle && zle reset-prompt
  }
fi

# --- Transient prompt (idea from powerlevel10k) -------------------------------
# After Enter, redraw the finished prompt as only the `character` module.
#   off       never
#   same-dir  only when the directory did not change (first prompt in a dir stays full)
#   always    every prompt
# Mode: $STARSHIP_PROMPT_TRANSIENT, else the state file written by set-transient.

_prompt_state_file() {
  printf '%s' "${XDG_CONFIG_HOME:-$HOME/.config}/starship-prompt/transient"
}

# Sets $_prompt_transient. Configs assembled before presets/_profiles.toml
# existed have no `transient` profile → off (run set-prompt to add it).
_prompt_transient_load() {
  local m="${STARSHIP_PROMPT_TRANSIENT:-}" f="$(_prompt_state_file)" cfg="$(_prompt_config_path)"
  [[ -z "$m" && -r "$f" ]] && m="$(<"$f")"
  case "$m" in
    same-dir|always) ;;
    *) m=off ;;
  esac
  if [[ "$m" != off ]] && ! { [[ -r "$cfg" ]] && [[ "$(<"$cfg")" == *$'\n[profiles]\ntransient = '* ]]; }; then
    m=off
  fi
  typeset -g _prompt_transient="$m"
}

# args: mode pwd last_pwd → 0 = collapse the finished prompt
_prompt_transient_collapse() {
  case "$1" in
    always) return 0 ;;
    same-dir) [[ "$2" == "$3" ]] ;;
    *) return 1 ;;
  esac
}

_prompt_transient_line_finish() {
  local last="${_prompt_transient_pwd-}"
  typeset -g _prompt_transient_pwd="$PWD"
  _prompt_transient_collapse "$_prompt_transient" "$PWD" "$last" || return 0
  typeset -g _prompt_full_PROMPT="$PROMPT" _prompt_full_RPROMPT="$RPROMPT"
  # A profile, not `starship module`: only `starship prompt` wraps escapes in %{…%}.
  PROMPT='$(starship prompt --profile transient --status="${STARSHIP_CMD_STATUS:-}" --keymap="${KEYMAP:-}")'
  RPROMPT=''
  zle .reset-prompt
}

_prompt_transient_restore() {
  (( ${+_prompt_full_PROMPT} )) || return 0
  PROMPT="$_prompt_full_PROMPT" RPROMPT="$_prompt_full_RPROMPT"
  unset _prompt_full_PROMPT _prompt_full_RPROMPT
}

# Hooks are installed at the end of this file (the loader needs _prompt_config_path).

# --- Paths & messaging --------------------------------------------------------

_prompt_config_path() {
  printf '%s' "${STARSHIP_CONFIG:-$HOME/.config/starship.toml}"
}

_prompt_presets() {
  printf '%s' "$STARSHIP_PROMPT_HOME/presets"
}

_prompt_ok() {
  # usage: _prompt_ok "prefix" layout theme [extra...]
  local prefix="$1" layout="$2" theme="$3"
  shift 3
  printf '%s \033[1;36m%s\033[0m | \033[1;35m%s\033[0m' "$prefix" "$layout" "$theme"
  (( $# )) && printf ' %s' "$*"
  printf '\n'
}

_prompt_err() {
  echo "$*" >&2
}

# --- Catalogs -----------------------------------------------------------------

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

_prompt_option_catalog() {
  # args: layout. name<TAB>description (all default on), only modules the layout defines.
  local line f
  local -a files=($(_prompt_layout_files "$1"))
  printf '%s\n' \
    'os	OS badge' \
    'time	Clock' \
    'azure	Azure subscription' \
    'package	Package version' |
  while IFS= read -r line; do
    grep -qs "^\[${line%%$'\t'*}\]" "${files[@]}" && printf '%s\n' "$line"
  done
}

_prompt_catalog_ids() {
  # first column of a TSV catalog on stdin
  awk -F'\t' 'NF { print $1 }'
}

_prompt_usage_layouts() {
  _prompt_layout_catalog | _prompt_catalog_ids | paste -sd'|' -
}

_prompt_usage_themes() {
  _prompt_theme_catalog | _prompt_catalog_ids | paste -sd'|' -
}

# --- fzf ----------------------------------------------------------------------

_prompt_require_fzf() {
  command -v fzf >/dev/null 2>&1 || {
    _prompt_err "fzf is required for interactive selection"
    return 1
  }
}

# stdin: TSV catalog → stdout: selected id(s) (col 1). Esc/no match → exit 1.
# args: prompt [extra fzf args...]
# With --multi, prints one id per line.
_prompt_fzf_pick() {
  local prompt="$1" out
  shift
  _prompt_require_fzf || return 1
  out=$(fzf --prompt="$prompt" --delimiter=$'\t' --height=40% --reverse "$@") || return 1
  print -r -- "$out" | awk -F'\t' 'NF { print $1 }'
}

_prompt_pick_or_cancel() {
  # args: catalog_fn prompt [extra fzf args...]
  # sets REPLY; returns 1 on cancel
  local catalog_fn="$1" prompt="$2"
  shift 2
  local out
  out=$("$catalog_fn" | _prompt_fzf_pick "$prompt" "$@") || {
    echo "Cancelled."
    return 1
  }
  [[ -n "$out" ]] || {
    echo "Cancelled."
    return 1
  }
  REPLY="$out"
}

# --- Assemble -----------------------------------------------------------------

# Append TOML fragments with blank-line separators.
_prompt_concat() {
  local f first=1
  for f in "$@"; do
    [[ -f "$f" ]] || continue
    (( first )) || printf '\n'
    cat "$f"
    first=0
  done
}

# Preset fragments for a layout, in assemble order.
_prompt_layout_files() {
  local d="$(_prompt_presets)"
  printf '%s\n' "$d/_shared.toml" "$d/$1.toml"
  case "$1" in
    slanted|framed) printf '%s\n' "$d/_modules.toml" "$d/_ribbon.toml" ;;
  esac
}

# prompt_assemble LAYOUT THEME OUTFILE [disabled_modules...]
prompt_assemble() {
  local layout="$1" theme="$2" outfile="$3"
  shift 3
  local -a disabled=("$@")
  local preset_dir layout_file
  preset_dir="$(_prompt_presets)"
  layout_file="$preset_dir/${layout}.toml"

  if [[ -z "$layout" || "$layout" == _* || "$layout" == */* || ! -f "$layout_file" ]]; then
    _prompt_err "Unknown layout: ${layout:-<empty>}"
    _prompt_err "Layouts: $(_prompt_usage_layouts)"
    return 1
  fi
  if [[ -z "$theme" ]]; then
    _prompt_err "Theme is required"
    return 1
  fi
  if ! grep -Fxq "[palettes.$theme]" "$preset_dir/_palettes.toml"; then
    _prompt_err "Unknown theme: $theme"
    _prompt_err "Themes: $(_prompt_usage_themes)"
    return 1
  fi

  local -a parts=(${(f)"$(_prompt_layout_files "$layout")"} "$preset_dir/_profiles.toml" "$preset_dir/_palettes.toml")
  local assembled
  assembled=$(_prompt_concat "${parts[@]}")
  case "$layout" in
    slanted|framed)
      local rail gen_toml
      if ! rail=$("$STARSHIP_PROMPT_HOME/bin/ribbon" gen_rail) \
        || ! gen_toml=$("$STARSHIP_PROMPT_HOME/bin/ribbon" gen_toml); then
        _prompt_err "ribbon generator failed"
        return 1
      fi
      assembled="${assembled//__RIGHT_RIBBON__/$rail}"
      assembled+=$'\n\n'"$gen_toml"
      ;;
  esac

  # Root keys (format/right_format) MUST precede any [table] — TOML assigns
  # bare keys to the most recent table. Build in a temp file, then mv, so a
  # failure never leaves a half-written config.
  local tmp="${outfile}.tmp.$$"
  printf '%s\n' "$assembled" > "$tmp" || return 1
  _prompt_set_palette "$tmp" "$theme"

  local mod
  for mod in "${disabled[@]}"; do
    [[ -n "$mod" ]] && _prompt_set_module_disabled "$tmp" "$mod"
  done
  "$STARSHIP_PROMPT_HOME/bin/set-icon" --apply "$tmp"
  mv "$tmp" "$outfile"
}

# $1 = file, $2 = theme (validated by callers). awk, not sed -i: BSD/GNU portable.
_prompt_set_palette() {
  local tmp="$1.palette.$$"
  awk -v t="$2" '!done && /^palette = / { print "palette = \"" t "\""; done = 1; next } { print }' "$1" > "$tmp" \
    && mv "$tmp" "$1"
}

# Ensure [module] has disabled = true (mutate in-place; no duplicate tables).
_prompt_set_module_disabled() {
  local file="$1" module="$2" tmp
  tmp=$(mktemp)
  awk -v mod="$module" '
    BEGIN { in_sec = 0 }
    $0 ~ "^\\[" mod "\\]$" {
      print; print "disabled = true"; in_sec = 1; next
    }
    /^\[/ { in_sec = 0; print; next }
    in_sec && /^disabled[[:space:]]*=/ { next }
    { print }
  ' "$file" > "$tmp" && mv "$tmp" "$file"
}

# Keep one previous config around (*.bak is gitignored).
_prompt_backup() {
  [[ -f "$1" ]] && cp "$1" "$1.bak"
}

_prompt_current_theme() {
  local config="$(_prompt_config_path)" theme="catppuccin_mocha" detected
  if [[ -f "$config" ]]; then
    detected=$(sed -n 's/^palette = "\(.*\)"/\1/p' "$config" | head -n1)
    [[ -n "$detected" ]] && theme="$detected"
  fi
  printf '%s' "$theme"
}

_prompt_theme_exists() {
  # $1 = theme, $2 = config file
  grep -Fxq "[palettes.$1]" "$2"
}

# args: layout kept... — modules in the layout's option catalog NOT kept → stdout.
_prompt_disabled_from_keep() {
  local layout="$1"
  shift
  local -a keep=("$@")
  local name desc selected k
  while IFS=$'\t' read -r name desc; do
    [[ -z "$name" ]] && continue
    selected=0
    for k in "${keep[@]}"; do
      [[ "$k" == "$name" ]] && { selected=1; break; }
    done
    (( selected )) || printf '%s\n' "$name"
  done < <(_prompt_option_catalog "$layout")
}

_prompt_preview() {
  local layout="$1" theme="$2"
  shift 2
  local -a disabled=("$@")
  local tmp
  tmp=$(mktemp -t starship-preview)
  if ! prompt_assemble "$layout" "$theme" "$tmp" "${disabled[@]}"; then
    rm -f "$tmp"
    return 1
  fi
  echo ""
  echo "── Preview ($layout · $theme${disabled:+ · off: ${disabled[*]}}) ──"
  TERM=xterm-256color STARSHIP_CONFIG="$tmp" starship prompt
  # slanted/lean keep the right side separate; framed inlines it above.
  if grep -q '^right_format' "$tmp"; then
    echo "  right: $(TERM=xterm-256color STARSHIP_CONFIG="$tmp" starship prompt --right)"
  fi
  echo ""
  echo "──────────────────────────────"
  rm -f "$tmp"
}

# --- Public commands ----------------------------------------------------------

set-prompt() {
  local layout="$1" theme="$2" config="$(_prompt_config_path)"

  if [[ -z "$layout" ]]; then
    _prompt_pick_or_cancel _prompt_layout_catalog "Select Prompt Layout ❯ " --with-nth=1,2 || return 0
    layout="$REPLY"
  fi

  if [[ "$layout" == "catppuccin" ]]; then
    layout="slanted"
    theme="catppuccin_mocha"
  fi

  theme="${theme:-$(_prompt_current_theme)}"

  _prompt_backup "$config"
  if ! prompt_assemble "$layout" "$theme" "$config"; then
    _prompt_err "Usage: set-prompt [layout] [theme]"
    _prompt_err "Layouts: $(_prompt_usage_layouts)"
    _prompt_err "Themes:  $(_prompt_usage_themes)"
    return 1
  fi
  _prompt_ok "✨ Starship layout:" "$layout" "$theme"
}

set-theme() {
  local config="$(_prompt_config_path)" theme="$1"

  if [[ ! -f "$config" ]]; then
    _prompt_err "Error: Starship config not found at $config"
    _prompt_err "Run configure-prompt or set-prompt first."
    return 1
  fi

  if [[ -z "$theme" ]]; then
    _prompt_pick_or_cancel _prompt_theme_catalog "Select Color Theme ❯ " --with-nth=1,2 || return 0
    theme="$REPLY"
  fi

  if ! _prompt_theme_exists "$theme" "$config"; then
    _prompt_err "Error: Theme '$theme' not found in available palettes."
    _prompt_err "Available themes:"
    sed -n 's/^\[palettes\.\(.*\)\]/  - \1/p' "$config" >&2
    return 1
  fi

  _prompt_backup "$config"
  _prompt_set_palette "$config" "$theme"
  printf '🎨 Starship color theme switched to: \033[1;35m%s\033[0m\n' "$theme"
}
alias set-palette="set-theme"

_prompt_transient_catalog() {
  printf '%s\n' \
    'off	Keep every prompt as drawn' \
    'same-dir	Collapse to ❯ when the directory did not change' \
    'always	Collapse every finished prompt to ❯'
}

# set-transient [off|same-dir|always] — saves the mode for new shells too.
set-transient() {
  local mode="$1" f="$(_prompt_state_file)"
  if [[ -z "$mode" ]]; then
    _prompt_pick_or_cancel _prompt_transient_catalog "Transient Prompt ❯ " --with-nth=1,2 || return 0
    mode="$REPLY"
  fi
  case "$mode" in
    off|same-dir|always) ;;
    *)
      _prompt_err "Unknown mode: $mode"
      _prompt_err "Usage: set-transient [off|same-dir|always]"
      return 1
      ;;
  esac
  mkdir -p "${f:h}" && printf '%s\n' "$mode" > "$f" || return 1
  [[ -n "${STARSHIP_PROMPT_TRANSIENT:-}" ]] && _prompt_err "Note: STARSHIP_PROMPT_TRANSIENT=$STARSHIP_PROMPT_TRANSIENT overrides this."
  _prompt_transient_load
  if [[ "$mode" != off && "$_prompt_transient" == off && -z "${STARSHIP_PROMPT_TRANSIENT:-}" ]]; then
    _prompt_err "Saved '$mode', but $(_prompt_config_path) has no transient profile."
    _prompt_err "Run set-prompt (or configure-prompt) to rebuild the config."
    return 1
  fi
  printf '⏳ Transient prompt: \033[1;36m%s\033[0m\n' "$mode"
}

# Font check (idea from powerlevel10k's wizard): show glyphs the presets need.
# Nerd Fonts v2 lack the 󰀵 (U+F0035) code points → boxes or blanks.
# Returns 1 when the wizard must stop.
_prompt_font_check() {
  local answer
  print -r -- "Font check:"
  print -r -- ""
  print -r -- $'    --->     \U000F0035  \U000F0372  \U000F033D  <---'
  print -r -- ""
  print -r -- "  You must see a diamond (◆), then Apple, Windows and Linux logos."
  answer=$(printf '%s\n' \
    'yes	Yes, the glyphs look right' \
    'font	No: install a Nerd Font (set-font)' \
    'skip	No: continue anyway' \
    | _prompt_fzf_pick "Glyphs OK? ❯ " --with-nth=2 --height=20%) || { echo "Cancelled."; return 1; }
  case "$answer" in
    yes|skip) return 0 ;;
    font)
      "$STARSHIP_PROMPT_HOME/bin/set-font" || return 1
      echo "Reload the terminal font, then run configure-prompt again."
      return 1
      ;;
    *) echo "Cancelled."; return 1 ;;
  esac
}

# Multi-step wizard: font check → layout → theme → modules → transient → preview → apply
configure-prompt() {
  local config="$(_prompt_config_path)" layout theme confirm transient
  local -a keep disabled

  _prompt_require_fzf || return 1
  # The module picker binds the `start` event, added in fzf 0.35.0.
  autoload -Uz is-at-least
  is-at-least 0.35 "${$(fzf --version)%% *}" || {
    _prompt_err "configure-prompt needs fzf 0.35 or newer; upgrade fzf"
    return 1
  }
  echo "🪄 Starship prompt wizard"
  echo ""

  _prompt_font_check || return 0
  echo ""

  _prompt_pick_or_cancel _prompt_layout_catalog "1/4 Layout ❯ " --with-nth=1,2 || return 0
  layout="$REPLY"

  _prompt_pick_or_cancel _prompt_theme_catalog "2/4 Theme ❯ " --with-nth=1,2 || return 0
  theme="$REPLY"

  keep=()
  local selected_lines fzf_status
  selected_lines=$(_prompt_option_catalog "$layout" | fzf \
    --prompt="3/4 Modules (Tab to toggle, Enter to confirm) ❯ " \
    --delimiter=$'\t' --with-nth=1,2 \
    --multi --height=40% --reverse \
    --sync --bind 'start:select-all') && fzf_status=0 || fzf_status=$?
  if (( fzf_status != 0 )); then
    echo "Cancelled."
    return 0
  fi
  keep=(${(@f)$(printf '%s\n' "$selected_lines" | awk -F'\t' 'NF { print $1 }')})

  disabled=(${(@f)$(_prompt_disabled_from_keep "$layout" "${keep[@]}")})

  # Current mode first, so Enter keeps it.
  transient=$({ _prompt_transient_catalog | grep "^$_prompt_transient	"; _prompt_transient_catalog | grep -v "^$_prompt_transient	"; } \
    | _prompt_fzf_pick "4/4 Transient prompt ❯ " --with-nth=1,2) || { echo "Cancelled."; return 0; }

  _prompt_preview "$layout" "$theme" "${disabled[@]}" || return 1
  if (( ${#disabled[@]} )); then
    echo "Disabled: ${disabled[*]}"
  else
    echo "Modules: all optional modules enabled"
  fi
  echo "Transient prompt: $transient"
  echo ""

  confirm=$(printf 'yes\tApply to %s\nno\tCancel\n' "$config" \
    | _prompt_fzf_pick "Apply this config? ❯ " --with-nth=1,2 --height=20%) || true
  [[ "$confirm" == "yes" ]] || { echo "Cancelled."; return 0; }

  _prompt_backup "$config"
  prompt_assemble "$layout" "$theme" "$config" "${disabled[@]}" || return 1
  _prompt_ok "✨ Applied:" "$layout" "$theme"
  (( ${#disabled[@]} )) && echo "   Off: ${disabled[*]}"
  set-transient "$transient" >/dev/null && echo "   Transient prompt: $transient"
  echo "   Open a new prompt line (or press Enter) to see it."
}

# --- Transient prompt hooks ---------------------------------------------------
_prompt_transient_load
precmd_functions=(${precmd_functions:#_prompt_transient_restore} _prompt_transient_restore)
if [[ -o interactive ]]; then
  autoload -Uz add-zle-hook-widget
  zle -N _prompt_transient_line_finish
  add-zle-hook-widget zle-line-finish _prompt_transient_line_finish
fi
