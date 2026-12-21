#!/usr/bin/env bash
# kitty-setup: installa la configurazione di kitty su macOS, Linux e WSL.
#
#   ./install.sh [opzioni]
#   curl -fsSL https://raw.githubusercontent.com/zReurX/kitty-setup/main/install.sh | bash
#   curl -fsSL .../install.sh | bash -s -- --dry-run
#
# Opzioni:
#   --dry-run           mostra cosa farebbe, senza cambiare nulla
#   --uninstall         rimuove la configurazione e ripristina l'ultimo backup
#   --no-install-kitty  non proporre di installare/aggiornare kitty
#   --no-deps           non proporre fzf, python3 e il font
#   --yes, -y           risponde sì a tutte le domande
#   --help, -h          questo aiuto
#
# Compatibile con bash 3.2 (quella di macOS). Exit code: 0 ok, 1 errore, 2 uso errato
# o sistema non supportato.
set -euo pipefail

REPO_URL="${KITTY_SETUP_REPO:-https://github.com/zReurX/kitty-setup.git}"
MIN_KITTY="0.46.0"   # serve per la barra del titolo su ogni split
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/kitty-setup"
CONF_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/kitty"
BACKUP_ROOT="$DATA_DIR/backups"
MARK_BEGIN="# >>> kitty-setup >>>"
MARK_END="# <<< kitty-setup <<<"
MANAGED_FLAG=".kitty-setup-managed"

DRY_RUN=0; UNINSTALL=0; INSTALL_KITTY=1; INSTALL_DEPS=1; ASSUME_YES=0
BACKUP_DIR=""

# --- Output ----------------------------------------------------------------
if [ -t 1 ]; then B=$'\033[1m'; G=$'\033[32m'; Y=$'\033[33m'; R=$'\033[31m'; C=$'\033[36m'; N=$'\033[0m'
else B=""; G=""; Y=""; R=""; C=""; N=""; fi
step() { printf '\n%s==> %s%s\n' "$B" "$*" "$N"; }
info() { printf '    %s\n' "$*"; }
ok()   { if [ "$DRY_RUN" -eq 1 ]; then printf "    %s(dry-run)%s %s\n" "$C" "$N" "$*"; else printf "    %s✓%s %s\n" "$G" "$N" "$*"; fi; }
warn() { printf '    %s!%s %s\n' "$Y" "$N" "$*" >&2; }
die()  { printf '%sErrore:%s %s\n' "$R" "$N" "$1" >&2; exit "${2:-1}"; }

usage() {
  cat <<'EOF_USAGE'
Uso: install.sh [opzioni]
  --dry-run           mostra cosa farebbe, senza cambiare nulla
  --uninstall         rimuove la configurazione e ripristina l'ultimo backup
  --no-install-kitty  non proporre di installare/aggiornare kitty
  --no-deps           non proporre fzf, python3 e il font
  --yes, -y           risponde sì a tutte le domande
  --help, -h          questo aiuto
EOF_USAGE
}

# Esegue un comando, o lo stampa soltanto in --dry-run
run() {
  if [ "$DRY_RUN" -eq 1 ]; then printf '    %s[dry-run]%s %s\n' "$C" "$N" "$*"; return 0; fi
  "$@"
}
# Mostra sempre il comando, poi lo esegue (per installazioni di software)
run_shown() {
  printf '    %s$ %s%s\n' "$C" "$*" "$N"
  [ "$DRY_RUN" -eq 1 ] && return 0
  "$@"
}

# Come run_shown, per una riga di shell con pipe: la mostra così com'è
run_shown_sh() {
  printf '    %s$ %s%s\n' "$C" "$1" "$N"
  [ "$DRY_RUN" -eq 1 ] && return 0
  sh -c "$1"
}

