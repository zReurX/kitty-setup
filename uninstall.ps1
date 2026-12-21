<#
.SYNOPSIS
  Rimuove la configurazione di kitty-setup dalla distro WSL (equivale a install.ps1 -Uninstall).
  Con irm | iex usa invece:  $env:KITTY_SETUP_ARGS = '--uninstall'; irm .../install.ps1 | iex
#>
[CmdletBinding()]
param(
    [string]$Distro,
    [switch]$DryRun,
    [switch]$Yes
)
$installer = Join-Path $PSScriptRoot 'install.ps1'
if (-not (Test-Path $installer)) {
    Write-Error 'install.ps1 non trovato accanto a questo script.'
    exit 1
}
$params = @{ Uninstall = $true; DryRun = $DryRun; Yes = $Yes }
if ($Distro) { $params.Distro = $Distro }
& $installer @params
exit $LASTEXITCODE
