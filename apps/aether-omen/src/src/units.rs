//! Services (systemd over D-Bus) and what starts with the desktop. Asked only while a window shows them.
use crate::hw::{self, run, text};
use crate::json::J;
use crate::obj;
use std::collections::HashMap;
use std::fs;
use std::path::PathBuf;

const BUS: [&str; 3] = ["org.freedesktop.systemd1", "/org/freedesktop/systemd1", "org.freedesktop.systemd1.Manager"];
fn side(s: &str) -> Option<&'static str> { match s { "user" => Some("--user"), "system" => Some("--system"), _ => None } }
fn manager(scope: &str, method: &str) -> Vec<J> { run("busctl", &[scope, "--json=short", "--timeout=8", "call", BUS[0], BUS[1], BUS[2], method]).and_then(|t| J::parse(t.trim())).and_then(|j| j.get("data").arr().first().map(|a| a.arr().to_vec())).unwrap_or_default() }
pub fn valid(n: &str) -> bool { n.len() < 200 && n.ends_with(".service") && !n.starts_with(['-', '.']) && n.bytes().all(|b| b.is_ascii_alphanumeric() || b":_.\\@-".contains(&b)) }
/// Without these the session or the system stops. They can be read, not stopped or disabled, here.
pub fn guard(n: &str) -> bool { ["dbus", "systemd-", "user@", "user-runtime-dir@", "getty", "autovt@", "polkit", "display-manager", "sddm", "greetd", "gdm", "lightdm", "ly.", "wayland-wm", "wayland-session", "graphical-session", "upower", "init.scope", "emergency", "rescue", "udisks2", "nvidia-persistenced", "nvidia-suspend", "nvidia-resume", "nvidia-hibernate"].iter().any(|p| n.starts_with(p)) }
pub fn list(scope: &str) -> Option<J> {
    let s = side(scope)?; let mut all: HashMap<String, [String; 5]> = HashMap::new(); let w = |j: &J, i: usize| j.arr().get(i).and_then(|x| x.str()).unwrap_or("").to_string();
    for u in manager(s, "ListUnits") { let n = w(&u, 0); if n.ends_with(".service") && w(&u, 2) != "not-found" { all.insert(n, [w(&u, 1), w(&u, 2), w(&u, 3), w(&u, 4), String::new()]); } } if all.is_empty() { return None }
    for f in manager(s, "ListUnitFiles") { let p = w(&f, 0); let n = p.rsplit('/').next().unwrap_or("").to_string(); if n.ends_with(".service") && !n.ends_with("@.service") { let e = all.entry(n).or_insert_with(|| [String::new(), "".into(), "inactive".into(), "dead".into(), String::new()]); e[4] = w(&f, 1) } }
    let mut v: Vec<_> = all.into_iter().collect(); v.sort(); let live: Vec<String> = v.iter().filter(|x| x.1[2] == "active").map(|x| x.0.clone()).collect(); let use_ = used(s, &live);
    Some(J::Arr(v.into_iter().map(|(n, e)| { let g = guard(&n); let k = crate::kinds::of(&n); let u = use_.get(&n).copied().unwrap_or((None, None)); J::Arr(vec![n.into(), e[0].as_str().into(), e[2].as_str().into(), e[3].as_str().into(), e[4].as_str().into(), g.into(), k.class.into(), k.what.into(), k.without.into(), u.0.into(), u.1.into()]) }).collect()))
}
/// Memory now and processor seconds so far of each running service
fn used(side: &str, units: &[String]) -> HashMap<String, (Option<f64>, Option<f64>)> {
    if units.is_empty() || hw::faked() { return HashMap::new() } let mut a = vec![side, "show", "--no-pager", "-p", "Id,MemoryCurrent,CPUUsageNSec", "--"]; a.extend(units.iter().map(String::as_str));
    run("systemctl", &a).unwrap_or_default().split("\n\n").map(|b| { let g = |k: &str| b.lines().find_map(|l| l.strip_prefix(k)?.strip_prefix('=')).unwrap_or(""); let n = |k: &str| g(k).parse::<f64>().ok().filter(|v| *v < 1e18); (g("Id").to_string(), (n("MemoryCurrent"), n("CPUUsageNSec").map(|v| v / 1e9))) }).collect()
}
pub fn failed() -> Vec<(String, String, String)> { let mut o = vec![]; for (s, b) in [("system", "--system"), ("user", "--user")] { for u in manager(b, "ListUnits") { let a = u.arr(); let g = |i: usize| a.get(i).and_then(|x| x.str()).unwrap_or("").to_string(); if g(3) == "failed" { o.push((s.to_string(), g(0), g(1))) } } } o }
pub fn show(scope: &str, n: &str) -> Option<J> {
    let s = side(scope)?; if !valid(n) { return None } let t = run("systemctl", &[s, "show", "--no-pager", "-p", "Id,Description,LoadState,ActiveState,SubState,UnitFileState,FragmentPath,MainPID,ExecMainStartTimestamp,MemoryCurrent,MemoryPeak,CPUUsageNSec,NRestarts,Result,Documentation,ActiveEnterTimestamp,TriggeredBy", "--", n])?;
    let logs = run("journalctl", &[if scope == "user" { "--user" } else { "--system" }, "-u", n, "-n", "60", "--no-pager", "-o", "short-iso", "-q"]).unwrap_or_default(); let mut j = J::Obj(t.lines().filter_map(|l| l.split_once('=')).map(|(k, v)| (k.to_string(), J::from(v))).collect()); j.set("logs", J::Arr(logs.lines().map(|l| J::Str(l.chars().take(400).collect())).collect())); j.set("guard", J::Bool(guard(n))); Some(j)
}
pub fn act(scope: &str, n: &str, what: &str) -> Result<String, String> {
    let s = side(scope).ok_or("no such scope")?; if !valid(n) { return Err("not a service".into()) } if !["start", "stop", "restart", "enable", "disable", "reset-failed"].contains(&what) { return Err("no such action".into()) }
    if guard(n) && ["stop", "disable", "restart"].contains(&what) { return Err(format!("{n} is essential and protected")) } if hw::faked() { return Ok("tried".into()) }
    // System services: systemd asks polkit, polkit asks you
    let o = std::process::Command::new("systemctl").args([s, "--no-pager", what, "--", n]).stdin(std::process::Stdio::null()).output().map_err(|e| e.to_string())?; if o.status.success() { return Ok(what.into()) }
    let e = String::from_utf8_lossy(&o.stderr); let e = e.lines().next().unwrap_or("The change failed").to_string(); Err(if e.contains("nteractive authentication") || e.contains("ccess denied") || e.contains("not authorized") || e.contains("dismissed") { "Not allowed: this needs the administrator's password, and nothing could ask for it, or it was refused".into() } else { e })
}

