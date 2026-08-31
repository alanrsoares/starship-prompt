# starship-prompt

Git-tracked Starship layouts, palettes, and shell helpers for this machine.

## Layout

```
starship-prompt/
├── bin/ribbon          # ribbon segment & end-cap helper (left & right transitions)
├── presets/            # layout TOMLs + _shared.toml / _modules.toml / _ribbon.toml / _palettes.toml
├── shell/prompt.zsh    # set-prompt, set-theme, configure-prompt, assemble helpers
└── README.md
```

`set-prompt` / `configure-prompt` assemble `~/.config/starship.toml` (Starship’s default path):

```
_shared.toml + layout.toml + (_modules.toml + _ribbon.toml for slanted|framed) + _palettes.toml
```

Optional wizard toggles (`os`, `time`, `azure`, `package`) flip `disabled = true` in-place after assemble.

## Setup

In `~/.zshrc`, after `starship init zsh`:

```zsh
export ZLE_RPROMPT_INDENT=0
eval "$(starship init zsh)"
source "$HOME/dev/starship-prompt/shell/prompt.zsh"
```

Requires [fzf](https://github.com/junegunn/fzf) for interactive pickers and `configure-prompt`.

## Usage

```zsh
configure-prompt                    # multi-step wizard (layout → theme → modules → preview → apply)

set-prompt                          # fzf layout picker (keeps current theme)
set-prompt slanted
set-prompt framed catppuccin_mocha
set-theme catppuccin_macchiato
set-palette tokyonight              # alias of set-theme
```

Layouts: `slanted` | `framed` | `pills` | `arrows` | `lean`  
Themes: `catppuccin_{mocha,latte,frappe,macchiato}` | `tokyonight` | `dracula` | `nord` | `gruvbox` | `p10k_rainbow`
