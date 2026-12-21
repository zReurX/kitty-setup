<#
.SYNOPSIS
  kitty-setup per Windows: kitty non ha una versione nativa per Windows, quindi
  installa kitty e la configurazione dentro WSL. kitty si apre poi tramite WSLg.

.DESCRIPTION
  - Controlla che WSL e una distro Linux siano presenti. Se mancano spiega come
    installarli e si ferma, senza installare nulla da solo.
  - Esegue install.sh dentro la distro. Sull'host Windows non cambia nulla.

.EXAMPLE
  .\install.ps1
  .\install.ps1 -DryRun
  .\install.ps1 -Distro Ubuntu -Yes
  irm https://raw.githubusercontent.com/<USER>/kitty-setup/main/install.ps1 | iex
  # con irm | iex le opzioni si passano cosi':
  $env:KITTY_SETUP_ARGS = '--dry-run'; irm .../install.ps1 | iex
#>
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '', Justification = 'Messaggi colorati per l''utente')]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', '', Justification = 'Passati a Invoke-KittySetup con @PSBoundParameters')]
[CmdletBinding()]
param(
    [string]$Distro,
    [switch]$DryRun,
    [switch]$Uninstall,
    [switch]$NoInstallKitty,
    [switch]$NoDeps,
    [switch]$Yes
)

$ErrorActionPreference = 'Stop'
$RawBase = if ($env:KITTY_SETUP_RAW) { $env:KITTY_SETUP_RAW } else { 'https://raw.githubusercontent.com/<USER>/kitty-setup/main' }

function Write-Step([string]$Text) { Write-Host "`n==> $Text" -ForegroundColor Cyan }
function Write-Info([string]$Text) { Write-Host "    $Text" }
function Write-Failure([string]$Text) { Write-Host "Errore: $Text" -ForegroundColor Red }

# Esegue wsl.exe con output UTF-8 (altrimenti l'elenco delle distro arriva in UTF-16)
function Invoke-Wsl {
    param([string[]]$Arguments)
    $env:WSL_UTF8 = '1'
    $ErrorActionPreference = 'Continue'   # in PowerShell 5.1 lo stderr di wsl.exe non deve fermare lo script
    $all = & wsl.exe @Arguments 2>&1
    $code = $LASTEXITCODE
    $stdout = $all | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] }
    $stderr = $all | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] }
    return @{
        Code   = $code
        Output = (($stdout | Out-String) -replace "`0", '')
        Error  = (($stderr | Out-String) -replace "`0", '')
    }
}