// ---- autostart
fn mine() -> PathBuf { std::env::var_os("XDG_CONFIG_HOME").map(PathBuf::from).unwrap_or_else(|| PathBuf::from(std::env::var_os("HOME").unwrap_or_default()).join(".config")).join("autostart") }
fn entry(t: &str, k: &str) -> Option<String> { let mut on = false; for l in t.lines() { let l = l.trim(); if l.starts_with('[') { on = l == "[Desktop Entry]" } else if on { if let Some((a, b)) = l.split_once('=') { if a.trim() == k { return Some(b.trim().into()) } } } } None }
fn escape(s: &str) -> String { s.bytes().map(|b| if b.is_ascii_alphanumeric() || b == b'_' || b == b'.' || b == b':' { (b as char).to_string() } else { format!("\\x{b:02x}") }).collect() }
const OURS: &str = "X-Aether-Omen=off";
pub fn startup() -> J {
    let mut seen: HashMap<String, (PathBuf, bool)> = HashMap::new(); for (d, own) in [(PathBuf::from("/etc/xdg/autostart"), false), (mine(), true)] { for e in fs::read_dir(d).into_iter().flatten().flatten() { let n = e.file_name().to_string_lossy().into_owned(); if n.ends_with(".desktop") { let base = seen.get(&n).is_some(); seen.insert(n, (e.path(), own && !base)); } } }
    let mut v: Vec<_> = seen.into_iter().collect(); v.sort(); let desk = "Hyprland"; let units: Vec<String> = v.iter().map(|x| format!("app-{}@autostart.service", escape(x.0.trim_end_matches(".desktop")))).collect(); let cost = costs(&units); let mut out = vec![];
    for ((n, (p, own)), u) in v.iter().zip(&units) { let t = text(p).unwrap_or_default(); let g = |k: &str| entry(&t, k); let has = |k: &str| g(k).map(|l| l.split(';').any(|x| x == desk)); let here = has("OnlyShowIn").unwrap_or(true) && !has("NotShowIn").unwrap_or(false); let on = g("Hidden").as_deref() != Some("true"); let c = cost.get(u);
        out.push(obj! { "id" => n.as_str(), "kind" => "app", "name" => g("Name").unwrap_or(n.clone()), "note" => g("Comment").unwrap_or_default(), "exec" => g("Exec").unwrap_or_default(), "icon" => g("Icon").unwrap_or_default(), "own" => *own, "on" => on, "here" => here, "why" => if here { "" } else { "Meant for another desktop, so it does not start on Hyprland" }, "file" => p.to_string_lossy().into_owned(), "ran" => c.map_or(J::Null, |c| c.0.clone()), "cpu" => c.and_then(|c| c.1), "mem" => c.and_then(|c| c.2), "state" => c.map_or(String::new(), |c| c.3.clone()) }) }
    let files = manager("--user", "ListUnitFiles"); let on: Vec<(String, String)> = files.iter().filter_map(|f| { let a = f.arr(); let p = a.first()?.str()?.rsplit('/').next()?.to_string(); let s = a.get(1)?.str()?; if p.ends_with(".service") && (s == "enabled" || s == "enabled-runtime") { Some((p, a[0].str()?.to_string())) } else { None } }).collect(); let cost = costs(&on.iter().map(|x| x.0.clone()).collect::<Vec<_>>());
    for (n, p) in on { let c = cost.get(&n); out.push(obj! { "id" => n.as_str(), "kind" => "service", "name" => c.map_or(n.clone(), |c| c.4.clone()), "note" => n.as_str(), "exec" => "", "icon" => "", "own" => p.contains("/.config/"), "on" => true, "here" => true, "why" => "", "guard" => guard(&n), "file" => p, "ran" => c.map_or(J::Null, |c| c.0.clone()), "cpu" => c.and_then(|c| c.1), "mem" => c.and_then(|c| c.2), "state" => c.map_or(String::new(), |c| c.3.clone()) }) }
    J::Arr(out)
}
type Cost = (J, Option<f64>, Option<f64>, String, String);
/// What systemd counted: started at, processor seconds, most memory
fn costs(units: &[String]) -> HashMap<String, Cost> {
    if units.is_empty() || hw::faked() { return HashMap::new() } let mut a = vec!["--user", "show", "--no-pager", "-p", "Id,Description,ActiveState,CPUUsageNSec,MemoryPeak,ExecMainStartTimestamp", "--"]; a.extend(units.iter().map(String::as_str)); let mut o = HashMap::new();
    for b in run("systemctl", &a).unwrap_or_default().split("\n\n") { let g = |k: &str| b.lines().find_map(|l| l.strip_prefix(k)?.strip_prefix('=')).unwrap_or(""); let n = |k: &str| g(k).parse::<f64>().ok().filter(|v| *v < 1e18); let at = g("ExecMainStartTimestamp"); o.insert(g("Id").to_string(), (if at.is_empty() { J::Null } else { J::from(at) }, n("CPUUsageNSec").map(|v| v / 1e9), n("MemoryPeak"), g("ActiveState").to_string(), g("Description").to_string())); } o
}
/// Off means a copy in your own folder that says so; the packaged file is never touched
pub fn toggle(id: &str, on: bool) -> Result<(), String> {
    if id.contains('/') || !id.ends_with(".desktop") || id.len() > 200 { return Err("no such entry".into()) } let e = |e: std::io::Error| e.to_string(); let (own, sys) = (mine().join(id), PathBuf::from("/etc/xdg/autostart").join(id));
    let t = fs::read_to_string(&own).or_else(|_| fs::read_to_string(&sys)).map_err(e)?; if on && t.contains(OURS) && sys.exists() { return fs::remove_file(own).map_err(e) }
    let mut inside = false; let mut done = false; let mut o = String::new(); for l in t.lines() { if l.trim().starts_with('[') { if inside && !done && !on { o.push_str("Hidden=true\n"); done = true } inside = l.trim() == "[Desktop Entry]" } if inside && (l.trim_start().starts_with("Hidden=") || l == OURS) { continue } o.push_str(l); o.push('\n') } if !on && !done { o.push_str("Hidden=true\n") }
    if !on && !own.exists() { o = o.replacen("Hidden=true\n", &format!("Hidden=true\n{OURS}\n"), 1) } fs::create_dir_all(mine()).map_err(e)?; let n = mine().join(format!(".{id}.new")); fs::write(&n, o).map_err(e)?; fs::rename(n, own).map_err(e)
}
#[cfg(test)]
mod tests { use super::*;
    #[test] fn names() { for ok in ["a.service", "app-x\\x2dy@autostart.service", "foo@1.service"] { assert!(valid(ok)) } for bad in ["-x.service", "a b.service", "x;rm.service", "a.timer", "../a.service", "$(x).service"] { assert!(!valid(bad), "{bad}") } assert!(act("system", "dbus-broker.service", "stop").is_err()); assert!(act("system", "x.service", "mask").is_err()); assert_eq!(escape("limine-snapper-notify"), "limine\\x2dsnapper\\x2dnotify"); }
    #[test] fn autostart_off_and_on() { let d = std::env::temp_dir().join(format!("aether-omen-as-{}", std::process::id())); std::env::set_var("XDG_CONFIG_HOME", &d); fs::create_dir_all(d.join("autostart")).unwrap(); let f = d.join("autostart/mine.desktop"); let was = "[Desktop Entry]\nName=X\nExec=x\n[Desktop Action a]\nName=Y\n"; fs::write(&f, was).unwrap();
        toggle("mine.desktop", false).unwrap(); let t = fs::read_to_string(&f).unwrap(); assert_eq!(entry(&t, "Hidden").as_deref(), Some("true")); assert!(t.contains("[Desktop Action a]\nName=Y")); toggle("mine.desktop", true).unwrap(); assert_eq!(fs::read_to_string(&f).unwrap(), was); assert!(toggle("../x.desktop", true).is_err()); fs::remove_dir_all(d).unwrap(); }
}
