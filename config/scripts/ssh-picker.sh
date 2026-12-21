#!/usr/bin/env bash
# Scegli uno o più server da ~/.ssh/config (Ctrl+Shift+S).
#   Invio su un server       -> nuova tab
#   Tab su più server, Invio -> una tab con tutti i server in griglia
#                               (poi Ctrl+Shift+B per scrivere in tutti insieme)
# Compatibile con bash 3.2 (macOS). Pattern produzione: KITTY_PROD_PATTERN.
PROD="${KITTY_PROD_PATTERN:-^rcu-device-}"
ESC=$(printf '\033')
# Percorsi di riserva: Homebrew, ~/.local/bin e i comandi di kitty (kitten)
PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin:$HOME/.local/kitty.app/bin:/Applications/kitty.app/Contents/MacOS:$HOME/Applications/kitty.app/Contents/MacOS"
export PATH

hosts=$(awk 'tolower($1)=="host"{for(i=2;i<=NF;i++) if($i !~ /[*?!]/) print $i}' \
          ~/.ssh/config ~/.ssh/config.d/* 2>/dev/null | sort -u)
if [ -z "$hosts" ]; then
  echo "Nessun host trovato in ~/.ssh/config (esempio: examples/ssh_config.example nella repo)"
  printf 'Premi Invio per chiudere...'; read -r _; exit 0
fi
if ! command -v fzf >/dev/null 2>&1; then
  echo "Serve fzf (install.sh lo propone; oppure: brew install fzf / sudo apt install fzf)"
  printf 'Premi Invio per chiudere...'; read -r _; exit 1
fi

sel=$(printf '%s\n' "$hosts" |
  awk -v p="$PROD" '{ if ($0 ~ p) printf "\033[1;31m%s\033[0m  \033[31m⚠ produzione\033[0m\n", $0; else print $0 }' |
  fzf --ansi -m --reverse --prompt='SSH > ' \
      --header=$'Invio: apri · Tab: seleziona più server · Esc: annulla\n' \
      --preview 'ssh -G {1} 2>/dev/null | grep -Ei "^(hostname|user|port|proxyjump|identityfile) "' \
      --preview-window=down:6) || exit 0
list=$(printf '%s\n' "$sel" | sed "s/${ESC}\[[0-9;]*m//g" | awk 'NF{print $1}')
[ -z "$list" ] && exit 0

# La connessione passa dalla funzione "s" di kitty-shell.sh, nella shell dell'utente
sh_bin="${SHELL:-bash}"
case "$(basename "$sh_bin")" in bash|zsh) ;; *) sh_bin=bash ;; esac
title() { if [[ "$1" =~ $PROD ]]; then echo "⚠ $1"; else echo "$1"; fi; }
open_in() {  # open_in HOST [opzioni di launch...]
  local h=$1; shift
  # shellcheck disable=SC2016  # $1 e $0 li espande la shell lanciata, non questa
  kitten @ launch "$@" --title "$(title "$h")" "$sh_bin" -ic 's "$1"; exec "$0"' "$sh_bin" "$h"
}

count=$(printf '%s\n' "$list" | wc -l | tr -d ' ')
first=$(printf '%s\n' "$list" | head -n 1)
if [ "$count" -eq 1 ]; then
  open_in "$first" --type=tab --tab-title "$first" >/dev/null
else
  wid=$(open_in "$first" --type=tab --tab-title "gruppo ($count)")
  printf '%s\n' "$list" | tail -n +2 | while IFS= read -r h; do
    open_in "$h" --match "window_id:$wid" --location=split >/dev/null
  done
  kitten @ goto-layout --match "window_id:$wid" grid
fi
