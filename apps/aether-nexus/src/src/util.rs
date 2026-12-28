//! Files, processes, time and hashes.
use std::{fs, io::{Read, Write}, os::unix::{fs::{OpenOptionsExt, PermissionsExt}, process::CommandExt}, path::{Path, PathBuf}, process::{Command, Stdio}, sync::mpsc, time::{Duration, SystemTime, UNIX_EPOCH}};

extern "C" { pub fn kill(pid: i32, sig: i32) -> i32; fn getuid() -> u32; }
pub fn uid() -> u32 { unsafe { getuid() } }
pub fn signal(pid: i32, sig: i32) -> bool { pid.abs() > 1 && unsafe { kill(pid, sig) == 0 } }

pub fn env(k: &str) -> Option<String> { std::env::var(k).ok().filter(|v| !v.is_empty()) }
pub fn home() -> PathBuf { PathBuf::from(env("HOME").unwrap_or_else(|| "/".into())) }
fn base(var: &str, rest: &str) -> PathBuf { env(var).map(PathBuf::from).unwrap_or_else(|| home().join(rest)) }
pub fn xdg_config() -> PathBuf { base("XDG_CONFIG_HOME", ".config") }
pub fn xdg_data() -> PathBuf { base("XDG_DATA_HOME", ".local/share") }
pub fn conf_dir() -> PathBuf { xdg_config().join("aether-nexus") }
pub fn state_dir() -> PathBuf { base("XDG_STATE_HOME", ".local/state").join("aether-nexus") }
pub fn runtime() -> PathBuf { env("NEXUS_RUNTIME").or(env("XDG_RUNTIME_DIR")).map(PathBuf::from).unwrap_or_else(state_dir) }
pub fn socket() -> PathBuf { runtime().join("aether-nexus.sock") }
/// "~/x" to a full path
pub fn full(p: &str) -> PathBuf { match p { "~" => home(), _ => p.strip_prefix("~/").map(|r| home().join(r)).unwrap_or_else(|| p.into()) } }
/// A full path to "~/x"
pub fn short(p: &Path) -> String { match p.strip_prefix(home()) { Ok(r) if r.as_os_str().is_empty() => "~".into(), Ok(r) => format!("~/{}", r.display()), _ => p.display().to_string() } }

