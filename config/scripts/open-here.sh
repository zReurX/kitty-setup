#!/bin/sh
# Apre la cartella corrente nel file manager del sistema.
if command -v open >/dev/null 2>&1 && [ "$(uname)" = Darwin ]; then exec open .
elif command -v explorer.exe >/dev/null 2>&1; then exec explorer.exe .
else exec xdg-open .
fi
