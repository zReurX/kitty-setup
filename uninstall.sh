#!/usr/bin/env bash
# Rimuove la configurazione di kitty-setup (equivale a install.sh --uninstall).
# Accetta anche --dry-run e --yes.
set -euo pipefail
exec "$(cd "$(dirname "$0")" && pwd)/install.sh" --uninstall "$@"