# Domanda sì/no. Con --yes risponde sì; senza terminale risponde no.
ask() {
  local ans
  if [ "$ASSUME_YES" -eq 1 ]; then info "$1 [s/N] s (--yes)"; return 0; fi
  if [ "$DRY_RUN" -eq 1 ]; then info "$1 [s/N] (dry-run: proseguo come se fosse sì)"; return 0; fi
  if ! { : </dev/tty; } 2>/dev/null; then warn "$1 -> no (nessun terminale; usa --yes)"; return 1; fi
  printf '    %s [s/N] ' "$1" >/dev/tty
  read -r ans </dev/tty || ans=""
  case "$ans" in s|S|si|SI|sì|y|Y|yes) return 0 ;; *) return 1 ;; esac
}

# --- Argomenti ---------------------------------------------------------------
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY_RUN=1 ;;
    --uninstall) UNINSTALL=1 ;;
    --no-install-kitty) INSTALL_KITTY=0 ;;
    --no-deps) INSTALL_DEPS=0 ;;
    -y|--yes) ASSUME_YES=1 ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; die "opzione sconosciuta: $1" 2 ;;
  esac
  shift
done

# --- Sistema -------------------------------------------------------------------
detect_os() {
  case "$(uname -s)" in
    Darwin) echo macos ;;
    Linux)
      if [ -n "${WSL_DISTRO_NAME:-}" ] || grep -qi microsoft /proc/version 2>/dev/null; then echo wsl
      else echo linux; fi ;;
    *) echo unsupported ;;
  esac
}
OS="$(detect_os)"
ARCH="$(uname -m)"
[ "$OS" = unsupported ] && die "sistema non supportato: $(uname -s). Su Windows usa install.ps1 (WSL)." 2

# Confronto versioni: vero se $1 >= $2
version_ge() { [ "$(printf '%s\n%s\n' "$2" "$1" | sort -t. -k1,1n -k2,2n -k3,3n | head -n1)" = "$2" ]; }

find_kitty() {
  local c
  for c in "$(command -v kitty 2>/dev/null || true)" \
           "$HOME/.local/kitty.app/bin/kitty" \
           "/Applications/kitty.app/Contents/MacOS/kitty" \
           "$HOME/Applications/kitty.app/Contents/MacOS/kitty"; do
    if [ -n "$c" ] && [ -x "$c" ]; then echo "$c"; return 0; fi
  done
  return 1
}

# --- Sorgente della config --------------------------------------------------------
# Se lo script gira da una copia della repo usa quella; se arriva da curl | bash
# clona (o aggiorna) la repo in $DATA_DIR/repo.
resolve_repo() {
  local self_dir=""
  if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
    self_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
  fi
  if [ -n "$self_dir" ] && [ -f "$self_dir/config/kitty.conf" ]; then
    REPO_DIR="$self_dir"; return
  fi
  REPO_DIR="$DATA_DIR/repo"
  [ "$UNINSTALL" -eq 1 ] && return 0   # per disinstallare non serve scaricare nulla
  case "$REPO_URL" in *"<USER>"*)
    die "URL della repo non configurato. Imposta KITTY_SETUP_REPO=https://github.com/TUO_UTENTE/kitty-setup.git oppure clona la repo e lancia ./install.sh" 2 ;;
  esac
  command -v git >/dev/null 2>&1 || die "serve git per scaricare la repo (oppure scarica lo zip e lancia ./install.sh)"
  if [ -d "$REPO_DIR/.git" ]; then
    step "Aggiorno la repo in $REPO_DIR"
    run git -C "$REPO_DIR" pull --ff-only
  else
    step "Scarico la repo in $REPO_DIR"
    run mkdir -p "$DATA_DIR"
    run git clone --depth 1 "$REPO_URL" "$REPO_DIR"
  fi
}

# --- Backup ---------------------------------------------------------------------
# Una sola cartella con timestamp per esecuzione, creata al primo backup
backup_path() {  # backup_path FILE_O_CARTELLA NOME_NEL_BACKUP
  if [ -z "$BACKUP_DIR" ]; then
    local base i=1
    base="$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)"
    BACKUP_DIR="$base"
    while [ -e "$BACKUP_DIR" ]; do BACKUP_DIR="$base-$i"; i=$((i + 1)); done
    run mkdir -p "$BACKUP_DIR"
  fi
  run cp -RP "$1" "$BACKUP_DIR/$2"
  ok "backup di $1 in $BACKUP_DIR/$2"
}

