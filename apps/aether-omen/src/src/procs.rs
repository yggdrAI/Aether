//! Every process, from /proc. One table serves the explorer, "busiest programs", the rules and game detection.
//! What cannot be attributed to a process is `None` and shown as N/A; totals are never divided up.
use crate::hw::{root, text};
use crate::json::{nums, J};
use crate::{obj, os};
use std::collections::{HashMap, HashSet, VecDeque};
use std::fs;
use std::time::Instant;

pub const COLS: [&str; 22] = ["pid", "ppid", "name", "uid", "state", "nice", "threads", "start", "cpu", "mem", "nv", "nvMem", "amd", "amdMem", "read", "write", "down", "up", "kind", "app", "grow", "guard"];
const KEEP: usize = 150; // samples of history for each process

#[derive(Clone, Default)]
pub struct Proc {
    pub pid: i32, pub ppid: i32, pub name: String, pub uid: u32, pub state: char, pub nice: i32, pub prio: i32, pub threads: f64, pub start: u64, pub rss: f64, pub cpu: f64,
    pub nv: Option<f64>, pub nv_mem: Option<f64>, pub amd: Option<f64>, pub amd_mem: Option<f64>, pub read: Option<f64>, pub write: Option<f64>, pub down: Option<f64>, pub up: Option<f64>,
    pub kernel: bool, pub grow: Option<f64>, pub ticks: f64,
}
struct Old { at: Instant, start: u64, ticks: f64, io: Option<(f64, f64)>, gpu: Option<f64>, comm: String, name: String }
#[derive(Default)]
pub struct Table {
    old: HashMap<i32, Old>, pub hist: HashMap<i32, VecDeque<[f32; 6]>>, drm: HashMap<i32, Vec<String>>, socks: HashMap<u64, i32>, net: HashMap<u64, (u64, u64)>,
    looked: Option<Instant>, net_seen: Option<Instant>, denied: HashSet<i32>, pub list: Vec<Proc>, pub games: HashMap<i32, Game>, checked: HashSet<(i32, u64)>, rules: String,
}
#[derive(Clone, Debug, PartialEq)]
pub struct Game { pub pid: i32, pub start: u64, pub name: String, pub exe: String, pub appid: String }

/// One line of /proc/PID/stat; the name may contain anything, even brackets
pub fn stat(pid: i32) -> Option<Proc> { parse(&text(root(&format!("/proc/{pid}/stat")))?) }
fn parse(s: &str) -> Option<Proc> {
    let (a, b) = (s.find('(')?, s.rfind(')')?); let f: Vec<&str> = s[b + 1..].split_whitespace().collect(); if f.len() < 22 { return None }
    let n = |i: usize| f[i].parse::<f64>().unwrap_or(0.0); let flags = f[6].parse::<u64>().unwrap_or(0);
    Some(Proc { pid: s[..a].trim().parse().ok()?, ppid: n(1) as i32, name: s[a + 1..b].into(), state: f[0].chars().next()?, prio: n(15) as i32, nice: n(16) as i32, threads: n(17), start: f[19].parse().ok()?, rss: n(21) * 4096.0, ticks: n(11) + n(12), kernel: flags & 0x0020_0000 != 0, ..Default::default() })
}
/// Programs without which the desktop or the system stops. They can be looked at, never ended from here.
pub fn guard(p: &Proc) -> bool {
    p.pid <= 2 || p.kernel || p.pid == std::process::id() as i32
        || matches!(p.name.as_str(), "systemd" | "(sd-pam)" | "Hyprland" | "dbus-broker" | "dbus-broker-launch" | "dbus-broker-lau" | "dbus-daemon" | "systemd-logind" | "systemd-udevd" | "systemd-journald" | "uwsm" | "Xwayland" | "polkitd" | "sddm" | "greetd" | "NetworkManager" | "start-hyprland")
}
fn io(pid: i32) -> Option<(f64, f64)> { let t = text(root(&format!("/proc/{pid}/io")))?; let g = |k: &str| t.lines().find_map(|l| l.strip_prefix(k)?.trim().parse::<f64>().ok()); Some((g("read_bytes:")?, g("write_bytes:")?)) }
fn grow(h: &VecDeque<[f32; 6]>, every: f64) -> Option<f64> {
    let n = h.len(); if n < 20 || (n as f64) * every < 55.0 { return None }
    // Rising means: each third of the time higher than the one before, not just one jump
    let third = n / 3; let m = |a: usize| h.iter().skip(a).take(third).map(|x| x[1] as f64).sum::<f64>() / third as f64; let (a, b, c) = (m(0), m(third), m(2 * third));
    if b > a * 1.02 && c > b * 1.02 && c - a > 24e6 { Some((c - a) / ((2 * third) as f64 * every / 60.0)) } else { None }
}

