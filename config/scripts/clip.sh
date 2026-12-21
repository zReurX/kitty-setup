#!/bin/sh
# Copia stdin negli appunti con lo strumento disponibile sul sistema.
if command -v pbcopy >/dev/null 2>&1; then exec pbcopy
elif command -v clip.exe >/dev/null 2>&1; then exec clip.exe
elif [ -n "${WAYLAND_DISPLAY:-}" ] && command -v wl-copy >/dev/null 2>&1; then exec wl-copy
elif command -v xclip >/dev/null 2>&1; then exec xclip -selection clipboard
elif command -v wl-copy >/dev/null 2>&1; then exec wl-copy
else exec kitten clipboard
fi
