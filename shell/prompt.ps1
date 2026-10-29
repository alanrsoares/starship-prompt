# ==============================================================================
#  starship-prompt -- PowerShell module & helpers
#  Source from $PROFILE after `starship init powershell`:
#    . "$HOME/dev/starship-prompt/shell/prompt.ps1"
# ==============================================================================

if (-not $env:STARSHIP_PROMPT_HOME) {
    $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
    $env:STARSHIP_PROMPT_HOME = (Split-Path -Parent $scriptDir).Replace('\', '/')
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

# Wrap prompt to export status and set ribbon env vars
if (Test-Path function:prompt) {
    if (-not $script:OriginalStarshipPrompt) {
        $script:OriginalStarshipPrompt = $function:prompt
        function global:prompt {
            $lastExit = if ($global:LASTEXITCODE -ne $null) { $global:LASTEXITCODE } else { 0 }
            $env:STARSHIP_CMD_STATUS = "$lastExit"
            _prompt_update_ribbon_env
            $global:LASTEXITCODE = $lastExit
            & $script:OriginalStarshipPrompt
        }
    }
}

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

    $parts += $palettesText
    $assembled = $parts -join "`n`n"

    if ($Layout -in @('slanted', 'framed')) {
        $sh = if (Get-Command sh -ErrorAction SilentlyContinue) { "sh" } else { "bash" }
        $rail = & $sh "$env:STARSHIP_PROMPT_HOME/bin/ribbon" gen_rail
        $genToml = & $sh "$env:STARSHIP_PROMPT_HOME/bin/ribbon" gen_toml
        $assembled = $assembled.Replace('__RIGHT_RIBBON__', ($rail -join "`n"))
        $assembled += "`n`n" + ($genToml -join "`n")
    }

    # Set palette
    $assembled = [regex]::Replace($assembled, 'palette\s*=\s*"[^"]+"', "palette = `"$Theme`"")

    # Disable modules
    if ($DisabledModules) {
        foreach ($mod in $DisabledModules) {
            if ([string]::IsNullOrWhiteSpace($mod)) { continue }
            $pattern = "(?m)^\[" + [regex]::Escape($mod) + "\]\s*$"
            if ($assembled -match $pattern) {
                $assembled = [regex]::Replace($assembled, $pattern, "[$mod]`ndisabled = true")
            }
        }
    }

    $parentDir = Split-Path -Parent $OutFile
    if ($parentDir -and -not (Test-Path $parentDir)) {
        New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
    }

    $tmp = "$OutFile.tmp.$PID"
    [System.IO.File]::WriteAllText($tmp, $assembled, [System.Text.UTF8Encoding]::new($false))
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

function configure-prompt {
    <#
    .SYNOPSIS
        Interactive multi-step Starship prompt wizard.
    #>
    if (-not (Get-Command fzf -ErrorAction SilentlyContinue)) {
        Write-Error "fzf is required for interactive selection"
        return
    }

    $config = _prompt_config_path
    Write-Host "Starship prompt wizard`n"

    $pickedLayout = _prompt_layout_catalog | fzf --prompt="1/3 Layout > " --delimiter="`t" --with-nth=1,2
    if (-not $pickedLayout) { Write-Host "Cancelled."; return }
    $layout = ($pickedLayout -split "`t")[0].Trim()

    $pickedTheme = _prompt_theme_catalog | fzf --prompt="2/3 Theme > " --delimiter="`t" --with-nth=1,2
    if (-not $pickedTheme) { Write-Host "Cancelled."; return }
    $theme = ($pickedTheme -split "`t")[0].Trim()

    $options = @(
        "os`tOS badge"
        "time`tClock"
        "azure`tAzure subscription"
        "package`tPackage version"
    )

    $pickedMods = $options | fzf --prompt="3/3 Modules (Tab to toggle, Enter to confirm) > " `
        --delimiter="`t" --with-nth=1,2 --multi

    $keep = if ($pickedMods) {
        $pickedMods | ForEach-Object { ($_ -split "`t")[0].Trim() }
    } else {
        @()
    }

    $disabled = @()
    foreach ($opt in $options) {
        $id = ($opt -split "`t")[0].Trim()
        if ($id -notin $keep) {
            $disabled += $id
        }
    }

    Write-Host "`nPreviewing configuration: $layout | $theme"
    if ($disabled) {
        Write-Host "Disabled modules: $($disabled -join ', ')"
    }

    $confirm = @("yes`tApply to $config", "no`tCancel") | fzf --prompt="Apply this config? > " --delimiter="`t" --with-nth=1,2
    if ($confirm -notmatch '^yes') {
        Write-Host "Cancelled."
        return
    }

    if (Test-Path $config) {
        Copy-Item $config "$config.bak" -Force
    }

    prompt_assemble -Layout $layout -Theme $theme -OutFile $config -DisabledModules $disabled
    Write-Host "[ok] Applied: $layout | $theme" -ForegroundColor Cyan
}

Set-Alias -Name set-prompt -Value Set-StarshipPrompt -Option AllScope -ErrorAction SilentlyContinue
Set-Alias -Name set-theme -Value Set-StarshipTheme -Option AllScope -ErrorAction SilentlyContinue
Set-Alias -Name set-palette -Value Set-StarshipTheme -Option AllScope -ErrorAction SilentlyContinue
