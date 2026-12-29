#!/bin/sh
# Tries a built bdlp without YouTube: ./smoke.sh ./bdlp
# Finds a video on a page from a server on this computer, with a cookie, and downloads it into a
# folder and a name with odd characters.
set -eu
bdlp=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
py=$(command -v python3 || command -v python)
dir=$(mktemp -d)
trap 'cd /; kill $server 2> /dev/null || true; wait $server 2> /dev/null || true; rm -rf "$dir"' EXIT
cd "$dir"
cat > server.py << 'PY'
import http.server
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path.startswith("/releases/"):
            if self.path == "/releases/latest":
                self.send_response(302)
                self.send_header("Location", "/releases/tag/v" + open("newest").read().strip())
                self.send_header("Content-Length", "0")
                self.end_headers()
                return
            name = "release/" + self.path.split("/")[-1]
            body = open(name, "rb").read() if "/download/" in self.path else b"a release"
            self.send_response(200)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        page = self.path == "/page"
        ok = self.headers.get("Cookie") == "a=b" and (page or self.path == "/clip.mp4")
        body = b'<title>clip</title><video src="/clip.mp4"></video>' if page else bytes(range(256)) * 4096
        lo = 0
        if self.headers.get("Range"):
            lo = int(self.headers["Range"].split("=")[1].split("-")[0])
        self.send_response(403 if not ok else 206 if self.headers.get("Range") else 200)
        self.send_header("Content-Type", "text/html" if page else "video/mp4")
        self.send_header("Content-Length", str(len(body) - lo))
        if self.headers.get("Range"):
            self.send_header("Content-Range", f"bytes {lo}-{len(body) - 1}/{len(body)}")
        self.end_headers()
        self.wfile.write(body[lo:])
    def do_HEAD(self):
        self.do_GET()
    def log_message(self, *a):
        pass
s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H)
open("port.tmp", "w").write(str(s.server_port))
import os
os.replace("port.tmp", "port")
s.serve_forever()
PY
"$py" server.py &
server=$!
for _ in 1 2 3 4 5 6 7 8 9 10; do [ -f port ] || sleep 1; done
printf '# Netscape HTTP Cookie File\n127.0.0.1\tFALSE\t/\tFALSE\t0\ta\tb\n' > cookies.txt
"$bdlp" --version
"$bdlp" --ignore-config -v --retries 1 --cookies cookies.txt -o 'new folder/é & 100%% %(title)s.%(ext)s' \
    --exec 'echo ran {}' "http://127.0.0.1:$(cat port)/page" > out
cat out
file=$(ls "new folder")
"$py" -c 'import sys; sys.exit(open(sys.argv[1], "rb").read() != bytes(range(256)) * 4096)' "new folder/$file"
grep -q 'ran .*new folder.* & 100% clip' out

# Prefer manual captions and preserve repeated speech after a pause.
"$py" - <<'PY'
import json
events = [
    dict(tStartMs=1000, dDurationMs=2000, segs=[dict(utf8="Hello"), dict(utf8=" world.")]),
    dict(tStartMs=1500, dDurationMs=1500, segs=[dict(utf8="Hello\nworld.")]),
    dict(tStartMs=62000, segs=[dict(utf8="Hello world.")]),
]
def track(cues):
    return [dict(ext="json3", data=json.dumps(dict(events=cues)))]
with open("talk.json", "w") as f:
    json.dump(dict(id="talk", title="Talk", formats=[], subtitles=dict(en=track(events)),
                   automatic_captions=dict(en=track([]), de=track([dict(segs=[dict(utf8="Hallo")])]))), f)
PY
transcript() { "$bdlp" --ignore-config --load-info-json talk.json --transcript "$@" > text && tr -d '\r' < text; }
[ "$(transcript)" = "$(printf 'Hello world.\n\nHello world.')" ]
[ "$(transcript --timestamps)" = "$(printf '[0:01] Hello world.\n[1:02] Hello world.')" ]
[ "$(transcript --sub-langs de)" = "Hallo" ]
if transcript --sub-langs fr; then exit 1; fi
[ ! -s text ]

