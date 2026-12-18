# ==============================================================================
#  starship-prompt -- PowerShell module & helpers
#  Source from $PROFILE after `starship init powershell`:
#    . "$HOME/dev/starship-prompt/shell/prompt.ps1"
# ==============================================================================

if (-not $env:STARSHIP_PROMPT_HOME) {
    $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
    $env:STARSHIP_PROMPT_HOME = (Split-Path -Parent $scriptDir).Replace('\', '/')
}

# Ensure starship-prompt bin directory is in PATH for ribbon helpers
$promptBin = "$env:STARSHIP_PROMPT_HOME/bin"
if ($env:Path -notlike "*$promptBin*") {
    $env:Path = "$promptBin;$env:Path"
}

# --- Catalogs -----------------------------------------------------------------

function _prompt_layout_catalog {
    @(
        "slanted`tSeamless Powerline Ribbon"
        "framed`t2-Line Framed with Connector Bar"
        "pills`tModern Rounded Capsules"
        "arrows`tClassic Powerline Arrows"
        "lean`tSub-millisecond Minimalist Text"
    )
}

function _prompt_theme_catalog {
    @(
        "catppuccin_mocha`tAuthentic Mocha Dark - matches Ghostty"
        "catppuccin_latte`tCatppuccin Light"
        "catppuccin_frappe`tCatppuccin Medium Dark"
        "catppuccin_macchiato`tCatppuccin Macchiato Dark"
        "tokyonight`tTokyo Night Dark"
        "dracula`tDracula Classic Dark"
        "nord`tNord Arctic Blue"
        "gruvbox`tGruvbox Warm Retro Dark"
        "p10k_rainbow`tPowerline10k Vivid Rainbow"
    )
}

function _prompt_config_path {
    if ($env:STARSHIP_CONFIG) { $env:STARSHIP_CONFIG } else { "$HOME\.config\starship.toml" }
}

function _prompt_presets_dir {
    "$env:STARSHIP_PROMPT_HOME/presets"
}

# --- Status & Ribbon Hook -----------------------------------------------------

function _prompt_update_ribbon_env {
    $ribbonScript = "$env:STARSHIP_PROMPT_HOME/bin/ribbon"
    if (Test-Path $ribbonScript) {
        $sh = if (Get-Command sh -ErrorAction SilentlyContinue) { "sh" } else { "bash" }
        $flags = & $sh "$ribbonScript" env 2>$null
        foreach ($line in $flags) {
            if ($line -match '^export\s+([^=]+)=(.*)') {
                [Environment]::SetEnvironmentVariable($matches[1], $matches[2], "Process")
            } elseif ($line -match '^unset\s+(.*)') {
                [Environment]::SetEnvironmentVariable($matches[1], $null, "Process")
            }
        }
    }
}

# Prompt wrapper removed

# --- Assemble -----------------------------------------------------------------

function prompt_assemble {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true, Position = 0)]
        [string]$Layout,

        [Parameter(Mandatory = $true, Position = 1)]
        [string]$Theme,

        [Parameter(Mandatory = $true, Position = 2)]
        [string]$OutFile,

        [Parameter(Position = 3, ValueFromRemainingArguments = $true)]
        [string[]]$DisabledModules
    )

    $presetDir = _prompt_presets_dir
    $layoutFile = "$presetDir/$Layout.toml"

    if (-not (Test-Path $layoutFile) -or $Layout.StartsWith('_')) {
        Write-Error "Unknown layout: $Layout"
        return $false
    }

    $palettesFile = "$presetDir/_palettes.toml"
    $palettesText = [System.IO.File]::ReadAllText($palettesFile, [System.Text.Encoding]::UTF8)
    if ($palettesText -notmatch "\[palettes\.$Theme\]") {
        Write-Error "Unknown theme: $Theme"
        return $false
    }

    $sharedText = [System.IO.File]::ReadAllText("$presetDir/_shared.toml", [System.Text.Encoding]::UTF8)
    $layoutText = [System.IO.File]::ReadAllText($layoutFile, [System.Text.Encoding]::UTF8)

    $parts = @($sharedText, $layoutText)

    if ($Layout -in @('slanted', 'framed')) {
        $modulesText = [System.IO.File]::ReadAllText("$presetDir/_modules.toml", [System.Text.Encoding]::UTF8)
        $ribbonText = [System.IO.File]::ReadAllText("$presetDir/_ribbon.toml", [System.Text.Encoding]::UTF8)
        $parts += $modulesText
        $parts += $ribbonText
    }

    $parts += [System.IO.File]::ReadAllText("$presetDir/_profiles.toml", [System.Text.Encoding]::UTF8)
    $parts += $palettesText
    $assembled = $parts -join "`n`n"

    if ($Layout -in @('slanted', 'framed')) {
        $prevEncoding = [Console]::OutputEncoding
        try {
            [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
            $sh = if (Get-Command sh -ErrorAction SilentlyContinue) { "sh" } else { "bash" }
            $rail = & $sh "$env:STARSHIP_PROMPT_HOME/bin/ribbon" gen_rail
            $genToml = & $sh "$env:STARSHIP_PROMPT_HOME/bin/ribbon" gen_toml
        } finally {
            [Console]::OutputEncoding = $prevEncoding
        }
        $assembled = $assembled.Replace('__RIGHT_RIBBON__', ($rail -join "`n"))
        $assembled += "`n`n" + ($genToml -join "`n")
    }

    # Set palette
    $assembled = [regex]::Replace($assembled, 'palette\s*=\s*"[^"]+"', "palette = `"$Theme`"")

    # Disable modules: replace the section's own `disabled = ...` line (a second
    # key is a TOML parse error that drops the whole config).
    foreach ($mod in $DisabledModules) {
        if ([string]::IsNullOrWhiteSpace($mod)) { continue }
        $inSec = $false
        $assembled = @(foreach ($line in ($assembled -split "`n")) {
            if ($line -match '^\[') {
                $inSec = $line.Trim() -eq "[$mod]"
                $line
                if ($inSec) { 'disabled = true' }
            } elseif (-not ($inSec -and $line -match '^disabled\s*=')) {
                $line
            }
        }) -join "`n"
    }

    $parentDir = Split-Path -Parent $OutFile
    if ($parentDir -and -not (Test-Path $parentDir)) {
        New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
    }

    $tmp = "$OutFile.tmp.$PID"
    [System.IO.File]::WriteAllText($tmp, $assembled, [System.Text.UTF8Encoding]::new($false))
    $sh = if (Get-Command sh -ErrorAction SilentlyContinue) { "sh" } else { "bash" }
    & $sh "$env:STARSHIP_PROMPT_HOME/bin/set-icon" --apply $tmp
    Move-Item -Path $tmp -Destination $OutFile -Force
    return $true
}

