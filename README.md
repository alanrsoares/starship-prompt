# starship-prompt

Git-tracked Starship layouts, palettes, and shell helpers for this machine.

## Layout

```
starship-prompt/
├── bin/ribbon          # left-ribbon end-cap helper (git vs dir, ok vs err)
├── presets/            # layout TOMLs + shared _palettes.toml / _ribbon.toml
├── shell/prompt.zsh    # set-prompt, set-theme, STARSHIP_CMD_STATUS export
└── README.md
```

`set-prompt` assembles `~/.config/starship.toml` (Starship’s default path):

```
layout.toml  +  (_ribbon.toml for slanted|framed)  +  _palettes.toml
```

## Setup

In `~/.zshrc`, after `starship init zsh`:

```zsh
export ZLE_RPROMPT_INDENT=0
eval "$(starship init zsh)"
source "$HOME/dev/starship-prompt/shell/prompt.zsh"
```

`~/.config/starship_presets` may be a symlink to `presets/` for older paths.

## Usage

```zsh
set-prompt                 # fzf layout picker (keeps current theme)
set-prompt slanted
set-prompt framed catppuccin_mocha
set-theme catppuccin_macchiato
set-palette tokyonight     # alias of set-theme
```

Layouts: `slanted` | `framed` | `pills` | `arrows` | `lean`  
Themes: `catppuccin_{mocha,latte,frappe,macchiato}` | `tokyonight` | `dracula` | `nord` | `gruvbox` | `p10k_rainbow`
