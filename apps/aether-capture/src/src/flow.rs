//! What happens by itself after a aether-capture. Nothing is set up to begin with, and a command runs only after you allowed exactly this command.
use crate::{db, media, now, shot, Core};
use serde_json::{json, Value};
use std::path::PathBuf;
use std::process::{Command, Stdio};
use std::sync::Arc;
pub const ACTIONS: [&str; 11] = ["copy", "editor", "ocr", "watermark", "collection", "tag", "folder", "open", "favorite", "pin", "command"];
pub fn list(core: &Core) -> Vec<Value> { core.db().query_row("SELECT value FROM settings WHERE key='flows'", [], |r| r.get::<_, String>(0)).ok().and_then(|t| serde_json::from_str(&t).ok()).unwrap_or_default() }
pub fn store(core: &Core, l: &Value) -> Result<(), String> {
    let old = list(core); let a = l.as_array().filter(|a| a.len() <= 50).ok_or("not a list")?; for f in a { if !["shot", "record", "gif", "replay"].contains(&f["on"].as_str().unwrap_or("")) { return Err("no such trigger".into()) }
        for x in f["do"].as_array().ok_or("no actions")? { let k = x["do"].as_str().unwrap_or(""); if !ACTIONS.contains(&k) { return Err("no such action".into()) } if k == "command" && f["enabled"] == true { let same = old.iter().any(|o| o["enabled"] == true && o["do"].as_array().into_iter().flatten().any(|y| y["do"] == "command" && y["arg"] == x["arg"])); if !same && l_allowed(x) != Some(true) { return Err("A command has to be allowed first".into()) } } } }
    core.db().execute("INSERT OR REPLACE INTO settings VALUES('flows',?)", [l.to_string()]).map_err(|e| e.to_string())?; Ok(())
}
/// The window sets `allowed` to the text of the command after the warning was confirmed; changing the command takes that back
fn l_allowed(x: &Value) -> Option<bool> { Some(x["allowed"].as_str()? == x["arg"].as_str()? && !x["arg"].as_str()?.trim().is_empty()) }
pub fn matches(f: &Value, what: &str, r: &Value) -> bool {
    let c = &f["if"]; let has = |k: &str, v: &str| c[k].as_str().is_none_or(|w| w.is_empty() || v.to_lowercase().contains(&w.to_lowercase()));
    f["enabled"] == true && f["on"] == what && has("app", r["app"].as_str().unwrap_or("")) && has("category", r["category"].as_str().unwrap_or("")) && has("text", r["ocr"].as_str().unwrap_or("")) && c["width"].as_f64().is_none_or(|w| r["w"].as_f64().unwrap_or(0.0) >= w) && c["seconds"].as_f64().is_none_or(|w| r["duration"].as_f64().unwrap_or(0.0) >= w)
}
pub fn fire(core: &Arc<Core>, what: &str, id: i64) { for f in list(core) { let Some(r) = db::one(&core.db(), id) else { return }; if matches(&f, what, &r) { run(core, &f, id); } } let _ = core.tidy(); }
pub fn run(core: &Arc<Core>, f: &Value, mut id: i64) -> Value {
    let mut told = vec![]; let mut ok = true; for a in f["do"].as_array().into_iter().flatten() { let k = a["do"].as_str().unwrap_or(""); match step(core, k, a, &mut id) { Ok(()) => told.push(k.to_string()), Err(e) => { ok = false; told.push(format!("{k}: {e}")); break } } }
    let t = told.join(", "); { let d = core.db(); let _ = d.execute("INSERT INTO runs(t,flow,aether-capture,ok,what) VALUES(?,?,?,?,?)", rusqlite::params![now(), f["name"].as_str().unwrap_or(""), id, ok, t]); let _ = d.execute("DELETE FROM runs WHERE id<=(SELECT max(id) FROM runs)-300", []); } if !ok { core.fail(&format!("Workflow: {}", f["name"].as_str().unwrap_or("")), &t) } core.changed(); json!({ "ok": ok, "what": t })
}
fn step(core: &Arc<Core>, k: &str, a: &Value, id: &mut i64) -> Result<(), String> {
    let arg = a["arg"].as_str().unwrap_or(""); let r = db::one(&core.db(), *id).ok_or("The aether-capture is gone")?; let p = r["path"].as_str().unwrap_or("").to_string(); let set = |k: &str, v: &str| db::set(&core.db(), *id, k, v).map(|_| ()).map_err(|e| e.to_string());
    match k {
        "copy" => if r["kind"] == "shot" { shot::clip(&shot::encode(&shot::load(&PathBuf::from(&p))?.to_rgba8(), "png", 0.0)?) } else { core.copy_text(&p) }, "editor" => { crate::window(&[if r["kind"] == "shot" { "editor" } else { "clip" }, &id.to_string()]); Ok(()) }
        "ocr" => media::read(core, *id).map(|_| ()), "watermark" => { let t = if arg.is_empty() { core.conf()["watermark"].as_str().unwrap_or("").to_string() } else { arg.into() }; *id = media::watermark(core, *id, &t)?["id"].as_i64().unwrap_or(*id); Ok(()) }
        "collection" => set("collection", arg.trim()), "tag" => { let mut t: Vec<&str> = r["tags"].as_array().into_iter().flatten().filter_map(|x| x.as_str()).collect(); let n = arg.trim().replace(',', " "); if !t.contains(&n.as_str()) { t.push(&n) } set("tags", &t.join(",")) } "favorite" => set("fav", "1"),
        "folder" => core.relocate(*id, arg).map(|_| ()), "open" => { core.apart(&["xdg-open", &p]); Ok(()) } "pin" => crate::pin(core, *id),
        "command" => { if l_allowed(a) != Some(true) { return Err("This command was not allowed".into()) } let mut c = Command::new("timeout").args(["60", "sh", "-c", arg]).env("FILE", &p).env("KIND", r["kind"].as_str().unwrap_or("")).env("WIDTH", r["w"].to_string()).env("HEIGHT", r["h"].to_string()).stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null()).spawn().map_err(|e| e.to_string())?; let s = c.wait().map_err(|e| e.to_string())?; if s.success() { Ok(()) } else { Err(format!("ended with {}", s.code().unwrap_or(-1))) } }
        _ => Err("no such action".into())
    }
}
