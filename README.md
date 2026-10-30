# starship-prompt

Git-tracked Starship layouts, palettes, and shell helpers for this machine.

## Layout

```
starship-prompt/
├── bin/ribbon          # ribbon end-cap helper (POSIX sh: Unix)
├── bin/ribbon.cmd      # ribbon end-cap helper (cmd: Windows)
├── fonts/              # MesloLGS NF fonts (Regular, Bold, Italic, Bold Italic)
├── presets/            # layout TOMLs + _shared.toml / _modules.toml / _ribbon.toml / _palettes.toml
├── shell/prompt.zsh    # zsh: set-prompt, set-theme, configure-prompt, assemble helpers
├── shell/prompt.bash   # bash: set-prompt, set-theme, configure-prompt, assemble helpers
├── shell/prompt.ps1    # powershell: set-prompt, set-theme, configure-prompt, assemble helpers
├── tests/test.zsh      # zsh tests/test.zsh — ribbon logic, assemble validation, all layout×theme combos
└── README.md
```

`set-prompt` / `configure-prompt` assemble `~/.config/starship.toml` (Starship’s default path):

```
_shared.toml + layout.toml + (_modules.toml + _ribbon.toml for slanted|framed) + _palettes.toml
```

Optional wizard toggles (`os`, `time`, `azure`, `package`; only those the layout defines) flip `disabled = true` in-place after assemble. Disabled modules drop out of the right ribbon's caps. The previous config is kept as `starship.toml.bak`.

The right ribbon's caps are `env_var` modules driven by `RIBBON_*` flags that `bin/ribbon env` exports once per prompt (from the precmd hook in `shell/prompt.zsh` or prompt hook in `shell/prompt.ps1`), so they cost no extra processes.

## Setup

### macOS & Linux (Zsh)

In `~/.zshrc`, after `starship init zsh`:

```zsh
export ZLE_RPROMPT_INDENT=0
eval "$(starship init zsh)"
source "$HOME/dev/starship-prompt/shell/prompt.zsh"
```

### Git Bash & Linux (Bash)

In `~/.bashrc`, after `eval "$(starship init bash)"`:

```bash
export STARSHIP_PROMPT_HOME="$HOME/dev/starship-prompt"
source "$STARSHIP_PROMPT_HOME/shell/prompt.bash"
```

### Windows (PowerShell)

In `$PROFILE`, after `starship init powershell`:

```powershell
$env:STARSHIP_PROMPT_HOME = "$HOME/dev/starship-prompt".Replace('\', '/')
Invoke-Expression (&starship init powershell)
. "$env:STARSHIP_PROMPT_HOME/shell/prompt.ps1"
```

Requires [fzf](https://github.com/junegunn/fzf) for interactive pickers and `configure-prompt`.

## Usage

```sh
configure-prompt                    # multi-step wizard (layout → theme → modules → preview → apply)

set-prompt                          # fzf layout picker (keeps current theme)
set-prompt slanted
set-prompt framed catppuccin_mocha
set-theme catppuccin_macchiato
set-palette tokyonight              # alias of set-theme
```

Layouts: `slanted` | `framed` | `pills` | `arrows` | `lean`  
Themes: `catppuccin_{mocha,latte,frappe,macchiato}` | `tokyonight` | `dracula` | `nord` | `gruvbox` | `p10k_rainbow`