pub fn read(p: impl AsRef<Path>) -> String { fs::read(p).map(|b| String::from_utf8_lossy(&b).into_owned()).unwrap_or_default() }
/// Written beside it first, readable by you only.
pub fn save(p: &Path, text: &str) -> Result<(), String> {
    let go = || -> std::io::Result<()> {
        if let Some(d) = p.parent() { fs::create_dir_all(d)?; }
        let real = fs::canonicalize(p).unwrap_or_else(|_| p.into()); // a link keeps being a link
        let tmp = real.with_extension(format!("new{}", std::process::id()));
        let mut f = fs::OpenOptions::new().write(true).create(true).truncate(true).mode(0o600).open(&tmp)?;
        f.write_all(text.as_bytes())?; f.sync_data()?; fs::rename(&tmp, &real)
    };
    go().map_err(|e| format!("Could not write {}: {e}", short(p)))
}
pub fn private_dir(p: &Path) { let _ = fs::create_dir_all(p); let _ = fs::set_permissions(p, fs::Permissions::from_mode(0o700)); }
pub fn now() -> f64 { SystemTime::now().duration_since(UNIX_EPOCH).map_or(0.0, |d| d.as_secs_f64()) }
pub fn nap(ms: u64) { std::thread::sleep(Duration::from_millis(ms)) }
pub fn spawn(f: impl FnOnce() + Send + 'static) { let _ = std::thread::Builder::new().stack_size(1 << 20).spawn(f); }
pub fn have(bin: &str) -> bool { if bin.contains('/') { return Path::new(bin).exists() } env("PATH").unwrap_or_else(|| "/usr/bin".into()).split(':').any(|d| Path::new(d).join(bin).exists()) }
pub fn random() -> String { let mut b = [0u8; 16]; let ok = fs::File::open("/dev/urandom").and_then(|mut f| f.read_exact(&mut b)); assert!(ok.is_ok(), "no random numbers"); b.iter().map(|x| format!("{x:02x}")).collect() }

/// Runs a program (never a shell) with a time limit. Ok is what it printed, Err what went wrong.
pub fn run(cmd: &[&str], input: Option<&[u8]>, ms: u64) -> Result<String, String> { run_raw(cmd, input, ms, 4 << 20).map(|b| String::from_utf8_lossy(&b).into_owned()) }
pub fn run_raw(cmd: &[&str], input: Option<&[u8]>, ms: u64, limit: u64) -> Result<Vec<u8>, String> {
    let mut c = Command::new(cmd[0]).args(&cmd[1..]).stdin(if input.is_some() { Stdio::piped() } else { Stdio::null() }).stdout(Stdio::piped()).stderr(Stdio::piped()).process_group(0).spawn().map_err(|e| if e.kind() == std::io::ErrorKind::NotFound { format!("{} is not installed", cmd[0]) } else { format!("{}: {e}", cmd[0]) })?;
    let (tx, rx) = mpsc::channel();
    let (mut out, mut err, t2) = (c.stdout.take().unwrap(), c.stderr.take().unwrap(), tx.clone());
    spawn(move || { let mut b = vec![]; let _ = (&mut out).take(limit).read_to_end(&mut b); let _ = tx.send((0, b)); });
    spawn(move || { let mut b = vec![]; let _ = (&mut err).take(65536).read_to_end(&mut b); let _ = t2.send((1, b)); });
    if let (Some(i), Some(mut w)) = (input, c.stdin.take()) { let i = i.to_vec(); spawn(move || { let _ = w.write_all(&i); }); }
    let end = std::time::Instant::now() + Duration::from_millis(ms);
    let mut got: [Vec<u8>; 2] = Default::default();
    for _ in 0..2 { match rx.recv_timeout(end.saturating_duration_since(std::time::Instant::now())) { Ok((i, b)) => got[i] = b, Err(_) => { signal(-(c.id() as i32), 9); let _ = c.wait(); return Err(format!("{} took too long", cmd[0])) } } }
    let st = c.wait().map_err(|e| e.to_string())?; let [o, e] = got;
    if st.success() { Ok(o) } else { let e = String::from_utf8_lossy(&e).trim().to_string(); Err(if e.is_empty() { format!("{} failed ({})", cmd[0], st.code().unwrap_or(-1)) } else { e }) }
}
/// Starts something that lives on its own, as the desktop does it.
pub fn launch(cmd: &[&str]) -> Result<(), String> { launch_in(cmd, None) }
pub fn launch_in(cmd: &[&str], dir: Option<&Path>) -> Result<(), String> {
    if env("NEXUS_DRY").is_some() { use std::io::Write as _; let _ = fs::OpenOptions::new().append(true).create(true).open(runtime().join("launched")).map(|mut f| writeln!(f, "{}", cmd.join(" "))); return Ok(()) } // trials only note it down
    let mut c = if have("uwsm") { let mut c = Command::new("uwsm"); c.args(["app", "--"]).args(cmd); c } else { let mut c = Command::new(cmd[0]); c.args(&cmd[1..]); c };
    if let Some(d) = dir { c.current_dir(d); }
    let mut k = c.stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null()).process_group(0).spawn().map_err(|e| format!("{}: {e}", cmd[0]))?;
    spawn(move || { let _ = k.wait(); }); Ok(())
}