# --- Installazione di kitty --------------------------------------------------------
install_kitty() {
  step "Installo kitty"
  if [ "$OS" = macos ] && command -v brew >/dev/null 2>&1; then
    info "Metodo: Homebrew (cask ufficiale)."
    ask "Eseguo: brew install --cask kitty ?" || { warn "kitty non installato"; return 0; }
    run_shown brew install --cask kitty || run_shown brew upgrade --cask kitty || die "installazione di kitty non riuscita"
    return
  fi
  info "Metodo: installer ufficiale di kitty, nella tua cartella utente, senza sudo."
  local cmd='curl -fL https://sw.kovidgoyal.net/kitty/installer.sh | sh /dev/stdin launch=n'
  info "Comando: $cmd"
  ask "Lo eseguo?" || { warn "kitty non installato"; return 0; }
  run_shown_sh "$cmd" || die "installazione di kitty non riuscita"
  if [ "$OS" != macos ]; then
    # Integrazione desktop (dalla documentazione ufficiale). Su WSL i .desktop
    # compaiono anche nel menu Start di Windows tramite WSLg.
    run mkdir -p "$HOME/.local/bin" "$HOME/.local/share/applications"
    run ln -sf "$HOME/.local/kitty.app/bin/kitty" "$HOME/.local/kitty.app/bin/kitten" "$HOME/.local/bin/"
    run cp "$HOME/.local/kitty.app/share/applications/kitty.desktop" \
           "$HOME/.local/kitty.app/share/applications/kitty-open.desktop" "$HOME/.local/share/applications/"
    if [ "$DRY_RUN" -eq 0 ]; then
      sed -i "s|Icon=kitty|Icon=$HOME/.local/kitty.app/share/icons/hicolor/256x256/apps/kitty.png|g;
              s|Exec=kitty|Exec=$HOME/.local/kitty.app/bin/kitty|g" "$HOME"/.local/share/applications/kitty*.desktop
    fi
    case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) warn "aggiungi ~/.local/bin al PATH per lanciare 'kitty' dal terminale" ;; esac
  fi
}

check_kitty() {
  step "Controllo kitty"
  local k v
  if k="$(find_kitty)"; then
    v="$("$k" --version 2>/dev/null | awk '{print $2}')"
    if version_ge "${v:-0}" "$MIN_KITTY"; then ok "kitty $v ($k)"; return; fi
    warn "kitty $v è più vecchio di $MIN_KITTY: alcune funzioni (nome su ogni split) non funzioneranno"
    if [ "$INSTALL_KITTY" -eq 1 ]; then install_kitty; fi
  else
    warn "kitty non trovato"
    if [ "$INSTALL_KITTY" -eq 1 ]; then install_kitty
    else info "salto l'installazione (--no-install-kitty)"; fi
  fi
}

# --- Dipendenze: fzf (palette e selettore SSH), python3 (trova) e font --------------------------------
pkg_install_cmd() {  # stampa il comando per installare i pacchetti Linux indicati
  if command -v apt-get >/dev/null 2>&1; then echo "sudo apt-get install -y $*"
  elif command -v dnf >/dev/null 2>&1; then echo "sudo dnf install -y $*"
  elif command -v pacman >/dev/null 2>&1; then echo "sudo pacman -S --needed --noconfirm $*"
  elif command -v zypper >/dev/null 2>&1; then echo "sudo zypper install -y $*"
  else return 1; fi
}
font_pkg() {
  if command -v apt-get >/dev/null 2>&1; then echo fonts-jetbrains-mono
  elif command -v dnf >/dev/null 2>&1; then echo jetbrains-mono-fonts
  elif command -v pacman >/dev/null 2>&1; then echo ttf-jetbrains-mono
  elif command -v zypper >/dev/null 2>&1; then echo jetbrains-mono-fonts
  else return 1; fi
}
python_pkg() {
  if command -v pacman >/dev/null 2>&1; then echo python; else echo python3; fi
}
has_python() {
  # Su macOS /usr/bin/python3 esiste sempre, ma senza Command Line Tools è solo un segnaposto
  if [ "$(command -v python3 2>/dev/null)" = /usr/bin/python3 ] && [ "$OS" = macos ]; then
    xcode-select -p >/dev/null 2>&1; return
  fi
  command -v python3 >/dev/null 2>&1
}
has_font() {  # il font usato in common.conf: JetBrains Mono (non serve una Nerd Font:
              # kitty include già i simboli Nerd Font)
  if command -v fc-list >/dev/null 2>&1 && grep -qiE 'JetBrains ?Mono' <<<"$(fc-list 2>/dev/null)"; then return 0; fi
  ls "$HOME/Library/Fonts"/JetBrainsMono* /Library/Fonts/JetBrainsMono* >/dev/null 2>&1
}