impl Table {
    /// `full`: also storage, graphics and network for each process. Only while somebody looks at them.
    pub fn scan(&mut self, cpus: f64, full: bool, nv: Option<&HashMap<i32, (f64, f64)>>) {
        let now = Instant::now(); let me = os::uid(); let mut list = vec![]; let mut old = HashMap::new();
        let slow = full && self.looked.is_none_or(|t| t.elapsed().as_secs() >= 10); if slow { self.looked = Some(now); self.socks.clear(); self.denied.clear() }
        for d in fs::read_dir(root("/proc")).into_iter().flatten().flatten() {
            let Some(pid) = d.file_name().to_str().and_then(|s| s.parse::<i32>().ok()) else { continue }; let Some(mut p) = stat(pid) else { continue };
            use std::os::unix::fs::MetadataExt; p.uid = d.metadata().map(|m| m.uid()).unwrap_or(0);
            let was = self.old.remove(&pid).filter(|o| o.start == p.start); let secs = was.as_ref().map(|o| now.duration_since(o.at).as_secs_f64().max(0.05));
            if let (Some(o), Some(s)) = (&was, secs) { p.cpu = ((p.ticks - o.ticks).max(0.0) / s / cpus).min(100.0) }
            let comm = p.name.clone(); p.name = match &was { Some(o) if o.comm == comm => o.name.clone(), _ => long_name(pid, &comm) };
            let (mut disk, mut gpu) = (None, None); let mine = p.uid == me;
            if full && !p.kernel {
                disk = if mine { io(pid) } else { None };
                if let (Some((r, w)), Some(o), Some(s)) = (disk, &was, secs) { if let Some((a, b)) = o.io { p.read = Some((r - a).max(0.0) / s); p.write = Some((w - b).max(0.0) / s) } }
                if slow || (mine && was.is_none()) { self.handles(pid) }
                if self.denied.contains(&pid) { gpu = None } else {
                    let (ns, mem) = self.drm.get(&pid).map_or((0.0, 0.0), |fds| drm(pid, fds)); gpu = Some(ns); p.amd_mem = Some(mem);
                    if let (Some(a), Some(s)) = (was.as_ref().and_then(|o| o.gpu), secs) { p.amd = Some(((ns - a).max(0.0) / s / 1e7).min(100.0)) }
                    p.down = Some(0.0); p.up = Some(0.0);
                }
                if let Some(m) = nv { let v = m.get(&pid).copied().unwrap_or((0.0, 0.0)); p.nv = Some(v.0); p.nv_mem = Some(v.1) }
            }
            old.insert(pid, Old { at: now, start: p.start, ticks: p.ticks, io: disk, gpu, comm, name: p.name.clone() }); list.push(p);
        }
        if full { self.network(&mut list, now) } else { self.net.clear(); self.net_seen = None; self.drm.clear(); self.looked = None }
        let live: HashSet<i32> = list.iter().map(|p| p.pid).collect();
        self.old = old; self.drm.retain(|p, _| live.contains(p)); self.checked.retain(|k| live.contains(&k.0));
        if full {
            self.hist.retain(|p, _| live.contains(p));
            for p in &mut list { if p.kernel { continue } let h = self.hist.entry(p.pid).or_default(); let f = |v: Option<f64>| v.unwrap_or(f64::NAN) as f32;
                h.push_back([p.cpu as f32, p.rss as f32, f(p.read.zip(p.write).map(|(a, b)| a + b)), f(p.nv), f(p.amd), f(p.down.zip(p.up).map(|(a, b)| a + b))]); if h.len() > KEEP { h.pop_front(); } p.grow = grow(h, 2.0) }
        } else { self.hist.clear() }
        self.list = list;
    }
    /// Which graphics and network handles a process holds
    fn handles(&mut self, pid: i32) {
        let Ok(d) = fs::read_dir(root(&format!("/proc/{pid}/fd"))) else { self.denied.insert(pid); return }; let mut cards = vec![];
        for e in d.flatten() { let Ok(l) = fs::read_link(e.path()) else { continue }; let l = l.to_string_lossy();
            if l.starts_with("/dev/dri/") { cards.push(e.file_name().to_string_lossy().into_owned()) } else if let Some(i) = l.strip_prefix("socket:[").and_then(|x| x.trim_end_matches(']').parse().ok()) { self.socks.insert(i, pid); } }
        if cards.is_empty() { self.drm.remove(&pid); } else { self.drm.insert(pid, cards); }
    }
    fn network(&mut self, list: &mut [Proc], now: Instant) {
        let Some(all) = os::tcp() else { for p in list { p.down = None; p.up = None } return };
        let secs = self.net_seen.replace(now).map_or(1.0, |t| now.duration_since(t).as_secs_f64()).max(0.05); let at: HashMap<i32, usize> = list.iter().enumerate().map(|(i, p)| (p.pid, i)).collect(); let mut next = HashMap::new();
        for (inode, rx, tx) in all {
            if let (Some((a, b)), Some(i)) = (self.net.get(&inode), self.socks.get(&inode).and_then(|p| at.get(p))) { let p = &mut list[*i]; if let Some(d) = &mut p.down { *d += rx.saturating_sub(*a) as f64 / secs } if let Some(u) = &mut p.up { *u += tx.saturating_sub(*b) as f64 / secs } }
            next.insert(inode, (rx, tx));
        }
        self.net = next;
    }
    /// One entry for each program: the busiest and the largest
    pub fn top(&self, want: usize) -> Vec<J> {
        let mut by: HashMap<&str, (f64, f64, f64, f64)> = HashMap::new(); for p in self.list.iter().filter(|p| p.rss > 0.0) { let e = by.entry(&p.name).or_default(); e.0 += p.cpu; e.1 += p.rss; e.2 += p.threads; e.3 += 1.0 }
        let mut l: Vec<_> = by.into_iter().collect(); l.sort_by(|a, b| b.1 .1.total_cmp(&a.1 .1)); let mut out: Vec<_> = l.drain(..want.min(l.len())).collect(); l.sort_by(|a, b| b.1 .0.total_cmp(&a.1 .0)); out.extend(l.into_iter().take(want)); out.sort_by(|a, b| b.1 .0.total_cmp(&a.1 .0));
        out.iter().map(|(n, p)| obj! { "name" => *n, "cpu" => p.0, "mem" => p.1, "threads" => p.2, "count" => p.3 }).collect()
    }
    /// Looks at each new process once; a game stays one until its process ends
    pub fn find_games(&mut self, names: &[String], steam: bool) {
        let rules = format!("{steam}{names:?}"); if rules != self.rules { self.rules = rules; self.checked.clear(); self.games.retain(|_, g| g.appid == "play") }
        let live: HashMap<i32, u64> = self.list.iter().map(|p| (p.pid, p.start)).collect(); self.games.retain(|p, g| live.get(p) == Some(&g.start));
        for p in self.list.iter().filter(|p| !p.kernel && p.rss > 0.0) {
            if !self.checked.insert((p.pid, p.start)) { continue }
            let cmd = fs::read(root(&format!("/proc/{}/cmdline", p.pid))).unwrap_or_default();
            if let Some((name, appid)) = is_game(&p.name, &cmd, names, steam) { self.games.entry(p.pid).or_insert(Game { pid: p.pid, start: p.start, exe: name.clone(), name, appid }); }
        }
    }
    pub fn json(&self, wins: &HashMap<i32, String>) -> J {
        let r = |v: Option<f64>, d: f64| v.map(|x| (x * d).round() / d); let boot = boot(); let mut uids: Vec<u32> = self.list.iter().map(|p| p.uid).collect(); uids.sort(); uids.dedup();
        let rows = self.list.iter().map(|p| { let app = wins.get(&p.pid); let kind = if p.kernel { "kernel" } else if app.is_some() { "app" } else if p.uid < 1000 { "system" } else { "background" };
            J::Arr(vec![J::Num(p.pid as f64), J::Num(p.ppid as f64), p.name.as_str().into(), J::Num(p.uid as f64), p.state.to_string().into(), J::Num(p.nice as f64), J::Num(p.threads), J::Num((boot + p.start as f64 / 100.0).round()), r(Some(p.cpu), 100.0).into(), J::Num(p.rss), r(p.nv, 1.0).into(), p.nv_mem.into(), r(p.amd, 10.0).into(), p.amd_mem.into(), r(p.read, 1.0).into(), r(p.write, 1.0).into(), r(p.down, 1.0).into(), r(p.up, 1.0).into(), kind.into(), app.cloned().unwrap_or_default().into(), r(p.grow, 1.0).into(), guard(p).into()]) }).collect::<Vec<_>>();
        obj! { "type" => "procs", "cols" => COLS.iter().map(|c| J::from(*c)).collect::<Vec<_>>(), "rows" => rows, "users" => J::Obj(uids.iter().map(|u| (u.to_string(), J::from(user(*u)))).collect()) }
    }
    pub fn history(&self, pid: i32) -> J { let h = self.hist.get(&pid); J::Obj(["cpu", "mem", "io", "nv", "amd", "net"].iter().enumerate().map(|(i, k)| (k.to_string(), nums(&h.map(|h| h.iter().map(|x| x[i] as f64).collect::<Vec<_>>()).unwrap_or_default()))).collect()) }
}
fn long_name(pid: i32, comm: &str) -> String { // the kernel cuts names after 15 letters
    if comm.len() < 15 { return comm.into() } let c = fs::read(root(&format!("/proc/{pid}/cmdline"))).unwrap_or_default(); let a = String::from_utf8_lossy(c.split(|b| *b == 0).next().unwrap_or(b"")).into_owned();
    let b = a.split(' ').next().unwrap_or("").rsplit('/').next().unwrap_or(""); if b.starts_with(comm) { b.chars().take(64).collect() } else { comm.into() }
}
/// Time on the Radeon's 3D and compute units in nanoseconds, and its memory. Several handles can belong to one client: count each once.
fn drm(pid: i32, fds: &[String]) -> (f64, f64) {
    let (mut ns, mut mem, mut seen) = (0.0, 0.0, HashSet::new());
    for f in fds { let Ok(t) = fs::read_to_string(root(&format!("/proc/{pid}/fdinfo/{f}"))) else { continue }; let g = |k: &str| t.lines().find_map(|l| l.strip_prefix(k).map(str::trim));
        if g("drm-driver:") != Some("amdgpu") || !seen.insert(g("drm-client-id:").unwrap_or("").to_string()) { continue } let n = |k: &str| g(k).and_then(|v| v.split(' ').next()?.parse::<f64>().ok()).unwrap_or(0.0);
        ns += n("drm-engine-gfx:") + n("drm-engine-compute:"); mem += (n("drm-memory-vram:") + n("drm-memory-gtt:")) * 1024.0 }
    (ns, mem)
}
pub fn boot() -> f64 { text(root("/proc/stat")).and_then(|t| t.lines().find_map(|l| l.strip_prefix("btime ")?.trim().parse().ok())).unwrap_or(0.0) }
pub fn user(uid: u32) -> String { text(root("/etc/passwd")).and_then(|t| t.lines().find_map(|l| { let f: Vec<&str> = l.split(':').collect(); if f.get(2)?.parse::<u32>().ok()? == uid { Some(f[0].to_string()) } else { None } })).unwrap_or_else(|| uid.to_string()) }

