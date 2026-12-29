# bdlp

Downloads from YouTube: videos, playlists, channels, live streams, subtitles, comments. Written in
[Blood](https://blood-lang.org).

```sh
bdlp https://youtu.be/aqz-KE-bpKQ          # best quality
bdlp -r 1080 URL                           # at most 1080p
bdlp -a URL                                # audio only
bdlp -x --audio-format mp3 URL             # as an MP3
bdlp -t mp4 URL                            # an MP4 that plays everywhere
bdlp -b helium URL                         # with your Helium logins
bdlp -b ardia:work URL                     # with a specific Ardia profile
bdlp -I 1:10 https://youtube.com/@NAME     # the first ten videos of a channel
bdlp "ytsearch5:big buck bunny"            # the first five search results
bdlp -F URL                                # list formats, then: bdlp -f 299+140 URL
bdlp --help                                # everything else
```

The finished file's path goes to stdout and everything else to stderr, so `mpv "$(bdlp -q URL)"`
works. Colors and progress bars only appear in a terminal; `NO_COLOR=1` or `--color never` turns colors off. If a download stops, run the same command again and it continues.

## Transcripts

```sh
bdlp --transcript URL > transcript.txt
bdlp --transcript --timestamps URL
bdlp --transcript --sub-langs ja URL
```

Only the transcript goes to stdout. bdlp uses YouTube captions and downloads no video or audio.
It prefers English and uses the creator's captions before automatic captions for the same language.
Use `--list-subs` to find a language code. Select one language per run.
If no captions match, bdlp prints an error to stderr and exits with a nonzero status.

## Installing

It's one program. On Linux (x86-64, Ubuntu 22.04 or newer) and macOS (Apple Silicon), put it anywhere on
your `PATH`:

```sh
mkdir -p ~/.local/bin
# Linux
curl -fL https://github.com/extoci/bdlp/releases/latest/download/bdlp-linux-x64.tar.gz | tar -xz -C ~/.local/bin
# macOS
curl -fL https://github.com/extoci/bdlp/releases/latest/download/bdlp-macos-arm64.tar.gz | tar -xz -C ~/.local/bin
```

If you download it with a browser on macOS instead, also run `xattr -d com.apple.quarantine bdlp`, as the
program isn't signed by a registered developer.

On Windows (x86-64), download
[bdlp.exe](https://github.com/extoci/bdlp/releases/latest/download/bdlp.exe) and run it from a terminal.
Windows is new here, and Blood's own support for it is experimental. `--xattrs` does nothing there.
SmartScreen may warn, as the program isn't signed.

[All releases](https://github.com/extoci/bdlp/releases)

`bdlp -U` replaces bdlp with the newest release. It checks the download's checksum and that it runs before it
touches the old one. bdlp never looks for updates by itself. Versions before 0.6.0 need one last download by
hand.

## What you need

- **curl** 7.75 or newer, for every request. macOS and Windows come with it.
- **ffmpeg**, for anything that changes a file: joining WebM or MKV, MP3s, embedding, cutting,
  sections. bdlp joins plain MP4 by itself. Some fully static ffmpeg builds crash when they open web
  addresses, which `--download-sections` needs; your system's package won't.

YouTube scrambles its links with a script, and Blood can't run JavaScript. So bdlp carries a
small engine, [QuickJS-ng](https://github.com/quickjs-ng/quickjs), which runs that script without access
to your files, network or programs. bdlp unpacks it once to `~/.cache/bdlp` (under 1 MB). If it can't run
there, bdlp uses an installed Bun, Deno, or Node 20 or newer, and without any of them it finds fewer
formats. `--js-runtimes bun` always uses your Bun, which saves about half a second per video.

## Beyond YouTube

Vimeo videos without DRM, links to media files and HLS playlists, and web pages with a plain video or an
embedded YouTube or Vimeo player also work. Other sites don't.

## Logins

YouTube doesn't let programs log in with a password. Log in with your browser and use `-b`, which reads
cookies straight from the profile. It knows `helium`, `ardia`,
`chromium`, `chrome` and `brave`. Without a profile name it takes the one used last. `--cookies
FILE` reads a cookies.txt file, and never changes it.

The first time, bdlp asks whether to remember your choice. If you say yes, it uses that browser without `-b`
from then on. It never asks again. The answer is in `~/.config/bdlp/browser` (`%APPDATA%\bdlp\browser` on
Windows): change it there, or delete it to be asked again. `--no-cookies-from-browser` leaves the login out
once.

On Linux and macOS the browser can stay open. On Windows, browsers let nobody else read their cookies while
they run, so bdlp waits until you close it. With a remembered browser it doesn't wait, but says so and goes on
without your login. Chrome and Brave lock their cookies to themselves on Windows, so use Helium or Ardia
there, or `--cookies FILE`.

If the cookies are locked with your desktop keyring, bdlp needs `secret-tool` (package
`libsecret-tools`) or `kwallet-query`. On macOS it asks Keychain.

curl decides which site gets which cookie. Decrypted cookies are never written to disk, put on a
command line, or handed to ffmpeg, aria2c and other tools.

## File names and `--print`

`-o` and `-O` take templates. `%(NAME)s` is a field; `bdlp -j URL` shows them all.

| | |
|---|---|
| `%(title).50s` | the first 50 characters |
| `%(playlist_index)03d` | padded with zeros |
| `%(upload_date>%Y-%m)s` | a date in your format |
| `%(artist,uploader\|Unknown)s` | the first one there is, or a text |
| `%(chapters.0.title)s`, `%(tags.:3)l` | inside lists; `l` joins with commas |
| `%(view_count+1)d` | a little arithmetic |
| `%(track_number&{} - \|)s` | text only when the field exists |
| `%(formats.:.format_id)j`, `%(title)q` | as JSON; quoted for a shell |

`-o` can also name other files (`-o 'thumbnail:%(id)s.%(ext)s'`), and `-P` sets folders the same way.

## Formats

`-f` takes ids and names: `b` (best with both), `bv` and `ba` (best video, best audio), `bv*` (may
include audio), `w…` for the worst. `+` joins, `/` is "or else", `,` downloads several, and
`[height<=720][ext=mp4]` filters. `-S res:1080,vcodec:h264,size` changes what counts as best.

## Settings

One option per line in `~/.config/bdlp/config` (`%APPDATA%\bdlp\config` on Windows), with `#` for comments:

```
-r 1080
--embed-metadata
--sponsorblock-remove sponsor
```

## If you know yt-dlp

Options, templates, filters and format selection mean the same here, with these exceptions:

- `-a` is audio only and `-r` is the height. For URLs from a file use `-B`; for speed, `--limit-rate`.
- Words that aren't a URL are searched on YouTube.
- Left out: plugins, passwords and TV-provider logins, geo tricks, and posing as a
  browser's TLS stack. bdlp says so when you use one of those options.
- Accepted without any effect: `--compat-options`, `--netrc`, `--prefer-insecure`,
  `--buffer-size`, `--file-access-retries` and `--hls-split-discontinuity`.

## Building

You need [Blood](https://blood-lang.org) 0.0.23, Clang 16 or newer, curl and unzip. `build.sh` downloads
QuickJS and checks that it's the exact file it expects.

```sh
blood pkg fetch
blood test
./build.sh          # makes ./bdlp; takes a few minutes. On Windows, use Git Bash
./smoke.sh ./bdlp   # tries it against a small server on your computer; needs Python
```

`blood build bdlp.main --release -o bdlp` makes one without the engine. Use `--dev` for a build in half a minute. Don't run `strip` on the finished file: that removes the
engine.

## Releasing

Change the version in `package.blood` and `src/main.blood` and merge that into `main`. When the tests have passed
on every system, the same run publishes the files it tested, makes the tag, and tries the update on every system.

## Where things are

| File in `src/` | |
|---|---|
| `main`, `options` | settings, the option table, `--help` |
| `job` | what happens to each video and playlist, in order |
| `tube`, `youtube`, `details`, `tabs`, `comments` | YouTube: requests, formats, descriptions, lists, comments |
| `player`, and `js/engine.c` | running YouTube's scripts |
| `sites` | Vimeo, media links, other pages |
| `fetch`, `live`, `net` | downloads, live streams, curl |
| `hls`, `dash`, `mp4` | stream playlists and MP4 joining |
| `ffmpeg`, `post`, `cuts` | everything after the download, SponsorBlock |
| `select`, `sort`, `filter`, `template` | `-f`, `-S`, `--match-filters`, `-o` |
| `update` | `-U` |
| `ui` | colors, progress bars and symbols in a terminal |
| `cookies`, `aes`, `dpapi` | browser profiles and cookie decryption |

HTTP goes through curl because Blood's TLS is, in its authors' words, unaudited and not for
production, and bdlp handles login cookies.

When YouTube stops working, start with `CLIENTS` in `src/tube.blood`.

## QuickJS

The downloads contain QuickJS-ng, under the [MIT License](js/LICENSE-quickjs).
