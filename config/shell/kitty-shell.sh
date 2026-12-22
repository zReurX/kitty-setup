# kitty-shell.sh: funzioni e alias per lavorare in kitty. Funziona in bash e zsh.
# install.sh aggiunge a ~/.bashrc e ~/.zshrc:  . ~/.config/kitty/shell/kitty-shell.sh

case $- in *i*) ;; *) return 0 ;; esac   # solo shell interattive

if [ -n "${ZSH_VERSION:-}" ]; then _ks_sh=zsh; else _ks_sh=bash; fi

# --- Cronologia (bash): più grande, senza duplicati, condivisa tra le tab ---
if [ "$_ks_sh" = bash ]; then
  HISTSIZE=100000
  HISTFILESIZE=200000
  HISTCONTROL=ignoreboth:erasedups
  HISTTIMEFORMAT='%F %T  '
  shopt -s histappend cmdhist
  case "${PROMPT_COMMAND:-}" in
    *"history -a"*) ;;
    *) PROMPT_COMMAND="history -a; history -n${PROMPT_COMMAND:+; $PROMPT_COMMAND}" ;;
  esac
fi

# --- SSH ---------------------------------------------------------------
# Finché resti collegato la tab cambia colore e lo sfondo si tinge:
#   rosso    dispositivi dei clienti: dev, oppure nomi che iniziano con rcu-device-
#            (pattern: KITTY_PROD_PATTERN)
#   arancio  qualsiasi altro ssh/s, per esempio un IP diretto dal cliente o in ufficio
PROD_PATTERN="${KITTY_PROD_PATTERN:-^rcu-device-}"
unalias s ssh 2>/dev/null

# Trova l'host tra gli argomenti di ssh (salta le opzioni, toglie utente@)
_ssh_host() {
  local a skip=
  for a in "$@"; do
    if [ -n "$skip" ]; then skip=; continue; fi
    case $a in
      -[BbcDEeFIiJLlmOoPpQRSWw]) skip=1 ;;
      -*) ;;
      *) a=${a#ssh://}; a=${a##*@}; echo "${a%%:*}"; return ;;
    esac
  done
}

