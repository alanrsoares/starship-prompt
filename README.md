# starship-prompt

Starship layouts, palettes, Nerd Fonts, and shell helpers for zsh, bash, and PowerShell, with a setup wizard.

## Layout

```
starship-prompt/
├── bin/ribbon          # ribbon end-cap helper (POSIX sh: Unix)
├── bin/ribbon.cmd      # ribbon end-cap helper (cmd: Windows)
├── bin/set-font        # install a bundled Nerd Font + set Ghostty font-family (POSIX sh)
├── bin/set-icon        # pick the OS badge icon from [os.symbols] (POSIX sh)
├── fonts/              # Nerd Fonts v3 (non-Mono), one dir per font + fonts.tsv catalog
├── presets/            # layout TOMLs + _shared.toml / _modules.toml / _ribbon.toml / _profiles.toml / _palettes.toml
├── shell/prompt.zsh    # zsh: set-prompt, set-theme, set-transient, configure-prompt, assemble helpers
├── shell/prompt.bash   # bash: set-prompt, set-theme, assemble helpers
├── shell/prompt.ps1    # powershell: set-prompt, set-theme, set-font, set-transient, configure-prompt
├── tests/test.zsh      # zsh tests/test.zsh — ribbon logic, assemble validation, all layout×theme combos
└── README.md
```

`set-prompt` / `configure-prompt` assemble `~/.config/starship.toml` (Starship’s default path):

```
_shared.toml + layout.toml + (_modules.toml + _ribbon.toml for slanted|framed) + _profiles.toml + _palettes.toml
```

Optional wizard toggles (`os`, `time`, `azure`, `package`; only those the layout defines) flip `disabled = true` in-place after assemble. Disabled modules drop out of the right ribbon's caps. The previous config is kept as `starship.toml.bak`.

The right ribbon's caps are `env_var` modules driven by `RIBBON_*` flags that `bin/ribbon env` exports once per prompt (from the precmd hook in `shell/prompt.zsh` or prompt hook in `shell/prompt.ps1`), so they cost no extra processes.

The right ribbon hides when the terminal is narrower than `STARSHIP_PROMPT_MIN_COLS` columns (default 100) and returns when it is wide again (zsh only; checked each prompt and on resize).

## Setup

Install [Starship](https://starship.rs) and [fzf](https://github.com/junegunn/fzf), then clone this repo. The examples use `~/dev/starship-prompt`; any path works if you change the `source` line to match.

```sh
git clone https://github.com/alanrsoares/starship-prompt.git ~/dev/starship-prompt
```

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

Requires [fzf](https://github.com/junegunn/fzf) for interactive pickers and `configure-prompt` (fzf 0.35 or newer).

## Usage

```sh
configure-prompt                    # wizard: font check → layout → theme → modules → transient → preview → apply

set-prompt                          # fzf layout picker (keeps current theme)
set-prompt slanted
set-prompt framed catppuccin_mocha
set-theme catppuccin_macchiato
set-palette tokyonight              # alias of set-theme

set-font                            # fzf font picker
set-font geist                      # install GeistMono Nerd Font + point Ghostty at it
set-font --list

set-icon                            # fzf OS icon picker
set-icon arch                       # always show the Arch logo (names are case-insensitive)
set-icon auto                       # back to the logo of the detected OS
set-icon --list

set-transient                       # fzf picker: off | same-dir | always
set-transient same-dir
```

Layouts: `slanted` | `framed` | `pills` | `arrows` | `lean`  
Themes: `catppuccin_{mocha,latte,frappe,macchiato}` | `tokyonight` | `dracula` | `nord` | `gruvbox` | `p10k_rainbow`  
Fonts: `geist` | `jetbrains` | `meslo` | `cascadia` | `fira` | `hack`

## Transient prompt

After you press Enter, the finished prompt is drawn again as only `❯` (the `transient` profile in `_profiles.toml`). This idea comes from powerlevel10k.

- `off`: keep every prompt.
- `same-dir`: collapse only when the directory did not change. The first prompt in each directory stays full.
- `always`: collapse every prompt.

`set-transient` writes the mode to `${XDG_CONFIG_HOME:-~/.config}/starship-prompt/transient`. `$STARSHIP_PROMPT_TRANSIENT` overrides the file. A config built before `_profiles.toml` existed has no `transient` profile, so the mode stays `off` until you run `set-prompt` again.

Shells: zsh supports all modes (a `zle-line-finish` hook). PowerShell uses Starship's `Enable-TransientPrompt`, so `same-dir` acts like `always`. Bash is not supported.

## Font check

`configure-prompt` starts with a glyph test, as in the powerlevel10k wizard. It shows powerline separators and the `nf-md` OS logos. If they show as boxes, the font has no Nerd Fonts v3 glyphs. Pick `set-font` to install one.

## OS symbols

`[os.symbols]` sets Nerd Font logos for about 30 systems (Debian, Fedora, NixOS, Alpine, Mint, Manjaro, …). Without them, Starship uses emoji. Starship rejects an unknown key and then drops the OS badge, so the test matrix checks for warnings.

`set-icon` shows one of these logos on every system. It puts the glyph in place of `$symbol` in the `[os]` format. `set-icon auto` puts `$symbol` back. The choice goes to `${XDG_CONFIG_HOME:-~/.config}/starship-prompt/icon`, and `set-prompt` / `configure-prompt` apply it again. The `lean` layout has no OS badge, so the icon shows only after you change to a different layout.

## Fonts

`set-font` copies `fonts/<id>/*` to the per-user font folder (`~/Library/Fonts`, `~/.local/share/fonts`, or `%LOCALAPPDATA%\Microsoft\Windows\Fonts` + HKCU registration from PowerShell).

If Ghostty is installed, it also writes a managed `font-family` block to the last Ghostty config file that Ghostty loads. The block starts with `font-family = ""`, which clears values from earlier files. The previous file is kept as `config.bak`. For other terminals, set the printed family name by hand.

All fonts are the **non-Mono** Nerd Fonts v3 variants. In the Mono variants, the Apple logo is about 20% taller than the Windows/Linux glyphs. In the non-Mono variants, the `nf-md-apple` glyph (`U+F0035`, used for `Macos`) has the same height as the other OS glyphs.

Fonts are from [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts) 3.5.1. Each font dir keeps its upstream license.
