//! Hyprland, through its own socket.
use crate::{json::J, util::*};
use std::{io::{Read, Write}, os::unix::net::UnixStream, time::Duration};
pub fn ask(cmd: &str) -> Option<String> {
    let mut s = UnixStream::connect(std::path::PathBuf::from(env("XDG_RUNTIME_DIR")?).join("hypr").join(env("HYPRLAND_INSTANCE_SIGNATURE")?).join(".socket.sock")).ok()?;
    s.set_read_timeout(Some(Duration::from_millis(1500))).ok()?; s.write_all(cmd.as_bytes()).ok()?;
    let mut b = vec![]; s.read_to_end(&mut b).ok()?; Some(String::from_utf8_lossy(&b).into_owned())
}
pub fn json(cmd: &str) -> J { ask(&format!("j/{cmd}")).and_then(|t| J::parse(&t)).unwrap_or(J::Null) }
pub fn eval(lua: &str) -> Result<(), String> { if env("NEXUS_DRY").is_some() { return launch(&["hyprland", lua]) } match ask(&format!("eval {lua}")) { Some(t) if t.trim() == "ok" => Ok(()), Some(t) => Err(format!("Hyprland: {}", cut(t.trim(), 200))), None => Err("Hyprland does not answer".into()) } }
/// When a panel gives the keyboard back, Hyprland returns to the window before it. So this waits until ours has let go.
fn after_us(body: &str) -> Result<(), String> {
    eval(&format!("local n = 0; local function try() n = n + 1; for _, l in ipairs(hl.get_layers()) do if l.namespace == \"aether-nexus\" and l.mapped and l.keyboard_interactivity == 1 and n < 60 then hl.timer(try, {{ timeout = 8, type = \"oneshot\" }}); return end end; {body} end; try()"))
}
fn addr(a: &str) -> Result<String, String> { let h = a.trim_start_matches("0x"); if !h.is_empty() && h.len() <= 16 && h.chars().all(|c| c.is_ascii_hexdigit()) { Ok(format!("address:0x{h}")) } else { Err("That is not a window".into()) } }
/// "3" or "name:gaming", as Lua
fn space(w: &str) -> Result<String, String> { if w.parse::<i32>().is_ok_and(|n| (1..=99).contains(&n)) { return Ok(w.into()) } let n = w.trim_start_matches("name:"); if !n.is_empty() && n.len() < 40 && n.chars().all(|c| c.is_alphanumeric() || " _-:".contains(c)) { Ok(format!("\"name:{n}\"")) } else { Err(format!("There is no workspace called {w}")) } }
pub fn focus(a: &str) -> Result<(), String> { let a = addr(a)?; after_us(&format!("if AetherWindows and AetherWindows.focus then AetherWindows.focus(\"{a}\") else hl.dispatch(hl.dsp.focus({{ window = \"{a}\" }})) end")) }
pub fn close(a: &str) -> Result<(), String> { let a = addr(a)?; eval(&format!("hl.dispatch(hl.dsp.window.close({{ window = \"{a}\" }}))")) }
pub fn workspace(w: &str) -> Result<(), String> { let w = space(w)?; after_us(&format!("hl.dispatch(hl.dsp.focus({{ workspace = {w} }}))")) }
pub fn bring(a: &str) -> Result<(), String> { let a = addr(a)?; let here = space(json("activeworkspace").s("name"))?; eval(&format!("hl.dispatch(hl.dsp.window.move({{ workspace = {here}, follow = false, window = \"{a}\" }}))"))?; focus(&a["address:".len()..]) }
pub fn send(w: &str) -> Result<(), String> { let w = space(w)?; after_us(&format!("hl.dispatch(hl.dsp.window.move({{ workspace = {w}, follow = true }}))")) }
