//! Hyprland over its own socket: no program is started for a question.
use crate::hw;
use crate::json::J;
use std::collections::HashMap;
use std::io::{Read, Write};
use std::os::unix::net::UnixStream;
use std::time::Duration;

fn ask(q: &str) -> Option<String> {
    if hw::faked() { return None }
    let (run, sig) = (std::env::var("XDG_RUNTIME_DIR").ok()?, std::env::var("HYPRLAND_INSTANCE_SIGNATURE").ok()?); let mut s = UnixStream::connect(format!("{run}/hypr/{sig}/.socket.sock")).ok()?;
    s.set_read_timeout(Some(Duration::from_secs(2))).ok()?; s.set_write_timeout(Some(Duration::from_secs(2))).ok()?; s.write_all(q.as_bytes()).ok()?; let mut o = String::new(); s.take(4 << 20).read_to_string(&mut o).ok()?; Some(o)
}
/// Process -> class of its window
pub fn windows() -> HashMap<i32, String> { ask("j/clients").and_then(|t| J::parse(&t)).map(|j| j.arr().iter().filter_map(|c| Some((c.get("pid").num()? as i32, c.get("class").str()?.to_string()))).filter(|c| c.0 > 0).collect()).unwrap_or_default() }
/// One window: `special` means put away on a hidden workspace
pub struct Win { pub addr: String, pub pid: i32, pub class: String, pub special: bool }
pub fn clients() -> Vec<Win> { ask("j/clients").and_then(|t| J::parse(&t)).map(|j| j.arr().iter().filter_map(|c| Some(Win { addr: c.get("address").str()?.into(), pid: c.get("pid").num().filter(|p| *p > 1.0)? as i32, class: c.get("class").str().unwrap_or("").into(), special: c.get("workspace").get("name").str().is_some_and(|n| n.starts_with("special")) })).collect()).unwrap_or_default() }
/// The compositor's messages, one a line
pub fn events() -> Option<UnixStream> { if hw::faked() { return None } UnixStream::connect(format!("{}/hypr/{}/.socket2.sock", std::env::var("XDG_RUNTIME_DIR").ok()?, std::env::var("HYPRLAND_INSTANCE_SIGNATURE").ok()?)).ok() }
/// As if its close button had been pressed
pub fn close(addr: &str) -> bool { addr.strip_prefix("0x").is_some_and(|a| a.bytes().all(|b| b.is_ascii_hexdigit())) && ask(&format!("eval hl.dispatch(hl.dsp.window.close({{ window = \"address:{addr}\" }}))")).is_some_and(|r| r.trim() == "ok") }
/// Blur, shadows, animations: on or off, for now. The person's own files are not touched.
pub const LOOKS: [&str; 3] = ["decoration:blur:enabled", "decoration:shadow:enabled", "animations:enabled"];
pub fn looks() -> Option<[bool; 3]> { let g = |o: &str| { let j = J::parse(&ask(&format!("j/getoption {o}"))?)?; j.get("bool").bool().or(j.get("int").num().map(|n| n != 0.0)) }; Some([g(LOOKS[0])?, g(LOOKS[1])?, g(LOOKS[2])?]) }
pub fn set_looks(v: [bool; 3]) -> bool { ask(&format!("eval hl.config({{ decoration = {{ blur = {{ enabled = {} }}, shadow = {{ enabled = {} }} }}, animations = {{ enabled = {} }} }})", v[0], v[1], v[2])).is_some_and(|r| r.trim() == "ok") }
/// The desktop's own loaders read what the person chose, also what changed in the meantime. Without them the values from before are put back.
pub fn looks_back(was: [bool; 3]) { if !ask("eval AetherMotion.load() AetherTheme.load()").is_some_and(|r| r.trim() == "ok") { set_looks(was); } }
pub fn dark(yes: bool) { ask(&format!("eval hl.dispatch(hl.dsp.dpms({{ action = \"{}\" }}))", if yes { "off" } else { "on" })); }
/// The built-in screen: name, width, height, rate, x, y, scale, highest rate at this size
pub struct Screen { pub name: String, pub w: f64, pub h: f64, pub rate: f64, pub x: f64, pub y: f64, pub scale: f64, pub best: f64 }
pub fn screen() -> Option<Screen> {
    let j = J::parse(&ask("j/monitors")?)?; let m = j.arr().iter().find(|m| m.get("name").str().is_some_and(|n| n.starts_with("eDP") && n.chars().all(|c| c.is_ascii_alphanumeric() || c == '-')))?; let n = |k: &str| m.get(k).num(); let (w, h, rate) = (n("width")?, n("height")?, n("refreshRate")?);
    let best = m.get("availableModes").arr().iter().filter_map(|a| a.str()?.strip_prefix(&format!("{w}x{h}@"))?.trim_end_matches("Hz").parse::<f64>().ok()).fold(rate, f64::max);
    Some(Screen { name: m.get("name").str()?.into(), w, h, rate, x: n("x")?, y: n("y")?, scale: n("scale")?, best })
}
pub fn set_rate(to: f64) -> bool {
    let Some(s) = screen() else { return hw::faked() }; let to = to.min(s.best); if (s.rate - to).abs() < 2.0 { return true }
    ask(&format!("eval hl.monitor({{ output = \"{}\", mode = \"{}x{}@{:.0}\", position = \"{}x{}\", scale = \"{}\" }})", s.name, s.w, s.h, to, s.x, s.y, s.scale)).is_some_and(|r| r.trim() == "ok")
}
