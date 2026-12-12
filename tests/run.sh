#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p build
swiftc -O -module-cache-path "$PWD/build/cache" -target arm64-apple-macos14.0 \
    src/{Text,Cursor,Motion,State,Voice}.swift tests/main.swift -o build/check
exec ./build/check
