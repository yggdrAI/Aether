//! Workflows, your own commands and your scripts.
use crate::{builtin, conf, exec::{self, What}, hub, hypr, json::J, obj, safety, util::*};
use std::{os::unix::fs::PermissionsExt, path::PathBuf};
fn step(d: &str, w: &str, with: &str) -> J { obj! { "do" => d, "what" => w, "with" => with } }
fn examples() -> Vec<J> { vec![
    obj! { "id" => "dev", "name" => "Development environment", "icon" => "code", "phrases" => vec![J::from("open my development environment"), J::from("start coding")], "steps" => vec![step("open", "{dev.project}", "{dev.editor}"), step("terminal", "{dev.project}", ""), step("open", "{dev.project}", "dolphin")] },
    obj! { "id" => "gaming", "name" => "Gaming setup", "icon" => "sports_esports", "phrases" => vec![J::from("switch to my gaming setup"), J::from("game mode")], "steps" => vec![step("profile", "{gaming.profile}", ""), step("workspace", "{gaming.workspace}", "")] },
    obj! { "id" => "quiet", "name" => "Quiet evening", "icon" => "bedtime", "phrases" => vec![J::from("wind down")], "steps" => vec![step("profile", "silent", ""), step("command", "brightness 30", ""), step("command", "volume 25", "")] },
] }
pub const KINDS: &[&str] = &["open", "app", "terminal", "workspace", "profile", "command", "shell", "url", "wait", "notify"];
fn file(n: &str) -> PathBuf { conf_dir().join(n) }
fn load(n: &str) -> Vec<J> { J::parse(&read(file(n))).map(|j| j.arr().to_vec()).unwrap_or_default() }
pub fn seed() { if !file("workflows.json").exists() { let _ = save(&file("workflows.json"), &conf::pretty(&J::Arr(examples()), 0)); } let d = conf_dir().join("scripts"); private_dir(&d); }
pub fn list() -> Vec<J> { load("workflows.json").into_iter().filter(|f| !f.s("id").is_empty() && !f.s("name").is_empty()).collect() }
pub fn own() -> Vec<J> { load("commands.json").into_iter().filter(|f| !f.s("name").is_empty() && !f.s("command").is_empty()).collect() }
fn change(n: &str, key: &str, id: &str, new: Option<J>) -> Result<(), String> { let t = read(file(n)); if !t.trim().is_empty() && J::parse(&t).is_none() { return Err(format!("{n} is not valid JSON. Correct it first, so nothing in it is lost.")) } let mut l = load(n); let at = l.iter().position(|f| f.s(key) == id); match (at, new) { (Some(i), Some(f)) => l[i] = f, (Some(i), None) => { l.remove(i); } (None, Some(f)) => l.push(f), _ => {} } save(&file(n), &conf::pretty(&J::Arr(l), 0)) }
pub fn save_flow(f: &J) -> Result<J, String> {
    let name = f.s("name").trim(); if name.is_empty() { return Err("The workflow needs a name".into()) } let steps: Vec<J> = f.get("steps").arr().iter().filter(|s| !s.s("what").trim().is_empty()).cloned().collect(); if steps.is_empty() { return Err("The workflow needs at least one step".into()) }
    for s in &steps { if !KINDS.contains(&s.s("do")) { return Err(format!("There is no step called {}", s.s("do"))) } if s.s("do") == "wait" && !s.s("what").parse::<f64>().is_ok_and(|n| (0.0..=600.0).contains(&n)) { return Err("Wait needs a number of seconds, up to 600".into()) } }
    let id = if f.s("id").is_empty() { let base: String = name.to_lowercase().chars().map(|c| if c.is_alphanumeric() { c } else { '-' }).collect(); let mut id = base.clone(); let mut n = 2; while list().iter().any(|x| x.s("id") == id) { id = format!("{base}-{n}"); n += 1 } id } else { f.s("id").to_string() };
    change("workflows.json", "id", &id, Some(obj! { "id" => id.as_str(), "name" => name, "icon" => if f.s("icon").is_empty() { "bolt" } else { f.s("icon") }, "phrases" => f.get("phrases").arr().to_vec(), "steps" => steps }))?; Ok(J::from(id))
}
pub fn del_flow(id: &str) -> Result<(), String> { change("workflows.json", "id", id, None) }
pub fn save_own(c: &J, old: &str) -> Result<(), String> { let n = c.s("name").trim().to_lowercase(); if n.is_empty() || n.contains(char::is_whitespace) { return Err("The name must be one word".into()) } if builtin::LIST.iter().any(|b| b.0 == n) { return Err(format!("{n} is a built-in command")) } if c.s("command").trim().is_empty() { return Err("The command is empty".into()) } if n != old && own().iter().any(|x| x.s("name") == n) { return Err(format!("There already is a command called {n}")) }
    change("commands.json", "name", if old.is_empty() { &n } else { old }, Some(obj! { "name" => n.as_str(), "command" => c.s("command").trim(), "about" => c.s("about"), "terminal" => c.b("terminal") })) }