# Uso: _ssh_wrap rosso|arancio TITOLO comando...
_ssh_wrap() {
  local col=$1 title=$2; shift 2
  if [ -z "${KITTY_WINDOW_ID:-}" ]; then "$@"; return; fi
  local w="window_id:$KITTY_WINDOW_ID" a=#ff9e64 i=#5c3a22 b=#231a14 m="◆" rc
  [ "$col" = rosso ] && { a=#f7768e; i=#5c2a35; b=#26141b; m="⚠"; }
  kitten @ set-tab-color --match "$w" active_bg=$a active_fg=#16161e inactive_bg=$i inactive_fg=$a
  kitten @ set-tab-title --match "$w" "$m $title"
  kitten @ set-colors    --match "id:$KITTY_WINDOW_ID" background=$b
  "$@"; rc=$?
  kitten @ set-colors    --match "id:$KITTY_WINDOW_ID" --reset
  kitten @ set-tab-title --match "$w" ""
  kitten @ set-tab-color --match "$w" active_bg=NONE active_fg=NONE inactive_bg=NONE inactive_fg=NONE
  return $rc
}

# Uso: _ssh_go HOST comando... (colore e titolo dall'host)
_ssh_go() {
  local h=$1; shift
  if [ -z "$h" ]; then "$@"; return; fi     # es. ssh -V: niente colori
  if [[ "$h" =~ $PROD_PATTERN ]]; then _ssh_wrap rosso "$h" "$@"; else _ssh_wrap arancio "$h" "$@"; fi
}

# s    = kitten ssh: porta sul server config, scorciatoie e split sullo stesso host
# ssh  = ssh normale (TERM compatibile), con gli stessi colori
# Se un dispositivo è molto minimale e "s" non funziona, usa "ssh".
s()   { _ssh_go "$(_ssh_host "$@")" kitten ssh "$@"; }
ssh() {
  if [ "${TERM:-}" = xterm-kitty ]; then
    _ssh_go "$(_ssh_host "$@")" env TERM=xterm-256color ssh "$@"
  else
    command ssh "$@"
  fi
}

# Tunnel verso le applicazioni dei dispositivi, aperti da dev e trova: mentre sei collegato le
# raggiungi dal Mac su http://localhost:PORTA. Formato: porta_dispositivo:porta_mac:nome
# (variabile KITTY_DEV_APPS). Si aprono solo per i servizi in ascolto sul dispositivo.
# Con "lan" tra gli argomenti (dev 2250 lan; variabile lan di dev e trova) = tunnel raggiungibili anche dalla rete locale (tutte le interfacce, VPN compresa)
KITTY_DEV_APPS=${KITTY_DEV_APPS:-"80:8080:web 3000:3000:WeightIT 3001:3001:SelfOperator 5005:5005:AutomationService 5001:5001:PLC-middleware 3400:3400:Device-Manager 1984:1984:go2rtc"}
_DEV_CM="$HOME/.ssh/rcu-cm"   # connessioni principali (una per dispositivo) e loro descrizione

# Connessione principale (ControlMaster) verso un dispositivo: è nostra, non di kitten ssh, così
# chiede la password una volta e la chiudiamo noi. Uso: _dev_cm SOCK TITOLO PERSISTENZA args-ssh...
# PERSISTENZA = secondi che resta aperta dopo l'ultima sessione (2, o di più se fa da ponte).
_dev_cm() {
  local sock=$1 title=$2 keep=$3; shift 3
  mkdir -p "$_DEV_CM" && chmod 700 "$_DEV_CM"
  command ssh -S "$sock" -O check x >/dev/null 2>&1 && return 0
  command ssh -f -N -o ControlMaster=yes -o ControlPersist="$keep" -S "$sock" "$@" || {
    echo "Collegamento non riuscito: vedi l'errore qui sopra (VPN, porta o utente)."; return 255; }
  printf '%s\n' "$title" > "$sock.info"
}

# Tunnel solo per le applicazioni in ascolto sul dispositivo (ss, o netstat sui sistemi vecchi)
_dev_tunnels() {
  local sock=$1 open spec r l n p bind=localhost
  [ -n "${lan:-}" ] && bind="*"
  open=" $(command ssh -S "$sock" x '(ss -ltnH || netstat -ltn) 2>/dev/null' </dev/null |
           awk '{ n = split($4, a, ":"); if (a[n] ~ /^[0-9]+$/) print a[n] }' | sort -un | tr '\n' ' ')"
  for spec in $(echo "$KITTY_DEV_APPS"); do
    r=${spec%%:*}; l=${spec#*:}; n=${l#*:}; l=${l%%:*}
    [[ "$open" == *" $r "* ]] || continue
    # Porta del Mac occupata (es. un altro dispositivo aperto): stessa +10000, poi +20000
    for p in "$l" $((l + 10000)) $((l + 20000)); do
      [ "$p" -gt 65535 ] && continue
      nc -z 127.0.0.1 "$p" >/dev/null 2>&1 && continue
      if command ssh -S "$sock" -O forward -L "${bind}:${p}:localhost:${r}" x >/dev/null 2>&1; then
        if [ "$p" = "$l" ]; then printf '   %-20s http://localhost:%s\n' "$n" "$p"
        else printf '   %-20s http://localhost:%s  (la %s sul Mac è occupata)\n' "$n" "$p" "$l"; fi
        printf '%s %s\n' "$p" "$n" >> "$sock.info"
      fi
      break
    done
  done
  [ "$(wc -l < "$sock.info")" -gt 1 ] || { echo "   nessuna applicazione in ascolto: nessun tunnel"; return 0; }
  [ "$bind" = "*" ] && echo "   aperti alla rete locale, stesse porte su: $( (hostname -I 2>/dev/null || ifconfig | awk '/inet / { print $2 }') |
    tr ' ' '\n' | awk '/^[0-9.]+$/ && !/^127\./' | tr '\n' ' ')"
  return 0
}

