#!/usr/bin/env python3
"""Usage: ./update.py [package ...]"""

import json
import os
import re
import subprocess
import sys
import urllib.request
from pathlib import Path

FILE = Path(__file__).parent / "sources.json"

def gh_get(path):
    req = urllib.request.Request(
        f"https://api.github.com/{path}",
        headers={"Accept": "application/vnd.github+json"},
    )
    if token := os.environ.get("GITHUB_TOKEN"):
        req.add_header("Authorization", f"Bearer {token}")
    with urllib.request.urlopen(req) as r:
        return json.load(r)

def latest_tag(p):
    owner, repo = p["owner"], p["repo"]
    if not p.get("prerelease") and not p.get("tagRegex"):
        return gh_get(f"repos/{owner}/{repo}/releases/latest")["tag_name"]

    releases = gh_get(f"repos/{owner}/{repo}/releases?per_page=100")
    rx = re.compile(p["tagRegex"]) if p.get("tagRegex") else None
    for r in releases:  # newest first
        if r["draft"]:
            continue
        if r["prerelease"] and not p.get("prerelease"):
            continue
        if rx and not rx.search(r["tag_name"]):
            continue
        return r["tag_name"]
    raise ValueError("no matching release found")

def prefetch(url):
    out = subprocess.run(
        ["nix", "store", "prefetch-file", "--json", url],
        check=True,
        capture_output=True,
        text=True,
    ).stdout
    return json.loads(out)["hash"]


def main():
    only = set(sys.argv[1:])
    data = json.loads(FILE.read_text())
    failed = False

    for name, p in data.items():
        if only and name not in only:
            continue
        try:
            tag = latest_tag(p)
            prefix = p.get("tagPrefix", "")
            if not tag.startswith(prefix):
                raise ValueError(f"tag {tag!r} lacks prefix {prefix!r}")
            version = tag[len(prefix) :]
            if version == p["version"]:
                print(f"{name}: up to date ({version})")
                continue

            print(f"{name}: {p['version']} -> {version}")
            hashes = {}
            for system, a in p["assets"].items():
                asset = a["name"].replace("{version}", version).replace("{tag}", tag)
                url = f"https://github.com/{p['owner']}/{p['repo']}/releases/download/{tag}/{asset}"
                hashes[system] = prefetch(url)

            for system, h in hashes.items():
                p["assets"][system]["hash"] = h
            p["version"] = version
            FILE.write_text(json.dumps(data, indent=2) + "\n")
        except Exception as e:
            failed = True
            print(f"{name}: FAILED: {e}", file=sys.stderr)

    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