check_deps() {
  step "Controllo fzf, python3 e font"
  local need_fzf=0 need_py=0 need_font=0 pkgs="" cmd
  if command -v fzf >/dev/null 2>&1; then ok "fzf presente"; else need_fzf=1; fi
  if has_python; then ok "python3 presente"; else need_py=1; fi
  if grep -q '^font_family *JetBrains Mono' "$REPO_DIR/config/common.conf"; then
    if has_font; then ok "font JetBrains Mono presente"; else need_font=1; fi
  fi
  [ $need_fzf -eq 0 ] && [ $need_py -eq 0 ] && [ $need_font -eq 0 ] && return 0
  [ $need_fzf -eq 0 ] || warn "manca fzf: serve alla palette (Ctrl+Shift+P) e al selettore SSH"
  [ $need_py -eq 0 ] || warn "manca python3: serve a trova (ricerca dei dispositivi in rete)"
  [ $need_font -eq 0 ] || warn "manca il font JetBrains Mono (kitty userà un font di ripiego)"

  if [ "$OS" = macos ]; then
    if ! command -v brew >/dev/null 2>&1; then
      [ $need_py -eq 0 ] || info "Per python3 basta: xcode-select --install"
      info "Installa Homebrew (https://brew.sh) oppure fzf e il font a mano."; return 0
    fi
    if [ $need_py -eq 1 ] && ask "Eseguo: brew install python ?"; then
      run_shown brew install python || warn "installazione di python3 non riuscita"
    fi
    if [ $need_fzf -eq 1 ] && ask "Eseguo: brew install fzf ?"; then
      run_shown brew install fzf || warn "installazione di fzf non riuscita"
    fi
    if [ $need_font -eq 1 ] && ask "Eseguo: brew install --cask font-jetbrains-mono ?"; then
      run_shown brew install --cask font-jetbrains-mono || warn "installazione del font non riuscita"
    fi
    return 0
  fi
  if [ $need_fzf -eq 1 ]; then pkgs="fzf"; fi
  if [ $need_py -eq 1 ]; then pkgs="$pkgs $(python_pkg)"; fi
  if [ $need_font -eq 1 ]; then pkgs="$pkgs $(font_pkg || true)"; fi
  # shellcheck disable=SC2086  # $pkgs è una lista di nomi di pacchetto
  if ! cmd="$(pkg_install_cmd $pkgs)"; then
    info "Gestore pacchetti non riconosciuto: installa a mano:$pkgs"; return 0
  fi
  info "Serve sudo per installare pacchetti di sistema. Comando: $cmd"
  if ask "Lo eseguo?"; then
    # shellcheck disable=SC2086  # $cmd va diviso in parole
    run_shown $cmd || warn "installazione non riuscita: puoi riprovare a mano"
  fi
}

# --- Collegamento della config --------------------------------------------------------
is_our_link() {
  [ -L "$CONF_DIR" ] && [ -d "$REPO_DIR/config" ] &&
    [ "$(cd "$CONF_DIR" 2>/dev/null && pwd -P)" = "$(cd "$REPO_DIR/config" && pwd -P)" ]
}