pub fn sha256(data: &[u8]) -> String {
    // Constants are the fractional parts of the roots of the first primes, as the standard defines them
    let primes: Vec<u32> = (2u32..).filter(|n| (2..*n).take_while(|d| d * d <= *n).all(|d| n % d != 0)).take(64).collect();
    let root = |p: u32, cube: bool| -> u32 { // 32 bits after the point, by whole numbers so that nothing is rounded
        let (mut lo, mut hi) = (0u128, 1u128 << 40);
        while hi - lo > 1 { let m = (lo + hi) / 2; let ok = if cube { m * m * m <= (p as u128) << 96 } else { m * m <= (p as u128) << 64 }; if ok { lo = m } else { hi = m } }
        lo as u32
    };
    let k: Vec<u32> = primes.iter().map(|p| root(*p, true)).collect();
    let mut h: Vec<u32> = primes[..8].iter().map(|p| root(*p, false)).collect();
    let mut m = data.to_vec(); m.push(0x80); while m.len() % 64 != 56 { m.push(0) } m.extend(((data.len() as u64) * 8).to_be_bytes());
    for c in m.chunks(64) {
        let mut w: Vec<u32> = c.chunks(4).map(|b| u32::from_be_bytes([b[0], b[1], b[2], b[3]])).collect();
        for i in 16..64 { let (a, b) = (w[i - 15], w[i - 2]); w.push(w[i - 16].wrapping_add(a.rotate_right(7) ^ a.rotate_right(18) ^ (a >> 3)).wrapping_add(w[i - 7]).wrapping_add(b.rotate_right(17) ^ b.rotate_right(19) ^ (b >> 10))) }
        let mut v = h.clone();
        for i in 0..64 {
            let t1 = v[7].wrapping_add(v[4].rotate_right(6) ^ v[4].rotate_right(11) ^ v[4].rotate_right(25)).wrapping_add((v[4] & v[5]) ^ (!v[4] & v[6])).wrapping_add(k[i]).wrapping_add(w[i]);
            let t2 = (v[0].rotate_right(2) ^ v[0].rotate_right(13) ^ v[0].rotate_right(22)).wrapping_add((v[0] & v[1]) ^ (v[0] & v[2]) ^ (v[1] & v[2]));
            v.rotate_right(1); v[4] = v[4].wrapping_add(t1); v[0] = t1.wrapping_add(t2);
        }
        for i in 0..8 { h[i] = h[i].wrapping_add(v[i]) }
    }
    h.iter().map(|x| format!("{x:08x}")).collect()
}

pub fn size(b: f64) -> String { let mut b = b; for u in ["B", "KB", "MB", "GB"] { if b < 1000.0 { return if b >= 100.0 || u == "B" || u == "KB" { format!("{b:.0} {u}") } else { format!("{b:.1} {u}") } } b /= 1000.0 } format!("{b:.1} TB") }
pub fn ago(t: f64) -> String { let s = (now() - t).max(0.0); if s < 60.0 { "just now".into() } else if s < 3600.0 { format!("{:.0} min ago", (s / 60.0).floor()) } else if s < 86400.0 { format!("{:.0} h ago", (s / 3600.0).floor()) } else { let d = (s / 86400.0).floor(); if d == 1.0 { "yesterday".into() } else if d < 60.0 { format!("{d:.0} days ago") } else { format!("{:.0} months ago", (d / 30.4).floor()) } } }
pub fn span(s: f64) -> String { let s = s.round() as i64; let (h, m, s) = (s / 3600, s / 60 % 60, s % 60); if h > 0 { format!("{h} h {m:02} min") } else if m > 0 && s > 0 { format!("{m} min {s:02} s") } else if m > 0 { format!("{m} min") } else { format!("{s} s") } }
pub fn cut(s: &str, n: usize) -> String { if s.chars().count() <= n { s.into() } else { s.chars().take(n.saturating_sub(1)).chain(['…']).collect() } }
/// "a b" as one word for a shell
pub fn quote(s: &str) -> String { if !s.is_empty() && s.chars().all(|c| c.is_alphanumeric() || "/._-+:@%,=".contains(c)) { s.into() } else { format!("'{}'", s.replace('\'', "'\\''")) } }
pub fn unescape_url(s: &str) -> String { let b = s.as_bytes(); let mut o = vec![]; let mut i = 0; while i < b.len() { if b[i] == b'%' { if let Some(x) = s.get(i + 1..i + 3).and_then(|h| u8::from_str_radix(h, 16).ok()) { o.push(x); i += 3; continue } } o.push(b[i]); i += 1 } String::from_utf8_lossy(&o).into_owned() }
pub fn escape_url(s: &str) -> String { s.bytes().map(|b| if b.is_ascii_alphanumeric() || b"-_.~".contains(&b) { (b as char).to_string() } else { format!("%{b:02X}") }).collect() }
#[cfg(test)] mod t { #[test] fn sha() { assert_eq!(super::sha256(b"abc"), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"); assert_eq!(super::sha256(b""), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"); } #[test] fn text() { assert_eq!(super::quote("it's"), "'it'\\''s'"); assert_eq!(super::unescape_url("a%20b%2"), "a b%2"); } }
