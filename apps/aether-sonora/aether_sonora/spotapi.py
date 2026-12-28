"""Spotify's Web API, for what needs your account: playlists, search, saved songs, devices.
Signing in uses OAuth with PKCE in your own browser; this program never sees your password. The sign-in is kept
encrypted (systemd-creds, bound to you and this computer) and never written down otherwise. Nothing fetched is stored."""
import base64, hashlib, json, os, secrets, subprocess, threading, time, urllib.parse
from http.server import BaseHTTPRequestHandler, HTTPServer
import requests
from .common import AGENT, STATE, Problem, write

ACCOUNTS, API = os.environ.get("SONORA_TEST_ACCOUNTS", "https://accounts.spotify.com"), os.environ.get("SONORA_TEST_API", "https://api.spotify.com/v1")
PORT, REDIRECT = 43879, "http://127.0.0.1:43879/callback"
SCOPES = "user-read-playback-state user-modify-playback-state playlist-read-private playlist-read-collaborative user-library-read user-library-modify user-read-recently-played"
FILE = STATE / "spotify.cred"
PAGE = "<!doctype html><meta charset=utf-8><title>Aether Sonora</title><body style='background:#0b0c0e;color:#f5f6f8;font:18px system-ui;display:grid;place-items:center;height:95vh'><p>%s</p>"

def crypt(how, data):
    r = subprocess.run(["systemd-creds", how, "--user", "--name=aether-sonora-spotify", "-", "-"], input=data, capture_output=True, timeout=20)
    if r.returncode: raise OSError(r.stderr.decode(errors="replace").strip())
    return r.stdout

