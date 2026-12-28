"""Plays your own files: ffmpeg decodes any format, GStreamer keeps time, PipeWire sounds.
Decoding runs on ahead of the sound, and the next track follows in the same stream, so albums have no gaps."""
import os, random, subprocess, threading, time
import gi
gi.require_version("Gst", "1.0"); gi.require_version("GstApp", "1.0")
from gi.repository import GLib, Gst, GstApp
from .common import DSP, STATE, Problem, read, write
import json

RATE, FRAME, CHUNK = 48000, 8, 800 * 8 # one picture's worth, 1/60 s
class Player:
    def __init__(self, lib, conf, changed, started, failed, drawn):
        Gst.init(None)
        self.lib, self.conf, self.changed, self.started, self.failed, self.drawn = lib, conf, changed, started, failed, drawn
        self.queue, self.order, self.at, self.shuffle, self.repeat = [], [], -1, False, "none" # order: places in the queue, as they are played
        self.pipe = None; self.playing = False; self.base = 0.0; self.marks = []; self.run = 0; self.track = None; self.heard = 0.0; self.counted = False; self.viz = None; self.target = None
        s = read(STATE / "player.json", {})
        try:
            self.queue = [i for i in s.get("queue", []) if lib.one("select 1 from tracks where id=?", i)]; self.shuffle = bool(s.get("shuffle")); self.repeat = s.get("repeat") if s.get("repeat") in ("none", "one", "all") else "none"
            if self.queue and len(self.queue) == len(s["queue"]): self.order, self.at = s["order"], s["at"]; self.base = float(s.get("pos", 0)); assert sorted(self.order) == list(range(len(self.queue))) and 0 <= self.at < len(self.order)
            else: self.reorder(0); self.at = 0 if self.queue else -1
        except (KeyError, TypeError, ValueError, AssertionError): self.reorder(0); self.at = 0 if self.queue else -1; self.base = 0.0
        self.track = lib.track(self.current()) if self.at >= 0 else None
        GLib.timeout_add(200, self.tick)
    # ---- what is next
    def current(self): return self.queue[self.order[self.at]] if 0 <= self.at < len(self.order) else None
    def reorder(self, first):
        rest = [i for i in range(len(self.queue)) if i != first]
        if self.shuffle: random.shuffle(rest); self.order = ([first] if self.queue else []) + rest; return 0
        self.order = list(range(len(self.queue))); return first
    def after(self, at, by_hand=False):
        if not self.order: return -1
        if self.repeat == "one" and not by_hand: return at
        if at + 1 < len(self.order): return at + 1
        return 0 if self.repeat == "all" else -1
    # ---- sound
    def build(self):
        self.pipe = Gst.parse_launch("appsrc name=src format=time block=true max-bytes=192000 max-buffers=0 max-time=0 caps=audio/x-raw,format=F32LE,rate=48000,channels=2,layout=interleaved ! tee name=t "
            "t. ! queue max-size-time=300000000 max-size-bytes=0 max-size-buffers=0 ! volume name=vol ! audioconvert ! pipewiresink name=out client-name=\"Aether Sonora\" "
            "stream-properties=\"props,node.name=aether-sonora,node.description=\\\"Aether Sonora\\\",application.name=\\\"Aether Sonora\\\",application.icon-name=aether-sonora,media.role=Music\" "
            "t. ! queue leaky=downstream max-size-time=3000000000 max-size-bytes=0 max-size-buffers=0 ! valve name=tap drop=true ! fakesink name=draw signal-handoffs=true sync=true async=false")
        self.src = self.pipe.get_by_name("src")
        if self.target: self.pipe.get_by_name("out").set_property("target-object", self.target)
        self.set_volume(self.conf["volume"], False); self.pipe.get_by_name("draw").connect("handoff", self.hand)
        self.pipe.get_by_name("tap").set_property("drop", self.viz is None)
        b = self.pipe.get_bus(); b.add_signal_watch(); b.connect("message::eos", lambda *_: self.ended()); b.connect("message::error", lambda _b, m: self.broke(m.parse_error()[0].message))
    def close(self):
        self.run += 1 # the feeder of the old run stops by itself
        if self.pipe:
            p, self.pipe = self.pipe, None; b = p.get_bus(); b.remove_signal_watch(); p.set_state(Gst.State.NULL)
    def begin(self, at, pos=0.0, play=True, fresh=True):
        """Starts the stream at one place of the order. Everything played by hand comes through here."""
        self.close(); self.at = at; self.track = self.lib.track(self.current()) if self.current() is not None else None; self.base = pos; self.marks = []; self.heard = 0.0; self.counted = pos > 5; self.playing = play and self.track is not None
        if not self.track: self.changed(); return
        if not play: self.changed(); return
        self.build(); self.marks = [(0.0, at, pos)]; threading.Thread(target=self.feed, args=(self.run, self.src, at, pos), daemon=True).start()
        self.pipe.set_state(Gst.State.PLAYING); self.started(self.track, not fresh); self.changed()
    def feed(self, run, src, at, pos):
        sent, misses = 0, 0 # frames
        while run == self.run and at >= 0:
            t = self.lib.one("select path,channels from tracks where id=?", self.queue[self.order[at]]) if at < len(self.order) else None; got = 0
            if t:
                chain = (["volume=replaygain=track:replaygain_noclip=1"] if self.conf["levelled"] else []) + (["pan=stereo|c0=c0|c1=c0"] if t["channels"] == 1 else []); level = ["-af", ",".join(chain)] if chain else [] # one channel on both sides, at full loudness
                ff = subprocess.Popen(["ffmpeg", "-v", "error", "-nostdin", *(["-ss", f"{pos:.3f}"] if pos > 0 else []), "-i", "file:" + t["path"], "-map", "0:a:0", *level, "-ac", "2", "-ar", str(RATE), "-f", "f32le", "-"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
                try:
                    while run == self.run:
                        d = ff.stdout.read(CHUNK)
                        d = d[:len(d) // FRAME * FRAME]
                        if not d: break
                        b = Gst.Buffer.new_wrapped(d); n = len(d) // FRAME; b.pts = sent * Gst.SECOND // RATE; b.duration = n * Gst.SECOND // RATE
                        if src.emit("push-buffer", b) != Gst.FlowReturn.OK: return
                        sent += n; got += n
                finally: ff.stdout.close(); ff.kill(); ff.wait()
            if run != self.run: return
            misses = 0 if got else misses + 1
            if not got: GLib.idle_add(self.failed, "This file could not be played: " + os.path.basename(t["path"]) if t else "A track is missing")
            if misses > 4 or misses and misses >= len(self.order): break
            nxt = self.after(at, by_hand=not got) # what comes next is decided now, about a second before it sounds
            if nxt < 0: break
            at, pos = nxt, 0.0; self.marks.append((sent / RATE, at, 0.0))
        if run == self.run: src.emit("end-of-stream")
    def hand(self, _s, buf, _p):
        v = self.viz
        if v and v.poll() is None:
            ok, m = buf.map(Gst.MapFlags.READ)
            if ok:
                try: os.write(v.stdin.fileno(), bytes(m.data))
                except (BlockingIOError, BrokenPipeError, ValueError): pass
                finally: buf.unmap(m)
    def now(self):
        """Place in the stream in seconds, and the mark it belongs to."""
        ok, ns = self.pipe.query_position(Gst.Format.TIME) if self.pipe else (False, 0); s = ns / Gst.SECOND if ok else 0.0
        return s, next((m for m in reversed(self.marks) if m[0] <= s + 0.02), None)
    def position(self):
        if not self.pipe: return self.base
        s, m = self.now(); p = s - m[0] + m[2] if m else self.base
        return max(0.0, min(p, self.track["duration"] or p)) if self.track else 0.0
    def tick(self):
        if self.pipe and self.playing:
            _, m = self.now(); self.heard += 0.2
            if m and (m[1] != self.at or m[0] > 0 and m is not self.marks[0]): # the next one has begun to sound
                self.marks = self.marks[self.marks.index(m):]
                if m[0] > 0 and getattr(self, "said", None) is not m: self.said = m; self.at = m[1]; self.track = self.lib.track(self.current()); self.heard = 0.0; self.counted = False; self.started(self.track); self.changed()
            if self.track and not self.counted and self.heard >= min(30, (self.track["duration"] or 60) / 2):
                self.counted = True
                if self.conf["history"]: self.lib.played(self.track["id"])
        return True
    def ended(self): self.close(); self.playing = False; self.base = 0.0; self.at = 0 if self.order else -1; self.track = self.lib.track(self.current()) if self.order else None; self.changed()
    def broke(self, why): p = self.position(); self.close(); self.playing = False; self.base = p; self.failed("Playback stopped: " + why); self.changed()
    # ---- controls
    def play(self, ids, start=0, shuffle=None):
        ids = [int(i) for i in ids][:20000]
        if not ids: raise Problem("There is nothing to play")
        if shuffle is not None: self.shuffle = shuffle
        self.queue = ids; start = random.randrange(len(ids)) if shuffle and start is None else max(0, min(len(ids) - 1, int(start or 0))); self.begin(self.reorder(start)); self.save()
    def toggle(self): self.pause() if self.playing else self.resume()
    def pause(self):
        if not self.playing: return
        # The stream is given back instead of held: closing a paused one can lock up GStreamer's PipeWire output, and the sound card may sleep
        self.base = self.position(); self.playing = False; self.close(); self.save(); self.changed()
    def resume(self):
        if self.playing: return
        if not self.track: raise Problem("Choose something to play first")
        h, c = self.heard, self.counted; self.begin(self.at, self.base, True, h == 0 and self.base < 1); self.heard, self.counted = h, c
    def skip(self, n):
        if not self.order: return
        if n < 0 and self.position() > 4: return self.seek(0)
        at = self.after(self.at, True) if n > 0 else self.at - 1 if self.at > 0 else len(self.order) - 1 if self.repeat == "all" else 0
        if at < 0: self.close(); self.ended()
        else: self.begin(at, 0.0, self.playing)
        self.save()
    def jump(self, at): 
        if 0 <= int(at) < len(self.order): self.begin(int(at)); self.save()
    def seek(self, s):
        if self.track: h, c = self.heard, self.counted; self.begin(self.at, max(0.0, min(float(s), max(0.0, (self.track["duration"] or 0) - 0.3))), self.playing, False); self.heard, self.counted = h, c
    def set_volume(self, v, keep=True):
        v = max(0.0, min(1.0, float(v)))
        if self.pipe: self.pipe.get_by_name("vol").set_property("volume", v ** 3)
        if keep: self.conf.set("volume", round(v, 3)); self.changed()
    def refeed(self):
        """What follows has changed: the part decoded in advance is made again."""
        if self.pipe: s = self.playing; p = self.position(); h, c = self.heard, self.counted; self.begin(self.at, p, s, False); self.heard, self.counted = h, c
    def route(self, target): self.target = target; self.refeed()
    def soon(self): return len(self.marks) > 1 # the next track is already in the stream
    def set_shuffle(self, on):
        if on == self.shuffle: return
        self.shuffle = bool(on)
        if self.order: soon = self.soon(); self.at = self.reorder(self.order[self.at]); self.marks = [(m[0], self.at, m[2]) for m in self.marks[:1]]; self.refeed()
        self.save(); self.changed()
    def set_repeat(self, r):
        if r not in ("none", "one", "all"): raise Problem("Unknown repeat mode")
        soon = self.soon(); self.repeat = r
        if soon: self.refeed()
        self.save(); self.changed()
    def add(self, ids, soon=False):
        ids = [int(i) for i in ids]
        if not self.order: self.queue = ids; self.at = self.reorder(0) if ids else -1; self.track = self.lib.track(self.current()) if ids else None; self.base = 0.0
        else:
            n = len(self.queue); self.queue += ids; new = list(range(n, n + len(ids))); p = self.at + 1 if soon else len(self.order); redo = self.soon(); self.order[p:p] = new
            if redo: self.refeed()
        self.save(); self.changed()
    def drop(self, at):
        at = int(at)
        if not 0 <= at < len(self.order): return
        gone, was = self.order.pop(at), at == self.at; self.queue.pop(gone); self.order = [o - (o > gone) for o in self.order]
        if at < self.at: self.at -= 1; self.marks = [(m[0], m[1] - 1, m[2]) for m in self.marks]
        if was: self.begin(min(self.at, len(self.order) - 1), 0.0, self.playing) if self.order else self.clear()
        elif self.soon(): self.refeed()
        self.save(); self.changed()
    def move(self, a, b):
        a, b = int(a), int(b)
        if not (0 <= a < len(self.order) and 0 <= b < len(self.order)): return
        cur = self.order[self.at]; self.order.insert(b, self.order.pop(a)); redo = self.soon(); self.at = self.order.index(cur); self.marks = [(m[0], self.at, m[2]) for m in self.marks[:1]]
        if redo: self.refeed()
        self.save(); self.changed()
    def clear(self): self.close(); self.queue, self.order, self.at, self.track, self.playing, self.base = [], [], -1, None, False, 0.0; self.save(); self.changed()
    def gone(self):
        """Files were removed from the library."""
        alive = {r["id"] for r in self.lib.q("select id from tracks")}
        for at in range(len(self.order) - 1, -1, -1):
            if self.queue[self.order[at]] not in alive: self.drop(at)
    def refresh(self):
        if self.track: self.track = self.lib.track(self.track["id"]) or self.track
    def save(self): write(STATE / "player.json", json.dumps({"queue": self.queue, "order": self.order, "at": self.at, "pos": round(self.position(), 2), "shuffle": self.shuffle, "repeat": self.repeat}))
    def state(self): return {"playing": self.playing, "track": self.track and {k: v for k, v in self.track.items() if k not in ("words", "path")}, "pos": self.position(), "volume": self.conf["volume"], "shuffle": self.shuffle, "repeat": self.repeat, "at": self.at, "count": len(self.order)}
    def upcoming(self): return [{**(self.lib.one("select id,title,artist,album,duration,art from tracks where id=?", self.queue[o]) or {}), "at": n} for n, o in enumerate(self.order[max(0, self.at - 5):self.at + 200], max(0, self.at - 5))]
    # ---- pictures of the sound
    def draw(self, on):
        if on and self.viz is None:
            self.viz = subprocess.Popen([DSP, "viz"], stdin=subprocess.PIPE, stdout=subprocess.PIPE); os.set_blocking(self.viz.stdin.fileno(), False); threading.Thread(target=self.lines, args=(self.viz,), daemon=True).start()
        elif not on and self.viz: v, self.viz = self.viz, None; v.kill(); v.wait()
        if self.pipe: self.pipe.get_by_name("tap").set_property("drop", self.viz is None)
    def lines(self, v):
        for line in v.stdout: GLib.idle_add(self.drawn, line, priority=GLib.PRIORITY_DEFAULT)
