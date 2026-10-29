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


# --- assemble validation
no "unknown theme rejected"            prompt_assemble framed nosuchtheme $T/x.toml
no "unknown layout rejected"           prompt_assemble _shared catppuccin_mocha $T/x.toml
ok "good assemble"                     prompt_assemble slanted nord $T/x.toml package
ok "palette set"                       grep -qx 'palette = "nord"' $T/x.toml
ok "disabled applied"                  grep -A1 '^\[package\]' $T/x.toml
ok "no tmp files left"                 test -z "$(ls $T | grep '\.tmp\.')"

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