class Api:
    def __init__(self, conf, changed):
        self.conf, self.changed, self.lock, self.tok, self.me, self.busy, self.note, self.wait, self.srv, self.http = conf, changed, threading.RLock(), None, None, False, "", 0, None, requests.Session()
        self.http.headers["User-Agent"] = AGENT; self.http.trust_env = False
    def load(self):
        """In a worker, at the start."""
        try: self.tok = json.loads(crypt("decrypt", FILE.read_bytes())) if FILE.exists() else None
        except (OSError, ValueError, subprocess.TimeoutExpired): self.note = "The saved sign-in could not be read. Please sign in again."
        if self.tok and self.tok.get("client") != self.conf["spotifyClient"]: self.tok = None
        if self.tok: self.profile()
        self.changed()
    def keep(self):
        try: write(FILE, crypt("encrypt", json.dumps(self.tok).encode()).decode())
        except (OSError, subprocess.TimeoutExpired): FILE.unlink(missing_ok=True); self.note = "This computer cannot store the sign-in safely, so it lasts until the next restart only."
    def state(self): return {"client": bool(self.conf["spotifyClient"]), "signedIn": self.tok is not None, "busy": self.busy, "note": self.note, "name": (self.me or {}).get("name", ""), "premium": (self.me or {}).get("premium"), "until": self.tok.get("until") if self.tok else None, "redirect": REDIRECT}
    def token(self, form):
        r = self.http.post(ACCOUNTS + "/api/token", data={"client_id": self.conf["spotifyClient"], **form}, timeout=15)
        if r.status_code >= 400:
            why = (r.json() if "json" in r.headers.get("content-type", "") else {}).get("error", "")
            if why == "invalid_grant": self.forget("Spotify asks you to sign in again. It does so every six months.")
            raise Problem({"invalid_grant": "Please sign in to Spotify again", "invalid_client": "Spotify does not know this client ID"}.get(why, f"Spotify refused the sign-in ({r.status_code})"))
        return r.json()
    # ---- signing in and out
    def login(self, browser):
        if not self.conf["spotifyClient"]: raise Problem("Enter your client ID first")
        if self.busy: raise Problem("Already waiting for your browser")
        verifier, state = secrets.token_urlsafe(64), secrets.token_urlsafe(24); got = {}
        class Back(BaseHTTPRequestHandler):
            def do_GET(h):
                u = urllib.parse.urlparse(h.path); q = dict(urllib.parse.parse_qsl(u.query)); mine = u.path == "/callback" and secrets.compare_digest(q.get("state", ""), state)
                if mine: got.update(q)
                h.send_response(200 if mine else 404); h.send_header("Content-Type", "text/html; charset=utf-8"); h.send_header("Cache-Control", "no-store"); h.end_headers()
                h.wfile.write((PAGE % ("Done. You can close this page." if "code" in q else "Not signed in. You can close this page.") if mine else "").encode())
            def log_message(h, *a): pass
        try: srv = HTTPServer(("127.0.0.1", PORT), Back)
        except OSError: raise Problem("Port 43879 is in use by another program")
        srv.timeout = 1; self.srv = srv; self.busy, self.note = True, ""; self.changed()
        challenge = base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).decode().rstrip("=")
        browser(ACCOUNTS + "/authorize?" + urllib.parse.urlencode({"client_id": self.conf["spotifyClient"], "response_type": "code", "redirect_uri": REDIRECT, "code_challenge_method": "S256", "code_challenge": challenge, "state": state, "scope": SCOPES}))
        try:
            end = time.time() + 300
            while not got and time.time() < end and self.srv: srv.handle_request()
            if not got: raise Problem("The sign-in was not finished")
            if "code" not in got: raise Problem("You did not allow the access" if got.get("error") == "access_denied" else "Spotify reported: " + str(got.get("error"))[:80])
            t = self.token({"grant_type": "authorization_code", "code": got["code"], "redirect_uri": REDIRECT, "code_verifier": verifier})
            with self.lock: self.tok = {"client": self.conf["spotifyClient"], "access": t["access_token"], "refresh": t["refresh_token"], "ends": time.time() + t.get("expires_in", 3600), "until": time.time() + 180 * 86400}; self.keep()
            self.profile()
        finally: srv.server_close(); self.srv = None; self.busy = False; self.changed()
    def cancel(self): self.srv = None
    def forget(self, note=""): self.tok, self.me, self.note = None, None, note; FILE.unlink(missing_ok=True); self.changed()
    # ---- asking
    def ask(self, method, path, params=None, body=None):
        with self.lock:
            if not self.tok: raise Problem("Sign in to Spotify first")
            if time.time() < self.wait: raise Problem(f"Spotify asks for a pause of {int(self.wait - time.time()) + 1} s")
            for turn in (0, 1):
                if turn or self.tok["ends"] < time.time() + 60:
                    t = self.token({"grant_type": "refresh_token", "refresh_token": self.tok["refresh"]}); self.tok.update(access=t["access_token"], ends=time.time() + t.get("expires_in", 3600), refresh=t.get("refresh_token") or self.tok["refresh"]); self.keep()
                try: r = self.http.request(method, API + path, params=params, json=body, headers={"Authorization": "Bearer " + self.tok["access"]}, timeout=15)
                except requests.RequestException: raise Problem("Spotify cannot be reached")
                if r.status_code != 401: break
            if r.status_code == 429: self.wait = time.time() + min(int(r.headers.get("Retry-After") or 5), 86400)
        if r.status_code >= 400:
            e = (r.json() if "json" in r.headers.get("content-type", "") else {}).get("error", {}); e = e if isinstance(e, dict) else {}
            raise Problem({"PREMIUM_REQUIRED": "Spotify allows this with Premium only", "NO_ACTIVE_DEVICE": "No active Spotify device. Start something in Spotify first.", "QUOTA_EXCEEDED": "Your client ID has used up its requests for now"}.get(e.get("reason"), {403: "Spotify does not allow this", 404: "Spotify did not find it", 429: "Spotify asks for a pause"}.get(r.status_code) or e.get("message") or f"Spotify answered {r.status_code}"))
        return r.json() if r.content and "json" in r.headers.get("content-type", "") else {}
    def profile(self):
        try: m = self.ask("GET", "/me"); self.me = {"name": m.get("display_name") or "", "premium": None if m.get("product") is None else m["product"] == "premium"}; self.note = ""
        except Problem as e: self.note = str(e)
    @staticmethod
    def pic(l): l = [i for i in l or [] if i.get("url", "").startswith("https://")]; return min(l, key=lambda i: abs((i.get("width") or 640) - 300))["url"] if l else ""
    def thing(self, i, kind=None):
        if not i or not i.get("uri"): return None
        kind = kind or i.get("type"); a = i.get("album") or {}
        sub = {"track": ", ".join(x["name"] for x in i.get("artists", [])), "album": ", ".join(x["name"] for x in i.get("artists", [])), "playlist": (i.get("owner") or {}).get("display_name") or "", "artist": "Artist", "episode": (i.get("show") or {}).get("name", "")}.get(kind, "")
        return {"kind": kind, "uri": i["uri"], "id": i.get("id"), "title": i.get("name", ""), "sub": sub, "album": a.get("name", ""), "art": self.pic(i.get("images") or a.get("images")), "duration": (i.get("duration_ms") or 0) / 1000, "link": (i.get("external_urls") or {}).get("spotify", ""), "n": ((i.get("items") or i.get("tracks") or {}).get("total") if kind == "playlist" else i.get("total_tracks")), "explicit": bool(i.get("explicit"))}
    def pages(self, path, pick, most=500, **params):
        out, off = [], 0
        while off < most:
            d = self.ask("GET", path, {"limit": 50, "offset": off, **params}); out += [t for t in (self.thing(pick(i)) for i in d.get("items", []) if i) if t]; off += 50
            if not d.get("next"): break
        return out
    def request(self, what, x):
        idd = lambda s: s if str(s).isalnum() and len(str(s)) < 60 else (_ for _ in ()).throw(Problem("Unknown item"))
        if what == "playlists": return self.pages("/me/playlists", lambda i: i)
        if what == "saved": return self.pages("/me/tracks", lambda i: i.get("track"), 300)
        if what == "albums": return self.pages("/me/albums", lambda i: i.get("album"), 200)
        if what == "recent": return [t for t in (self.thing(i.get("track")) for i in self.ask("GET", "/me/player/recently-played", {"limit": 50}).get("items", [])) if t]
        if what == "playlist": return self.pages(f"/playlists/{idd(x)}/items", lambda i: i.get("item") or i.get("track"))
        if what == "album":
            a = self.ask("GET", f"/albums/{idd(x)}"); out = [self.thing(i) for i in a.get("tracks", {}).get("items", [])]
            for t in out: t["art"], t["album"] = self.pic(a.get("images")), a.get("name", "")
            return out
        if what == "artist": return self.pages(f"/artists/{idd(x)}/albums", lambda i: i, 50)
        if what == "search":
            if not str(x).strip(): return []
            d = self.ask("GET", "/search", {"q": str(x)[:200], "type": "track,album,artist,playlist", "limit": 10}); return [t for k in ("tracks", "artists", "albums", "playlists") for t in (self.thing(i) for i in d.get(k, {}).get("items", []) if i) if t]
        if what == "devices": return [{"id": d["id"], "name": d["name"], "kind": d.get("type", ""), "on": d.get("is_active", False), "volume": d.get("volume_percent"), "fixed": d.get("is_restricted", False)} for d in self.ask("GET", "/me/player/devices").get("devices", []) if d.get("id")]
        if what == "transfer": self.ask("PUT", "/me/player", body={"device_ids": [idd(x)]}); return True
        if what == "queue": self.ask("POST", "/me/player/queue", {"uri": x}); return True
        if what == "play": # {context, uri}: a song inside its playlist or album
            b = {"context_uri": x["context"], "offset": {"uri": x["uri"]}} if x.get("context") else {"uris": [x["uri"]]}; self.ask("PUT", "/me/player/play", body=b); return True
        if what == "has": return bool((self.ask("GET", "/me/library/contains", {"uris": x}) or [False])[0])
        if what in ("save", "unsave"): self.ask("PUT" if what == "save" else "DELETE", "/me/library", {"uris": x}); return True
        raise Problem("Unknown request")