link_config() {
  step "Collego la configurazione: $CONF_DIR -> $REPO_DIR/config"
  if is_our_link; then ok "già collegata"; return; fi
  if [ -f "$CONF_DIR/$MANAGED_FLAG" ] && [ ! -L "$CONF_DIR" ]; then
    # Copia installata in precedenza da kitty-setup: si aggiorna, tenendo local.conf
    backup_path "$CONF_DIR" kitty-installata
    if [ -f "$CONF_DIR/local.conf" ] && [ ! -f "$REPO_DIR/config/local.conf" ]; then
      run cp "$CONF_DIR/local.conf" "$BACKUP_DIR/local.conf.keep"
    fi
    run rm -rf "$CONF_DIR"
  elif [ -e "$CONF_DIR" ] || [ -L "$CONF_DIR" ]; then
    # Config dell'utente: è questo il backup che --uninstall propone di ripristinare
    backup_path "$CONF_DIR" kitty
    if [ -f "$CONF_DIR/kitty.conf" ]; then
      info "La tua config precedente è nel backup: sposta le parti che vuoi tenere in config/local.conf"
    fi
    run rm -rf "$CONF_DIR"
  fi
  run mkdir -p "$(dirname "$CONF_DIR")"
  if run ln -s "$REPO_DIR/config" "$CONF_DIR" 2>/dev/null; then
    ok "symlink creato: 'git pull' nella repo aggiorna la config"
  else
    warn "symlink non riuscito: copio i file (per aggiornare dovrai rieseguire install.sh)"
    run cp -R "$REPO_DIR/config" "$CONF_DIR"
    run touch "$CONF_DIR/$MANAGED_FLAG"
    if [ -n "$BACKUP_DIR" ] && [ -f "$BACKUP_DIR/local.conf.keep" ]; then
      run cp "$BACKUP_DIR/local.conf.keep" "$CONF_DIR/local.conf"; ok "local.conf mantenuto"
    fi
  fi
}

write_os_conf() {
  local f="$CONF_DIR/os/current.conf"
  step "Configurazione per $OS ($ARCH)"
  if [ -f "$f" ] && grep -qx "include $OS.conf" "$f"; then ok "os/current.conf già a posto"; return; fi
  if [ "$DRY_RUN" -eq 1 ]; then run "scrivo '$f' con: include $OS.conf"; return; fi
  printf '# Generato da install.sh: non modificare, non versionato\ninclude %s.conf\n' "$OS" >"$f"
  ok "os/current.conf -> os/$OS.conf"
}

# --- File della shell --------------------------------------------------------------------
shell_rc_files() {
  local any=0 rc
  for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
    [ -f "$rc" ] && { echo "$rc"; any=1; }
  done
  if [ $any -eq 0 ]; then
    case "$(basename "${SHELL:-bash}")" in zsh) echo "$HOME/.zshrc" ;; *) echo "$HOME/.bashrc" ;; esac
  fi
}

add_shell_hook() {
  step "Collego le funzioni della shell (s, ssh con avviso, tt, tn, kh...)"
  local rc
  for rc in $(shell_rc_files); do
    if [ -f "$rc" ] && grep -qF "$MARK_BEGIN" "$rc"; then ok "$rc già configurato"; continue; fi
    [ -f "$rc" ] && backup_path "$rc" "$(basename "$rc")"
    if [ "$DRY_RUN" -eq 1 ]; then run "aggiungo il blocco kitty-setup a $rc"; continue; fi
    {
      printf '\n%s\n' "$MARK_BEGIN"
      # shellcheck disable=SC2016  # $HOME va scritto letterale nel file della shell
      printf '[ -f "$HOME/.config/kitty/shell/kitty-shell.sh" ] && . "$HOME/.config/kitty/shell/kitty-shell.sh"\n'
      printf '%s\n' "$MARK_END"
    } >>"$rc"
    ok "aggiunto a $rc"
  done
}

