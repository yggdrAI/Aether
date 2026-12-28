"""Looks up artists, albums and credits in MusicBrainz, and similar artists in ListenBrainz. Both are open databases.
What you look up is sent to them, nothing else; it can be switched off."""
import re, threading, time
import requests
from .common import AGENT, Problem
MB, LB = "https://musicbrainz.org/ws/2/", "https://labs.api.listenbrainz.org/similar-artists/json"
ALGO = "session_based_days_7500_session_300_contribution_5_threshold_10_limit_100_filter_True_skip_30"
ID = re.compile(r"[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}")
class Discover:
    def __init__(self, conf): self.conf, self.lock, self.last, self.seen, self.http = conf, threading.Lock(), 0, {}, requests.Session(); self.http.headers["User-Agent"] = AGENT
    def get(self, url, **q):
        if not self.conf["discover"]: raise Problem("Discovery is switched off in Settings")
        key = url + repr(sorted(q.items()))
        if key in self.seen: return self.seen[key]
        for turn in range(3):
            with self.lock: # MusicBrainz asks for one request a second
                time.sleep(max(0, self.last + 1.1 - time.time())); self.last = time.time()
                try: r = self.http.get(url, params=q, timeout=15)
                except requests.RequestException: raise Problem("The music database cannot be reached")
            if r.status_code != 503: break
            time.sleep(1.5)
        if r.status_code == 404: raise Problem("Nothing found")
        if r.status_code >= 400: raise Problem("The music database is busy, try again in a moment")
        d = r.json()
        if len(self.seen) > 300: self.seen.clear()
        self.seen[key] = d; return d
    def search(self, words, kind):
        words = str(words).strip()[:150]
        if not words: return []
        q = re.sub(r'([+\-&|!(){}\[\]^"~*?:\\/])', r"\\\1", words)
        if kind == "artist": return [{"kind": "artist", "id": a["id"], "title": a["name"], "sub": " · ".join(x for x in (a.get("type"), (a.get("area") or {}).get("name"), (a.get("life-span") or {}).get("begin", "")[:4], a.get("disambiguation")) if x)} for a in self.get(MB + "artist", query=q, fmt="json", limit=20).get("artists", [])]
        if kind == "album": return [self.group(g) for g in self.get(MB + "release-group", query=q, fmt="json", limit=20).get("release-groups", [])]
        return [{"kind": "track", "id": r["id"], "title": r["title"], "sub": self.names(r), "secs": (r.get("length") or 0) / 1000, "album": ((r.get("releases") or [{}])[0]).get("title", "")} for r in self.get(MB + "recording", query=q, fmt="json", limit=25).get("recordings", [])]
    @staticmethod
    def names(r): return "".join(c.get("name", "") + c.get("joinphrase", "") for c in r.get("artist-credit", []) if isinstance(c, dict))
    def group(self, g): return {"kind": "album", "id": g["id"], "title": g["title"], "sub": self.names(g) or g.get("primary-type") or "", "year": g.get("first-release-date", "")[:4], "type": " ".join([g.get("primary-type") or "", *g.get("secondary-types", [])]), "art": f"https://coverartarchive.org/release-group/{g['id']}/front-250"}
    def check(self, i):
        if not ID.fullmatch(str(i)): raise Problem("Unknown entry")
        return i
    def artist(self, i):
        d = self.get(MB + "artist/" + self.check(i), inc="genres+url-rels", fmt="json"); g = self.get(MB + "release-group", artist=i, fmt="json", limit=100, type="album|ep").get("release-groups", [])
        links = [{"name": n, "url": r["url"]["resource"]} for r in d.get("relations", []) for n in [{"official homepage": "Website", "bandcamp": "Bandcamp", "wikidata": None}.get(r["type"])] if n and r["url"]["resource"].startswith("https://") and not r.get("ended")]
        return {"id": i, "name": d["name"], "about": " · ".join(x for x in (d.get("type"), (d.get("area") or {}).get("name"), "–".join(x for x in ((d.get("life-span") or {}).get("begin") or "", (d.get("life-span") or {}).get("end") or "") if x)) if x), "genres": [x["name"] for x in sorted(d.get("genres", []), key=lambda x: -x["count"])[:6]], "links": links[:4],
                "albums": sorted([self.group(x) for x in g if not x.get("secondary-types")], key=lambda x: x["year"] or "9999")}
    def similar(self, i): 
        d = self.get(LB, artist_mbids=self.check(i), algorithm=ALGO); d = d if isinstance(d, list) else []; return [{"kind": "artist", "id": a["artist_mbid"], "title": a["name"], "sub": a.get("comment") or a.get("type") or ""} for a in d[:24] if ID.fullmatch(a.get("artist_mbid", ""))]
    def album(self, i):
        d = self.get(MB + "release", **{"release-group": self.check(i)}, inc="recordings+labels+artist-credits", fmt="json", limit=5).get("releases", []); r = next((x for x in d if x.get("status") == "Official"), d[0] if d else None)
        if not r: raise Problem("Nothing found")
        return {"id": i, "title": r["title"], "artist": self.names(r), "date": r.get("date", ""), "label": ", ".join({(l.get("label") or {}).get("name", "") for l in r.get("label-info", [])} - {""}), "country": r.get("country") or "", "tracks": [{"id": t["recording"]["id"], "title": t["title"], "n": t["number"], "secs": (t.get("length") or 0) / 1000} for m in r.get("media", []) for t in m.get("tracks", [])]}
    def credits(self, i):
        d = self.get(MB + "recording/" + self.check(i), inc="artist-credits+artist-rels+work-rels+work-level-rels+releases", fmt="json"); by = {}
        for r in d.get("relations", []):
            if "artist" in r: by.setdefault(", ".join(r.get("attributes") or []) or r["type"], []).append(r["artist"]["name"])
            for w in (r.get("work") or {}).get("relations", []):
                if "artist" in w: by.setdefault(w["type"], []).append(w["artist"]["name"])
        return {"id": i, "title": d["title"], "artist": self.names(d), "date": d.get("first-release-date", ""), "credits": [{"role": k[:1].upper() + k[1:], "names": ", ".join(dict.fromkeys(v))} for k, v in by.items()]}