# Uso: _dev_open COLORE TITOLO ETICHETTA argomenti-ssh... (host compreso)
# Sessione sul dispositivo con i suoi tunnel; tutto si chiude 2 secondi dopo l'ultima sessione.
# Ricollegarsi mentre è ancora aperto riusa connessione e tunnel (stesse porte, niente password).
_dev_open() {
  local col=$1 title=$2 sock="$_DEV_CM/$3"; shift 3
  if command ssh -S "$sock" -O check x >/dev/null 2>&1 && [ "$(wc -l < "$sock.info")" -gt 1 ]; then
    echo "   connessione già aperta: stessi tunnel (vedi: tunnel)"
    [ -n "${lan:-}" ] && ! head -1 "$sock.info" | grep -q 'LAN$' &&
      echo "   ATTENZIONE: tunnel solo su localhost. Per la rete locale chiudila con: tunnel, poi ricollegati"
  else
    [ -n "${lan:-}" ] && title="$title · LAN"
    _dev_cm "$sock" "$title" 2 "$@" || return 255
    printf '%s\n' "$title" > "$sock.info"   # anche se era aperta come ponte, senza tunnel
    _dev_tunnels "$sock"
  fi
  # La sessione viaggia sulla connessione principale: niente secondo login, niente condivisione di kitten
  _ssh_wrap "$col" "$title" kitten ssh --kitten share_connections=no -o ControlPath="$sock" -o ControlMaster=no "$@"
}

