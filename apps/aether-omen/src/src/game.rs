//! Frame rates from MangoHud, which sits inside the game and measures every frame. Nothing is estimated:
//! without it there is no frame rate. It writes to a folder in memory; the service reads along and starts a new file now and then.
use crate::json::J;
use crate::{hw, obj, rec};
use std::fs;
use std::io::{Read, Write};
use std::path::PathBuf;
use std::time::{Duration, Instant};

pub fn run_dir() -> PathBuf { PathBuf::from(std::env::var_os("AETHER_OMEN_RUNTIME").or_else(|| std::env::var_os("XDG_RUNTIME_DIR")).unwrap_or("/tmp".into())).join("aether-omen") }
fn frames_dir() -> PathBuf { run_dir().join("frames") }
/// MangoHud's library, or a copy named by OMEN_MANGOHUD (tests)
pub fn mango() -> Option<PathBuf> { let c = std::env::var_os("OMEN_MANGOHUD").map(PathBuf::from).into_iter().chain(["/usr/lib/mangohud".into(), "/usr/lib64/mangohud".into()]); c.into_iter().find(|p| p.join("libMangoHud_shim.so").exists()) }
fn slug(s: &str) -> String { let t: String = s.to_lowercase().chars().map(|c| if c.is_ascii_alphanumeric() { c } else { '-' }).take(48).collect(); if t.trim_matches('-').is_empty() { "game".into() } else { t } }

/// What the overlay may show: our name, MangoHud's words for it
pub const PARTS: [(&str, &str); 17] = [("fps", "fps"), ("lows", "fps_metrics=avg,0.01,0.001"), ("frame", "frametime"), ("graph", "frame_timing"), ("cpu", "cpu_stats"), ("cpuTemp", "cpu_temp"), ("cpuClock", "cpu_mhz"), ("cpuWatts", "cpu_power"), ("gpu", "gpu_stats"), ("gpuTemp", "gpu_temp"), ("gpuClock", "gpu_core_clock"), ("gpuWatts", "gpu_power"), ("vram", "vram"), ("fan", ""), ("ram", "ram"), ("net", "network"), ("battery", "battery\nbattery_watt")];
/// The overlay's settings in MangoHud's language
pub fn config(o: &J, game: &str) -> String {
    let n = |k: &str, d: f64| o.get(k).num().unwrap_or(d); let s = |k: &str| o.get(k).str().unwrap_or("").to_string(); let hex = |k: &str, d: &str| { let c = s(k); let c = c.trim_start_matches('#').to_string(); if c.len() == 6 && c.bytes().all(|b| b.is_ascii_hexdigit()) { c } else { d.into() } };
    let mut t = format!("# Written by Aether Omen for: {}\n# Change it in the window (Gaming Overlay); this file is written again each time.\nlegacy_layout=0\n", rec::clean(game));
    t += &format!("output_folder={}\nautostart_log=1\nlog_interval=0\ncontrol=aether-omen-%p\n", frames_dir().display());
    if s("engine") != "mangohud" { return t + "no_display\nfps\n" } // measured inside, drawn by our own layer
    let layout = s("layout"); let parts: Vec<String> = o.get("parts").arr().iter().filter_map(|x| x.str().map(String::from)).collect();
    t += &format!("position={}\nfont_size={:.0}\nbackground_alpha={:.2}\nalpha={:.2}\ntext_color={}\ngpu_color={a}\ncpu_color={a}\nengine_color={a}\nvram_color={a}\nram_color={a}\nframetime_color={a}\nbackground_color=05070a\nround_corners={:.0}\ncellpadding_y={:.2}\noffset_x={:.0}\noffset_y={:.0}\ntoggle_hud={}\n", ["top-left", "top-right", "bottom-left", "bottom-right", "top-center", "bottom-center"].iter().find(|p| **p == s("place")).unwrap_or(&"top-left"), n("size", 20.0), n("back", 0.5), n("alpha", 1.0), hex("ink", "f5f6f8"), n("round", 8.0), n("gap", 0.0) / 20.0 - 0.085, n("margin", 12.0), n("margin", 12.0), if s("hotkey").is_empty() { "Shift_R+F12".into() } else { s("hotkey") }, a = hex("accent", "5fe3ff"));
    if o.get("border").bool() == Some(false) { t += "hud_no_margin\n" } if layout == "minimal" { t += "horizontal\nhud_compact\n" } if layout == "compact" { t += "hud_compact\n" }
    if let Some(f) = o.get("font").str().filter(|f| f.starts_with('/') && !f.contains('\n') && fs::metadata(f).is_ok()) { t += &format!("font_file={f}\n") }
    for (k, w) in PARTS { if !w.is_empty() && parts.iter().any(|p| p == k) { t += w; t.push('\n') } } if layout == "graph" { t += "graphs=cpu_load,gpu_load,gpu_temp,vram\nframe_timing\n" } t
}
pub fn write_config(o: &J, game: &str) -> Option<PathBuf> { let d = crate::home("XDG_CONFIG_HOME", ".config").join("overlay"); fs::create_dir_all(&d).ok()?; fs::create_dir_all(frames_dir()).ok()?; let p = d.join(format!("{}.conf", slug(game))); let c = config(o, game); if hw::text(&p).as_deref() != Some(c.trim()) { fs::write(&p, c).ok()? } Some(p) }

