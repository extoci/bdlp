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
echo "smoke test passed"