# --- Interactive Switchers ---------------------------------------------------

function Set-StarshipPrompt {
    <#
    .SYNOPSIS
        Switch Starship layout (and optional theme).
    .EXAMPLE
        set-prompt slanted catppuccin_mocha
        set-prompt lean
        set-prompt
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)]
        [ValidateSet('slanted', 'framed', 'pills', 'arrows', 'lean')]
        [string]$Layout,

        [Parameter(Position = 1)]
        [ValidateSet('catppuccin_mocha', 'catppuccin_latte', 'catppuccin_frappe', 'catppuccin_macchiato', 'tokyonight', 'dracula', 'nord', 'gruvbox', 'p10k_rainbow')]
        [string]$Theme
    )

    $config = _prompt_config_path

    if (-not $Layout) {
        if (Get-Command fzf -ErrorAction SilentlyContinue) {
            $picked = _prompt_layout_catalog | fzf --prompt="Select Layout > " --delimiter="`t" --with-nth=1,2
            if (-not $picked) { Write-Host "Cancelled."; return }
            $Layout = ($picked -split "`t")[0].Trim()
        } else {
            $Layout = "slanted"
        }
    }

    if (-not $Theme) {
        if (Test-Path $config) {
            $existing = [System.IO.File]::ReadAllText($config, [System.Text.Encoding]::UTF8)
            if ($existing -match 'palette\s*=\s*"([^"]+)"') {
                $Theme = $matches[1]
            }
        }
        if (-not $Theme) { $Theme = "catppuccin_mocha" }
    }

    if (Test-Path $config) {
        Copy-Item $config "$config.bak" -Force
    }

    $ok = prompt_assemble -Layout $Layout -Theme $Theme -OutFile $config
    if ($ok) {
        Write-Host "[ok] Starship layout: $Layout | $Theme" -ForegroundColor Cyan
    }
}

