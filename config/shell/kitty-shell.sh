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
# Server di produzione: nome che inizia con rcu-device- (cambialo con
# KITTY_PROD_PATTERN). Finché resti collegato la tab diventa rossa con "⚠"
# nel titolo e lo sfondo rossiccio.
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

# Uso: _ssh_wrap HOST comando...
_ssh_wrap() {
  local host=$1; shift
  if [[ -z "${KITTY_WINDOW_ID:-}" || ! "$host" =~ $PROD_PATTERN ]]; then "$@"; return; fi
  local w="window_id:$KITTY_WINDOW_ID" rc
  kitten @ set-tab-color --match "$w" active_bg=#f7768e active_fg=#16161e inactive_bg=#5c2a35 inactive_fg=#f7768e
  kitten @ set-tab-title --match "$w" "⚠ $host"
  kitten @ set-colors    --match "id:$KITTY_WINDOW_ID" background=#26141b
  "$@"; rc=$?
  kitten @ set-colors    --match "id:$KITTY_WINDOW_ID" --reset
  kitten @ set-tab-title --match "$w" ""
  kitten @ set-tab-color --match "$w" active_bg=NONE active_fg=NONE inactive_bg=NONE inactive_fg=NONE
  return $rc
}

# s    = kitten ssh: porta sul server config, scorciatoie e split sullo stesso host
# ssh  = ssh normale (TERM compatibile), con lo stesso avviso rosso
# Se un dispositivo è molto minimale e "s" non funziona, usa "ssh".
s()   { _ssh_wrap "$(_ssh_host "$@")" kitten ssh "$@"; }
ssh() {
  if [ "${TERM:-}" = xterm-kitty ]; then
    _ssh_wrap "$(_ssh_host "$@")" env TERM=xterm-256color ssh "$@"
  else
    command ssh "$@"
  fi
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