remove_shell_hook() {
  local rc tmp
  for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
    if [ ! -f "$rc" ] || ! grep -qF "$MARK_BEGIN" "$rc"; then continue; fi
    backup_path "$rc" "$(basename "$rc")"
    if [ "$DRY_RUN" -eq 1 ]; then run "tolgo il blocco kitty-setup da $rc"; continue; fi
    tmp="$(mktemp)"
    # toglie il blocco e la riga vuota che install.sh aveva messo prima
    awk -v b="$MARK_BEGIN" -v e="$MARK_END" '
      $0==b { skip=1; held=0; next }
      $0==e { skip=0; next }
      skip  { next }
      held  { print prev; held=0 }
      $0=="" { prev=$0; held=1; next }
      { print }
      END { if (held) print prev }' "$rc" >"$tmp"
    cat "$tmp" >"$rc"; rm -f "$tmp"
    ok "tolto da $rc"
  done
}

# --- Disinstallazione ------------------------------------------------------------------------
uninstall() {
  step "Rimuovo la configurazione di kitty-setup"
  if is_our_link; then
    run rm -f "$CONF_DIR"; ok "symlink rimosso"
  elif [ -f "$CONF_DIR/$MANAGED_FLAG" ]; then
    backup_path "$CONF_DIR" kitty-installata
    run rm -rf "$CONF_DIR"; ok "copia rimossa"
  elif [ -e "$CONF_DIR" ]; then
    warn "$CONF_DIR non è stata installata da kitty-setup: non la tocco"
  else
    info "nessuna configurazione da rimuovere"
  fi
  run rm -f "$REPO_DIR/config/os/current.conf"
  remove_shell_hook

  # Ripristina il backup più recente che contiene una config precedente
  local last=""
  if [ -d "$BACKUP_ROOT" ]; then
    # shellcheck disable=SC2012  # nomi con timestamp, senza spazi
    # solo backup di config dell'utente ("kitty"), mai di copie di kitty-setup
    last="$(ls -1d "$BACKUP_ROOT"/*/kitty 2>/dev/null | sort | tail -n 1 || true)"
    if [ -n "$last" ] && [ -f "$last/$MANAGED_FLAG" ]; then last=""; fi
  fi
  if [ -n "$last" ] && [ ! -e "$CONF_DIR" ]; then
    if ask "Ripristino la config precedente da $last ?"; then
      run cp -RP "$last" "$CONF_DIR"; ok "config precedente ripristinata"
    fi
  fi
  step "Fatto"
  info "kitty e la cartella $DATA_DIR non sono stati toccati."
  info "Per rimuovere anche quelli: rm -rf \"$DATA_DIR\" (e disinstalla kitty dal tuo sistema)."
}

# --- Main ------------------------------------------------------------------------------------
main() {
  printf '%skitty-setup%s  sistema: %s (%s)%s\n' "$B" "$N" "$OS" "$ARCH" \
    "$([ "$DRY_RUN" -eq 1 ] && echo "  [dry-run: nessuna modifica]")"
  resolve_repo
  if [ "$UNINSTALL" -eq 1 ]; then uninstall; exit 0; fi
  if [ "$DRY_RUN" -eq 1 ] && [ ! -d "$REPO_DIR/config" ]; then
    info "(dry-run: la repo non è stata scaricata, mi fermo qui)"; exit 0
  fi

  check_kitty
  if [ "$INSTALL_DEPS" -eq 1 ]; then check_deps; fi
  link_config
  write_os_conf
  run chmod +x "$REPO_DIR/config/scripts/"*.sh
  add_shell_hook

  step "Fatto"
  if [ -n "$BACKUP_DIR" ]; then info "Backup: $BACKUP_DIR"; fi
  case "$OS" in
    macos) info "Avvia kitty dal Launchpad o con: open -a kitty" ;;
    wsl)   info "Avvia kitty dal menu Start di Windows (voce della distro) o da WSL con: kitty &" ;;
    linux) info "Avvia kitty dal menu delle applicazioni o con: kitty" ;;
  esac
  info "Dentro kitty: Ctrl+Shift+P per la palette dei comandi, 'kh' per l'elenco delle scorciatoie."
  info "Apri un nuovo terminale per caricare le funzioni della shell."
}

main
