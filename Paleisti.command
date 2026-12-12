#!/bin/bash
set -eu
cd "$(dirname "$0")"
app="$PWD/Sufleris.app"
if [[ ! -x "$app/Contents/MacOS/Sufleris" || ! -x "$app/Contents/MacOS/balsas" ]]; then
    echo "Trūksta vykdomųjų failų. Išskleisk visą archyvą arba iš naujo surink programą pagal README.md." >&2
    exit 1
fi
/usr/bin/codesign --verify --deep --strict "$app"
if [[ ! -f /opt/homebrew/opt/whisper.cpp/lib/libwhisper.1.dylib || ! -f /opt/homebrew/opt/ggml/lib/libggml.1.dylib ]]; then
    echo "Balso sekimui reikia bibliotekų whisper.cpp ir ggml. Žr. README.md." >&2
fi
if [[ ! -s "$HOME/Tools/whisper-models/ggml-large-v3-turbo.bin" && ! -s "$HOME/.local/share/whisper/ggml-large-v3.bin" ]]; then
    echo "Balso sekimui reikia vietinio „Whisper“ modelio. Žr. README.md." >&2
fi
if [[ "${1:-}" == "--check" ]]; then
    echo "Programa rasta, parašas patikrintas."
    exit 0
fi
exec /usr/bin/open "$app"