# tunnel = connessioni aperte da dev/trova con i loro tunnel; Invio chiude quelle scelte (Tab = più d'una)
tunnel() {
  local f sock list sel
  [ -n "${ZSH_VERSION:-}" ] && setopt localoptions nullglob   # zsh: nessun file = nessun errore
  for f in "$_DEV_CM"/*.info; do
    [ -e "$f" ] || continue
    sock=${f%.info}
    if command ssh -S "$sock" -O check x >/dev/null 2>&1; then
      list+="$(basename "$sock")  $(head -1 "$f")  $(tail -n +2 "$f" | awk '{ printf "· %s :%s ", $2, $1 }')"$'\n'
    else
      rm -f -- "$f" "$sock"   # connessione già chiusa: tolgo i resti
    fi
  done
  [ -z "$list" ] && { echo "Nessun tunnel aperto."; return 0; }
  if [ ! -t 1 ] || ! command -v fzf >/dev/null; then printf '%s' "$list"; return 0; fi
  sel=$(printf '%s' "$list" | fzf -m --reverse --prompt='Tunnel > ' \
          --header=$'Invio: chiudi (con i suoi tunnel) · Tab: più di uno · Esc: esci\n') || return 0
  printf '%s\n' "$sel" | while read -r f _; do
    command ssh -S "$_DEV_CM/$f" -O exit x 2>/dev/null && echo "Chiuso: $f"
  done
}

# dev = dispositivo dietro il gateway VPN: la porta X del gateway porta alla 22 del dispositivo.
# Uso: dev porta [utente] [lan]   es. dev 2212 · dev 2240 metricode
#      dev IP [utente] [lan]      dispositivo nella rete in cui sei, senza passare dal gateway
# L'utente si ricorda per ogni dispositivo: dalla seconda volta basta la porta (predefinito pi).
# Il dispositivo si riconosce dalla sua chiave SSH, non dalla porta né da un nome: la porta
# può passare a un altro cliente e i nomi (rcu-device-self...) si ripetono tra i clienti.
# File: ~/.ssh/known_hosts_rcu (chiavi) e ~/.ssh/rcu_users (utenti). Gateway: KITTY_DEV_GATEWAY.
# Imposta nel chiamante id, user e ba (argomenti ssh verso il dispositivo dietro la porta).
_dev_id() {
  local port=$1 gw="${KITTY_DEV_GATEWAY:-192.168.60.10}" key users="$HOME/.ssh/rcu_users"
  user=$2
  # Una sola connessione e un solo tipo di chiave: OpenSSH 9.8+ blocca per un po' chi apre
  # troppe connessioni senza login, e dal gateway arrivano tutti i colleghi.
  # Le righe "# host SSH-2.0-..." sono la versione, non la chiave: OpenSSH 10 le stampa anche su stdout
  key=$(ssh-keyscan -T 5 -t ed25519 -p "$port" "$gw" 2>/dev/null | awk '$1 !~ /^#/ { print $3; exit }')
  if [ -z "$key" ]; then echo "Nessuna risposta da $gw:$port: VPN o rete attiva? Indirizzo e porta giusti?"; return 255; fi
  id="rcu-$(printf '%s' "$key" | cksum | cut -d' ' -f1)"   # stesso dispositivo = stesso id
  _dev_user "$id"
  ba=(-p "$port" -l "$user" -o HostName="$gw" -o HostKeyAlias="$id" -o UserKnownHostsFile="$HOME/.ssh/known_hosts_rcu"
      -o HashKnownHosts=no -o StrictHostKeyChecking=accept-new -o ConnectTimeout=5 "$id")
}

# Utente per il dispositivo ID: quello dato (e lo ricorda), o quello ricordato, o pi
_dev_user() {
  local users="$HOME/.ssh/rcu_users"
  if [ -n "$user" ]; then
    { grep -v "^$1 " "$users" 2>/dev/null; echo "$1 $user"; } > "$users.tmp" && mv "$users.tmp" "$users"
  else
    user=$(awk -v id="$1" '$1 == id { print $2 }' "$users" 2>/dev/null); user=${user:-pi}
  fi
}

dev() {
  local id user a lan=""; local -a ba args
  for a in "$@"; do if [ "$a" = lan ]; then lan=1; else args+=("$a"); fi; done
  set -- "${args[@]}"
  if [[ "${1:-}" =~ ^[0-9]+(\.[0-9]+){3}$ ]]; then
    local KITTY_DEV_GATEWAY=$1   # stesso giro del gateway, ma dritto sulla 22 del dispositivo
    _dev_id 22 "${2:-}" || return
    echo "→ $1, utente $user"
    _dev_open arancio "$1 · $user" "$id" "${ba[@]}"
    return
  fi
  if [[ ! "${1:-}" =~ ^[0-9]+$ ]]; then
    echo "Uso: dev porta|IP [utente] [lan]   (utente: pi o metricode; si ricorda per ogni dispositivo)"
    return 2
  fi
  _dev_id "$1" "${2:-}" || return
  echo "→ porta $1, utente $user"
  _dev_open rosso "VPN $1 · $user" "$id" "${ba[@]}"
}

# trova = dispositivi con SSH aperto in una rete, poi ti colleghi scegliendo dall'elenco.
#   trova                  rete del Mac (/24), collegamento diretto (arancio)
#   trova 192.168.1.0/24   un'altra rete del Mac
#   trova PORTA [utente] [rete]
#                          dal dispositivo dietro la porta PORTA del gateway VPN (il "ponte"): cerca
#                          nella sua rete e ti collega al dispositivo scelto passando da lui (rosso).
#                          Sul ponte non si copia niente: lo script gli arriva via SSH e gira in memoria.
# Con "lan" in fondo i tunnel sono aperti anche alla rete locale.
# Per ogni dispositivo mostra nome e versione SSH/sistema senza collegarti.
trova() {
  local net ip rows sel user def id tid bsock a bu="" lan=""; local -a ba args
  for a in "$@"; do if [ "$a" = lan ]; then lan=1; else args+=("$a"); fi; done
  set -- "${args[@]}"
  net=${1:-}
  local scan="$HOME/.config/kitty/scripts/trova-ssh.py"
  command -v fzf >/dev/null || { echo "Serve fzf (brew install fzf / sudo apt install fzf)"; return 1; }
  if [[ "$net" =~ ^[0-9]+$ ]]; then
    net=""; for a in "${@:2}"; do case $a in *[./]*) net=$a ;; *) bu=$a ;; esac; done
    _dev_id "$1" "$bu" || return
    bsock="$_DEV_CM/$id"
    echo "→ ponte: porta $1, utente $user"
    # Resta aperta 2 minuti oltre l'ultimo uso: il tempo di scegliere, poi la tiene viva il collegamento
    _dev_cm "$bsock" "VPN $1 · $user (ponte)" 120 "${ba[@]}" || return 255
    net=${net:-$(command ssh -S "$bsock" x 'if command -v ip >/dev/null; then ip -4 -o addr show scope global |
        awk '\''$2 !~ /^(docker|br-|veth|tun|wg|tailscale|zt)/ { sub(/\/.*/, "", $4); print $4 }'\''
        else hostname -I | tr " " "\n"; fi' </dev/null | awk -F. 'NF == 4 { printf "%s%s.%s.%s.0/24", s, $1, $2, $3; s = "," }')}
    [ -z "$net" ] && { echo "Non trovo la rete del ponte: usa  trova $1 192.168.10.0/24"; return 1; }
    echo "Cerco dal ponte in $net..."
    rows=$(command ssh -S "$bsock" x "command -v python3 >/dev/null || { echo 'Sul ponte manca python3' >&2; exit 1; }
                                     python3 - --info '$net'" < "$scan") || return 1
    # Il ponte stesso compare nell'elenco: lo segno
    ip=" $(command ssh -S "$bsock" x 'hostname -I 2>/dev/null' </dev/null) "
    rows=$(printf '%s\n' "$rows" | awk -F'\t' -v me="$ip" '$1 != "" { n = $2; if (index(me, " " $1 " ")) n = n " (ponte)"
                                                          printf "%-15s  %-30s %s\n", $1, n, $3 }')
  else
    command -v python3 >/dev/null || { echo "Serve python3"; return 1; }
    if [ -z "$net" ]; then
      # shortcut: assume una /24 sull'interfaccia principale; per reti diverse passa la rete a mano
      ip=$(ipconfig getifaddr "$(route -n get default 2>/dev/null | awk '/interface:/{print $2}')" 2>/dev/null ||
           hostname -I 2>/dev/null | awk '{print $1}')
      [ -z "$ip" ] && { echo "Non trovo la rete: usa  trova 192.168.1.0/24"; return 1; }
      net="${ip%.*}.0/24"
    fi
    echo "Cerco dispositivi con SSH (porta 22) in $net..."
    # Connessioni in parallelo alla porta 22 (circa 2-3 secondi per una /24); finisce prima che
    # parta fzf, così nessuno dei due altera il terminale dell'altro (prima non vedevi cosa scrivevi).
    rows=$(python3 "$scan" "$net" </dev/null) || return 1
    [ -n "$rows" ] && echo "Trovati $(printf '%s\n' "$rows" | wc -l | tr -d ' '), leggo i nomi..."
    # Nome: mDNS (nome.local, es. Raspberry), poi DNS della rete. In parallelo, ~2 secondi al massimo
    [ -n "$rows" ] && rows=$(printf '%s\n' "$rows" | xargs -P 32 -n 1 sh -c '
          ip=$1
          n=$(dig +short +time=1 +tries=1 -x "$ip" @224.0.0.251 -p 5353 2>/dev/null | grep -v "^;" | head -1)
          [ -z "$n" ] && n=$(dig +short +time=1 +tries=1 -x "$ip" 2>/dev/null | grep -v "^;" | head -1)
          [ -z "$n" ] && { set -- $(getent hosts "$ip" 2>/dev/null); n=${2:-}; }
          b=$(ssh-keyscan -T 2 -t ed25519 "$ip" 2>&1 | sed -n "s/^# [^ ]* SSH-2.0-//p" | head -1)
          n=${n%.}; printf "%-15s  %-30s %s\n" "$ip" "${n:--}" "$b"' _)
  fi
  [ -z "$rows" ] && { echo "Nessun dispositivo con SSH in $net"; return 0; }
  sel=$(printf '%s\n' "$rows" | sort -t. -k1,1n -k2,2n -k3,3n -k4,4n |
        fzf --reverse --prompt='SSH > ' --header=$'IP               nome                           SSH · sistema\nInvio: collegati · Esc: annulla') || return 0
  ip=${sel%% *}
  if [ -z "$bsock" ]; then
    printf 'Utente [pi]: '; read -r user
    _dev_open arancio "$ip · ${user:-pi}" "$ip" -o ConnectTimeout=5 "${user:-pi}@$ip"
    return
  fi
  # Collegamento al dispositivo scelto passando dal ponte (ProxyJump sulla sua connessione): il login
  # è del Mac, con la tua chiave. Gli IP di produzione si ripetono tra i clienti, quindi chiave e
  # utente si ricordano per ponte + IP.
  tid="$id-$ip"; user=""; _dev_user "$tid"; def=$user
  printf 'Utente [%s]: ' "$def"; read -r user
  if [ -n "$user" ]; then _dev_user "$tid"; else user=$def; fi
  # Nome corto per la connessione: macOS non accetta percorsi di socket oltre ~100 caratteri
  _dev_open rosso "VPN ${1} → $ip · $user" "rcu-$(printf '%s' "$tid" | cksum | cut -d' ' -f1)" -l "$user" -o ProxyCommand="ssh -S '$bsock' -W %h:%p x" \
    -o HostKeyAlias="$tid" -o UserKnownHostsFile="$HOME/.ssh/known_hosts_rcu" -o HashKnownHosts=no \
    -o StrictHostKeyChecking=accept-new -o ConnectTimeout=10 "$ip"
}

if [ "$_ks_sh" = bash ]; then
  complete -F _known_hosts s 2>/dev/null
elif command -v compdef >/dev/null 2>&1; then
  compdef s=ssh
fi

# --- Scorciatoie kitty dalla shell -------------------------------------
alias icat='kitten icat'                        # mostra immagini nel terminale
alias kdiff='kitten diff'                       # diff side-by-side con colori
alias clip='kitten clipboard'                   # cmd | clip  copia (funziona anche via SSH)
alias kpaste='kitten clipboard --get-clipboard' # incolla dagli appunti
alias kh='"$HOME"/.config/kitty/scripts/palette.sh --print | less -R'  # elenco scorciatoie
tt()  { kitten @ set-tab-title "$*"; }          # tt backend   rinomina la tab
tn()  { kitten @ set-window-title --match "id:$KITTY_WINDOW_ID" "$*"; }  # tn database  rinomina lo split
vs()  { kitten @ launch --location=vsplit --cwd=current "$@" >/dev/null; }  # vs htop
hs()  { kitten @ launch --location=hsplit --cwd=current "$@" >/dev/null; }

# --- Utilità -----------------------------------------------------------
alias ..='cd ..'
alias ...='cd ../..'
alias myip='curl -s https://ifconfig.me; echo'
alias serve='python3 -m http.server'            # condivide la cartella sulla porta 8000
if command -v ss >/dev/null 2>&1; then alias ports='ss -tulpn'
else alias ports='lsof -iTCP -sTCP:LISTEN -n -P'; fi
mkcd() { mkdir -p "$1" && cd "$1" || return; }
extract() {
  case "$1" in
    *.tar.gz|*.tgz)   tar xzf "$1" ;;
    *.tar.xz)         tar xJf "$1" ;;
    *.tar.bz2)        tar xjf "$1" ;;
    *.tar)            tar xf  "$1" ;;
    *.zip)            unzip   "$1" ;;
    *.gz)             gunzip  "$1" ;;
    *.7z)             7z x    "$1" ;;
    *) echo "extract: formato non riconosciuto: $1" >&2; return 1 ;;
  esac
}

# --- Strumenti, attivati solo se installati -----------------------------
if command -v fzf >/dev/null 2>&1; then
  eval "$(fzf "--$_ks_sh" 2>/dev/null)"
  export FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS:---reverse --height=40% --border}"
fi
command -v zoxide   >/dev/null 2>&1 && eval "$(zoxide init "$_ks_sh")"   # z progetto / zi
command -v starship >/dev/null 2>&1 && eval "$(starship init "$_ks_sh")"
command -v batcat   >/dev/null 2>&1 && alias bat='batcat'
command -v fdfind   >/dev/null 2>&1 && alias fd='fdfind'
unset _ks_sh
