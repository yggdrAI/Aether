//! Running commands. There is one way in: prepare() makes a preview with a ticket, and only approve() with that
//! ticket, sent after you confirmed, starts exactly the text that was shown. Tickets work once and expire.
use crate::{conf, flows, hub, json::J, obj, plugins, redact, safety, util::*};
use std::{collections::HashMap, io::Read, os::unix::process::CommandExt, process::{Command, Stdio}, sync::Mutex, time::Instant};

pub enum What { Run { cmd: String, cwd: String, terminal: bool, source: String }, Flow { flow: J, input: String }, Kill { pid: i32, start: String, sig: i32 }, Trash(String), Plugin(String), Forget(String) }
struct Ticket { what: What, level: u8, need: &'static str, trust: Option<String>, made: Instant }
static TICKETS: Mutex<Option<HashMap<String, Ticket>>> = Mutex::new(None);
const EARLY: u128 = 350; // a key still held down from the step before must not confirm
fn ticket(t: Ticket) -> String { let id = random(); let mut g = TICKETS.lock().unwrap(); let m = g.get_or_insert_default(); m.retain(|_, t| t.made.elapsed().as_secs() < 300); m.insert(id.clone(), t); id }

/// The preview of a command. A refused one gets no ticket, so there is nothing that could be approved.
pub fn prepare(cmd: &str, cwd: Option<&str>, terminal: bool, source: &str, title: &str, trust: Option<String>) -> Result<J, String> {
    let cmd = cmd.trim(); if cmd.is_empty() { return Err("There is no command".into()) } if cmd.len() > 20000 { return Err("That command is too long".into()) } if cmd.contains('\0') { return Err("That is not a command".into()) }
    let dir = cwd.map(full).filter(|d| d.is_dir()).unwrap_or_else(home).display().to_string(); let r = safety::check_in(cmd, &dir);
    let need = if r.level == safety::DANGER { "run" } else { "" }; let trust = trust.filter(|_| r.level < safety::DANGER && source != "ai"); let terminal = terminal || r.tty || r.root;
    let id = if r.level >= safety::NEVER { String::new() } else { ticket(Ticket { what: What::Run { cmd: cmd.into(), cwd: dir.clone(), terminal, source: source.into() }, level: r.level, need, trust: trust.clone(), made: Instant::now() }) };
    Ok(obj! { "token" => id, "title" => if title.is_empty() { if source == "ai" { "Run this suggestion?" } else { "Run this command?" } } else { title }, "command" => cmd, "cwd" => short(std::path::Path::new(&dir)), "risk" => r.json(), "terminal" => terminal, "need" => need, "trust" => trust.is_some(), "source" => source, "yes" => "Run" })
}
/// The same for things that are not shell commands
pub fn confirm(what: What, title: &str, lines: Vec<(u8, String)>, danger: bool, yes: &str, trust: Option<String>) -> J {
    let level = lines.iter().map(|l| l.0).max().unwrap_or(0).max(danger as u8); let trust = trust.filter(|_| level < safety::DANGER); let need = if level >= safety::DANGER { "run" } else { "" };
    let id = if level >= safety::NEVER { String::new() } else { ticket(Ticket { what, level, need, trust: trust.clone(), made: Instant::now() }) };
    obj! { "token" => id, "title" => title, "command" => "", "risk" => obj! { "level" => level as i32, "why" => lines.iter().map(|(l, t)| obj! { "level" => *l as i32, "text" => t.as_str() }).collect::<Vec<_>>(), "root" => false, "terminal" => false }, "need" => need, "trust" => trust.is_some(), "yes" => yes }
}
pub fn drop_ticket(id: &str) { if let Some(m) = TICKETS.lock().unwrap().as_mut() { m.remove(id); } }
pub fn approve(id: &str, phrase: &str, trust: bool, terminal: Option<bool>) -> Result<J, String> {
    let t = { let mut g = TICKETS.lock().unwrap(); let m = g.get_or_insert_default(); let Some(t) = m.get(id) else { return Err("This confirmation is no longer valid. Start again.".into()) };
        if t.made.elapsed().as_secs() >= 300 { m.remove(id); return Err("This confirmation is too old. Start again.".into()) }
        if t.made.elapsed().as_millis() < EARLY { return Err("early".into()) }
        if !t.need.is_empty() && phrase.trim().to_lowercase() != t.need { return Err(format!("Type \"{}\" to confirm", t.need)) } m.remove(id).unwrap() };
    if t.level >= safety::NEVER { return Err("This is refused".into()) }
    if let (true, Some(h)) = (trust, &t.trust) { conf::put_in("trusted", h, Some(J::Bool(true)))?; }
    match t.what {
        What::Run { cmd, cwd, terminal: tty, source } => { let id = start(&cmd, &cwd, tty || terminal == Some(true), &source, t.level)?; Ok(obj! { "job" => id.as_str(), "close" => tty || terminal == Some(true) }) }
        What::Flow { flow, input } => { spawn(move || flows::play(&flow, &input)); Ok(obj! { "close" => true }) }
        What::Kill { pid, start, sig } => { if started(pid).as_deref() != Some(&start) { return Err("That process has already ended".into()) } if !signal(pid, sig) { return Err("The system did not allow it".into()) } Ok(obj! { "say" => if sig == 9 { "Process ended at once" } else { "Asked it to close" }, "again" => true }) }
        What::Trash(p) => { run(&["gio", "trash", "--", &p], None, 20000)?; Ok(obj! { "say" => "Moved to the trash", "again" => true }) }
        What::Plugin(h) => { plugins::enable(&h)?; Ok(obj! { "say" => "Plugin turned on", "plugins" => true }) }
        What::Forget(w) => { match w.as_str() { "chats" => crate::ai::forget(), "commands" => { let _ = std::fs::remove_file(log()); JOBS.lock().unwrap().retain(|j| j.state == "running") } w => conf::forget(w) } Ok(obj! { "say" => "Cleared", "again" => true }) }
    }
}
/// Which start of this process number it is, so that a number used again is never mistaken for it
pub fn started(pid: i32) -> Option<String> { let t = read(format!("/proc/{pid}/stat")); t.rsplit_once(')').and_then(|x| x.1.split_whitespace().nth(19).map(String::from)) }
pub fn trusted(hash: &str) -> bool { conf::at("trusted").b(hash) }

struct Job { id: String, cmd: String, cwd: String, source: String, level: u8, terminal: bool, taken: bool, out: String, state: &'static str, code: Option<i32>, begin: f64, end: f64, pid: i32, cut: bool, n: usize }
static JOBS: Mutex<Vec<Job>> = Mutex::new(Vec::new());
const KEEP: usize = 200_000;
fn log() -> std::path::PathBuf { state_dir().join("commands.jsonl") }
impl Job { fn json(&self, out: bool) -> J { let mut j = obj! { "id" => self.id.as_str(), "command" => self.cmd.as_str(), "cwd" => short(std::path::Path::new(&self.cwd)), "source" => self.source.as_str(), "level" => self.level as i32, "terminal" => self.terminal, "state" => self.state, "code" => self.code.map(f64::from), "begin" => self.begin, "end" => self.end, "cut" => self.cut }; if out { j.set("out", J::from(self.out.as_str())); j.set("n", J::from(self.n)) } j } }
fn tell(id: &str) { let j = JOBS.lock().unwrap().iter().find(|j| j.id == id).map(|j| j.json(false)); if let Some(j) = j { hub::tell(obj! { "ev" => "job", "job" => j }); } }
fn finish(id: &str, code: Option<i32>) {
    let line = { let mut g = JOBS.lock().unwrap(); let Some(j) = g.iter_mut().find(|j| j.id == id) else { return }; if j.end > 0.0 { return } j.end = now(); j.code = code; if j.state != "stopped" { j.state = if code == Some(0) { "done" } else { "failed" } }
        obj! { "command" => redact::all(&j.cmd), "cwd" => j.cwd.as_str(), "source" => j.source.as_str(), "code" => code.map(f64::from), "state" => j.state, "begin" => j.begin.floor(), "end" => j.end.floor() }.text() };
    if conf::on("search.history") { let mut all: Vec<String> = read(log()).lines().map(String::from).collect(); all.push(line); let from = all.len().saturating_sub(500); let _ = save(&log(), &(all[from..].join("\n") + "\n")); }
    tell(id)
}
/// Earlier commands, newest first
pub fn history() -> Vec<J> { read(log()).lines().rev().filter_map(J::parse).collect() }
fn clean_env(c: &mut Command) { for (k, _) in std::env::vars() { if k.starts_with("NEXUS_") || ["CREDENTIALS_DIRECTORY", "NOTIFY_SOCKET", "INVOCATION_ID", "JOURNAL_STREAM"].contains(&k.as_str()) { c.env_remove(k); } } }
fn start(cmd: &str, cwd: &str, terminal: bool, source: &str, level: u8) -> Result<String, String> {
    let id = random()[..12].to_string();
    { let mut g = JOBS.lock().unwrap(); if g.iter().filter(|j| j.state == "running").count() >= 12 { return Err("Twelve commands are already running".into()) } if g.len() > 30 { if let Some(i) = g.iter().position(|j| j.state != "running") { g.remove(i); } }
      g.push(Job { id: id.clone(), cmd: cmd.into(), cwd: cwd.into(), source: source.into(), level, terminal, taken: false, out: String::new(), state: "running", code: None, begin: now(), end: 0.0, pid: 0, cut: false, n: 0 }); }
    let fail = |e: String| -> Result<String, String> { JOBS.lock().unwrap().retain(|j| j.id != id); Err(e) };
    if terminal {
        let me = std::env::current_exe().map(|p| p.display().to_string()).unwrap_or_else(|_| "aether-nexus".into()); let term = conf::text("dev.terminal"); let term = if have(&term) { term } else if have("kitty") { "kitty".into() } else { "alacritty".into() };
        let mut a: Vec<&str> = vec![&term]; if term == "foot" || term == "kitty" { } else if term == "gnome-terminal" || term == "kgx" { a.push("--") } else { a.push("-e") } a.extend([me.as_str(), "in-terminal", id.as_str()]);
        if let Err(e) = launch_in(&a, Some(std::path::Path::new(cwd))) { return fail(e) }
        let i = id.clone(); spawn(move || { nap(15000); if JOBS.lock().unwrap().iter().any(|j| j.id == i && !j.taken) { finish(&i, None); } }); tell(&id); return Ok(id)
    }
    let (mut r, w) = match std::io::pipe() { Ok(p) => p, Err(e) => return fail(e.to_string()) }; let w2 = match w.try_clone() { Ok(w) => w, Err(e) => return fail(e.to_string()) };
    let mut c = Command::new("bash"); c.args(["--noprofile", "--norc", "-c", cmd]).current_dir(cwd).stdin(Stdio::null()).stdout(w).stderr(w2).process_group(0).env("TERM", "dumb").env("PAGER", "cat").env("GIT_PAGER", "cat").env("SYSTEMD_PAGER", ""); clean_env(&mut c);
    let mut k = match c.spawn() { Ok(k) => k, Err(e) => return fail(format!("bash: {e}")) }; drop(c); // drops our ends of the pipe
    if let Some(j) = JOBS.lock().unwrap().iter_mut().find(|j| j.id == id) { j.pid = k.id() as i32 } tell(&id);
    let i = id.clone(); spawn(move || { let (mut b, mut rest) = ([0u8; 16384], vec![]);
        while let Ok(n) = r.read(&mut b) { if n == 0 { break } rest.extend(&b[..n]);
            let good = match std::str::from_utf8(&rest) { Ok(_) => rest.len(), Err(e) if e.error_len().is_none() => e.valid_up_to(), Err(_) => rest.len() }; let t = plain(&String::from_utf8_lossy(&rest[..good])); rest.drain(..good); if t.is_empty() { continue }
            let send = { let mut g = JOBS.lock().unwrap(); match g.iter_mut().find(|j| j.id == i) { Some(j) if j.out.len() < KEEP => { j.out += &t; j.n += 1; Some(j.n) } Some(j) => { j.cut = true; None } None => None } }; if let Some(n) = send { hub::tell(obj! { "ev" => "out", "id" => i.as_str(), "add" => t, "n" => n }); nap(15) } }
        let _ = done(&i, k.wait().ok()); });
    Ok(id)
}
fn done(id: &str, st: Option<std::process::ExitStatus>) -> Option<()> { use std::os::unix::process::ExitStatusExt; let st = st?; finish(id, st.code().or(st.signal().map(|s| 128 + s))); Some(()) }
/// Without colours and other orders to a terminal
pub fn plain(t: &str) -> String { let mut o = String::new(); let mut c = t.chars().peekable(); while let Some(x) = c.next() { match x { '\u{1b}' => match c.next() { Some('[') => { while c.next().is_some_and(|y| !('@'..='~').contains(&y)) {} } Some(']') => { while let Some(y) = c.next() { if y == '\u{7}' { break } if y == '\u{1b}' { c.next(); break } } } _ => {} }, '\r' => { if c.peek() != Some(&'\n') { o.push('\n') } } '\n' | '\t' => o.push(x), x if x.is_control() => {} x => o.push(x) } } o }
pub fn stop(id: &str) -> Result<(), String> { let pid = { let mut g = JOBS.lock().unwrap(); let j = g.iter_mut().find(|j| j.id == id && j.state == "running").ok_or("It is not running")?; if j.pid == 0 { return Err("Stop it in its terminal".into()) } j.state = "stopped"; j.pid }; signal(-pid, 15); let i = id.to_string(); spawn(move || { nap(2500); if JOBS.lock().unwrap().iter().any(|j| j.id == i && j.end == 0.0) { signal(-pid, 9); } }); Ok(()) }
pub fn jobs() -> J { J::Arr(JOBS.lock().unwrap().iter().rev().map(|j| j.json(false)).collect()) }
pub fn job(id: &str) -> Option<J> { JOBS.lock().unwrap().iter().find(|j| j.id == id).map(|j| j.json(true)) }
pub fn wait(id: &str) -> Option<i32> { loop { match JOBS.lock().unwrap().iter().find(|j| j.id == id) { Some(j) if j.end > 0.0 || j.terminal => return if j.terminal { Some(0) } else { j.code }, None => return None, _ => {} } nap(40) } }
/// For a step of a workflow, which was approved as a whole
pub fn step(cmd: &str, cwd: &str) -> Result<String, String> { let r = safety::check_in(cmd, cwd); if r.level >= safety::NEVER { return Err("One step is refused".into()) } start(cmd, cwd, r.tty || r.root, "workflow", r.level) }
/// The terminal window fetches its command, once
pub fn take(id: &str) -> Result<J, String> { let mut g = JOBS.lock().unwrap(); let j = g.iter_mut().find(|j| j.id == id && j.terminal && !j.taken && j.end == 0.0).ok_or("This command was already run or has expired")?; j.taken = true; Ok(obj! { "command" => j.cmd.as_str(), "cwd" => j.cwd.as_str() }) }
pub fn taken_done(id: &str, code: i32) { finish(id, Some(code)) }
/// What `aether-nexus in-terminal` does
pub fn in_terminal(id: &str) -> i32 {
    let j = match hub::call("job.take", obj! { "id" => id }) { Ok(j) => j, Err(e) => { eprintln!("{e}"); nap(3000); return 1 } };
    println!("\x1b[2m{} $\x1b[0m {}\n", short(std::path::Path::new(j.s("cwd"))), j.s("command")); let t = now();
    extern "C" { fn signal(s: i32, h: usize) -> usize; } unsafe { signal(2, 1); } // Ctrl+C stops the command, not this window
    let mut c = Command::new("bash"); c.args(["--noprofile", "--norc", "-c", &format!("trap - INT; {}", j.s("command"))]).current_dir(j.s("cwd")); clean_env(&mut c);
    unsafe { c.pre_exec(|| { signal(2, 0); Ok(()) }); }
    use std::os::unix::process::ExitStatusExt; let code = c.status().map(|s| s.code().or(s.signal().map(|n| 128 + n)).unwrap_or(1)).unwrap_or(127); let _ = hub::call("job.done", obj! { "id" => id, "code" => code });
    println!("\n\x1b[{}m{}\x1b[0m\x1b[2m, exit status {code}, {}. Press Enter to close.\x1b[0m", if code == 0 { "32" } else { "31" }, if code == 0 { "Finished" } else { "Failed" }, span(now() - t)); let mut s = String::new(); let _ = std::io::stdin().read_line(&mut s); 0
}
#[cfg(test)] mod t { use super::*;
    fn tok(j: &J) -> String { j.s("token").into() }
    // Nothing dangerous can start here: refused commands get no ticket, and the only ones approved are "true" and "exit 3".
    #[test] fn refused_has_no_ticket() { for c in ["rm -rf /", "rm -rf ~", ":(){ :|:& };:"] { let p = prepare(c, None, false, "you", "", None).unwrap(); assert_eq!(tok(&p), ""); assert_eq!(p.get("risk").n("level"), 3.0) } assert!(approve("", "run", false, None).is_err()); assert!(approve("made-up", "run", false, None).is_err()); }
    #[test] fn danger_needs_the_word() { let p = prepare("git push --force", None, false, "you", "", None).unwrap(); nap(400); for w in ["", "yes", "ru"] { assert!(approve(&tok(&p), w, false, None).is_err()) } drop_ticket(&tok(&p)); assert!(approve(&tok(&p), "run", false, None).is_err(), "taken back"); }
    #[test] fn once_and_not_too_early() { let p = prepare("exit 3", Some("/"), false, "you", "", None).unwrap(); assert_eq!(approve(&tok(&p), "", false, None).unwrap_err(), "early"); nap(400); let r = approve(&tok(&p), "", false, None).unwrap(); assert!(approve(&tok(&p), "", false, None).is_err(), "only once"); assert_eq!(wait(r.s("job")), Some(3)); assert_eq!(job(r.s("job")).unwrap().s("state"), "failed"); }
    #[test] fn ai_is_never_trusted() { assert!(!prepare("true", None, false, "ai", "", Some("h".into())).unwrap().b("trust")); assert!(!prepare("rm -r x", None, false, "you", "", Some("h".into())).unwrap().b("trust")); assert!(prepare("true", None, false, "you", "", Some("h".into())).unwrap().b("trust")); }
    #[test] fn flow_with_refused_step() { let j = confirm(What::Forget("x".into()), "t", vec![(3, "no".into())], false, "Yes", None); assert_eq!(tok(&j), ""); }
    #[test] fn colours_go() { assert_eq!(plain("\u{1b}[31mred\u{1b}[0m\u{1b}]0;t\u{7}!\r\nx\u{8}"), "red!\nx"); } }