pub fn is_game(name: &str, cmd: &[u8], games: &[String], steam: bool) -> Option<(String, String)> {
    let arg0 = String::from_utf8_lossy(cmd.split(|c| *c == 0).next().unwrap_or(b"")).into_owned(); let base = arg0.rsplit(['/', '\\']).next().unwrap_or("").to_lowercase(); let n = name.to_lowercase();
    if let Some(g) = games.iter().find(|g| { let g = g.to_lowercase(); g == n || g == base || (n.len() == 15 && g.starts_with(&n)) }) { return Some((g.clone(), String::new())) }
    if steam && n == "reaper" { let id = String::from_utf8_lossy(cmd).split('\0').find_map(|a| a.strip_prefix("AppId=").map(String::from))?; return Some((steam_name(&id).unwrap_or("Steam game".into()), id)) } None
}
fn steam_name(id: &str) -> Option<String> {
    if !id.bytes().all(|b| b.is_ascii_digit()) { return None } let h = std::env::var("HOME").ok()?; let base = format!("{h}/.local/share/Steam/steamapps"); let mut dirs = vec![base.clone()];
    if let Some(t) = text(format!("{base}/libraryfolders.vdf")) { dirs.extend(t.lines().filter_map(|l| { let f: Vec<&str> = l.split('"').collect(); if f.get(1) == Some(&"path") { Some(format!("{}/steamapps", f.get(3)?)) } else { None } })) }
    dirs.iter().find_map(|d| text(format!("{d}/appmanifest_{id}.acf"))?.lines().find_map(|l| { let f: Vec<&str> = l.split('"').collect(); if f.get(1) == Some(&"name") { f.get(3).map(|s| s.to_string()) } else { None } }))
}

