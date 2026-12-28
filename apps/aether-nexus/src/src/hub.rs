//! The private socket between the window, the command line and the service: one JSON object per line.
use crate::{json::J, obj, util::*};
use std::{collections::HashMap, io::{BufRead, BufReader, Read, Write}, os::unix::{fs::PermissionsExt, net::{UnixListener, UnixStream}}, sync::{atomic::{AtomicU64, Ordering}, mpsc::{sync_channel, SyncSender}, Mutex}};
struct Client { to: SyncSender<String>, ui: bool }
static ALL: Mutex<Option<HashMap<u64, Client>>> = Mutex::new(None);
static NEXT: AtomicU64 = AtomicU64::new(1);
/// To every open window
pub fn tell(j: J) -> bool { let t = j.text(); let g = ALL.lock().unwrap(); let to: Vec<_> = g.iter().flat_map(|m| m.values().filter(|c| c.ui).map(|c| c.to.clone())).collect(); drop(g); to.iter().fold(false, |a, c| c.send(t.clone()).is_ok() || a) }
pub fn say(t: &str, bad: bool) { tell(obj! { "ev" => "say", "text" => t, "bad" => bad }); }
pub fn window() -> bool { ALL.lock().unwrap().iter().any(|m| m.values().any(|c| c.ui)) }
pub type Handler = fn(&str, &J, &dyn Fn(J)) -> Result<J, String>;
pub fn serve(handle: Handler) -> std::io::Result<()> {
    let p = socket(); if UnixStream::connect(&p).is_ok() { eprintln!("Aether Nexus is already running"); std::process::exit(0) }
    let _ = std::fs::remove_file(&p); let l = UnixListener::bind(&p)?; std::fs::set_permissions(&p, std::fs::Permissions::from_mode(0o600))?;
    for s in l.incoming().flatten() { spawn(move || client(s, handle)) } Ok(())
}
fn client(s: UnixStream, handle: Handler) {
    let id = NEXT.fetch_add(1, Ordering::Relaxed); let (tx, rx) = sync_channel::<String>(2000); let Ok(mut w) = s.try_clone() else { return };
    ALL.lock().unwrap().get_or_insert_default().insert(id, Client { to: tx.clone(), ui: false });
    spawn(move || { for l in rx { if w.write_all((l + "\n").as_bytes()).is_err() { break } } });
    let mut r = BufReader::new(s); loop { let mut l = vec![]; match (&mut r).take(4 << 20).read_until(b'\n', &mut l) { Ok(n) if n > 0 && l.ends_with(b"\n") => {} _ => break }
        let Some(j) = std::str::from_utf8(&l).ok().and_then(J::parse) else { continue }; if j.s("m") == "hello" { if let Some(c) = ALL.lock().unwrap().as_mut().and_then(|m| m.get_mut(&id)) { c.ui = true } }
        let tx = tx.clone(); spawn(move || { let out = |e: J| { let _ = tx.send(e.text()); }; let n = j.get("id").clone(); let r = match handle(j.s("m"), j.get("p"), &out) { Ok(r) => obj! { "id" => n, "r" => r }, Err(e) => obj! { "id" => n, "e" => e } }; let _ = tx.send(r.text()); }); }
    if let Some(m) = ALL.lock().unwrap().as_mut() { m.remove(&id); }
}
/// One question from the command line
pub fn call(m: &str, p: J) -> Result<J, String> {
    let mut s = UnixStream::connect(socket()).map_err(|_| "The service is not running. Start it with: systemctl --user start aether-nexus")?;
    s.write_all((obj! { "id" => 1, "m" => m, "p" => p }.text() + "\n").as_bytes()).map_err(|e| e.to_string())?;
    for l in BufReader::new(s).lines().map_while(Result::ok) { let Some(j) = J::parse(&l) else { continue }; if j.n("id") == 1.0 { return if let Some(e) = j.get("e").str() { Err(e.into()) } else { Ok(j.get("r").clone()) } } } Err("No answer".into())
}