function Set-StarshipTheme {
    <#
    .SYNOPSIS
        Switch Starship color palette.
    .EXAMPLE
        set-theme tokyonight
        set-theme
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)]
        [ValidateSet('catppuccin_mocha', 'catppuccin_latte', 'catppuccin_frappe', 'catppuccin_macchiato', 'tokyonight', 'dracula', 'nord', 'gruvbox', 'p10k_rainbow')]
        [string]$Theme
    )

    $config = _prompt_config_path

    if (-not $Theme) {
        if (Get-Command fzf -ErrorAction SilentlyContinue) {
            $picked = _prompt_theme_catalog | fzf --prompt="Select Theme > " --delimiter="`t" --with-nth=1,2
            if (-not $picked) { Write-Host "Cancelled."; return }
            $Theme = ($picked -split "`t")[0].Trim()
        } else {
            $Theme = "catppuccin_mocha"
        }
    }

    if (-not (Test-Path $config)) {
        Set-StarshipPrompt -Theme $Theme
        return
    }

    Copy-Item $config "$config.bak" -Force
    $content = [System.IO.File]::ReadAllText($config, [System.Text.Encoding]::UTF8)
    $content = [regex]::Replace($content, 'palette\s*=\s*"[^"]+"', "palette = `"$Theme`"")
    [System.IO.File]::WriteAllText($config, $content, [System.Text.UTF8Encoding]::new($false))
    Write-Host "[ok] Starship color theme switched to: $Theme" -ForegroundColor Magenta
}

function _prompt_font_catalog {
    # id<TAB>family<TAB>description, shared with bin/set-font
    Get-Content -Path "$env:STARSHIP_PROMPT_HOME/fonts/fonts.tsv" -Encoding UTF8 |
        Where-Object { $_.Trim() }
}

function Set-StarshipFont {
    <#
    .SYNOPSIS
        Install a bundled Nerd Font. On Windows, register it for the user.
        On macOS/Linux, delegate to bin/set-font (which also sets Ghostty font-family).
    .EXAMPLE
        set-font geist
        set-font
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)]
        [string]$Font
    )

    $onWindows = $env:OS -eq 'Windows_NT'
    if (-not $onWindows) {
        $sh = if (Get-Command sh -ErrorAction SilentlyContinue) { "sh" } else { "bash" }
        if ($Font) { & $sh "$env:STARSHIP_PROMPT_HOME/bin/set-font" $Font }
        else { & $sh "$env:STARSHIP_PROMPT_HOME/bin/set-font" }
        return
    }

    $catalog = _prompt_font_catalog
    if (-not $Font) {
        if (-not (Get-Command fzf -ErrorAction SilentlyContinue)) {
            Write-Error "fzf is required for interactive selection"
            return
        }
        $picked = $catalog | fzf --prompt="Select Font > " --delimiter="`t" --with-nth=1,3
        if (-not $picked) { Write-Host "Cancelled."; return }
        $Font = ($picked -split "`t")[0].Trim()
    }

    $entry = $catalog | Where-Object { ($_ -split "`t")[0] -eq $Font } | Select-Object -First 1
    $srcDir = "$env:STARSHIP_PROMPT_HOME/fonts/$Font"
    if (-not $entry -or -not (Test-Path $srcDir)) {
        $ids = ($catalog | ForEach-Object { ($_ -split "`t")[0] }) -join '|'
        Write-Error "Unknown font: $Font (fonts: $ids)"
        return
    }
    $family = ($entry -split "`t")[1]

    # Per-user install (no admin): copy + register under HKCU.
    $dest = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
    $regPath = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    if (-not (Test-Path $regPath)) { New-Item -Path $regPath -Force | Out-Null }

    Get-ChildItem -Path $srcDir -File | Where-Object { $_.Extension -in '.ttf', '.otf' } | ForEach-Object {
        $target = Join-Path $dest $_.Name
        Copy-Item $_.FullName $target -Force
        $kind = if ($_.Extension -eq '.otf') { 'OpenType' } else { 'TrueType' }
        Set-ItemProperty -Path $regPath -Name "$($_.BaseName) ($kind)" -Value $target
    }

    Write-Host "[ok] Installed $family -> $dest" -ForegroundColor Cyan
    Write-Host "     Set your terminal font to: $family (restart the terminal to see it)"
}

