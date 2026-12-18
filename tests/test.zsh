#!/usr/bin/env zsh
# Run: zsh tests/test.zsh   (needs starship on PATH for the full matrix)
emulate -L zsh
ROOT="${${(%):-%x}:A:h:h}"
source "$ROOT/shell/prompt.zsh"
T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
fails=0

ok() { # desc, [!] command...
  local d="$1" want=0; shift
  [[ "$1" == "!" ]] && { want=1; shift; }
  "$@" >/dev/null 2>&1; local rc=$?
  if (( (rc != 0) == want )); then print -P "%F{green}ok%f   $d"; else print -P "%F{red}FAIL%f $d"; (( fails++ )); fi
}
no() { local d="$1"; shift; ok "$d" ! "$@"; }
ribbon_env() { (cd "$1" && HOME="${HOME_OVERRIDE:-$HOME}" STARSHIP_CONFIG="${2:-/dev/null}" "$ROOT/bin/ribbon" env); }
has() { ribbon_env "$@" | grep -qx "export $3=1"; }

# --- ribbon env: adjacency, skipping inactive modules
mkdir $T/p; touch $T/p/Cargo.toml $T/p/bun.lock $T/p/package-lock.json
ok "start cap on first active (rust)"  has $T/p /dev/null RIBBON_START_rust
no "no start cap on bun"               has $T/p /dev/null RIBBON_START_bun
ok "rust→bun adjacent"                 has $T/p /dev/null RIBBON_rust_bun
no "rust→node skipped (bun between)"   has $T/p /dev/null RIBBON_rust_node
ok "node→time adjacent"                has $T/p /dev/null RIBBON_node_time

# --- disabled modules drop out of the chain
printf '[time]\ndisabled = true\n[bun]\ndisabled = true\n' > $T/cfg.toml
no "disabled bun has no cap"           has $T/p $T/cfg.toml RIBBON_rust_bun
ok "rust→node once bun disabled"       has $T/p $T/cfg.toml RIBBON_rust_node
no "disabled time has no cap"          has $T/p $T/cfg.toml RIBBON_node_time

# --- azure follows ~/.azure/azureProfile.json
mkdir -p $T/h/.azure $T/e; touch $T/h/.azure/azureProfile.json
HOME_OVERRIDE=$T/h ok "azure active via ~/.azure" has $T/e /dev/null RIBBON_START_azure
HOME_OVERRIDE=$T/e ok "azure inactive w/o profile" ! has $T/e /dev/null RIBBON_START_azure


# --- prompt.zsh sourcing under nounset (set -u)
ok "prompt.zsh sources under set -u"   zsh -u -c "source $ROOT/shell/prompt.zsh"

# --- assemble validation
no "unknown theme rejected"            prompt_assemble framed nosuchtheme $T/x.toml
no "unknown layout rejected"           prompt_assemble _shared catppuccin_mocha $T/x.toml
ok "good assemble"                     prompt_assemble slanted nord $T/x.toml package
ok "palette set"                       grep -qx 'palette = "nord"' $T/x.toml
ok "disabled applied"                  grep -A1 '^\[package\]' $T/x.toml
ok "no tmp files left"                 test -z "$(ls $T | grep '\.tmp\.')"

# --- bash assemble: portable palette edit (BSD sed has no bare -i)
ok "bash assemble sets palette"        bash -c "source $ROOT/shell/prompt.bash && prompt_assemble lean nord $T/b.toml && grep -qx 'palette = \"nord\"' $T/b.toml"
ok "bash assemble has transient profile" grep -qx 'transient = "$character"' $T/b.toml
bsh() { bash -c "source $ROOT/shell/prompt.bash && STARSHIP_CONFIG=$T/b.toml $*"; }
no "bash unknown theme rejected"       bsh prompt_assemble lean nosuchtheme $T/bx.toml
no "bash _* layout rejected"           bsh prompt_assemble _shared nord $T/bx.toml
no "bash set-prompt fails on bad layout" bsh set-prompt nosuchlayout
no "bash set-theme rejects unknown"    bsh set-theme nosuchtheme
mkdir -p $T/badhome/bin; ln -s $ROOT/presets $T/badhome/presets; printf '#!/bin/sh\nexit 1\n' > $T/badhome/bin/ribbon; chmod +x $T/badhome/bin/ribbon
no "bash fails when ribbon fails"     bash -c "source $ROOT/shell/prompt.bash && STARSHIP_PROMPT_HOME=$T/badhome prompt_assemble slanted nord $T/bad.toml"
no "zsh fails when ribbon fails"      eval 'STARSHIP_PROMPT_HOME=$T/badhome prompt_assemble slanted nord $T/bad.toml'
ok "no config or tmp on ribbon failure" test -z "$(ls $T | grep '^bad\.toml')"
ok "bash set-theme keeps palette"      grep -qx 'palette = "nord"' $T/b.toml

