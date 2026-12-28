"""Records the screen, a window or an area: record.py none|system|mic|both
The desktop portal asks what to record; GStreamer encodes on the Radeon (or on the processor); ffmpeg packs an MP4.
Prints one JSON line per change. SIGINT or SIGTERM ends the recording properly."""
import datetime, json, os, signal, subprocess, sys
import warnings; warnings.simplefilter("ignore")
import gi
gi.require_version("Gst", "1.0")
from gi.repository import Gio, GLib, Gst

say = lambda **k: print(json.dumps(k), flush=True)
def fail(text): say(state="error", text=text); sys.exit(1)
P, W, SC = "org.freedesktop.portal.Desktop", "/org/freedesktop/portal/desktop", "org.freedesktop.portal.ScreenCast"

class Recorder:
    def __init__(self, audio):
        self.audio, self.loop, self.pipe, self.ff, self.n, self.session, self.ending = audio, GLib.MainLoop(), None, None, 0, None, False
        self.bus = Gio.bus_get_sync(Gio.BusType.SESSION)
        for s in (signal.SIGINT, signal.SIGTERM): GLib.unix_signal_add(GLib.PRIORITY_HIGH, s, self.stop)

    def ask(self, method, sig, *args, options=None, then=None):
        """One portal request; its answer arrives as a signal on an object whose path is known beforehand."""
        self.n += 1; token = f"aether{os.getpid()}_{self.n}"
        path = f"/org/freedesktop/portal/desktop/request/{self.bus.get_unique_name()[1:].replace('.', '_')}/{token}"
        def answer(_c, _s, _p, _i, _m, params):
            self.bus.signal_unsubscribe(sub); code, res = params.unpack()
            if code: self.quit(None if code == 1 else "The desktop portal refused")
            else: then(res)
        sub = self.bus.signal_subscribe(P, "org.freedesktop.portal.Request", "Response", path, None, 0, answer)
        o = {"handle_token": GLib.Variant("s", token), **(options or {})}
        self.bus.call_sync(P, W, SC, method, GLib.Variant(sig, (*args, o)), None, 0, 20000)

    def run(self):
        try: self.ask("CreateSession", "(a{sv})", options={"session_handle_token": GLib.Variant("s", f"aether{os.getpid()}")}, then=self.sources)
        except GLib.Error as e: fail("No screen recording portal: " + e.message)
        self.loop.run()

    def sources(self, res):
        self.session = res["session_handle"]
        self.bus.signal_subscribe(P, "org.freedesktop.portal.Session", "Closed", self.session, None, 0, lambda *_: self.stop())
        self.ask("SelectSources", "(oa{sv})", self.session, options={"types": GLib.Variant("u", 3), "cursor_mode": GLib.Variant("u", 2)},
                 then=lambda _r: self.ask("Start", "(osa{sv})", self.session, "", then=self.record))

    def record(self, res):
        if not res.get("streams"): return self.quit("Nothing was chosen")
        node = res["streams"][0][0]
        ret, fds = self.bus.call_with_unix_fd_list_sync(P, W, SC, "OpenPipeWireRemote", GLib.Variant("(oa{sv})", (self.session, {})), GLib.VariantType("(h)"), 0, 20000, None)
        self.fd = fds.get(ret.unpack()[0])
        Gst.init(None); has = lambda n: Gst.ElementFactory.find(n) is not None
        out = subprocess.run(["xdg-user-dir", "VIDEOS"], capture_output=True, text=True).stdout.strip()
        if not out or out.rstrip("/") == os.path.expanduser("~"): out = os.path.expanduser("~/Videos")
        out = os.path.join(out, "Recordings"); os.makedirs(out, exist_ok=True)
        self.file = os.path.join(out, datetime.datetime.now().strftime("Recording %Y-%m-%d %H.%M.%S.mp4"))
        enc = ("vapostproc ! video/x-raw(memory:VAMemory),format=NV12 ! vah264enc rate-control=cqp qpi=22 qpp=24 key-int-max=120" if has("vah264enc") and not os.environ.get("MONO_SOFT") else
               "videoconvert ! video/x-raw,format=I420 ! x264enc speed-preset=veryfast tune=zerolatency pass=quant quantizer=23 key-int-max=120")
        rate = "videorate drop-only=true max-rate=60 ! " if has("videorate") else ""
        d = f"pipewiresrc fd={self.fd} path={node} do-timestamp=true keepalive-time=500 ! {rate}queue max-size-buffers=8 ! {enc} ! h264parse config-interval=-1 ! queue max-size-time=3000000000 max-size-buffers=0 max-size-bytes=0 ! mux. "
        feeds = {"none": [], "system": ["true"], "mic": ["false"], "both": ["true", "false"]}[self.audio]
        src = lambda sink: f'pipewiresrc do-timestamp=true stream-properties="props,media.class=Stream/Input/Audio,media.category=Capture,stream.aether-capture.sink={sink},node.name=aether-recorder,application.name=\\"Screen recording\\"" ! audioconvert ! audioresample ! audio/x-raw,rate=48000,channels=2 ! queue max-size-time=3000000000 max-size-buffers=0 max-size-bytes=0'
        aac = "fdkaacenc bitrate=160000" if has("fdkaacenc") else "avenc_aac"
        if len(feeds) == 1: d += f"{src(feeds[0])} ! {aac} ! mux. "
        elif feeds: d += "audiomixer name=mix ! audioconvert ! " + f"{aac} ! mux. " + " ".join(f"{src(f)} ! mix." for f in feeds) + " "
        r, w = os.pipe()
        self.ff = subprocess.Popen(["ffmpeg", "-hide_banner", "-loglevel", "error", "-n", "-f", "mpegts", "-i", "pipe:0", "-c", "copy", "-movflags", "+faststart", self.file], stdin=r, stderr=subprocess.PIPE, start_new_session=True)
        os.close(r); self.w = w
        try: self.pipe = Gst.parse_launch(d + f"mpegtsmux name=mux ! fdsink fd={w} sync=false")
        except GLib.Error as e: return self.quit("This computer cannot encode the recording: " + e.message)
        b = self.pipe.get_bus(); b.add_signal_watch(); b.connect("message", self.message); self.told = False
        self.pipe.set_state(Gst.State.PLAYING)

    def message(self, _b, m):
        if m.type == Gst.MessageType.EOS: self.quit()
        elif m.type == Gst.MessageType.ERROR: self.quit(m.parse_error()[0].message)
        elif m.type == Gst.MessageType.STATE_CHANGED and m.src == self.pipe and m.parse_state_changed()[1] == Gst.State.PLAYING and not self.told: self.told = True; say(state="on", file=self.file)

    def stop(self, *_):
        if self.ending: return True
        self.ending = True
        if self.pipe and self.told: self.pipe.send_event(Gst.Event.new_eos()); GLib.timeout_add_seconds(4, self.quit)
        else: self.quit()
        return True

    def quit(self, wrong=None):
        if self.pipe: self.pipe.set_state(Gst.State.NULL)
        if self.ff:
            os.close(self.w); err = self.ff.communicate(timeout=60)[1].decode(errors="replace").strip(); self.ff = None
            if os.path.exists(self.file) and os.path.getsize(self.file) > 1000: say(state="saved", file=self.file)
            else: wrong = wrong or err or "Nothing was recorded"
        if self.session:
            try: self.bus.call_sync(P, self.session, "org.freedesktop.portal.Session", "Close", None, None, 0, 2000)
            except GLib.Error: pass
        if wrong: say(state="error", text=wrong)
        self.pipe = None; self.loop.quit(); return False

if __name__ == "__main__":
    a = sys.argv[1] if len(sys.argv) == 2 else ""
    if a not in ("none", "system", "mic", "both"): sys.exit(__doc__)
    Recorder(a).run()
