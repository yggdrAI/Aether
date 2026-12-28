//! Plugins: a folder with plugin.json and a program that reads one JSON question and prints one JSON answer.
//! Each runs in its own sandbox (bubblewrap): no network, no files, no environment, unless its manifest asks
//! and you agreed. Your agreement counts for exactly the files you saw; when they change it is asked again.
use crate::{conf, exec::{self, What}, json::J, obj, secrets, util::*};
use std::{fs, path::{Path, PathBuf}};
#[derive(Clone)] pub struct Plugin { pub id: String, pub dir: PathBuf, pub m: J, pub hash: String, pub on: bool, pub bad: String }
pub fn dirs() -> [PathBuf; 2] { [conf_dir().join("plugins"), xdg_data().join("aether-nexus/plugins")] }
fn hash(d: &Path) -> String { fn add(d: &Path, pre: &str, o: &mut Vec<String>) { for e in fs::read_dir(d).into_iter().flatten().flatten() { let n = format!("{pre}/{}", e.file_name().to_string_lossy()); let p = e.path(); if e.file_type().is_ok_and(|t| t.is_symlink()) { o.push(format!("{n} -> {}", fs::read_link(&p).unwrap_or_default().display())) } else if p.is_dir() { if !n.ends_with("__pycache__") { add(&p, &n, o) } } else { o.push(format!("{n} {}", sha256(&fs::read(&p).unwrap_or_default()))) } } } let mut o = vec![]; add(d, "", &mut o); o.sort(); sha256(o.join("\n").as_bytes()) }
/// What is wrong with a manifest, if anything
fn check(id: &str, m: &J) -> Result<(), String> {
    let ok = |s: &str| !s.is_empty() && s.len() < 40 && s.chars().all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '-');
    if !ok(id) { return Err("the folder's name may only have a-z, 0-9 and -".into()) } for k in ["name", "description"] { if m.s(k).is_empty() { return Err(format!("\"{k}\" is missing")) } }
    if m.at("exec.run").arr().iter().any(|a| a.str().is_none()) || m.at("exec.run").arr().is_empty() { return Err("\"exec.run\" is missing".into()) }
    if m.get("commands").arr().is_empty() { return Err("it has no commands".into()) } for c in m.get("commands").arr() { if !ok(c.s("name")) || c.s("title").is_empty() { return Err("a command needs a name and a title".into()) } if !["list", "text", "markdown"].contains(&c.at("output.type").str().unwrap_or("")) { return Err(format!("{}: output.type must be list, text or markdown", c.s("name"))) } if c.at("input.type").str() != Some("object") { return Err(format!("{}: input must be a schema of type object", c.s("name"))) } }
    for f in m.at("permissions.files").arr() { let p = full(f.s("path")); let s = p.display().to_string(); let h = home(); if !p.starts_with(&h) || p == h || s.contains("/..") || [".ssh", ".gnupg", ".config", ".local", ".cache", ".mozilla", ".pki", ".aws", ".kube"].iter().any(|x| p.starts_with(h.join(x))) { return Err(format!("it asks for {}, which no plugin may have", f.s("path"))) } }
    for s in m.at("permissions.secrets").arr() { if !s.str().is_some_and(ok) { return Err("a secret's name may only have a-z, 0-9 and -".into()) } }
    for n in m.at("exec.needs").arr() { if !n.str().is_some_and(have) { return Err(format!("needs {}, which is not installed", n.str().unwrap_or("?"))) } } Ok(())
}
pub fn list() -> Vec<Plugin> {
    let mut v: Vec<Plugin> = vec![]; for d in dirs() { for e in fs::read_dir(d).into_iter().flatten().flatten() { let dir = e.path(); let id = e.file_name().to_string_lossy().into_owned(); if !dir.join("plugin.json").exists() || v.iter().any(|p| p.id == id) { continue }
        let m = J::parse(&read(dir.join("plugin.json"))); let bad = match &m { None => "plugin.json is not valid JSON".into(), Some(m) => check(&id, m).err().unwrap_or_default() }; let h = hash(&dir); let on = bad.is_empty() && conf::at("plugins").s(&id) == h; v.push(Plugin { id, dir, m: m.unwrap_or(J::Null), hash: h, on, bad }) } }
    v.sort_by(|a, b| a.id.cmp(&b.id)); v
}
pub fn find(id: &str) -> Result<Plugin, String> { list().into_iter().find(|p| p.id == id).ok_or_else(|| format!("There is no plugin called {id}")) }
/// Its permissions in words
pub fn rights(m: &J) -> Vec<(u8, String)> { let mut v = vec![]; if m.at("permissions.network").bool() == Some(true) { v.push((1, "Use the internet".to_string())) } for f in m.at("permissions.files").arr() { v.push((1, format!("{} {}", if f.b("write") { "Read and change" } else { "Read" }, f.s("path")))) } for s in m.at("permissions.secrets").arr() { v.push((1, format!("Receive the key you save as \"{}\"", s.str().unwrap_or("")))) } if v.is_empty() { v.push((0, "Nothing: no internet, no files, no keys".into())) } v }
pub fn json() -> J { J::Arr(list().iter().map(|p| obj! { "id" => p.id.as_str(), "name" => if p.m.s("name").is_empty() { &p.id } else { p.m.s("name") }, "about" => p.m.s("description"), "icon" => if p.m.s("icon").is_empty() { "extension" } else { p.m.s("icon") }, "version" => p.m.s("version"), "on" => p.on, "bad" => p.bad.as_str(), "changed" => !p.on && !conf::at("plugins").s(&p.id).is_empty(), "rights" => rights(&p.m).into_iter().map(|r| J::from(r.1)).collect::<Vec<_>>(), "commands" => p.m.get("commands").arr().iter().map(|c| obj! { "name" => c.s("name"), "title" => c.s("title") }).collect::<Vec<_>>(), "secrets" => p.m.at("permissions.secrets").arr().iter().filter_map(J::str).map(|s| obj! { "name" => s, "have" => secrets::has(&format!("plugin-{}-{s}", p.id)) }).collect::<Vec<_>>(), "dir" => short(&p.dir) }).collect()) }
pub fn ask_enable(id: &str) -> Result<J, String> { let p = find(id)?; if !p.bad.is_empty() { return Err(format!("{id}: {}", p.bad)) } let mut l = vec![(0, p.m.s("description").to_string()), (0, "It will be able to:".into())]; l.extend(rights(&p.m)); Ok(obj! { "confirm" => exec::confirm(What::Plugin(format!("{id}:{}", p.hash)), &format!("Turn on \"{}\"?", p.m.s("name")), l, false, "Turn on", None) }) }
pub fn enable(what: &str) -> Result<(), String> { let (id, h) = what.split_once(':').unwrap_or((what, "")); let p = find(id)?; if p.hash != h || !p.bad.is_empty() { return Err("The plugin changed in the meantime. Look at it again.".into()) } for f in p.m.at("permissions.files").arr().iter().filter(|f| f.b("write")) { let _ = fs::create_dir_all(full(f.s("path"))); } conf::put_in("plugins", id, Some(J::from(h))) }
pub fn disable(id: &str) -> Result<(), String> { conf::put_in("plugins", id, None) }