pub fn del_own(n: &str) -> Result<(), String> { change("commands.json", "name", n, None) }
/// Programs in ~/.config/aether-nexus/scripts: (file, title). A line "# aether-nexus: Title" gives the title.
pub fn scripts() -> Vec<(PathBuf, String)> { let mut v: Vec<_> = std::fs::read_dir(conf_dir().join("scripts")).into_iter().flatten().flatten().filter(|e| e.metadata().is_ok_and(|m| m.is_file() && m.permissions().mode() & 0o100 != 0)).map(|e| { let p = e.path(); let t = read(&p).lines().take(10).find_map(|l| l.split_once("aether-nexus:").map(|x| x.1.trim().to_string())).unwrap_or_else(|| p.file_stem().unwrap_or_default().to_string_lossy().into_owned()); (p, t) }).collect(); v.sort(); v }

/// {dev.project} from the settings, {input} from what was typed behind the name
fn fill(t: &str, input: &str, shell: bool) -> String { let mut o = String::new(); let mut rest = t; while let Some(i) = rest.find('{') { o.push_str(&rest[..i]); let r = &rest[i..]; let Some(z) = r.find('}') else { o.push_str(r); return o }; let k = &r[1..z]; if k == "input" { o.push_str(&if shell { quote(input) } else { input.into() }) } else if let Some(v) = conf::at(k).str().filter(|_| k.contains('.')) { o.push_str(&if shell { quote(&full(v).display().to_string()) } else { v.into() }) } else { o.push_str(&r[..=z]) } rest = &r[z + 1..] } o + rest }
fn ready(f: &J, input: &str) -> J { let mut f = f.clone(); let steps = f.get("steps").arr().iter().map(|s| { let sh = s.s("do") == "shell"; step(s.s("do"), &fill(s.s("what"), input, sh), &fill(s.s("with"), input, false)) }).collect::<Vec<_>>(); f.set("steps", J::Arr(steps)); f }
fn tell(s: &J) -> String { let w = s.s("what"); match s.s("do") { "open" => if s.s("with").is_empty() { format!("Open {w}") } else { format!("Open {w} with {}", s.s("with")) }, "app" => format!("Start {w}"), "terminal" => format!("Open a terminal in {w}"), "workspace" => format!("Go to workspace {}", w.trim_start_matches("name:")), "profile" => format!("Power profile: {w}"), "command" => format!("Nexus command: {w}"), "shell" => format!("Run: {w}"), "url" => format!("Open {w}"), "wait" => format!("Wait {w} s"), _ => format!("Notify: {w}") } }
pub fn describe(id: &str) -> Vec<String> { list().iter().find(|f| f.s("id") == id).map(|f| ready(f, "…").get("steps").arr().iter().map(tell).collect()).unwrap_or_default() }
/// Starts it at once when it only opens things. With shell commands in it, it is shown first.
pub fn start(id: &str, input: &str) -> Result<J, String> {
    let f = list().into_iter().find(|f| f.s("id") == id).ok_or("This workflow no longer exists")?; let f = ready(&f, input); let steps = f.get("steps").arr();
    let shell: Vec<&J> = steps.iter().filter(|s| s.s("do") == "shell").collect(); let hash = sha256(f.get("steps").text().as_bytes());
    if !shell.is_empty() && !(exec::trusted(&hash) && shell.iter().all(|s| safety::check(s.s("what")).level < safety::DANGER)) {
        let mut l: Vec<(u8, String)> = vec![]; for s in steps { if s.s("do") == "shell" { let r = safety::check(s.s("what")); l.push((r.level, tell(s))); for w in r.why { l.push((w.0, format!("   {}", w.1))) } } else { l.push((0, tell(s))) } }
        return Ok(obj! { "confirm" => exec::confirm(What::Flow { flow: f.clone(), input: input.into() }, &format!("Run \"{}\"?", f.s("name")), l, false, "Run all", Some(hash)) })
    }
    let g = f.clone(); let i = input.to_string(); spawn(move || play(&g, &i)); Ok(obj! { "close" => true })
}
pub fn play(f: &J, _input: &str) { for (n, s) in f.get("steps").arr().iter().enumerate() { if let Err(e) = act(s) { let t = format!("{} stopped at step {}: {e}", f.s("name"), n + 1); hub::say(&t, true); notify(f.s("name"), &t, true); return } } }
pub fn notify(title: &str, text: &str, urgent: bool) { if env("NEXUS_DRY").is_some() { let _ = launch(&["notify", title, text]); return } let _ = run(&["notify-send", "-a", "Aether Nexus", "-i", "aether-nexus", "-u", if urgent { "critical" } else { "normal" }, "--", title, text], None, 4000); }
fn act(s: &J) -> Result<(), String> {
    let w = s.s("what"); let p = full(w); match s.s("do") {
        "open" => { if !p.exists() { return Err(format!("{w} does not exist")) } let p = p.display().to_string(); let with = s.s("with"); if with.is_empty() { launch(&["xdg-open", &p]) } else { let a: Vec<&str> = with.split_whitespace().chain([p.as_str()]).collect(); if !have(a[0]) { return Err(format!("{} is not installed", a[0])) } launch(&a) } }
        "app" => crate::act::app(w, ""), "terminal" => { if !p.is_dir() { return Err(format!("{w} is not a folder")) } let t = conf::text("dev.terminal"); launch_in(&[if have(&t) { &t } else { "kitty" }], Some(&p)) }
        "workspace" => hypr::workspace(w), "profile" => builtin::profile(w), "command" => { let (n, a) = w.split_once(' ').unwrap_or((w, "")); builtin::perform(n, a.trim()).map(|_| ()) }
        "shell" => { let id = exec::step(w, &home().display().to_string())?; match exec::wait(&id) { Some(0) => Ok(()), c => Err(format!("the command failed (exit status {})", c.map_or("none".into(), |c| c.to_string()))) } }
        "url" => url(w), "wait" => { nap((w.parse::<f64>().unwrap_or(0.0).clamp(0.0, 600.0) * 1000.0) as u64); Ok(()) } "notify" => { notify("Aether Nexus", w, false); Ok(()) } k => Err(format!("unknown step {k}")) }
}
pub fn url(u: &str) -> Result<(), String> { if u.starts_with("https://") || u.starts_with("http://") { launch(&["xdg-open", u]) } else { Err("Only web addresses can be opened this way".into()) } }
/// Your own command or script, always as a preview unless you trust it
pub fn own_start(name: &str, input: &str) -> Result<J, String> { let c = own().into_iter().find(|c| c.s("name") == name).ok_or("This command no longer exists")?; let t = c.s("command"); let cmd = if t.contains("{input}") || input.is_empty() { fill(t, input, true) } else { format!("{t} {}", input.split_whitespace().map(quote).collect::<Vec<_>>().join(" ")) }; go(&cmd, c.b("terminal"), "your command", &sha256(cmd.as_bytes())) }
pub fn script(path: &str, input: &str) -> Result<J, String> { let p = scripts().into_iter().map(|s| s.0).find(|p| p.display().to_string() == path).ok_or("This script no longer exists")?; let cmd = format!("{} {}", quote(path), input.split_whitespace().map(quote).collect::<Vec<_>>().join(" ")); go(cmd.trim(), false, "your script", &sha256(&[std::fs::read(p).unwrap_or_default(), cmd.clone().into_bytes()].concat())) }
fn go(cmd: &str, term: bool, src: &str, hash: &str) -> Result<J, String> { let r = safety::check(cmd); if exec::trusted(hash) && r.level < safety::DANGER { let p = exec::prepare(cmd, None, term, src, "", None)?; nap(400); return exec::approve(p.s("token"), "", false, None) } Ok(obj! { "confirm" => exec::prepare(cmd, None, term, src, "", Some(hash.into()))? }) }
#[cfg(test)] mod t { #[test] fn input_is_quoted() { assert_eq!(super::fill("echo {input}", "a; rm x", true), "echo 'a; rm x'"); assert_eq!(super::fill("{nope} {", "", true), "{nope} {"); assert_eq!(super::fill("{dev.editor}", "", false), "code"); } }
