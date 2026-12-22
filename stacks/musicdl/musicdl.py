"""downloads the songs on my lists from youtube music into the music library.

every list file in /music/lists (csv, spotify json or "artist - title" lines) becomes a playlist
<name>.m3u8 in /music with its first LIMIT songs. songs already downloaded are skipped, songs that
leave a list stay on disk. loops: scan, download, sleep INTERVAL_HOURS, repeat.
"""

import csv
import json
import os
import re
import sys
import time
from pathlib import Path

from mutagen.oggopus import OggOpus
from yt_dlp import YoutubeDL
from ytmusicapi import YTMusic

MUSIC = Path("/music")
LISTS = MUSIC / "lists"
STATE = MUSIC / ".musicdl"
DONE = STATE / "done.json"        # "artist - title" (lowercase) -> file path relative to /music
FAILED = STATE / "failed.txt"     # songs not found or not downloaded in the last run
LIMIT = int(os.environ.get("LIMIT", "500"))
INTERVAL = float(os.environ.get("INTERVAL_HOURS", "24"))
PAUSE = 3                         # seconds between downloads, to stay polite


def log(msg):
    print(time.strftime("%Y-%m-%d %H:%M:%S"), msg, flush=True)


def clean(name):
    """a safe file or folder name (samba/windows rules)."""
    name = re.sub(r'[<>:"/\\|?*\x00-\x1f]', "_", name).strip(" .")
    return name[:120] or "_"


def pick(row, *words):
    """the first column whose header contains one of the words."""
    for word in words:
        for key, value in row.items():
            if key and word in key.lower() and value:
                return value.strip()
    return ""


def read_list(path):
    """[(artist, title, album)] in list order."""
    text = path.read_text(encoding="utf-8-sig")
    songs = []
    if path.suffix == ".json":  # spotify account data export (YourLibrary.json)
        for t in json.loads(text).get("tracks", []):
            songs.append((t.get("artist", ""), t.get("track", ""), t.get("album", "")))
    elif path.suffix == ".csv":  # exports from transfer services: needs track and artist columns
        for row in csv.DictReader(text.splitlines()):
            songs.append((pick(row, "artist"), pick(row, "track name", "title", "track", "name"),
                          pick(row, "album")))
    else:  # one "artist - title" per line, # comments at the line start or after two spaces (failed.txt)
        for line in text.splitlines():
            line = re.split(r"^#|\s{2,}#", line.strip(), maxsplit=1)[0]
            if " - " in line:
                artist, title = line.split(" - ", 1)
                songs.append((artist.strip(), title.strip(), ""))
    return [s for s in songs if s[0] and s[1]][:LIMIT]


def find(yt, artist, title):
    """the best youtube music match: a song if there is one, else a video."""
    query = f"{artist} {title}"
    for kind in ("songs", "videos"):
        for hit in yt.search(query, filter=kind, limit=5):
            if hit.get("videoId"):
                return hit
    return None


def download(hit, artist, title, album):
    """download one song as opus, tag it, return its path relative to /music."""
    album = album or (hit.get("album") or {}).get("name") or "singles"
    rel = Path(clean(artist)) / clean(album) / f"{clean(title)}.opus"
    target = MUSIC / rel
    target.parent.mkdir(parents=True, exist_ok=True)
    opts = {
        "format": "bestaudio/best",
        "outtmpl": str(target.with_suffix("")) + ".%(ext)s",
        "postprocessors": [
            {"key": "FFmpegExtractAudio", "preferredcodec": "opus"},  # no re-encode if already opus
            {"key": "FFmpegThumbnailsConvertor", "format": "jpg", "when": "before_dl"},  # webp -> jpg
            {"key": "EmbedThumbnail"},
        ],
        "writethumbnail": True,
        "quiet": True,
        "no_warnings": True,
        "noprogress": True,
        "cachedir": False,
    }
    with YoutubeDL(opts) as ydl:
        ydl.download([f"https://music.youtube.com/watch?v={hit['videoId']}"])
    tags = OggOpus(target)
    tags["title"], tags["artist"], tags["album"] = title, artist, album
    tags.save()
    return str(rel).replace(os.sep, "/")


def save(path, text):
    """write to a temp file and rename it, so a crash never leaves half a file."""
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_text(text, encoding="utf-8")
    tmp.replace(path)


def run(yt):
    STATE.mkdir(exist_ok=True)
    LISTS.mkdir(exist_ok=True)
    done = json.loads(DONE.read_text(encoding="utf-8")) if DONE.exists() else {}
    failed = []
    for path in sorted(LISTS.iterdir()):
        if path.suffix not in (".csv", ".json", ".txt"):
            continue
        try:
            songs = read_list(path)
        except Exception as e:  # one bad list must not stop the others
            failed.append(f"# {path.name}: {e}")
            log(f"can't read {path.name}: {e}")
            continue
        log(f"{path.name}: {len(songs)} songs")
        entries = []
        for artist, title, album in songs:
            key = f"{artist} - {title}".lower()
            if key not in done or not (MUSIC / done[key]).exists():
                try:
                    hit = find(yt, artist, title)
                    if not hit:
                        raise LookupError("no match")
                    done[key] = download(hit, artist, title, album)
                    save(DONE, json.dumps(done, indent=1, ensure_ascii=False))
                    log(f"got {artist} - {title}")
                    time.sleep(PAUSE)
                except Exception as e:  # one bad song must not stop the run
                    failed.append(f"{artist} - {title}  # {e}")
                    log(f"failed {artist} - {title}: {e}")
                    continue
            entries.append(done[key])
        playlist = MUSIC / f"{path.stem}.m3u8"
        playlist.write_text("#EXTM3U\n" + "".join(f"{e}\n" for e in entries), encoding="utf-8")
    FAILED.write_text("".join(f"{f}\n" for f in failed), encoding="utf-8")
    log(f"done, {len(failed)} failed (see {FAILED})")


def main():
    yt = YTMusic()
    while True:
        try:
            run(yt)
        except Exception as e:
            log(f"run failed: {e}")
        if "--once" in sys.argv:
            break
        time.sleep(INTERVAL * 3600)


if __name__ == "__main__":
    main()