function Set-StarshipIcon {
    <#
    .SYNOPSIS
        Pick the OS badge icon (delegates to bin/set-icon).
    .EXAMPLE
        set-icon arch
        set-icon auto
        set-icon
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)]
        [string]$Icon
    )
    $sh = if (Get-Command sh -ErrorAction SilentlyContinue) { "sh" } else { "bash" }
    # Same config path as this shell ($HOME in sh can differ on Windows).
    $prevConfig = $env:STARSHIP_CONFIG
    $prevEncoding = [Console]::OutputEncoding
    try {
        $env:STARSHIP_CONFIG = _prompt_config_path
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        if ($Icon) { & $sh "$env:STARSHIP_PROMPT_HOME/bin/set-icon" $Icon }
        else { & $sh "$env:STARSHIP_PROMPT_HOME/bin/set-icon" }
    } finally {
        $env:STARSHIP_CONFIG = $prevConfig
        [Console]::OutputEncoding = $prevEncoding
    }
}

# --- Transient prompt (idea from powerlevel10k) -------------------------------
# Same state file as shell/prompt.zsh. Starship's PowerShell hook can only
# replace the prompt text, so 'same-dir' acts like 'always' here.

function _prompt_state_file {
    $base = if ($env:XDG_CONFIG_HOME) { $env:XDG_CONFIG_HOME } else { Join-Path $HOME '.config' }
    Join-Path (Join-Path $base 'starship-prompt') 'transient'
}

function _prompt_transient_mode {
    $m = $env:STARSHIP_PROMPT_TRANSIENT
    if (-not $m) {
        $f = _prompt_state_file
        if (Test-Path $f) { $m = "$(Get-Content -Path $f -TotalCount 1)".Trim() }
    }
    if ($m -in 'same-dir', 'always') { $m } else { 'off' }
}

if (-not (Test-Path function:Invoke-Starship-TransientFunction)) {
    function global:Invoke-Starship-TransientFunction {
        & starship module character
    }
}

function _prompt_transient_apply {
    if (-not (Get-Command Enable-TransientPrompt -ErrorAction SilentlyContinue)) { return }
    if ((_prompt_transient_mode) -eq 'off') { Disable-TransientPrompt } else { Enable-TransientPrompt }
}

function Set-StarshipTransient {
    <#
    .SYNOPSIS
        Collapse finished prompts to the character module: off | same-dir | always.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)]
        [string]$Mode
    )
    if (-not $Mode) {
        if (-not (Get-Command fzf -ErrorAction SilentlyContinue)) {
            Write-Error "fzf is required for interactive selection"
            return
        }
        $picked = @("off`tKeep every prompt as drawn", "same-dir`tCollapse when the directory did not change", "always`tCollapse every finished prompt") |
            fzf --prompt="Transient Prompt > " --delimiter="`t" --with-nth=1,2
        if (-not $picked) { Write-Host "Cancelled."; return }
        $Mode = ($picked -split "`t")[0].Trim()
    }
    if ($Mode -notin 'off', 'same-dir', 'always') {
        Write-Error "Unknown mode: $Mode (off|same-dir|always)"
        return
    }
    $f = _prompt_state_file
    New-Item -ItemType Directory -Path (Split-Path -Parent $f) -Force | Out-Null
    Set-Content -Path $f -Value $Mode -Encoding ASCII
    if ($env:STARSHIP_PROMPT_TRANSIENT) { Write-Warning "STARSHIP_PROMPT_TRANSIENT=$env:STARSHIP_PROMPT_TRANSIENT overrides this." }
    _prompt_transient_apply
    Write-Host "[ok] Transient prompt: $Mode" -ForegroundColor Cyan
}

# At load, only enable: do not replace a user's own Enter key handler.
if ((_prompt_transient_mode) -ne 'off') { _prompt_transient_apply }

# Font check (idea from powerlevel10k's wizard). Returns $false to stop the wizard.
function _prompt_font_check {
    $glyphs = "$([char]0xE0B2)$([char]0xE0B0)  " +
        (@(0xF0035, 0xF0372, 0xF033D | ForEach-Object { [char]::ConvertFromUtf32($_) }) -join '  ')
    Write-Host "Font check:`n"
    Write-Host "    --->  $glyphs  <---`n"
    Write-Host "  You must see a diamond, then Apple, Windows and Linux logos."
    $picked = @("yes`tYes, the glyphs look right", "font`tNo: install a Nerd Font (set-font)", "skip`tNo: continue anyway") |
        fzf --prompt="Glyphs OK? > " --delimiter="`t" --with-nth=2 --height=20%
    if (-not $picked) { Write-Host "Cancelled."; return $false }
    switch (($picked -split "`t")[0].Trim()) {
        'font' {
            Set-StarshipFont
            Write-Host "Set the terminal font, then run configure-prompt again."
            return $false
        }
        default { return $true }
    }
}

