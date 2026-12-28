#!/bin/sh
# Builds ./bdlp (bdlp.exe on Windows) with a JavaScript engine inside. Needs Blood, Clang, curl and
# unzip. On Windows, run it in Git Bash, which needs no unzip.
set -eu
cd "$(dirname "$0")"
quickjs=0.19.0
quickjs_sha=755a7a2f1c432402e31d7b7e903be09ce30d73a3be6ed4c9f219e1c0621946c7
cc=${BLOOD_CC:-clang}
exe=
# YouTube's script needs more stack than Windows gives a program by default.
flags="-lm -lpthread"
case "$(uname -s)" in
MINGW* | MSYS*) exe=.exe flags="-Wl,/STACK:8388608" ;;
Darwin) flags="-Wl,-dead_strip" ;;
*) flags="-Wl,--gc-sections -s $flags" ;;
esac
sha() { if command -v sha256sum > /dev/null; then sha256sum < "$1"; else shasum -a 256 < "$1"; fi | cut -c1-64; }

mkdir -p build
blood build bdlp.main --release -o "build/bdlp$exe" &

curl -fsSL --retry 5 -o build/quickjs.zip "https://github.com/quickjs-ng/quickjs/releases/download/v$quickjs/quickjs-amalgam.zip"
[ "$(sha build/quickjs.zip)" = "$quickjs_sha" ] || { echo "QuickJS isn't the file it should be" >&2; exit 1; }
mkdir -p build/quickjs
# Git Bash has no unzip, but Windows' tar opens zip files.
if [ -n "$exe" ]; then "$SYSTEMROOT/System32/tar.exe" -xf build/quickjs.zip -C build/quickjs; else unzip -qo build/quickjs.zip -d build/quickjs; fi
# The license as C text.
sed 's/\r$//; s/\\/\\\\/g; s/"/\\"/g; s/^/"/; s/$/\\n"/' js/LICENSE-quickjs > build/quickjs/license.h
# shellcheck disable=SC2086
"$cc" -std=gnu11 -Os -DNDEBUG -D_GNU_SOURCE -w -ffunction-sections -fdata-sections -Ibuild/quickjs \
    js/engine.c build/quickjs/quickjs-amalgam.c -o "build/engine$exe" $flags

# It should run a script, survive endless recursion and offer nothing but the language.
cat > build/try.js << 'JS'
let deep = "no error";
try { (function f() { f(); })(); } catch (e) { deep = e.name; }
print("engine", deep, typeof process, typeof std, typeof require);
JS
got=$("build/engine$exe" build/try.js | tr -d '\r')
[ "$got" = "engine RangeError undefined undefined undefined" ] || { echo "The JavaScript engine doesn't work: $got" >&2; exit 1; }

wait $!
{
    cat "build/bdlp$exe" "build/engine$exe"
    # What src/player.blood looks for at the end of the file.
    printf '%s%016dbdlp-js1' "$(sha "build/engine$exe")" "$(wc -c < "build/engine$exe" | tr -d ' ')"
} > build/whole
chmod +x build/whole
mv build/whole "bdlp$exe"
rm -r build
