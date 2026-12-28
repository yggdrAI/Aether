"""The equalizer (PipeWire's own filter, in a process of its own) and where each app's sound goes."""
import json, re, subprocess, time
from .common import BANDS, STATE, Problem, write
IN = "effect_input.aether-sonora"
PRESETS = {"Flat": [0] * 10, "Warm": [3, 3, 2.5, 1.5, 0.5, 0, -0.5, -1, -1.5, -2], "Bass": [6, 5, 4, 2, 0, 0, 0, 0, 0, 0], "Clear": [-1, -1, -1.5, -1, 0, 1, 2, 3, 3, 2.5], "Voices": [-4, -3, -1, 1, 3, 3.5, 3, 1.5, 0, -1], "Night": [-6, -4, -2, 0, 1, 1.5, 1, 0, -2, -3], "Smile": [5, 4, 2, 0, -1.5, -1.5, 0, 2, 4, 5]}
def find(name):
    r = subprocess.run(["pw-cli", "info", name], capture_output=True, text=True, timeout=5); m = re.search(r"id: (\d+)", r.stdout); return m and m[1]
class Equalizer:
    def __init__(self, conf, failed): self.conf, self.failed, self.p = conf, failed, None
    def values(self):
        g = self.conf["eqGains"]; pre = -max(0.0, *g) # room for what is raised, so nothing clips
        return [("pre", 0.0, 1.0, pre)] + [(f"b{i}", f, 1.41, v) for i, (f, v) in enumerate(zip(BANDS, g))]
    def config(self):
        n = "\n".join(f'          {{ type = builtin label = {"bq_highshelf" if k == "pre" else "bq_peaking"} name = {k} control = {{ "Freq" = {f} "Q" = {q} "Gain" = {g:.2f} }} }}' for k, f, q, g in self.values())
        names = ["pre"] + [f"b{i}" for i in range(10)]; links = "\n".join(f'          {{ output = "{a}:Out" input = "{b}:In" }}' for a, b in zip(names, names[1:]))
        return f"""context.properties = {{ log.level = 1 }}
context.spa-libs = {{ audio.convert.* = audioconvert/libspa-audioconvert support.* = support/libspa-support }}
context.modules = [
  {{ name = libpipewire-module-rt flags = [ ifexists nofail ] }}
  {{ name = libpipewire-module-protocol-native }}
  {{ name = libpipewire-module-client-node }}
  {{ name = libpipewire-module-adapter }}
  {{ name = libpipewire-module-filter-chain
    args = {{ node.description = "Equalizer" media.name = "Equalizer"
      filter.graph = {{
        nodes = [
{n}
        ]
        links = [
{links}
        ] }}
      audio.channels = 2 audio.position = [ FL FR ]
      aether-capture.props = {{ node.name = "{IN}" media.class = Audio/Sink filter.smart = true filter.smart.name = "aether-sonora-equalizer" }}
      playback.props = {{ node.name = "effect_output.aether-sonora" node.passive = true media.role = DSP }} }} }}
]
"""
    def on(self): return self.p is not None and self.p.poll() is None
    def apply(self):
        if self.conf["eq"] and not self.on():
            f = STATE / "equalizer.conf"; write(f, self.config()); self.p = subprocess.Popen(["pipewire", "-c", str(f)], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        elif not self.conf["eq"]: self.stop()
        else: self.push()
    def push(self):
        v = ", ".join(f'"{k}:Gain", {g:.2f}' for k, _, _, g in self.values()); subprocess.run(["pw-cli", "set-param", IN, "Props", "{ params = [ %s ] }" % v], capture_output=True, timeout=5)
    def stop(self):
        """Lets the programs go on to the real device first: a device that vanishes under them makes WirePlumber pause them."""
        if not self.p: return
        for n in (IN, "effect_output.aether-sonora"):
            if i := find(n): subprocess.run(["pw-metadata", "-n", "filters", i, "filter.smart.disabled", "true", "Spa:String:JSON"], capture_output=True, timeout=5)
        time.sleep(0.4); self.p.terminate(); self.p.wait(5); self.p = None
    def watch(self):
        if self.p and self.p.poll() is not None and self.conf["eq"]: self.p = None; self.conf.set("eq", False); self.failed("The equalizer stopped"); return True
        return False
def routes():
    out = {}
    for m in re.finditer(r"id:(\d+) key:'target\.object' value:'([^']*)'", subprocess.run(["pw-metadata"], capture_output=True, text=True, timeout=5).stdout): out[m[1]] = m[2]
    return out
def check(target):
    if target is not None and not re.fullmatch(r"[\w.:+-]{1,200}", str(target)): raise Problem("Unknown device")
def route(node, target):
    node = int(node); check(target)
    if target is None: r = subprocess.run(["pw-metadata", "-d", str(node), "target.object"], capture_output=True, timeout=5)
    else: r = subprocess.run(["pw-metadata", str(node), "target.object", str(target)], capture_output=True, timeout=5)
    if r.returncode: raise Problem("PipeWire refused the change")
