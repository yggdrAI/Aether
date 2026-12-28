"""Lyrics for your own files: from a .lrc or .txt file beside the music, from the file's tags, and, if you
switch it on, from LRCLIB, an open database people contribute to. Never for Spotify: its rules do not allow it."""
import json, re, time
from pathlib import Path
import requests
from .common import AGENT, Problem
STAMP = re.compile(r"\[(\d{1,3}):(\d{1,2}(?:[.:]\d{1,3})?)\]")
def parse(text):
    """Timed lines [[seconds, words]], or None if there are no times."""
    out, off = [], 0.0
    m = re.search(r"\[offset:\s*([+-]?\d+)\s*\]", text or "", re.I); off = int(m[1]) / 1000 if m else 0.0
    for line in (text or "").splitlines():
        t = STAMP.findall(line)
        if t: w = re.sub(r"<\d+:[\d.]+>", "", STAMP.sub("", line)).strip(); out += [[max(0.0, int(a) * 60 + float(b.replace(":", ".")) - off), w] for a, b in t]
    return sorted(out) if len(out) > 1 else None
def plain(text): return "\n".join(l for l in (re.sub(r"^\[\w+:.*\]$", "", x).rstrip() for x in text.splitlines())).strip()
class Words:
    def __init__(self, lib, conf): self.lib, self.conf, self.wait = lib, conf, 0
    def find(self, i, fresh=False):
        t = self.lib.track(i)
        if not t: return None
        p = Path(t["path"])
        for f in (p.with_suffix(".lrc"), p.with_suffix(".txt")):
            try: s = f.read_text(encoding="utf-8-sig", errors="replace")[:200000] if f.is_file() else ""
            except OSError: s = ""
            if s.strip(): return self.out(s, "File beside the music")
        if (t["words"] or "").strip(): return self.out(t["words"], "The file's own tags")
        r = self.lib.one("select * from lyrics where track=?", i)
        if r and (r["synced"] or r["plain"]): return self.out(r["synced"] or r["plain"], r["source"])
        if not self.conf["lyricsOnline"]: return {"lines": None, "text": "", "source": "", "off": True}
        if r and not fresh and time.time() - r["at"] < 7 * 86400: return {"lines": None, "text": "", "source": "", "instrumental": r["source"] == "instrumental"}
        if time.time() < self.wait: raise Problem("LRCLIB asks for a pause")
        ask = lambda path, q: requests.get("https://lrclib.net/api/" + path, params=q, headers={"User-Agent": AGENT, "Lrclib-Client": "Aether Sonora 1.0"}, timeout=12)
        q = {"track_name": t["title"], "artist_name": t["artist"]}
        try:
            r = ask("get", {**q, "album_name": t["album"], "duration": round(t["duration"] or 0)}); d = r.json() if r.status_code == 200 else None
            if r.status_code == 404: r = ask("search", q); d = min((x for x in r.json() if abs((x.get("duration") or 0) - (t["duration"] or 0)) < 4), key=lambda x: (not x.get("syncedLyrics"), abs(x["duration"] - t["duration"])), default=None) if r.status_code == 200 else None
        except (requests.RequestException, ValueError): raise Problem("LRCLIB cannot be reached")
        if r.status_code in (429, 503): self.wait = time.time() + int(r.headers.get("Retry-After") or 60) * 1.2; raise Problem("LRCLIB asks for a pause")
        d = d or {}; none = bool(d.get("instrumental")); s, w = d.get("syncedLyrics") or "", d.get("plainLyrics") or ""
        self.lib.x("insert or replace into lyrics(track,at,synced,plain,source) values(?,?,?,?,?)", i, time.time(), s, w, "instrumental" if none else "LRCLIB")
        return self.out(s or w, "LRCLIB") if s or w else {"lines": None, "text": "", "source": "", "instrumental": none}
    @staticmethod
    def out(s, source): l = parse(s); return {"lines": l, "text": "" if l else plain(s), "source": source}
