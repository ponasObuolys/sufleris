set -eu
w=/opt/homebrew/opt/whisper.cpp
g=/opt/homebrew/opt/ggml
clang -O3 -I"$w/include" -I"$g/include" -L"$w/lib" -lwhisper -L"$g/lib" -lggml "$src/recognize.c" -o "$dest"
codesign --force --sign - "$dest"