# --- TRAPWINCH: chain to a user handler, no self-chain when re-sourced
ok "user TRAPWINCH chained"            zsh -c "TRAPWINCH() { print -n u; }; source $ROOT/shell/prompt.zsh; source $ROOT/shell/prompt.zsh; [[ \$(TRAPWINCH) == u ]]"
ok "re-source keeps a later wrapper"   zsh -c "source $ROOT/shell/prompt.zsh; functions -c TRAPWINCH w0; TRAPWINCH() { print -n w; w0; }; source $ROOT/shell/prompt.zsh; [[ \$(TRAPWINCH) == w ]]"
no "re-source does not self-chain"     zsh -c "source $ROOT/shell/prompt.zsh; source $ROOT/shell/prompt.zsh; (( \$+functions[_prompt_user_winch] ))"

# --- set-font: catalog, install, Ghostty config edit
sf() { STARSHIP_FONT_DIR=$T/fonts STARSHIP_GHOSTTY_CONFIG=$T/ghostty/config "$ROOT/bin/set-font" "$@"; }
for id in ${(f)"$(cut -f1 $ROOT/fonts/fonts.tsv)"}; do
  ok "font $id has files"              test -n "$(ls $ROOT/fonts/$id/*.(ttf|otf)(N))"
done
no "unknown font rejected"             sf nosuchfont
mkdir -p $T/ghostty; printf 'theme = nord\nfont-family = Iosevka\n# font-family = keep-comment\n' > $T/ghostty/config
ok "set-font geist"                    sf geist
ok "fonts copied"                      test -f $T/fonts/GeistMonoNerdFont-Regular.otf
ok "ghostty family set"                grep -qx 'font-family = "GeistMono Nerd Font"' $T/ghostty/config
ok "ghostty earlier values reset"      grep -qx 'font-family = ""' $T/ghostty/config
no "old font-family removed"           grep -qx 'font-family = Iosevka' $T/ghostty/config
ok "other settings kept"               grep -qx 'theme = nord' $T/ghostty/config
ok "comments kept"                     grep -qx '# font-family = keep-comment' $T/ghostty/config
ok "set-font hack"                     sf hack
ok "switch replaces block"             test "$(grep -c '^font-family = "' $T/ghostty/config)" -eq 2
ok "new family set"                    grep -qx 'font-family = "Hack Nerd Font"' $T/ghostty/config
ok "ghostty backup kept"               test -f $T/ghostty/config.bak
rm -rf $T/ghostty
ok "creates missing ghostty config"    sf fira
ok "new config has family"             grep -qx 'font-family = "FiraCode Nerd Font"' $T/ghostty/config

# --- OS glyphs: Material Design apple matches Windows/Linux height in non-Mono NF v3
ok "macOS glyph is nf-md-apple"        grep -qx $'Macos = "\U000f0035"' $ROOT/presets/_modules.toml

# --- OS symbols: Nerd Font glyphs for common distros (Starship's defaults are emoji)
for f in _modules pills arrows; do
  ok "$f Debian is nf-linux-debian"       grep -qx $'Debian = ""' $ROOT/presets/$f.toml
  ok "$f NixOS is nf-linux-nixos"         grep -qx $'NixOS = ""' $ROOT/presets/$f.toml
done