/// `aether-omen play COMMAND`: starts a game with MangoHud when that is installed, otherwise just starts it
pub fn play(cmd: &[&str]) -> i32 {
    use std::os::unix::process::CommandExt; let Some(first) = cmd.first() else { eprintln!("aether-omen play COMMAND"); return 2 };
    let name = std::env::var("OMEN_GAME").ok().or_else(|| std::env::var("SteamAppId").ok().and_then(|id| crate::procs::is_game("reaper", format!("\0AppId={id}").as_bytes(), &[], true)).map(|g| g.0)).unwrap_or_else(|| cmd.iter().rev().find(|c| c.to_lowercase().ends_with(".exe")).unwrap_or(first).rsplit(['/', '\\']).next().unwrap_or("game").to_string());
    let r = crate::ask(obj! { "do" => "play", "name" => name.as_str(), "pid" => std::process::id() as f64 }); let mut c = std::process::Command::new(first); c.args(&cmd[1..]);
    if let (Some(m), Some(f)) = (mango(), r.as_ref().and_then(|r| r.get("data").get("config").str())) { let old = std::env::var("LD_PRELOAD").unwrap_or_default(); let shim = if m.starts_with("/usr") { "/usr/$LIB/mangohud/libMangoHud_shim.so".into() } else { m.join("libMangoHud_shim.so").display().to_string() };
        c.env("MANGOHUD", "1").env("MANGOHUD_CONFIGFILE", f).env("LD_PRELOAD", if old.is_empty() { shim } else { format!("{old}:{shim}") }); if !m.starts_with("/usr") { c.env("LD_LIBRARY_PATH", &m); } }
    let e = c.exec(); eprintln!("aether-omen: {first}: {e}"); 127
}

/// Follows the file MangoHud is writing
#[derive(Default)]
pub struct Tail { file: Option<(PathBuf, fs::File)>, rest: String, cols: Option<(usize, usize)>, looked: Option<Instant>, pub seen: Option<Instant>, size: u64, pub recent: std::collections::VecDeque<f64> }
impl Tail {
    pub fn read(&mut self) -> Vec<f64> {
        if self.looked.is_none_or(|t| t.elapsed() >= Duration::from_secs(2)) { self.looked = Some(Instant::now());
            let newest = fs::read_dir(frames_dir()).into_iter().flatten().flatten().filter(|e| { let n = e.file_name(); let n = n.to_string_lossy(); n.ends_with(".csv") && !n.ends_with("_summary.csv") }).filter_map(|e| Some((e.metadata().ok()?.modified().ok()?, e.path()))).max();
            if let Some((_, p)) = newest { if self.file.as_ref().is_none_or(|f| f.0 != p) { if let Ok(f) = fs::File::open(&p) { if let Some((old, _)) = self.file.replace((p, f)) { let _ = fs::remove_file(old); } self.rest.clear(); self.cols = None; self.size = 0 } } } }
        let Some((_, f)) = &mut self.file else { return vec![] }; let mut b = vec![]; if f.take(4 << 20).read_to_end(&mut b).is_err() || b.is_empty() { return vec![] }
        self.size += b.len() as u64; self.rest.push_str(&String::from_utf8_lossy(&b)); let end = self.rest.rfind('\n').map_or(0, |i| i + 1); let lines: String = self.rest.drain(..end).collect(); let mut o = vec![];
        for l in lines.lines() { let c: Vec<&str> = l.split(',').collect(); if let Some(i) = c.iter().position(|x| *x == "frametime") { self.cols = Some((i, c.len())); continue } if let Some((i, n)) = self.cols { if c.len() == n { if let Some(v) = c[i].parse::<f64>().ok().filter(|v| *v > 0.0) { o.push(v) } } } }
        if !o.is_empty() { self.seen = Some(Instant::now()) } self.recent.extend(&o); while self.recent.len() > 240 { self.recent.pop_front(); } o
    }
    pub fn large(&self) -> bool { self.size > 24 << 20 }
    pub fn restarted(&mut self) { self.size = 0; self.looked = None }
    pub fn end(&mut self) { *self = Tail::default(); for e in fs::read_dir(frames_dir()).into_iter().flatten().flatten() { if e.path().extension().is_some_and(|x| x == "csv") { let _ = fs::remove_file(e.path()); } } }
}
/// A word to every MangoHud we started: "hud" shows or hides it, "logging=1" and "logging=0" start and stop measuring
pub fn tell(word: &str) -> usize {
    use std::os::linux::net::SocketAddrExt; let t = fs::read_to_string("/proc/net/unix").unwrap_or_default(); let mut names: Vec<&str> = t.lines().filter_map(|l| l.split_whitespace().last()?.strip_prefix('@')).filter(|n| n.starts_with("aether-omen-")).collect(); names.sort(); names.dedup(); let mut n = 0;
    for name in names { let Ok(a) = std::os::unix::net::SocketAddr::from_abstract_name(name) else { continue }; let Ok(mut s) = std::os::unix::net::UnixStream::connect_addr(&a) else { continue }; let _ = s.set_read_timeout(Some(Duration::from_millis(400))); let mut b = [0u8; 512]; let _ = s.read(&mut b); if s.write_all(format!(":{word};").as_bytes()).is_ok() { n += 1; std::thread::sleep(Duration::from_millis(60)) } } n
}

#[cfg(test)]
mod tests { use super::*;
    #[test] fn settings_cannot_smuggle_lines() { let o = J::parse(r##"{"engine":"mangohud","ink":"#ff\nexec=x","place":"top-right\nfoo","parts":["fps","evil","cpu"],"layout":"compact","font":"/etc/x\nexec=y"}"##).unwrap(); let c = config(&o, "a\nexec=rm"); assert!(!c.contains("\nexec") && !c.contains("evil") && !c.contains("\nfoo")); assert!(c.contains("\nfps\n") && c.contains("\ncpu_stats\n") && c.contains("position=top-left")); assert_eq!(slug("../../x"), "------x"); }
}
