//! What happens to a program after its last window is closed, and what still runs without one.
//! A program is the process that owned the window (its number and start time) and those of its descendants that belong to it;
//! never "everything with this name". Services, the desktop, terminals and what was started inside a terminal are left alone.
//! The order is always: wait, look again, ask the program to end (SIGTERM), wait. SIGKILL only when the person confirms it.
use crate::json::J;
use crate::procs::{self, Proc};
use crate::{fetch, home, hw, hypr, now, obj, os, store, Hub};
use std::collections::{HashMap, HashSet, VecDeque};
use std::io::{BufRead, BufReader};
use std::process::{Command, Stdio};
use std::sync::Arc;
use std::thread::sleep;
use std::time::{Duration, Instant};

pub const POLICIES: [&str; 5] = ["complete", "graceful", "allow", "tray", "ask"];
const TERMS: &[&str] = &["kitty", "foot", "footclient", "alacritty", "konsole", "wezterm-gui", "ghostty", "gnome-terminal-", "xterm", "tilix", "terminator", "tmux", "screen", "zellij"];
/// Programs that people leave working without a window. Only left alone until the person chooses something else for them.
const KEEP: &[&str] = &["steam", "steamwebhelper", "lutris", "heroic", "obs", "virt-manager", "virtualboxvm", "vmware", "transmission-gt", "transmission-qt", "syncthing", "nextcloud", "dropbox", "easyeffects", "openrgb", "solaar", "aether-nexus", "aether-sonora"];
const PARTIAL: [&str; 7] = [".crdownload", ".part", ".partial", ".download", ".!qb", ".aria2", ".opdownload"];