/// What was typed, as the input the plugin declares: the last text field takes all the remaining words
fn input(schema: &J, args: &str) -> Result<J, String> {
    let need: Vec<&str> = schema.get("required").arr().iter().filter_map(J::str).collect(); let props = schema.get("properties").fields(); let mut words = args.trim(); let mut o = obj! {};
    for (i, (k, p)) in props.iter().enumerate() { let last = i + 1 == props.len(); let (w, rest) = if last { (words, "") } else { words.split_once(' ').unwrap_or((words, "")) }; words = rest.trim(); let w = w.trim();
        if w.is_empty() { if need.contains(&k.as_str()) { return Err(format!("It needs: {}", if p.s("description").is_empty() { k } else { p.s("description") })) } continue }
        let v = match p.s("type") { "number" | "integer" => J::Num(w.parse::<f64>().ok().filter(|n| p.s("type") == "number" || n.fract() == 0.0).ok_or(format!("{k} must be a number"))?), "boolean" => J::Bool(["yes", "true", "on", "1"].contains(&w)), _ => J::from(w) };
        let e = p.get("enum").arr(); if !e.is_empty() && !e.contains(&v) { return Err(format!("{k} must be one of: {}", e.iter().filter_map(J::str).collect::<Vec<_>>().join(", "))) } o.set(k, v) } Ok(o)
}
pub fn call(id: &str, cmd: &str, args: &str) -> Result<J, String> {
    let p = find(id)?; if !p.on { return Err(format!("{id} is not turned on")) } let c = p.m.get("commands").arr().iter().find(|c| c.s("name") == cmd).cloned().ok_or("The plugin has no such command")?; let inp = input(c.get("input"), args)?;
    let mut keys = obj! {}; for s in p.m.at("permissions.secrets").arr().iter().filter_map(J::str) { if let Some(v) = secrets::get(&format!("plugin-{id}-{s}")) { keys.set(s, J::from(v)) } }
    let out = sandbox(&p, &obj! { "command" => cmd, "input" => inp, "secrets" => keys }.text())?; let j = J::parse(out.trim()).ok_or(format!("{id} gave an answer that is not JSON"))?;
    if let Some(e) = j.get("error").str() { return Err(cut(e, 300)) } let want = c.at("output.type").str().unwrap_or(""); if j.s("type") != want { return Err(format!("{id} answered with \"{}\" instead of \"{want}\"", cut(j.s("type"), 20))) }
    if want != "list" { return Ok(obj! { "type" => want, "text" => cut(j.s("text"), 60000) }) }
    // Only known fields, as text of limited length
    let f = |i: &J, k: &str, n: usize| cut(i.s(k), n); Ok(obj! { "type" => "list", "items" => j.get("items").arr().iter().take(100).filter(|i| !i.s("title").is_empty()).map(|i| obj! { "title" => f(i, "title", 200), "sub" => f(i, "subtitle", 300), "icon" => { let n = f(i, "icon", 40); if n.chars().all(|c| c.is_ascii_alphanumeric() || c == '_') { n } else { String::new() } }, "open" => f(i, "open", 2000), "copy" => f(i, "copy", 20000), "run" => f(i, "run", 4000) }).collect::<Vec<_>>() })
}
fn sandbox(p: &Plugin, input: &str) -> Result<String, String> {
    let dir = fs::canonicalize(&p.dir).map_err(|e| e.to_string())?.display().to_string(); let m = &p.m;
    let mut a: Vec<String> = ["prlimit", "--as=2000000000", "--cpu=20", "--nofile=256", "--fsize=50000000", "bwrap", "--unshare-all", "--die-with-parent", "--new-session", "--clearenv", "--cap-drop", "ALL", "--ro-bind", "/usr", "/usr", "--symlink", "usr/lib", "/lib", "--symlink", "usr/lib64", "/lib64", "--symlink", "usr/bin", "/bin", "--symlink", "usr/bin", "/sbin", "--proc", "/proc", "--dev", "/dev", "--tmpfs", "/tmp", "--setenv", "PATH", "/usr/bin", "--setenv", "LANG", "C.UTF-8", "--setenv", "HOME", "/tmp", "--setenv", "PYTHONDONTWRITEBYTECODE", "1", "--ro-bind-try", "/etc/localtime", "/etc/localtime"].map(String::from).to_vec();
    let mut add = |x: &[&str]| a.extend(x.iter().map(|s| s.to_string()));
    if m.at("permissions.network").bool() == Some(true) { add(&["--share-net"]); for f in ["/etc/resolv.conf", "/etc/nsswitch.conf", "/etc/hosts", "/etc/ssl", "/etc/ca-certificates", "/run/systemd/resolve"] { add(&["--ro-bind-try", f, f]) } }
    for f in m.at("permissions.files").arr() { let s = full(f.s("path")); let Ok(real) = fs::canonicalize(&s) else { continue }; if !real.starts_with(home()) || real == home() || real.starts_with(home().join(".ssh")) || real.starts_with(home().join(".gnupg")) || real.starts_with(home().join(".config")) || real.starts_with(home().join(".local")) { return Err(format!("{} leads somewhere no plugin may go", f.s("path"))) } add(&[if f.b("write") { "--bind" } else { "--ro-bind" }, &real.display().to_string(), &s.display().to_string()]) }
    add(&["--ro-bind", &dir, "/plugin", "--chdir", "/plugin", "--"]); for x in m.at("exec.run").arr() { add(&[x.str().unwrap_or("")]) }
    let a: Vec<&str> = a.iter().map(String::as_str).collect(); let ms = (m.at("exec.timeout").num().unwrap_or(10.0).clamp(1.0, 60.0) * 1000.0) as u64;
    run_raw(&a, Some(input.as_bytes()), ms, 1 << 20).map(|b| String::from_utf8_lossy(&b).into_owned()).map_err(|e| format!("{}: {}", p.id, cut(e.replace("prlimit", "it").lines().last().unwrap_or("failed"), 300)))
}
#[cfg(test)] mod t { use super::*; fn m(t: &str) -> J { J::parse(t).unwrap() }
    #[test] fn forbidden_places() { for p in ["~", "~/.ssh", "~/.config/x", "/etc", "~/a/../.ssh", "~/.local/share"] { let j = m(&format!(r#"{{"name":"a","description":"b","permissions":{{"files":[{{"path":"{p}"}}]}},"exec":{{"run":["true"]}},"commands":[{{"name":"c","title":"d","input":{{"type":"object"}},"output":{{"type":"list"}}}}]}}"#)); assert!(check("x", &j).unwrap_err().contains("no plugin may have"), "{p}") } }
    #[test] fn inputs() { let s = m(r#"{"type":"object","properties":{"n":{"type":"integer"},"text":{"type":"string"}},"required":["n"]}"#); assert_eq!(input(&s, "3 a b c").unwrap().text(), r#"{"n":3,"text":"a b c"}"#); assert!(input(&s, "x y").is_err()); assert!(input(&s, "").is_err()); assert_eq!(input(&s, "4").unwrap().text(), r#"{"n":4}"#); } }