# --- set-icon: catalog from [os.symbols], state file, [os] format edit
si() { STARSHIP_CONFIG=$T/i.toml XDG_CONFIG_HOME=$T/ixdg "$ROOT/bin/set-icon" "$@"; }
glyph() { "$ROOT/bin/set-icon" --list | awk -F'\t' -v n="$1" '$1 == n { print $2 }'; }
badge() { grep -qF "[ $1 ](\$style)" $T/i.toml; } # badge GLYPH|'$symbol'
arch=$(glyph Arch) nixos=$(glyph NixOS)
ok "icon catalog has Arch glyph"       test -n "$arch"
ok "icon catalog has all symbols"      test "$("$ROOT/bin/set-icon" --list | wc -l)" -eq "$(sed -n '/^\[os.symbols\]/,/^$/p' $ROOT/presets/_modules.toml | grep -c ' = ')"
no "unknown icon rejected"             si nosuchos
for l in slanted pills arrows; do
  rm -rf $T/ixdg
  XDG_CONFIG_HOME=$T/ixdg prompt_assemble $l nord $T/i.toml
  ok "$l starts with \$symbol"         badge '$symbol'
  ok "$l set-icon arch (any case)"     si arch
  ok "$l state file has Arch"          grep -qx Arch $T/ixdg/starship-prompt/icon
  ok "$l format has arch glyph"        badge "$arch"
  ok "$l switch icon"                  si NixOS
  ok "$l format has nixos glyph"       badge "$nixos"
  XDG_CONFIG_HOME=$T/ixdg prompt_assemble $l nord $T/i.toml
  ok "$l assemble keeps icon"          badge "$nixos"
  ok "$l set-icon auto"                si auto
  ok "$l auto restores \$symbol"       badge '$symbol'
done
XDG_CONFIG_HOME=$T/ixdg prompt_assemble lean nord $T/i.toml
ok "lean (no badge) still saves icon"  si Debian
si Arch >/dev/null
ok "bash assemble applies icon"        env XDG_CONFIG_HOME=$T/ixdg bash -c "source $ROOT/shell/prompt.bash && prompt_assemble pills nord $T/ib.toml"
ok "bash config has arch glyph"        grep -qF "[ $arch ](\$style)" $T/ib.toml

# --- transient prompt: mode logic + set-transient state file
ok "always collapses"                  _prompt_transient_collapse always /a /b
ok "same-dir collapses in same dir"    _prompt_transient_collapse same-dir /a /a
no "same-dir keeps first prompt in dir" _prompt_transient_collapse same-dir /a /b
no "off never collapses"               _prompt_transient_collapse off /a /a
ok "assembled config has transient profile" grep -qx 'transient = "$character"' $T/x.toml
st() { STARSHIP_CONFIG=$T/x.toml XDG_CONFIG_HOME=$T/xdg STARSHIP_PROMPT_TRANSIENT= set-transient "$@"; }
no "unknown transient mode rejected"   st sometimes
ok "set-transient same-dir"            st same-dir
ok "state file written"                grep -qx same-dir $T/xdg/starship-prompt/transient
ok "mode loaded"                       test "$_prompt_transient" = same-dir
ok "env overrides state file"          eval 'STARSHIP_CONFIG=$T/x.toml XDG_CONFIG_HOME=$T/xdg STARSHIP_PROMPT_TRANSIENT=always _prompt_transient_load; test "$_prompt_transient" = always'
ok "bad env value falls back to off"   eval 'STARSHIP_CONFIG=$T/x.toml XDG_CONFIG_HOME=$T/nope STARSHIP_PROMPT_TRANSIENT=bogus _prompt_transient_load; test "$_prompt_transient" = off'
printf 'palette = "nord"\n' > $T/old.toml
ok "old config without profile → off"  eval 'STARSHIP_CONFIG=$T/old.toml XDG_CONFIG_HOME=$T/xdg _prompt_transient_load; test "$_prompt_transient" = off'
no "set-transient warns on old config" eval 'STARSHIP_CONFIG=$T/old.toml XDG_CONFIG_HOME=$T/xdg STARSHIP_PROMPT_TRANSIENT= set-transient always'

# --- full matrix through starship
if (( $+commands[starship] )); then
  for l in slanted framed pills arrows lean; do
    for t in ${(f)"$(_prompt_theme_catalog | _prompt_catalog_ids)"}; do
      prompt_assemble $l $t $T/m.toml
      ok "starship accepts $l/$t" test -z "$(cd $T && STARSHIP_CONFIG=$T/m.toml starship prompt 2>&1 >/dev/null </dev/null | grep -i 'warn\|error')"
    done
  done
fi

(( fails )) && { print "$fails failed"; exit 1; }
print "all passed"
