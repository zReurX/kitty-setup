# kitty-setup

La mia configurazione di [kitty](https://sw.kovidgoyal.net/kitty/) con un installer per **macOS**, **Linux** e **Windows (tramite WSL)**.

È pensata per lavorare con split, tab e molti server SSH:

- **Palette dei comandi** (`Ctrl+Shift+P`): cerchi una scorciatoia e con Invio la esegui; con `←` `→` passi da una categoria all'altra. Con `kh` stampi l'elenco a colori.
- **Snippet per i server** (`Ctrl+Shift+X`): comandi pronti divisi in gruppi (servizi, log, sistema, rete, nmap, screen, docker) che vengono scritti nel terminale senza Invio.
- **Selettore SSH** (`Ctrl+Shift+S`): legge gli host da `~/.ssh/config`. Con `Tab` ne scegli più di uno e si aprono in griglia; poi con `Ctrl+Shift+B` scrivi in tutti insieme.
- **Avviso produzione**: sugli host `rcu-device-*` la tab diventa rossa e lo sfondo rossiccio, sia con `ssh` sia con `s`. Il pattern si cambia con la variabile `KITTY_PROD_PATTERN`.
- **Un nome per ogni split**: barra del titolo su ogni pannello, rinomina con `Ctrl+Shift+R` o `tn nome`.
- **Effetti grafici discreti** (kitty 0.49+): split inattivi più scuri, bagliore sullo split che prende il focus, dissolvenza al cambio tab, scia del cursore fluida, faretto sul mouse con `Ctrl+Shift+F3`. Si regolano in `config/shaders/aspetto.pipeline` e si spengono in `config/shader-settings.conf`.
- Tema Tokyo Night, notifica quando un comando lungo finisce, ricerca fuzzy nello scrollback, evidenziazione di ERROR/WARN nei log.

Richiede kitty **0.46 o più recente** (la barra del titolo per ogni split è arrivata con la 0.46). L'installer lo controlla.

## Installazione

### macOS e Linux

```bash
curl -fsSL https://raw.githubusercontent.com/zReurX/kitty-setup/main/install.sh | bash
```

Se preferisci leggere il codice prima di eseguirlo:

```bash
git clone https://github.com/zReurX/kitty-setup.git
cd kitty-setup
less install.sh          # leggilo
./install.sh --dry-run   # guarda cosa farebbe
./install.sh
```

Con `curl | bash` la repo viene clonata in `~/.local/share/kitty-setup/repo`.

### Windows (PowerShell)

kitty non ha una versione nativa per Windows: lo script lo installa **dentro WSL**, e la finestra si apre tramite WSLg.

```powershell
irm https://raw.githubusercontent.com/zReurX/kitty-setup/main/install.ps1 | iex
```

Se preferisci leggere il codice prima di eseguirlo:

```powershell
git clone https://github.com/zReurX/kitty-setup.git
cd kitty-setup
notepad install.ps1         # leggilo
.\install.ps1 -DryRun
.\install.ps1               # opzioni: -Distro Ubuntu -Yes -NoInstallKitty -NoDeps -Uninstall
```

Se WSL o una distro mancano, lo script spiega come installarli (`wsl --install`) e si ferma, senza installare nulla da solo. Sull'host Windows non cambia nulla. Con `irm | iex` le opzioni si passano così: `$env:KITTY_SETUP_ARGS = '--dry-run'`.

Dopo l'installazione kitty si avvia dal menu Start (voce "kitty" della distro) oppure con `wsl -- ~/.local/kitty.app/bin/kitty`.

## Opzioni di install.sh

| Opzione | Effetto |
|---|---|
| `--dry-run` | mostra cosa farebbe, senza cambiare nulla |
| `--uninstall` | rimuove la configurazione e propone di ripristinare l'ultimo backup |
| `--no-install-kitty` | non propone di installare o aggiornare kitty |
| `--no-deps` | non propone fzf e il font JetBrains Mono |
| `--yes`, `-y` | risponde sì a tutte le domande |

Con `curl | bash` si passano così: `curl -fsSL …/install.sh | bash -s -- --dry-run`.

## Cosa fa l'installer

1. Rileva il sistema (macOS, Linux, WSL) e l'architettura.
2. **kitty**: se manca o è più vecchio della 0.46, mostra il comando e chiede conferma prima di installarlo:
   - macOS: `brew install --cask kitty` se c'è Homebrew, altrimenti l'installer ufficiale;
   - Linux e WSL: installer ufficiale in `~/.local/kitty.app`, senza sudo, con l'icona nel menu delle applicazioni.
3. **fzf e font**: se mancano li propone, con Homebrew su macOS o con il gestore pacchetti su Linux. Su Linux serve sudo, e lo dice prima. Il font usato è JetBrains Mono: non serve una Nerd Font, perché kitty include già quei simboli.
4. **Backup** di `~/.config/kitty` e dei file della shell che tocca, in `~/.local/share/kitty-setup/backups/<data-ora>/`.
5. **Collega** `~/.config/kitty` alla cartella `config/` della repo con un symlink, così un `git pull` aggiorna la config. Se il symlink non è possibile, copia i file.
6. Scrive `config/os/current.conf`, che sceglie le impostazioni del sistema operativo.
7. Aggiunge a `~/.bashrc` e/o `~/.zshrc` un blocco delimitato da `# >>> kitty-setup >>>` che carica le funzioni della shell.

Puoi rieseguirlo quante volte vuoi: quello che è già a posto non viene toccato.

## Struttura

```
config/                     -> diventa ~/.config/kitty
├── kitty.conf              solo include: common -> os/current -> local
├── common.conf             impostazioni valide ovunque
├── os/macos.conf           Option come Alt, barra del titolo, font più grande
├── os/linux.conf
├── os/wsl.conf             parte da linux.conf
├── themes/tokyonight.conf
├── comandi.txt             voci della palette e snippet (aggiungi pure le tue)
├── scripts/                palette, selettore SSH, appunti, apri cartella
├── shell/kitty-shell.sh    s, ssh con avviso, tt, tn, vs, hs, kh, clip... (bash e zsh)
├── sessions/lavoro.session
└── local.conf.example      copialo in local.conf per le tue modifiche (non versionato)
examples/ssh_config.example host, bastion (ProxyJump), tunnel
```

## Personalizzare

- Modifiche personali: copia `config/local.conf.example` in `config/local.conf`. Viene caricato per ultimo ed è ignorato da git.
- Pattern dei server di produzione: `export KITTY_PROD_PATTERN='^prod-'` nel tuo `~/.bashrc` o `~/.zshrc`, prima del blocco kitty-setup.
- Nuove voci nella palette o nuovi snippet: una riga in `config/comandi.txt`.

## Scorciatoie principali

| Tasti | Azione |
|---|---|
| `Ctrl+Shift+P` | palette dei comandi (cerca ed esegui) |
| `Ctrl+Shift+X` | snippet per i server |
| `Ctrl+Shift+S` | scegli i server SSH (Tab = più server in griglia) |
| `Ctrl+Shift+B` | scrivi in tutti gli split della tab |
| `Ctrl+Shift+\` / `Ctrl+Shift+-` | split affiancato / sotto |
| `Alt+Frecce` | spostarsi tra gli split |
| `Ctrl+Shift+R` | rinomina lo split |
| `Ctrl+Shift+Z` | zoom sullo split e ritorno |
| `Ctrl+Shift+F` | cerca nello scrollback |
| `Ctrl+Shift+M` | evidenzia ERROR/WARN/OK |

L'elenco completo è nella palette, oppure scrivi `kh`. Su macOS `Alt` è il tasto Option.

## Disinstallare

```bash
./uninstall.sh            # oppure: ./install.sh --uninstall
```

```powershell
.\uninstall.ps1           # oppure, senza clonare:
$env:KITTY_SETUP_ARGS = '--uninstall'; irm https://raw.githubusercontent.com/zReurX/kitty-setup/main/install.ps1 | iex
```

Rimuove il symlink (o la copia), il blocco nei file della shell e propone di ripristinare l'ultimo backup. kitty, fzf e il font restano installati.

## Licenza

MIT
