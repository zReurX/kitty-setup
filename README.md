# kitty-setup

La mia configurazione di [kitty](https://sw.kovidgoyal.net/kitty/) con un installer per **macOS**, **Linux** e **Windows (tramite WSL)**.

È pensata per lavorare con split, tab e molti server SSH:

- **Palette dei comandi** (`Ctrl+Shift+P`): cerchi una scorciatoia e con Invio la esegui; con `←` `→` passi da una categoria all'altra. Con `kh` stampi l'elenco a colori.
- **Snippet per i server** (`Ctrl+Shift+X`): comandi pronti divisi in gruppi (servizi, log, sistema, rete, nmap, screen, docker) che vengono scritti nel terminale senza Invio.
- **Selettore SSH** (`Ctrl+Shift+S`): legge gli host da `~/.ssh/config`. Con `Tab` ne scegli più di uno e si aprono in griglia; poi con `Ctrl+Shift+B` scrivi in tutti insieme.
- **Dispositivi via VPN e in rete**: `dev 2250` si collega al dispositivo dietro quella porta del gateway e ricorda l'utente; `trova` cerca in pochi secondi i dispositivi con SSH nella rete in cui sei, con nome e sistema; `trova 2250` cerca dalla rete del cliente attraverso quel dispositivo e ti collega agli altri passando da lui. Tab rossa per i dispositivi, arancio per ogni altro SSH. Vedi [Dispositivi via VPN e in rete](#dispositivi-via-vpn-dev-e-in-rete-trova).
- **Avviso produzione**: con `dev` e sugli host `rcu-device-*` la tab diventa rossa e lo sfondo rossiccio; con ogni altro `ssh`/`s` diventa arancio. Il pattern si cambia con la variabile `KITTY_PROD_PATTERN`.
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
| `--no-deps` | non propone fzf, python3 e il font JetBrains Mono |
| `--yes`, `-y` | risponde sì a tutte le domande |

Con `curl | bash` si passano così: `curl -fsSL …/install.sh | bash -s -- --dry-run`.

## Cosa fa l'installer

1. Rileva il sistema (macOS, Linux, WSL) e l'architettura.
2. **kitty**: se manca o è più vecchio della 0.46, mostra il comando e chiede conferma prima di installarlo:
   - macOS: `brew install --cask kitty` se c'è Homebrew, altrimenti l'installer ufficiale;
   - Linux e WSL: installer ufficiale in `~/.local/kitty.app`, senza sudo, con l'icona nel menu delle applicazioni.
3. **fzf, python3 e font**: se mancano li propone (python3 serve a `trova`), con Homebrew su macOS o con il gestore pacchetti su Linux. Su Linux serve sudo, e lo dice prima. Il font usato è JetBrains Mono: non serve una Nerd Font, perché kitty include già quei simboli.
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
├── scripts/                palette, selettore SSH, ricerca dispositivi, appunti, apri cartella
├── shell/kitty-shell.sh    s, ssh con avviso, tt, tn, vs, hs, kh, clip... (bash e zsh)
├── sessions/lavoro.session
└── local.conf.example      copialo in local.conf per le tue modifiche (non versionato)
examples/ssh_config.example host, bastion (ProxyJump), tunnel
```

## Dispositivi via VPN (`dev`) e in rete (`trova`)

**Colori delle tab SSH**, finché resti collegato:

| Colore | Quando |
|--------|--------|
| 🔴 rosso `⚠` | `dev`, oppure un host che si chiama `rcu-device-…` |
| 🟠 arancio `◆` | qualsiasi altro `ssh`/`s`: un IP diretto dal cliente, i dispositivi in ufficio, il selettore `Ctrl+Shift+S` |

### `dev`: dispositivi dietro il gateway VPN

Con la VPN attiva, il gateway `192.168.60.10` inoltra una sua porta (per esempio 2250) alla porta 22 di un dispositivo. La porta cambia e può passare al dispositivo di un altro cliente.

```bash
dev 2250              # utente pi (Raspberry)
dev 2250 metricode    # utente metricode (VM): da qui in poi basta "dev PORTA" per quel dispositivo
```

Se sei nella stessa rete del dispositivo e ne conosci l'IP, `dev` ci va dritto, senza gateway e senza la scansione di `trova` (tab arancio, stessi tunnel):

```bash
dev 192.168.1.50             # o: dev 192.168.1.50 metricode
```

- **Niente nomi da inventare.** Il dispositivo si riconosce dalla sua chiave SSH, non dalla porta e non dal nome: i nomi (`rcu-device-self`…) si ripetono tra i clienti e un nome dato a mano può essere sbagliato. Il nome vero lo vedi nel prompt una volta collegato.
- **L'utente si ricorda** per ogni dispositivo: lo scrivi la prima volta (o quando cambia), poi basta la porta. Se non l'hai mai scritto, vale `pi`.
- **Porta riusata da un altro cliente:** chiave diversa, quindi dispositivo diverso. Nessun avviso di chiave cambiata, e l'utente salvato per il primo dispositivo non si applica al secondo.

File usati: `~/.ssh/known_hosts_rcu` (chiavi dei dispositivi, separate dal tuo `known_hosts`) e `~/.ssh/rcu_users` (utente per dispositivo). Il gateway si cambia con la variabile `KITTY_DEV_GATEWAY`.

Come funziona: prima di collegarsi `dev` legge la chiave ed25519 del dispositivo con `ssh-keyscan` (una sola connessione), ne ricava un identificativo e si collega con `kitten ssh` usando quell'identificativo come alias della chiave (`HostKeyAlias`).

| Messaggio | Cosa fare |
|-----------|-----------|
| `Nessuna risposta da 192.168.60.10:PORTA` | VPN spenta o porta sbagliata (si arrende dopo 5 secondi) |
| `Permission denied` | Utente sbagliato: `dev PORTA metricode` (o `pi`) |

Limiti: la prima volta su un dispositivo SSH accetta la sua chiave senza chiedere conferma. Dispositivi clonati dalla stessa immagine hanno la stessa chiave, quindi per `dev` sono lo stesso dispositivo e condividono l'utente salvato. Sui dispositivi con OpenSSH 9.8 o più recente, molte connessioni di fila senza login fanno scattare un blocco temporaneo di circa 15 secondi: con un uso normale di `dev` non succede.

### Applicazioni dei dispositivi dal Mac

Mentre sei collegato con `dev` o `trova`, le applicazioni **in esecuzione** sul dispositivo si aprono nel browser del Mac:

| Applicazione | Sul dispositivo | Sul Mac |
|--------------|-----------------|---------|
| web | 80 | http://localhost:8080 |
| WeightIT | 3000 | http://localhost:3000 |
| SelfOperator | 3001 | http://localhost:3001 |
| AutomationService | 5005 | http://localhost:5005 |
| PLC-middleware | 5001 | http://localhost:5001 |
| Device-Manager | 3400 | http://localhost:3400 |
| go2rtc | 1984 | http://localhost:1984 |

- **Solo i servizi attivi.** Appena collegato, `dev`/`trova` guardano quali di queste porte sono in ascolto sul dispositivo (`ss`, o `netstat` sui sistemi vecchi) e aprono il tunnel solo per quelle, stampando gli indirizzi. Un servizio avviato dopo il collegamento non ha tunnel: ricollegati.
- **Si chiudono con la sessione.** Due secondi dopo che chiudi l'ultima sessione su quel dispositivo (split compresi) la connessione e i suoi tunnel si chiudono: ricollegandoti ritrovi le stesse porte.
- **Stesso dispositivo, di nuovo:** se è ancora aperto, la nuova sessione riusa la stessa connessione e gli stessi tunnel (niente password).
- **Porta del Mac occupata** (un altro dispositivo aperto, un server locale): usa la stessa più 10000 (es. `13000`) e lo scrive.

Come funziona: la connessione principale la apre `dev`/`trova` con ssh (`ControlMaster`, la password si chiede qui, una volta); controlla le porte e aggiunge i tunnel su quella stessa connessione; poi la sessione `kitten ssh` viaggia sopra di essa (`share_connections=no`, così kitty non tiene aperte connessioni sue). Le connessioni stanno in `~/.ssh/rcu-cm/`.

Le applicazioni si cambiano con la variabile `KITTY_DEV_APPS` (formato `porta_dispositivo:porta_mac:nome`).

#### Aprire i tunnel alla rete locale

Di norma i tunnel rispondono solo su `localhost`. Aggiungendo `lan` rispondono su tutte le interfacce del tuo computer (wifi, ethernet), quindi anche gli altri dispositivi della rete raggiungono le applicazioni:

```bash
dev 2250 lan              # solo per questo collegamento
dev 2250 metricode lan
trova lan                 # anche con trova: trova 2250 lan
```

Da un altro dispositivo: `http://IP_DEL_TUO_COMPUTER:3000` (gli IP vengono stampati al collegamento). In `tunnel` queste connessioni finiscono con `LAN`.

- **Chiunque sia in rete ci arriva**, VPN compresa, senza password SSH: usalo solo su reti fidate e chiudi quando hai finito.
- **Connessione già aperta su localhost:** chiudila prima con `tunnel`, poi ricollegati.
- **Una sola direzione:** la rete locale raggiunge il dispositivo del cliente, non il contrario.
- **Non risponde?** Controlla il firewall del computer.

### `tunnel`: vedere e chiudere i tunnel aperti

```bash
tunnel
```

Elenca le connessioni aperte da `dev`/`trova` con i loro tunnel, per esempio `VPN 2250 · pi · WeightIT :3000 · PLC-middleware :5001`. Invio chiude quella scelta con i suoi tunnel (Tab per sceglierne più di una). Serve soprattutto quando una pagina aperta nel browser tiene viva la connessione dopo che hai chiuso la sessione.

### `trova`: dispositivi con SSH nella rete in cui sei

Dal cliente o in ufficio, senza VPN:

```bash
trova                    # la /24 della rete del Mac/PC, es. 192.168.1.0/24
trova 10.0.5.0/24        # una rete a scelta
```

Prova la porta 22 di tutti gli indirizzi in parallelo (2-3 secondi per una /24) e mostra un elenco filtrabile con, per ogni dispositivo, senza collegarti né fare login:

- **IP**
- **nome**: dal mDNS (`nome.local`, lo annunciano per esempio i Raspberry) o dal DNS della rete; `-` se nessuno lo conosce
- **SSH · sistema**: la versione che il dispositivo annuncia da solo, es. `OpenSSH_9.2p1 Raspbian-2+deb12u3`

Invio, scrivi l'utente (vuoto = `pi`) e ti collega (tab arancio), con i tunnel come `dev`. Usa `python3` (già presente su macOS e quasi tutti i Linux). Un dispositivo in wifi addormentato può non rispondere: rilancia `trova`.

### `trova PORTA`: dalla VPN, attraverso un dispositivo del cliente (ponte)

Apri sul gateway la porta di **un solo** dispositivo del cliente e da lì raggiungi tutti gli altri:

```bash
trova 2250                      # cerca nella rete del dispositivo dietro la porta 2250
trova 2250 metricode            # con l'utente per il ponte (poi lo ricorda, come dev)
trova 2250 192.168.10.0/24      # in una rete precisa del cliente
```

1. Si collega al dispositivo dietro la porta (il **ponte**), come `dev`.
2. Dal ponte cerca la porta 22 nella sua rete (tutte le sue reti /24, esclusi Docker e VPN). Sul ponte **non si copia niente**: lo script gli arriva attraverso la connessione e gira in memoria. Serve `python3` sul ponte.
3. Elenco filtrabile con gli **IP di produzione**, il nome (dal DNS del cliente) e la versione SSH/sistema; il ponte stesso è segnato `(ponte)`.
4. Scegli, scrivi l'utente (la volta dopo lo propone lui) e ti collega a quel dispositivo **passando dal ponte**: tab rossa, tunnel per le sue applicazioni, chiusura automatica come `dev`.

Il login sul dispositivo scelto è quello **del tuo Mac**: il ponte fa solo da tubo (`ProxyCommand ssh -W` sulla sua connessione già aperta). Niente password se la tua chiave pubblica è su quel dispositivo; altrimenti la chiede, una volta per collegamento. Non serve toccare `~/.ssh/config`: è tutto nei comandi.

- Chiavi e utenti si ricordano per **ponte + IP** (gli IP di produzione si ripetono tra i clienti, il ponte no): `~/.ssh/known_hosts_rcu` e `~/.ssh/rcu_users`, come `dev`.
- Il ponte resta aperto finché c'è un collegamento che passa da lui, più 2 minuti (il tempo di scegliere dall'elenco). Lo vedi in `tunnel` come `(ponte)` e lo chiudi da lì.
- Se poi fai `dev` sulla stessa porta mentre il ponte è aperto, riusa la connessione e apre i tunnel del ponte.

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

Rimuove il symlink (o la copia), il blocco nei file della shell e propone di ripristinare l'ultimo backup. kitty, fzf, python3 e il font restano installati.

## Licenza

MIT