const SECRET: [&str; 10] = ["KEY", "TOKEN", "SECRET", "PASS", "AUTH", "COOKIE", "CREDENTIAL", "SESSION_ID", "PRIVATE", "BEARER"];
/// Everything about one process that this user may see
pub fn detail(pid: i32) -> Option<J> {
    let p = stat(pid)?; let f = |n: &str| root(&format!("/proc/{pid}/{n}")); let st = text(f("status")).unwrap_or_default(); let g = |k: &str| st.lines().find_map(|l| l.strip_prefix(k)?.strip_prefix(':').map(|v| v.trim().to_string()));
    let list = |n: &str| fs::read(f(n)).ok().map(|b| b.split(|c| *c == 0).filter(|a| !a.is_empty()).map(|a| String::from_utf8_lossy(a).chars().take(400).collect::<String>()).take(300).collect::<Vec<_>>());
    let env = list("environ").map(|v| { let mut v: Vec<String> = v.into_iter().map(|e| { let (k, x) = e.split_once('=').unwrap_or((&e, "")); let hide = SECRET.iter().any(|s| k.to_uppercase().contains(s)); format!("{k}={}", if hide { "(hidden)" } else { x }) }).collect(); v.sort(); v });
    let kb = |k: &str| g(k).and_then(|v| v.split(' ').next()?.parse::<f64>().ok()).map(|v| v * 1024.0); let roll = text(f("smaps_rollup")).unwrap_or_default(); let pss = roll.lines().find_map(|l| l.strip_prefix("Pss:")?.trim().split(' ').next()?.parse::<f64>().ok()).map(|v| v * 1024.0);
    let link = |n: &str| fs::read_link(f(n)).ok().map(|l| l.to_string_lossy().into_owned()); let strs = |v: Option<Vec<String>>| v.map_or(J::Null, |v| J::Arr(v.into_iter().map(J::Str).collect())); let uid: u32 = g("Uid").and_then(|u| u.split_whitespace().next()?.parse().ok()).unwrap_or(0);
    let caps = g("CapEff").and_then(|c| u64::from_str_radix(&c, 16).ok()).unwrap_or(0); let word = |v: Option<String>| v.map_or(J::Null, J::Str);
    Some(obj! { "pid" => pid as f64, "ppid" => p.ppid as f64, "start" => (boot() + p.start as f64 / 100.0).round(), "name" => p.name.as_str(), "user" => user(uid), "uid" => uid as f64, "mine" => uid == os::uid(), "guard" => guard(&p), "privileged" => uid == 0 || caps != 0, "caps" => format!("{caps:x}"),
        "exe" => word(link("exe")), "cwd" => word(link("cwd")), "cmd" => strs(list("cmdline")), "env" => strs(env), "nice" => p.nice as f64, "prio" => p.prio as f64, "affinity" => os::affinity(pid).map(|m| m as f64), "threads" => p.threads, "rss" => p.rss, "pss" => pss, "swap" => kb("VmSwap"), "peak" => kb("VmHWM"), "virtual" => kb("VmSize"),
        "groups" => word(g("Groups")), "nnp" => g("NoNewPrivs").as_deref() == Some("1"), "seccomp" => g("Seccomp").as_deref().is_some_and(|s| s != "0"), "cgroup" => word(text(f("cgroup")).map(|c| c.rsplit("::").next().unwrap_or("").to_string())), "files" => fs::read_dir(f("fd")).ok().map(|d| d.count() as f64), "switches" => g("voluntary_ctxt_switches").and_then(|v| v.parse::<f64>().ok()) })
}
/// The process a window means, only if it is still the same one: numbers are used again
pub fn same(pid: i32, start: f64) -> Result<Proc, &'static str> { let mut p = stat(pid).ok_or("This process has already ended")?; if ((boot() + p.start as f64 / 100.0).round() - start).abs() > 1.5 { return Err("This process has already ended") } use std::os::unix::fs::MetadataExt; p.uid = fs::metadata(root(&format!("/proc/{pid}"))).map(|m| m.uid()).unwrap_or(0); Ok(p) }
pub fn act(what: &str, pid: i32, start: f64, v: Option<f64>, cpus: usize) -> Result<String, String> {
    let p = same(pid, start)?; let e = |e: std::io::Error| if e.raw_os_error() == Some(1) || e.raw_os_error() == Some(13) { "Linux does not allow it: the process belongs to another user, or it needs administrator rights".to_string() } else { e.to_string() };
    if p.uid != os::uid() { return Err(format!("{} belongs to {}. Only your own programs can be changed here", p.name, user(p.uid))) }
    let harsh = matches!(what, "term" | "kill" | "stop"); if harsh && guard(&p) { return Err(format!("{} keeps the desktop or the system running and is protected", p.name)) }
    match what {
        "term" => os::signal(pid, 15).map_err(e)?, "kill" => os::signal(pid, 9).map_err(e)?, "stop" => os::signal(pid, 19).map_err(e)?, "cont" => os::signal(pid, 18).map_err(e)?,
        "nice" => { let n = v.filter(|n| (-20.0..=19.0).contains(n)).ok_or("Not a valid priority")? as i32; for t in tasks(pid) { os::set_nice(t, n).map_err(e)? } let is = stat(pid).map_or(n, |p| p.nice); if is != n { return Err(format!("Linux kept the priority at {is}")) } }
        "affinity" => { let all = if cpus >= 64 { u64::MAX } else { (1 << cpus) - 1 }; let m = v.map(|v| v as u64 & all).filter(|m| *m != 0).ok_or("At least one processor thread is needed")?; for t in tasks(pid) { os::set_affinity(t, m).map_err(e)? } if os::affinity(pid) != Some(m) { return Err("Linux did not take the change".into()) } }
        _ => return Err("no such action".into()) }
    Ok(p.name)
}
fn tasks(pid: i32) -> Vec<i32> { let v: Vec<i32> = fs::read_dir(format!("/proc/{pid}/task")).into_iter().flatten().flatten().filter_map(|d| d.file_name().to_str()?.parse().ok()).collect(); if v.is_empty() { vec![pid] } else { v } }

