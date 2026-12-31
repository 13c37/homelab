"""Checks before the helper may join any torrent: the vpn is up and the share holds only listed bundles."""

import io
import json
import os
import secrets
import sys
import urllib.request
import zipfile
from pathlib import Path

APP = Path(__file__).resolve().parent
SHARE = APP / "data" / "share"
API = "https://swarm.manycopies.org/share/v1/"
GB = 20
UPLOAD_KIB = "1024"


def bundles():
    lines = (APP / "bundles.txt").read_text().splitlines()
    return dict(line.split() for line in lines if line and not line.startswith("#"))


def check_vpn():
    """The tunnel is cloudflare warp, and cloudflare says whether a request came through it."""
    with urllib.request.urlopen("https://www.cloudflare.com/cdn-cgi/trace", timeout=15) as r:
        trace = dict(line.split("=", 1) for line in r.read().decode().splitlines() if "=" in line)
    if trace.get("warp") not in ("on", "plus"):
        sys.exit("stopped: this container is not behind the vpn")
    print("vpn is up, peers see", trace["ip"])


def check_plan(plan, allowed):
    if plan["mode"] != "sync" or plan["scope"] != "hosted" or plan["budget"] > GB * 10**9:
        sys.exit("stopped: not a share of the hosted papers within the limit")
    for job in plan["jobs"]:
        if job["source"] != "pmc" or job.get("discover") or allowed.get(job["hash"]) != job["name"]:
            sys.exit(f"stopped: {job['name']} is not in bundles.txt")


def post(name, body):
    req = urllib.request.Request(
        API + name,
        json.dumps(body, ensure_ascii=False).encode(),
        headers={"Content-Type": "application/json", "User-Agent": "ManyCopies-Volunteer/1"},
    )
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read()


def fetch_share(allowed):
    """Asks once for a share. Only the assignment and the torrent files are kept, never the code in the zip."""
    token = secrets.token_hex(32)
    plan = json.loads(post("plan", {"token": token, "mode": "sync", "scope": "hosted", "gb": GB}))
    check_plan(plan["plan"], allowed)
    kit = zipfile.ZipFile(io.BytesIO(post("bundle", {**plan, "token": token})))
    (SHARE / "metadata").mkdir(parents=True, exist_ok=True)
    for job in plan["plan"]["jobs"]:
        name = f"metadata/{job['hash']}.torrent.partinfo"
        (SHARE / name).write_bytes(kit.read(name))
    (SHARE / "share.json").write_bytes(kit.read("share.json"))   # last: it marks the share as complete


def main():
    os.umask(0o077)
    allowed = bundles()
    check_vpn()
    if not (SHARE / "share.json").exists():
        fetch_share(allowed)
    check_plan(json.loads((SHARE / "share.json").read_text())["plan"], allowed)
    # no --sync: nothing is reported to the coordinator. the helper checks signature, hashes and size itself.
    os.execv(sys.executable, [sys.executable, "-u", str(APP / "volunteer.py"), "--start", "--upload-kib", UPLOAD_KIB])


if __name__ == "__main__":
    main()
