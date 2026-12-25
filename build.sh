#!/bin/sh
# Builds ./bdlp (bdlp.exe on Windows) with a JavaScript engine inside. Needs Blood, Clang and Bun 1.5.
# On Windows, run it in Git Bash.
set -eu
cd "$(dirname "$0")"
exe=
case "$(uname -s)" in MINGW* | MSYS*) exe=.exe ;; esac
sha() { if command -v sha256sum > /dev/null; then sha256sum < "$1"; else shasum -a 256 < "$1"; fi | cut -c1-64; }

mkdir -p build
blood build bdlp.main --release -o "build/bdlp$exe" &
bun build --compile --minify --aot --outfile "build/engine$exe" js/engine.js
wait $!
{
    cat "build/bdlp$exe" "build/engine$exe"
    # What src/player.blood looks for at the end of the file.
    printf '%s%016dbdlp-js1' "$(sha "build/engine$exe")" "$(wc -c < "build/engine$exe" | tr -d ' ')"
} > build/whole
chmod +x build/whole
mv build/whole "bdlp$exe"
rm "build/bdlp$exe" "build/engine$exe"