#[cfg(test)]
mod tests { use super::*;
    #[test] fn games() { let g = vec!["cs2".to_string(), "Hades2.exe".to_string(), "a-very-long-game-name".to_string()];
        assert!(is_game("cs2", b"/x/cs2\0-a", &g, false).is_some()); assert!(is_game("wine64-preload", b"Z:\\Games\\hades2.EXE\0", &g, false).is_some()); assert!(is_game("a-very-long-gam", b"", &g, false).is_some());
        assert!(is_game("bash", b"bash\0cs2", &g, false).is_none()); assert_eq!(is_game("reaper", b"reaper\0SteamLaunch\0AppId=730", &[], true).unwrap().1, "730"); assert!(is_game("reaper", b"reaper\0SteamLaunch\0AppId=730", &[], false).is_none()); }
    #[test] fn odd_names() { let p = parse("42 (a) b (c) S 7 1 1 0 -1 4194304 0 0 0 0 10 5 0 0 20 -5 3 0 900 1000 25 0 0").unwrap(); assert_eq!((p.pid, p.ppid, p.name.as_str(), p.nice, p.threads, p.start), (42, 7, "a) b (c", -5, 3.0, 900)); assert_eq!(p.ticks, 15.0); assert_eq!(p.rss, 25.0 * 4096.0); }
    #[test] fn protects() { let me = stat(std::process::id() as i32).unwrap(); assert!(guard(&me)); assert!(act("kill", 1, boot(), None, 16).is_err()); assert!(same(me.pid, 5.0).is_err()); }
    #[test] fn growth_needs_a_trend() { let mut h = VecDeque::new(); for i in 0..60 { h.push_back([0.0, 1e8 + i as f32 * 2e6, 0.0, 0.0, 0.0, 0.0]) } assert!(grow(&h, 2.0).unwrap() > 4e7); for x in h.iter_mut() { x[1] = 1e8 } h[59][1] = 9e8; assert!(grow(&h, 2.0).is_none()); }
    #[test] fn a_child_can_be_changed_and_ended() { let mut c = std::process::Command::new("sleep").arg("30").spawn().unwrap(); let pid = c.id() as i32; std::thread::sleep(std::time::Duration::from_millis(60)); let s = (boot() + stat(pid).unwrap().start as f64 / 100.0).round();
        act("nice", pid, s, Some(7.0), 16).unwrap(); assert_eq!(stat(pid).unwrap().nice, 7); act("affinity", pid, s, Some(5.0), 16).unwrap(); assert_eq!(os::affinity(pid), Some(5)); assert!(act("affinity", pid, s, Some(0.0), 16).is_err()); assert!(act("kill", pid, s + 50.0, None, 16).is_err()); act("term", pid, s, None, 16).unwrap(); assert!(!c.wait().unwrap().success()); }
}