# Updates a copy of bdlp from releases on this computer. The new version only knows how to say 9.9.9.
mkdir installed release
case "$(uname -s)" in
MINGW* | MSYS*)
    asset=bdlp.exe mine=installed/bdlp.exe
    echo 'int puts(const char *); int main(void) { return puts("9.9.9") < 0; }' > new.c
    "${BLOOD_CC:-clang}" new.c -o release/bdlp.exe
    ;;
*)
    case "$(uname -s)" in Darwin) asset=bdlp-macos-arm64.tar.gz ;; *) asset=bdlp-linux-x64.tar.gz ;; esac
    mine=installed/bdlp
    printf '#!/bin/sh\necho 9.9.9\n' > bdlp
    chmod +x bdlp
    tar -czf "release/$asset" bdlp
    rm bdlp
    ;;
esac
cp "$bdlp" "$mine"
update() { BDLP_RELEASES="http://127.0.0.1:$(cat port)/releases" "$mine" --ignore-config --retries 1 -U; }
version() { "$mine" --version | tr -d '\r'; }
was=$(version)
echo "$was" > newest
update
[ "$(version)" = "$was" ]
echo 9.9.9 > newest
# A wrong checksum, then a release that isn't what it says, change nothing.
printf '%064d  %s\n' 0 "$asset" > release/SHA256SUMS
if update; then exit 1; fi
sum() { if command -v sha256sum > /dev/null; then sha256sum -- "$1"; else shasum -a 256 -- "$1"; fi; }
(cd release && sum "$asset" > ../sums && mv ../sums SHA256SUMS)
echo 9.9.8 > newest
if update; then exit 1; fi
[ "$(version)" = "$was" ]
echo 9.9.9 > newest
update
[ "$(version)" = 9.9.9 ]
[ -z "$(ls -A installed | grep update || true)" ]

# The same cookie from a made-up Helium profile. macOS keeps the key in Keychain, so not there.
case "$(uname -s)" in
MINGW* | MSYS*)
    profile="imput/Helium/User Data"
    sealed=0707070707070707070707071da0b1e8f5fdff60f06e10609631c439bf0ed055e6d7137ebd835f52f99e43bb45348e07495261383ce35e7cba0829dc9a
    # Windows seals the key for whoever runs this.
    key=$(powershell -NoProfile -Command 'Add-Type -AssemblyName System.Security; [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("DPAPI") + [Security.Cryptography.ProtectedData]::Protect([byte[]](0..31), $null, "CurrentUser"))' | tr -d '\r\n')
    export LOCALAPPDATA="$(cygpath -m "$dir")"
    ;;
Linux)
    profile=net.imput.helium
    sealed=2bb01eebe40ccff8b9d3b700273158b01eee6bedeecab4de6dba0816a56b0038d3dd57fac24bf9d72551272302fd9719
    key=
    export HELIUM_CONFIG_HOME="$dir"
    ;;
*) echo "smoke test passed"; exit ;;
esac
mkdir -p "$profile/Default/Network"
printf '{"os_crypt":{"encrypted_key":"%s"}}' "$key" > "$profile/Local State"
"$py" - "$profile/Default/Network/Cookies" "$sealed" << 'PY'
import sqlite3, sys
db = sqlite3.connect(sys.argv[1])
db.execute("CREATE TABLE meta (key, value)")
db.execute("INSERT INTO meta VALUES ('version', '24')")
db.execute("CREATE TABLE cookies (host_key, name, value, encrypted_value, path, expires_utc, is_secure)")
db.execute("INSERT INTO cookies VALUES ('127.0.0.1', 'a', '', ?, '/', 0, 0)", (b"v10" + bytes.fromhex(sys.argv[2]),))
db.commit()
db.close()
PY
"$bdlp" --ignore-config --retries 1 -b helium -o 'from helium.%(ext)s' "http://127.0.0.1:$(cat port)/page"
[ -s "from helium.mp4" ]
echo "smoke test passed"