function Invoke-KittySetup {
    [OutputType([int])]
    [CmdletBinding()]
    param(
        [string]$Distro,
        [switch]$DryRun,
        [switch]$Uninstall,
        [switch]$NoInstallKitty,
        [switch]$NoDeps,
        [switch]$Yes
    )
    # --- 1. Sistema -----------------------------------------------------------------
    if ($env:OS -ne 'Windows_NT') {
        Write-Failure "install.ps1 e' per Windows. Su macOS e Linux usa install.sh."; return 2
    }

    # --- 2. WSL ---------------------------------------------------------------------
    Write-Step 'Controllo WSL'
    if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
        Write-Info "WSL non e' installato. Per installarlo:"
        Write-Info '  1. apri PowerShell come amministratore'
        Write-Info '  2. esegui:  wsl --install'
        Write-Info '  3. riavvia il PC, apri "Ubuntu" dal menu Start e crea utente e password'
        Write-Info '  4. rilancia questo script'
        return 1
    }

    $list = Invoke-Wsl @('--list', '--quiet')
    $distros = @($list.Output -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    if ($list.Code -ne 0 -or $distros.Count -eq 0) {
        Write-Info "WSL e' presente ma non c'e' nessuna distro Linux. Per installare Ubuntu:"
        Write-Info '  wsl --install -d Ubuntu'
        Write-Info 'Poi apri "Ubuntu" dal menu Start, crea utente e password e rilancia questo script.'
        return 1
    }
    Write-Info ("Distro trovate: " + ($distros -join ', '))

    $wslTarget = @()
    if ($Distro) {
        if ($distros -notcontains $Distro) { Write-Failure "la distro '$Distro' non esiste. Disponibili: $($distros -join ', ')"; return 2 }
        $wslTarget = @('-d', $Distro)
        Write-Info "Uso la distro: $Distro"
    } else {
        Write-Info 'Uso la distro predefinita (scegline un''altra con -Distro NOME)'
    }

    # WSLg (le finestre grafiche Linux) arriva con le versioni recenti di WSL
    $ver = Invoke-Wsl @('--version')
    if ($ver.Code -ne 0 -or $ver.Output -notmatch 'WSLg') {
        Write-Host '    ! Non trovo WSLg: per aprire kitty serve. Aggiorna WSL con:  wsl --update' -ForegroundColor Yellow
    }

    # --- 3. Opzioni per install.sh ----------------------------------------------------
    $shArgs = @()
    if ($DryRun) { $shArgs += '--dry-run' }
    if ($Uninstall) { $shArgs += '--uninstall' }
    if ($NoInstallKitty) { $shArgs += '--no-install-kitty' }
    if ($NoDeps) { $shArgs += '--no-deps' }
    if ($Yes) { $shArgs += '--yes' }
    if ($env:KITTY_SETUP_ARGS) { $shArgs += ($env:KITTY_SETUP_ARGS -split '\s+' | Where-Object { $_ }) }
    foreach ($a in $shArgs) {
        if ($a -notmatch '^--?[a-z-]+$') { Write-Failure "opzione non valida: $a"; return 2 }
    }

    # --- 4. Esecuzione dentro WSL --------------------------------------------------------
    $localSh = if ($PSScriptRoot) { Join-Path $PSScriptRoot 'install.sh' } else { $null }
    if ($localSh -and (Test-Path $localSh)) {
        $conv = Invoke-Wsl ($wslTarget + @('--', 'wslpath', '-a', $localSh))
        if ($conv.Code -ne 0) { Write-Failure "impossibile convertire il percorso per WSL: $($conv.Error)$($conv.Output)"; return 1 }
        $linuxPath = $conv.Output.Trim()
        Write-Step "Eseguo install.sh dalla tua copia della repo ($linuxPath)"
        $cmd = $wslTarget + @('--', 'bash', $linuxPath) + $shArgs
    } else {
        if ($RawBase -match '<USER>') {
            Write-Failure 'URL della repo non configurato: imposta $env:KITTY_SETUP_RAW oppure clona la repo e lancia .\install.ps1'; return 2
        }
        Write-Step 'Scarico ed eseguo install.sh dentro WSL'
        $inner = "curl -fsSL '$RawBase/install.sh' | bash -s -- $($shArgs -join ' ')"
        Write-Info "Comando in WSL: $inner"
        $cmd = $wslTarget + @('--', 'bash', '-c', $inner)
    }

    & wsl.exe @cmd | Out-Host   # Out-Host: l'output non finisce nel valore di ritorno
    $code = $LASTEXITCODE
    if ($code -ne 0) { Write-Failure "install.sh e' terminato con codice $code"; return $code }

    # --- 5. Come avviare kitty ------------------------------------------------------------
    # le opzioni possono arrivare anche da KITTY_SETUP_ARGS (irm | iex)
    if (($shArgs -notcontains '--uninstall') -and ($shArgs -notcontains '--dry-run')) {
        Write-Step 'Come avviare kitty'
        Write-Info 'kitty gira dentro WSL e la finestra la mostra WSLg:'
        Write-Info '  - dal menu Start: cerca "kitty" (voce con il nome della distro)'
        $d = if ($Distro) { "-d $Distro " } else { '' }
        Write-Info "  - da PowerShell:  wsl $($d)-- ~/.local/kitty.app/bin/kitty"
        Write-Info "Su Windows non e' stato modificato nulla."
    }
    return 0
}

# Con irm | iex non si usa exit, altrimenti si chiuderebbe la finestra di PowerShell
$rc = Invoke-KittySetup @PSBoundParameters
if ($PSCommandPath) { exit $rc } elseif ($rc -ne 0) { Write-Host "kitty-setup terminato con codice $rc" -ForegroundColor Yellow }