function configure-prompt {
    <#
    .SYNOPSIS
        Interactive multi-step Starship prompt wizard.
    #>
    if (-not (Get-Command fzf -ErrorAction SilentlyContinue)) {
        Write-Error "fzf is required for interactive selection"
        return
    }
    # The module picker binds the `start` event, added in fzf 0.35.0.
    $fzfVersion = [version](((fzf --version) -split ' ')[0])
    if ($fzfVersion -lt [version]'0.35') {
        Write-Error "configure-prompt needs fzf 0.35 or newer (found $fzfVersion); upgrade fzf"
        return
    }

    $config = _prompt_config_path
    Write-Host "Starship prompt wizard`n"

    if (-not (_prompt_font_check)) { return }

    $pickedLayout = _prompt_layout_catalog | fzf --prompt="1/4 Layout > " --delimiter="`t" --with-nth=1,2
    if (-not $pickedLayout) { Write-Host "Cancelled."; return }
    $layout = ($pickedLayout -split "`t")[0].Trim()

    $pickedTheme = _prompt_theme_catalog | fzf --prompt="2/4 Theme > " --delimiter="`t" --with-nth=1,2
    if (-not $pickedTheme) { Write-Host "Cancelled."; return }
    $theme = ($pickedTheme -split "`t")[0].Trim()

    $options = @(
        "os`tOS badge"
        "time`tClock"
        "azure`tAzure subscription"
        "package`tPackage version"
    )

    $pickedMods = $options | fzf --prompt="3/4 Modules (Tab to toggle, Enter to confirm) > " `
        --delimiter="`t" --with-nth=1,2 --multi --sync --bind 'start:select-all'
    if (-not $pickedMods) { Write-Host "Cancelled."; return }
    $keep = $pickedMods | ForEach-Object { ($_ -split "`t")[0].Trim() }

    $disabled = @()
    foreach ($opt in $options) {
        $id = ($opt -split "`t")[0].Trim()
        if ($id -notin $keep) {
            $disabled += $id
        }
    }

    $pickedTransient = @("off`tKeep every prompt as drawn", "always`tCollapse every finished prompt") |
        fzf --prompt="4/4 Transient prompt > " --delimiter="`t" --with-nth=1,2
    if (-not $pickedTransient) { Write-Host "Cancelled."; return }
    $transient = ($pickedTransient -split "`t")[0].Trim()

    Write-Host "`nPreviewing configuration: $layout | $theme"
    if ($disabled) {
        Write-Host "Disabled modules: $($disabled -join ', ')"
    }
    Write-Host "Transient prompt: $transient"

    $confirm = @("yes`tApply to $config", "no`tCancel") | fzf --prompt="Apply this config? > " --delimiter="`t" --with-nth=1,2
    if ($confirm -notmatch '^yes') {
        Write-Host "Cancelled."
        return
    }

    if (Test-Path $config) {
        Copy-Item $config "$config.bak" -Force
    }

    if (-not (prompt_assemble -Layout $layout -Theme $theme -OutFile $config -DisabledModules $disabled)) { return }
    Write-Host "[ok] Applied: $layout | $theme" -ForegroundColor Cyan
    Set-StarshipTransient -Mode $transient
}

Set-Alias -Name set-prompt -Value Set-StarshipPrompt -Option AllScope -ErrorAction SilentlyContinue
Set-Alias -Name set-theme -Value Set-StarshipTheme -Option AllScope -ErrorAction SilentlyContinue
Set-Alias -Name set-palette -Value Set-StarshipTheme -Option AllScope -ErrorAction SilentlyContinue
Set-Alias -Name set-font -Value Set-StarshipFont -Option AllScope -ErrorAction SilentlyContinue
Set-Alias -Name set-icon -Value Set-StarshipIcon -Option AllScope -ErrorAction SilentlyContinue
Set-Alias -Name set-transient -Value Set-StarshipTransient -Option AllScope -ErrorAction SilentlyContinue