#[derive(Clone, Debug, PartialEq)]
pub enum Plan { Leave(&'static str), Ask, End { rest: bool } }
/// `choice`: what the person set for this program; `left`: why its kind is left alone when nothing is set
pub fn plan(choice: Option<&str>, tray: bool, tray_default: &str, left: Option<&'static str>) -> Plan {
    match choice {
        Some("allow") => Plan::Leave("You let it run in the background"), Some("tray") if tray => Plan::Leave("It keeps its tray icon"), Some("ask") => Plan::Ask, Some("graceful") => Plan::End { rest: false }, Some("complete" | "tray") => Plan::End { rest: true },
        _ => if let Some(w) = left { Plan::Leave(w) } else if tray { match tray_default { "allow" => Plan::Leave("Programs with a tray icon may stay"), "complete" => Plan::End { rest: true }, _ => Plan::Ask } } else { Plan::End { rest: true } }
    }
}

#[derive(Default)]
pub struct Apps { cases: HashSet<i32>, names: HashMap<(i32, u64), String>, pub log: VecDeque<J>, pub alone: u64 }
type Id = (i32, u64);
type All = HashMap<i32, Proc>;

pub fn everything() -> All {
    use std::os::unix::fs::MetadataExt;
    std::fs::read_dir(hw::root("/proc")).into_iter().flatten().flatten().filter_map(|d| { let pid = d.file_name().to_str()?.parse().ok()?; let mut p = procs::stat(pid)?; p.uid = d.metadata().ok()?.uid(); Some((pid, p)) }).collect()
}
fn alive(id: Id) -> bool { procs::stat(id.0).is_some_and(|p| p.start == id.1 && p.state != 'Z') }
fn scope(pid: i32) -> String { hw::text(hw::root(&format!("/proc/{pid}/cgroup"))).and_then(|t| t.rsplit("::").next().map(|s| s.trim().to_string())).unwrap_or_default() }
fn exe(pid: i32) -> String { std::fs::read_link(hw::root(&format!("/proc/{pid}/exe"))).map(|p| p.to_string_lossy().trim_end_matches(" (deleted)").to_string()).unwrap_or_default() }
/// Only programs that systemd keeps in a group of their own as an app; a service has an owner that decides about it
fn is_app(scope: &str) -> bool { scope.contains("/app.slice/") && scope.ends_with(".scope") }
fn terminal(name: &str) -> bool { let n = name.to_lowercase(); TERMS.iter().any(|t| n == *t || n.starts_with(&format!("{t}:"))) }
fn in_terminal(pid: i32, all: &All, scope: &str) -> bool {
    let last = scope.rsplit('/').next().unwrap_or(""); if TERMS.iter().any(|t| last.starts_with(&format!("{t}-")) || last.contains(&format!("-{t}-"))) { return true }
    let mut p = pid; for _ in 0..40 { let Some(x) = all.get(&p) else { return false }; if x.ppid <= 1 { return false } p = x.ppid; if all.get(&p).is_some_and(|x| terminal(&x.name)) { return true } } false
}
/// Two processes belong to one program when they share the program's own folder or its group; /usr/bin says nothing
fn own_folder(exe: &str) -> Option<&str> { let d = exe.rsplit_once('/')?.0; if ["/usr/bin", "/bin", "/usr/local/bin", "/usr/sbin", "/usr/lib", ""].contains(&d) || d.ends_with("/.local/bin") { None } else { Some(d) } }
fn belongs(root: (&str, &str), child: (&str, &str)) -> bool { root.0 == child.0 || (!root.1.is_empty() && root.1 == child.1) || own_folder(root.1).is_some_and(|d| child.1.starts_with(&format!("{d}/"))) }

/// The program: its first process and the descendants that belong to it. Another program started from it is not part of it.
fn tree(root: i32, all: &All, wins: &HashSet<i32>, whole: bool) -> Vec<Id> {
    let Some(r) = all.get(&root) else { return vec![] }; let me = (scope(root), exe(root)); let mut kids: HashMap<i32, Vec<i32>> = HashMap::new(); for p in all.values() { kids.entry(p.ppid).or_default().push(p.pid) }
    let mut out = vec![(root, r.start)]; let mut todo = kids.get(&root).cloned().unwrap_or_default();
    while let Some(pid) = todo.pop() { let Some(p) = all.get(&pid) else { continue }; if p.uid != r.uid || p.state == 'Z' || procs::guard(p) || wins.contains(&pid) { continue }
        if whole || belongs((&me.0, &me.1), (&scope(pid), &exe(pid))) { out.push((pid, p.start)); if let Some(k) = kids.get(&pid) { todo.extend(k) } } }
    out
}
/// Never touched by a rule or a button, whatever is set
fn barred(p: &Proc, scope: &str) -> Option<&'static str> {
    if procs::guard(p) { Some("The desktop needs it") } else if p.uid != os::uid() { Some("It belongs to another user") } else if !is_app(scope) { Some("It runs as a service, which has its own owner") } else { None }
}
fn left(p: &Proc, all: &All, scope: &str) -> Option<&'static str> {
    let n = p.name.to_lowercase(); if terminal(&n) { Some("A terminal: jobs may go on in it") } else if in_terminal(p.pid, all, scope) { Some("Started from a terminal") } else if KEEP.contains(&n.as_str()) || n.starts_with("qemu-") { Some("This kind often works without a window") } else { None }
}
/// Process numbers behind the icons in the tray
fn tray() -> HashSet<i32> {
    let call = |a: &[&str]| { let mut v = vec!["--user", "--json=short", "--timeout=2"]; v.extend(a); hw::run("busctl", &v).and_then(|t| J::parse(t.trim())) };
    let Some(l) = call(&["get-property", "org.kde.StatusNotifierWatcher", "/StatusNotifierWatcher", "org.kde.StatusNotifierWatcher", "RegisteredStatusNotifierItems"]) else { return HashSet::new() };
    l.get("data").arr().iter().filter_map(|x| { let bus = x.str()?.split('/').next()?.to_string(); if bus.is_empty() || bus.starts_with('-') { return None } call(&["call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "GetConnectionUnixProcessID", "s", &bus])?.get("data").arr().first()?.num().map(|n| n as i32) }).collect()
}
/// Who plays or records sound right now
/// Programs that play or record now. A stream made by PipeWire itself names no process, but its client does.
fn sound() -> HashSet<i32> {
    let list = |k: &str| hw::run("pactl", &["-f", "json", "list", k]).and_then(|t| J::parse(t.trim())); let id = |j: &J| j.get("properties").get("application.process.id").str().and_then(|x| x.parse::<i32>().ok());
    let name = |j: &J| j.str().map(String::from).or(j.num().map(|n| format!("{n:.0}"))); let mut who = None::<HashMap<String, i32>>; let mut o = HashSet::new();
    for l in ["sink-inputs", "source-outputs"].iter().filter_map(|k| list(k)) { for s in l.arr().iter().filter(|s| s.get("corked").bool() == Some(false)) {
        let p = id(s).or_else(|| { let w = who.get_or_insert_with(|| list("clients").map(|c| c.arr().iter().filter_map(|c| Some((name(c.get("index"))?, id(c)?))).collect()).unwrap_or_default()); w.get(&name(s.get("client"))?).copied() }); o.extend(p) } }
    o
}
fn partial(name: &str) -> bool { let n = name.to_lowercase(); PARTIAL.iter().any(|e| n.ends_with(e)) }
fn downloading(t: &[Id]) -> bool { t.iter().any(|p| std::fs::read_dir(hw::root(&format!("/proc/{}/fd", p.0))).into_iter().flatten().flatten().any(|f| std::fs::read_link(f.path()).is_ok_and(|l| partial(&l.to_string_lossy())))) }
fn written(t: &[Id]) -> f64 { t.iter().filter_map(|p| hw::text(hw::root(&format!("/proc/{}/io", p.0)))?.lines().find_map(|l| l.strip_prefix("write_bytes:")?.trim().parse::<f64>().ok())).sum() }
/// Something it should finish first
fn busy(t: &[Id], chosen: bool) -> Option<&'static str> {
    if downloading(t) { return Some("a download is not finished") } if !chosen { let s = sound(); if t.iter().any(|p| s.contains(&p.0)) { return Some("it is playing or recording sound") } }
    let a = written(t); sleep(Duration::from_secs(3)); if written(t) - a > 8e6 { Some("it is still writing files") } else { None }
}
/// Memory that only this process has: goes back to the system when it ends
fn own_mem(pid: i32) -> f64 { hw::text(hw::root(&format!("/proc/{pid}/status"))).map_or(0.0, |t| t.lines().filter_map(|l| l.strip_prefix("RssAnon:").or(l.strip_prefix("VmSwap:"))?.split_whitespace().next()?.parse::<f64>().ok()).sum::<f64>() * 1024.0) }
fn nice(class: &str) -> String { let s = class.rsplit('.').find(|s| !s.is_empty() && *s != "desktop").unwrap_or(class).replace(['-', '_'], " "); let mut c = s.chars(); c.next().map_or(s.clone(), |f| f.to_uppercase().collect::<String>() + c.as_str()) }

fn wait_gone(t: &[Id], secs: f64) -> bool { let s = Instant::now(); loop { if !t.iter().any(|p| alive(*p)) { return true } if s.elapsed().as_secs_f64() > secs { return false } sleep(Duration::from_millis(200)) } }
/// Asks the program to end, then what is left of it. Returns what still runs.
fn end(t: &[Id], rest: bool) -> Vec<Id> {
    if alive(t[0]) { let _ = os::signal(t[0].0, 15); } let patient = if rest { 12.0 } else { 20.0 }; if wait_gone(&t[..1], patient) && wait_gone(t, 3.0) { return vec![] }
    if rest { for p in t.iter().filter(|p| alive(**p)) { let _ = os::signal(p.0, 15); } wait_gone(t, 8.0); } t.iter().copied().filter(|p| alive(*p)).collect()
}
pub fn log_file() -> std::path::PathBuf { home("XDG_STATE_HOME", ".local/state").join("apps.json") }
fn told(hub: &Hub, app: &str, what: &str, kind: &str, mem: f64) {
    let mut a = hub.apps.lock().unwrap_or_else(|e| e.into_inner()); a.log.push_front(obj! { "t" => now(), "app" => app, "what" => what, "kind" => kind, "mem" => mem }); a.log.truncate(80); let j = J::Arr(a.log.iter().cloned().collect()); drop(a); store(&log_file(), &j);
    let mut s = hub.lock(); Hub::event(&mut s, "app", &format!("{app}: {what}")); Hub::send(&mut s, "events", "{\"type\":\"changed\",\"what\":\"apps\"}");
}
/// A question with buttons in the notification center. No answer means: leave it.
fn ask(title: &str, body: &str, buttons: &[(&str, &str)]) -> Option<String> {
    if std::env::var_os("OMEN_QUIET").is_some() { eprintln!("question: {title}: {body}"); return std::env::var("OMEN_ANSWER").ok() }
    let mut c = Command::new("notify-send"); c.args(["-a", "Aether Omen", "-i", "aether-omen", "-t", "60000"]); for (k, l) in buttons { c.arg("-A").arg(format!("{k}={l}")); } let o = c.args(["--", title, body]).stdin(Stdio::null()).stderr(Stdio::null()).output().ok()?; let a = String::from_utf8_lossy(&o.stdout).trim().to_string(); if a.is_empty() { None } else { Some(a) }
}

/// Follows windows opening and closing. Sleeps on the compositor's own messages, so it costs nothing in between.
pub fn follow(hub: Arc<Hub>) {
    hub.apps.lock().unwrap_or_else(|e| e.into_inner()).log = fetch(&log_file()).arr().iter().take(80).cloned().collect(); let mut wins: HashMap<String, hypr::Win> = HashMap::new();
    loop {
        let Some(s) = hypr::events() else { sleep(Duration::from_secs(5)); continue };
        let see = |wins: &mut HashMap<String, hypr::Win>, old: bool| { let l = hypr::clients(); let mut a = hub.apps.lock().unwrap_or_else(|e| e.into_inner()); for w in &l { if let Some(p) = procs::stat(w.pid) { if !w.class.is_empty() { a.names.insert((w.pid, p.start), w.class.clone()); } } } a.names.retain(|k, _| alive(*k)); if old { for w in l { wins.insert(w.addr.clone(), w); } } else { *wins = l.into_iter().map(|w| (w.addr.clone(), w)).collect() } };
        see(&mut wins, false);
        for l in BufReader::new(s).lines().map_while(Result::ok) { let Some((what, x)) = l.split_once(">>") else { continue };
            match what {
                "openwindow" => see(&mut wins, true),
                "closewindow" => { let Some(w) = wins.remove(&format!("0x{x}")) else { continue }; if wins.values().any(|o| o.pid == w.pid) { continue } let Some(p) = procs::stat(w.pid) else { continue };
                    if hub.lock().conf.get("close").bool() != Some(true) || !hub.apps.lock().unwrap_or_else(|e| e.into_inner()).cases.insert(w.pid) { continue }
                    let hub = hub.clone(); std::thread::spawn(move || { let id = (w.pid, p.start); case(&hub, id, &w.class); hub.apps.lock().unwrap_or_else(|e| e.into_inner()).cases.remove(&id.0); }); }
                "configreloaded" | "monitoraddedv2" => { hub.lock().again = true; hub.bell.notify_all() }
                _ => {} } }
        sleep(Duration::from_secs(2));
    }
}
fn has_window(t: &[Id]) -> bool { hypr::clients().iter().any(|w| t.iter().any(|p| p.0 == w.pid)) }
/// One program whose last window was closed
fn case(hub: &Arc<Hub>, id: Id, class: &str) {
    let grace = hub.lock().conf.get("closeGrace").num().unwrap_or(10.0); if wait_gone(&[id], grace) { hub.apps.lock().unwrap_or_else(|e| e.into_inner()).alone += 1; return }
    let app = nice(class); let mut waited = false; let mut asked = false;
    for _ in 0..720 { // a long download: looked at every 30 s, for 6 hours at most
        if !alive(id) { if waited { told(hub, &app, "ended by itself", "self", 0.0) } return } let all = everything(); let wins: HashSet<i32> = hypr::clients().iter().map(|w| w.pid).collect(); let t = tree(id.0, &all, &wins, false); if t.is_empty() || wins.contains(&id.0) || has_window(&t) { return }
        let sc = scope(id.0); let Some(p) = all.get(&id.0) else { return }; if barred(p, &sc).is_some() { return }
        let (on, choice, tray_default) = { let s = hub.lock(); let c = &s.conf; (c.get("close").bool() == Some(true), c.get("apps").get(class).str().map(String::from), c.get("closeTray").str().unwrap_or("ask").to_string()) }; if !on { return }
        let icon = tray(); let has = t.iter().any(|p| icon.contains(&p.0)); let mut rest = true; let mut sure = choice.is_some() || tray_default == "complete"; // told to end everything: sound is no reason to stay
        match plan(choice.as_deref(), has, &tray_default, left(p, &all, &sc)) {
            Plan::Leave(why) => { told(hub, &app, &format!("still runs without a window. {why}"), "left", 0.0); return }
            Plan::Ask if !asked => { asked = true; let mem: f64 = t.iter().map(|p| own_mem(p.0)).sum(); let a = ask(&format!("{app} is still running"), &format!("Its window is closed, but it holds {:.0} MB.", mem / 1e6), &[("quit", "Quit"), ("always", "Always quit"), ("keep", "Always keep")]);
                match a.as_deref() { Some("quit") => sure = true, Some("always") => { choose(hub, class, "complete"); sure = true } Some("keep") => { choose(hub, class, "allow"); told(hub, &app, "stays in the background, as you chose", "left", 0.0); return } _ => { told(hub, &app, "still runs without a window. The question was not answered", "left", 0.0); return } }
                if has_window(&t) { return } }
            Plan::Ask => sure = true, Plan::End { rest: r } => rest = r }
        if let Some(why) = busy(&t, sure) { if !waited { waited = true; told(hub, &app, &format!("not ended yet: {why}"), "waits", 0.0) } sleep(Duration::from_secs(27)); continue }
        if has_window(&t) { return } finish(hub, &app, &t, rest); return
    }
}
fn finish(hub: &Arc<Hub>, app: &str, t: &[Id], rest: bool) {
    let mem: f64 = t.iter().map(|p| own_mem(p.0)).sum(); let n = Instant::now(); let over = end(t, rest); let took = n.elapsed().as_secs_f64();
    if over.is_empty() { told(hub, app, &format!("ended in {took:.0} s, {} process{} closed", t.len(), if t.len() == 1 { "" } else { "es" }), "ended", mem); return }
    told(hub, app, &format!("did not end when asked; {} of {} processes still run", over.len(), t.len()), "stuck", 0.0); if !rest { return }
    let (hub, app) = (hub.clone(), app.to_string()); std::thread::spawn(move || if ask(&format!("{app} does not end"), "It was asked twice. Ending it by force loses what it has not saved.", &[("force", "End by force"), ("keep", "Leave it")]).as_deref() == Some("force") { force(&hub, &app, &over) });
}
fn force(hub: &Hub, app: &str, t: &[Id]) { let mem: f64 = t.iter().map(|p| own_mem(p.0)).sum(); for p in t { if alive(*p) { let _ = os::signal(p.0, 9); } } let ok = wait_gone(t, 3.0); told(hub, app, if ok { "ended by force, as you confirmed" } else { "could not be ended" }, if ok { "forced" } else { "stuck" }, if ok { mem } else { 0.0 }) }

pub fn choose(hub: &Hub, class: &str, policy: &str) { let mut s = hub.lock(); let mut a = s.conf.get("apps").clone(); if let J::Obj(o) = &mut a { o.retain(|e| e.0 != class); if !policy.is_empty() { o.push((class.into(), policy.into())) } } s.conf.set("apps", a); let (p, c) = (s.conf_path.clone(), s.conf.clone()); drop(s); store(&p, &c) }

struct Found { root: Id, class: String, t: Vec<Id>, windows: usize, state: &'static str }
fn find(hub: &Hub, all: &All) -> Vec<Found> {
    let cl = hypr::clients(); let wins: HashSet<i32> = cl.iter().map(|w| w.pid).collect(); let icons = tray(); let names = hub.apps.lock().unwrap_or_else(|e| e.into_inner()).names.clone(); let mut out: Vec<Found> = vec![]; let mut used: HashSet<i32> = HashSet::new();
    for w in &cl { if used.contains(&w.pid) { continue } let Some(p) = all.get(&w.pid) else { continue }; let t = tree(w.pid, all, &wins, terminal(&p.name)); used.extend(t.iter().map(|x| x.0)); let mine: Vec<_> = cl.iter().filter(|x| x.pid == w.pid).collect(); out.push(Found { root: (w.pid, p.start), class: w.class.clone(), t, windows: mine.len(), state: if mine.iter().all(|x| x.special) { "minimised" } else { "window" } }) }
    // Apps without a window: what is left in the app groups, each under its first process
    let rest: HashSet<i32> = all.values().filter(|p| !used.contains(&p.pid) && p.uid == os::uid() && p.state != 'Z' && !procs::guard(p) && is_app(&scope(p.pid))).map(|p| p.pid).collect();
    for pid in rest.iter().filter(|p| !rest.contains(&all[p].ppid)) { let p = &all[pid]; let mut t = vec![(*pid, p.start)]; let mut i = 0; while i < t.len() { let a = t[i].0; t.extend(rest.iter().filter(|x| all[x].ppid == a).map(|x| (*x, all[x].start))); i += 1 }
        let class = t.iter().find_map(|x| names.get(x).cloned()).unwrap_or_else(|| p.name.clone()); out.push(Found { root: (*pid, p.start), class, state: if t.iter().any(|x| icons.contains(&x.0)) { "tray" } else { "background" }, t, windows: 0 }) }
    out
}
pub fn list(hub: &Hub) -> J {
    let all = everything(); let cpu: HashMap<Id, f64> = hub.table.lock().unwrap_or_else(|e| e.into_inner()).list.iter().map(|p| ((p.pid, p.start), p.cpu)).collect(); let conf = hub.lock().conf.clone(); let td = conf.get("closeTray").str().unwrap_or("ask"); let boot = procs::boot(); let icons = tray(); let loud = sound();
    J::Arr(find(hub, &all).into_iter().map(|f| { let p = &all[&f.root.0]; let sc = scope(f.root.0); let choice = conf.get("apps").get(&f.class).str(); let bar = barred(p, &sc); let has = f.t.iter().any(|x| icons.contains(&x.0));
        let (does, why) = if let Some(w) = bar { ("leave", w) } else { match plan(choice, has, td, left(p, &all, &sc)) { Plan::Leave(w) => ("leave", w), Plan::Ask => ("ask", ""), Plan::End { rest: true } => ("complete", ""), Plan::End { rest: false } => ("graceful", "") } };
        obj! { "id" => format!("{}:{}", f.root.0, f.root.1), "pid" => f.root.0 as f64, "start" => f.root.1 as f64, "class" => f.class.as_str(), "name" => nice(&f.class), "state" => f.state, "windows" => f.windows as f64, "tray" => has, "sound" => f.t.iter().any(|x| loud.contains(&x.0)), "since" => boot + f.root.1 as f64 / 100.0,
            "mem" => f.t.iter().map(|x| own_mem(x.0)).sum::<f64>(), "cpu" => f.t.iter().filter_map(|x| cpu.get(x)).sum::<f64>(), "cpuSecs" => f.t.iter().filter_map(|x| all.get(&x.0)).map(|p| p.ticks / 100.0).sum::<f64>(), "choice" => choice.unwrap_or(""), "does" => does, "why" => why, "barred" => bar.is_some(), "terminal" => terminal(&p.name),
            "procs" => f.t.iter().filter_map(|x| all.get(&x.0)).map(|p| obj! { "pid" => p.pid as f64, "ppid" => p.ppid as f64, "name" => p.name.as_str(), "mem" => own_mem(p.pid) }).collect::<Vec<_>>() } }).collect())
}
/// Quit from the window or the command line: windows are closed first, so that a program can still ask about unsaved work
pub fn quit(hub: &Arc<Hub>, pid: i32, start: u64, hard: bool) -> Result<J, String> {
    let all = everything(); let f = find(hub, &all).into_iter().find(|f| f.root == (pid, start)).ok_or("This program has already ended")?; if let Some(w) = barred(&all[&pid], &scope(pid)) { return Err(w.into()) } let app = nice(&f.class);
    if terminal(&all[&pid].name) && hard { return Err("A terminal is closed with its window".into()) }
    let hub = hub.clone(); std::thread::spawn(move || {
        if hard { force(&hub, &app, &f.t); return } if f.windows > 0 { hub.apps.lock().unwrap_or_else(|e| e.into_inner()).cases.insert(pid); for w in hypr::clients().iter().filter(|w| w.pid == pid) { hypr::close(&w.addr); }
            let s = Instant::now(); while has_window(&f.t) { if s.elapsed().as_secs() > 20 { told(&hub, &app, "kept its window open. It may be asking something", "waits", 0.0); hub.apps.lock().unwrap_or_else(|e| e.into_inner()).cases.remove(&pid); return } sleep(Duration::from_millis(250)) } }
        if wait_gone(&f.t, 4.0) { told(&hub, &app, "ended with its window", "ended", 0.0) } else if !terminal(&f.class) { finish(&hub, &app, &f.t, true) } hub.apps.lock().unwrap_or_else(|e| e.into_inner()).cases.remove(&pid); }); Ok(J::Bool(true))
}

#[cfg(test)]
mod tests { use super::*;
    #[test] fn policies() { let e = Plan::End { rest: true };
        assert_eq!(plan(None, false, "ask", None), e); assert_eq!(plan(None, true, "ask", None), Plan::Ask); assert_eq!(plan(None, true, "complete", None), e); assert!(matches!(plan(None, true, "allow", None), Plan::Leave(_)));
        assert!(matches!(plan(None, false, "complete", Some("terminal")), Plan::Leave(_))); assert_eq!(plan(Some("complete"), true, "allow", Some("kind")), e); assert_eq!(plan(Some("tray"), false, "ask", None), e); assert!(matches!(plan(Some("tray"), true, "ask", None), Plan::Leave(_)));
        assert_eq!(plan(Some("graceful"), false, "ask", None), Plan::End { rest: false }); assert_eq!(plan(Some("ask"), false, "ask", None), Plan::Ask); assert!(matches!(plan(Some("allow"), false, "ask", None), Plan::Leave(_))); }
    #[test] fn groups() { let b = "/user.slice/user-1000.slice/user@1000.service/"; assert!(is_app(&format!("{b}app.slice/app-graphical.slice/app-Hyprland-dolphin-ac.scope"))); for s in ["app.slice/dbus-:1.2-org.kde.kmtpd5@0.service", "session.slice/pipewire.service", "background.slice/aether-omen.service", "init.scope"] { assert!(!is_app(&format!("{b}{s}")), "{s}") }
        let none = All::new(); assert!(in_terminal(5, &none, "/x/app.slice/kitty-302609-0.scope")); assert!(in_terminal(5, &none, "/x/app-Hyprland-kitty-c44b.scope")); assert!(!in_terminal(5, &none, "/x/app-Hyprland-discord-c44b.scope")); }
    #[test] fn who_belongs() { assert!(belongs(("/a.scope", "/usr/bin/x"), ("/a.scope", "/usr/bin/y"))); assert!(!belongs(("/a.scope", "/usr/bin/x"), ("/b.scope", "/usr/bin/y"))); assert!(belongs(("/a.scope", "/opt/discord/Discord"), ("/b.scope", "/opt/discord/chrome_crashpad_handler"))); assert!(!belongs(("/a.scope", "/opt/discord/Discord"), ("/b.scope", "/opt/discordant/x"))); assert!(!belongs(("/a.scope", ""), ("/b.scope", ""))); }
    #[test] fn small_things() { assert!(partial("/home/x/a.zip.crdownload") && partial("/x/film.mkv.!qB") && !partial("/x/part.txt")); assert_eq!(nice("org.kde.dolphin"), "Dolphin"); assert_eq!(nice("brave-browser"), "Brave browser"); assert!(terminal("tmux: server") && terminal("kitty") && !terminal("kittysay")); }
    /// A real parent with a real child, both in a group of their own: the child is found, ended, and nothing else is
    #[test] fn ends_a_tree_and_only_that() { let mut other = Command::new("sleep").arg("31").spawn().unwrap(); let mut c = Command::new("bash").args(["-c", "trap true TERM; sleep 32 & wait; wait"]).spawn().unwrap(); sleep(Duration::from_millis(250)); let all = everything(); let t = tree(c.id() as i32, &all, &HashSet::new(), false); assert_eq!(t.len(), 2, "{t:?}"); assert!(!t.iter().any(|p| p.0 == other.id() as i32));
        let r = std::thread::spawn(move || end(&t, true)); assert!(c.wait().is_ok()); assert!(r.join().unwrap().is_empty()); assert!(other.try_wait().unwrap().is_none()); other.kill().unwrap(); other.wait().unwrap(); }
    #[test] fn a_reused_number_is_somebody_else() { let mut c = Command::new("sleep").arg("30").spawn().unwrap(); let p = procs::stat(c.id() as i32).unwrap(); assert!(alive((p.pid, p.start))); assert!(!alive((p.pid, p.start + 1))); c.kill().unwrap(); c.wait().unwrap(); }
}
