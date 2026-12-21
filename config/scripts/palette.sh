#!/usr/bin/env bash
# Palette dei comandi kitty: cerchi una scorciatoia e con Invio la esegui.
#   palette.sh ID_FINESTRA            tutte le voci   (Ctrl+Shift+P)
#   palette.sh ID_FINESTRA Snippet    solo gli snippet (Ctrl+Shift+X)
#   palette.sh --print                elenco a colori  (comando kh)
# Nella palette ← e → scorrono le categorie (serve fzf 0.47 o più recente).
DIR="$(cd "$(dirname "$0")" && pwd)"
DB="$DIR/../comandi.txt"
# Percorsi di riserva: Homebrew, ~/.local/bin e i comandi di kitty (kitten)
PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin:$HOME/.local/kitty.app/bin:/Applications/kitty.app/Contents/MacOS:$HOME/Applications/kitty.app/Contents/MacOS"
export PATH

# Una riga per voce: testo colorato <TAB> azione
# render CATEGORIA MODO GRUPPO: CATEGORIA filtra la colonna 1 (Snippet), GRUPPO quella mostrata
render() {
  awk -F' *¦ *' -v only="$1" -v mode="$2" -v group="$3" '
    function vis(s,  c) { c = s; gsub(/\033\[[0-9;]*m/, "", c); return length(c) }
    function pad(s, w) { while (vis(s) < w) s = s " "; return s }
    function cap(k) { return "\033[48;5;238;38;5;231;1m " k " \033[0m" }
    function caps(k,   n, w, i, j, m, t, out) {
      # Comandi della shell (non tasti): testo ciano, niente tasti disegnati
      if (k !~ /^(Ctrl|Alt|Shift|F[0-9]+)/) return "\033[1;36m" k "\033[0m"
      n = split(k, w, / /); out = ""
      for (i = 1; i <= n; i++) {
        if (w[i] == ">" || w[i] == "/") { out = out "\033[90m" w[i] "\033[0m "; continue }
        m = split(w[i], t, /\+/)
        if (t[m] == "") { m--; t[m] = t[m] "+" }   # tasto "+" finale
        for (j = 1; j <= m; j++) out = out (j > 1 ? "\033[90m+\033[0m" : "") cap(t[j])
        out = out " "
      }
      return out
    }
    BEGIN {
      col["Split"] = "34"; col["Tab"] = "35"; col["SSH"] = "31"; col["Output"] = "32"
      col["Selezione"] = "33"; col["Varie"] = "37"; col["Shell"] = "36"; col["Snippet"] = "93"
    }
    /^#/ || NF < 3 { next }
    {
      cat = $1; keys = $2; desc = $3; act = (NF >= 4 ? $4 : "")
      # Negli snippet la 4ª colonna è il gruppo (Rete, Screen...), mostrato come categoria
      grp = cat; if (cat == "Snippet" && act != "") grp = act
      if (only != "" && cat != only) next
      if (group != "" && grp != group) next
      c = (cat == "Snippet" ? "93" : (col[cat] ? col[cat] : "37"))
      if (mode == "cats") { if (!(grp in seen)) { seen[grp]; print grp }; next }
      if (cat == "Snippet") { act = "send:" desc; k = " \033[1;93m" keys "\033[0m"; d = "\033[37m" desc "\033[0m" }
      else { k = caps(keys); d = desc }
      if (mode == "print") {
        if (grp != last) { printf "\n \033[1;%sm━━ %s \033[0m\n", c, toupper(grp); last = grp }
        printf "   %s %s\n", pad(k, 34), d
      } else {
        # ▶ esegue una azione di kitty, ✎ scrive il comando nel terminale, · solo promemoria
        dot = (act == "" ? "\033[90m·\033[0m" : (cat == "Snippet" ? "\033[93m✎\033[0m" : "\033[32m▶\033[0m"))
        printf "%s %s %s %s\t%s\n", dot, pad("\033[" c "m" grp "\033[0m", 10), pad(k, 34), d, act
      }
    }' "$DB"
}

# Intestazione: elenco delle categorie con quella attiva evidenziata, poi la legenda
header() {
  { echo "Tutte"; render "$1" cats; } | awk -v cur="${2:-Tutte}" '
    { printf "%s", ($0 == cur ? "\033[7;1m " $0 " \033[0m" : " \033[90m" $0 "\033[0m") }
    END { printf "\n\033[90m← → categoria · scrivi per cercare · Invio: ▶ esegue, ✎ scrive nel terminale · Esc chiude\033[0m\n" }'
}

# Azioni fzf per passare alla categoria precedente o successiva: step +1|-1 CATEGORIA PROMPT
if [ "$1" = "--step" ]; then
  cur="${4% > }"
  next=$({ echo "Tutte"; render "$3" cats; } | awk -v cur="$cur" -v d="$2" '
    { c[NR - 1] = $0; if ($0 == cur) i = NR - 1 } END { print c[(i + d + NR) % NR] }')
  g="$next"; [ "$g" = Tutte ] && g=""
  printf 'change-prompt(%s > )+reload(%q --list %q %q)+change-header:%s' \
    "$next" "$0" "$3" "$g" "$(header "$3" "$next")"
  exit 0
fi
[ "$1" = "--list" ] && { render "$2" "" "$3"; exit 0; }

if [ "$1" = "--print" ]; then
  printf '\n \033[1mKITTY · SCORCIATOIE E COMANDI\033[0m   (Ctrl+Shift+P per cercarle ed eseguirle)\n'
  render "$2" print
  echo
  exit 0
fi

if ! command -v fzf >/dev/null 2>&1; then
  echo "Per la palette serve fzf, che non trovo."
  echo "Installalo con:  brew install fzf   (Linux: sudo apt install fzf)"
  printf 'Premi Invio per chiudere...'; read -r _; exit 1
fi
target="$1"; only="$2"
# ← → tra le categorie solo con fzf 0.47+ (transform e $FZF_PROMPT); prima resta la ricerca semplice
nav=()
if fzf --version | awk '{ split($1, v, "."); exit !(v[1] > 0 || v[2] >= 47) }'; then
  step="$(printf '%q --step' "$0")"
  nav=(--header="$(header "$only")" --header-first
       --bind="right:transform:$step +1 $(printf %q "$only") \"\$FZF_PROMPT\""
       --bind="left:transform:$step -1 $(printf %q "$only") \"\$FZF_PROMPT\"")
else
  nav=(--header=$'Scrivi per cercare · Invio: ▶ esegue, ✎ scrive nel terminale · Esc: chiudi\n')
fi
# --cycle: da cima con ↑ si arriva in fondo, senza scorrere tutta la lista
sel=$(render "$only" | fzf --ansi --reverse --no-sort --exact -i --cycle --delimiter=$'\t' --with-nth=1 \
        --prompt='Tutte > ' "${nav[@]}" \
        --preview='printf "%s" {2}' --preview-window=down:2:wrap) || exit 0
action="${sel#*$'\t'}"
[ -z "$action" ] && exit 0          # voce solo informativa

case "$action" in
  send:*)
    # Scrive il comando nella finestra da cui hai aperto la palette, senza Invio
    kitten @ send-text --match "id:$target" -- "${action#send:}" ;;
  *)
    # Esegue l'azione dopo la chiusura della palette, così agisce sulla finestra giusta.
    # nohup: il processo sopravvive alla chiusura della palette (setsid non c'è su macOS)
    nohup sh -c 'sleep 0.2; set -f; kitten @ action $1' _ "$action" >/dev/null 2>&1 &
    disown 2>/dev/null ;;
esac
