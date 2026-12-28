//! Recorded sessions. One file each: a line of JSON, then rows of differences, packed into as few bytes as they need
//! (about 60 KB for an hour). Written in pieces every 20 seconds; what is lost in a crash is at most that.
use crate::json::J;
use crate::obj;
use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};

/// Everything that is measured once a second: name and the smallest step that is kept
pub const KEYS: [(&str, f64); 62] = [
    ("cpu", 0.1), ("cpuTemp", 0.1), ("cpuWatts", 0.1), ("clock", 1.0), ("nv", 1.0), ("nvTemp", 1.0), ("nvWatts", 0.1), ("nvMem", 1.0), ("amd", 1.0), ("amdTemp", 1.0), ("mem", 0.1), ("down", 100.0), ("up", 100.0), ("read", 1000.0), ("write", 1000.0), ("ssdTemp", 1.0), ("battery", 1.0), ("batWatts", 0.1), ("fan1", 100.0), ("fan2", 100.0),
    ("clockAvg", 1.0), ("load", 0.01), ("switches", 100.0), ("cpuWait", 0.1), ("memWait", 0.1), ("ioWait", 0.1), ("swap", 1.0), ("nvClock", 1.0), ("nvMemClock", 1.0), ("nvEnc", 1.0), ("nvDec", 1.0), ("nvBus", 1.0), ("amdClock", 1.0), ("amdMem", 1.0), ("riops", 1.0), ("wiops", 1.0), ("busy", 0.1), ("ping", 0.1), ("fps", 0.1), ("frame", 0.01), ("frameMax", 0.01), ("cpuCap", 1.0), ("cpuHot", 1.0), ("nvCap", 1.0), ("nvHot", 1.0), ("coreMax", 0.1),
    ("c0", 1.0), ("c1", 1.0), ("c2", 1.0), ("c3", 1.0), ("c4", 1.0), ("c5", 1.0), ("c6", 1.0), ("c7", 1.0), ("c8", 1.0), ("c9", 1.0), ("c10", 1.0), ("c11", 1.0), ("c12", 1.0), ("c13", 1.0), ("c14", 1.0), ("c15", 1.0)];
pub const N: usize = KEYS.len();
pub fn at(k: &str) -> usize { KEYS.iter().position(|x| x.0 == k).unwrap() }
pub const KINDS: [&str; 5] = ["gaming", "development", "benchmark", "battery", "general"];

pub struct Pack { t: i64, last: [i64; N] }
impl Default for Pack { fn default() -> Pack { Pack { t: 0, last: [0; N] } } }
fn put(o: &mut Vec<u8>, mut v: u64) { while v >= 128 { o.push(v as u8 | 128); v >>= 7 } o.push(v as u8) }
fn get(b: &[u8], i: &mut usize) -> Option<u64> { let (mut v, mut s) = (0u64, 0); loop { let c = *b.get(*i)?; *i += 1; if s > 63 { return None } v |= ((c & 127) as u64) << s; if c < 128 { return Some(v) } s += 7 } }
impl Pack {
    /// Per value: 0 is "no reading", 1 "same as before"; runs of up to 100 unchanged values take one byte
    pub fn row(&mut self, t: f64, v: &[f64], o: &mut Vec<u8>) {
        let ms = (t * 1000.0) as i64; put(o, (ms - self.t).max(0) as u64); self.t = self.t.max(ms); let mut same = 0u64;
        for i in 0..N { let x = v.get(i).copied().unwrap_or(f64::NAN); if !x.is_finite() { if same > 0 { put(o, same); same = 0 } put(o, 0); continue }
            let q = (x / KEYS[i].1).round().clamp(-9e15, 9e15) as i64; let d = q - self.last[i]; if d == 0 { same += 1; continue } if same > 0 { put(o, same); same = 0 } self.last[i] = q; put(o, 100 + (((d << 1) ^ (d >> 63)) as u64)) }
        if same > 0 { put(o, same) }
    }
}
pub fn unpack(b: &[u8], mut f: impl FnMut(f64, &[f64; N])) {
    let mut p = Pack::default(); let mut i = 0; let mut row = [0.0; N];
    while i < b.len() { let Some(d) = get(b, &mut i) else { return }; p.t += d as i64; let mut k = 0;
        while k < N { let Some(c) = get(b, &mut i) else { return }; if c == 0 { row[k] = f64::NAN; k += 1 } else if c < 100 { for _ in 0..c { if k >= N { return } row[k] = p.last[k] as f64 * KEYS[k].1; k += 1 } } else { let z = c - 100; p.last[k] += (z >> 1) as i64 ^ -((z & 1) as i64); row[k] = p.last[k] as f64 * KEYS[k].1; k += 1 } }
        f(p.t as f64 / 1000.0, &row) }
}

/// Frame times in steps of 0.05 ms up to one second, so that the lows are exact without keeping every frame
pub struct Frames { bins: Vec<u32>, pub n: u64, pub ms: f64, pub spikes: u64, pub min: f64, pub max: f64, usual: f64 }
impl Default for Frames { fn default() -> Frames { Frames { bins: vec![0; 20001], n: 0, ms: 0.0, spikes: 0, min: f64::NAN, max: f64::NAN, usual: 0.0 } } }
impl Frames {
    pub fn add(&mut self, ms: f64) { if !(ms > 0.0 && ms < 60000.0) { return } self.bins[((ms * 20.0) as usize).min(20000)] += 1; self.n += 1; self.ms += ms; if self.usual > 0.0 && ms > self.usual * 2.5 && ms > self.usual + 8.0 { self.spikes += 1 } self.usual = if self.usual == 0.0 { ms } else { self.usual * 0.98 + ms.min(self.usual * 3.0) * 0.02 } }
    pub fn second(&mut self, fps: f64) { self.min = self.min.min(fps); self.max = self.max.max(fps) }
    /// Frame rate that all but this share of the frames reached. Needs enough frames to mean something.
    pub fn low(&self, share: f64) -> Option<f64> { let want = self.n as f64 * share; if want < 10.0 { return None } let mut c = 0.0; for (i, b) in self.bins.iter().enumerate().rev() { c += *b as f64; if c >= want { return Some(1000.0 / ((i as f64 + 0.5) / 20.0)) } } None }
    pub fn json(&self) -> J { obj! { "frames" => self.n as f64, "avg" => if self.ms > 0.0 { Some(1000.0 * self.n as f64 / self.ms) } else { None }, "min" => self.min, "max" => self.max, "low1" => self.low(0.01), "low01" => self.low(0.001), "spikes" => self.spikes as f64 } }
}

pub fn dir() -> PathBuf { crate::home("XDG_STATE_HOME", ".local/state").join("sessions") }
pub struct Rec { pub id: String, pub name: String, pub kind: String, pub start: f64, pub bytes: usize, pub auto: bool, last: f64, path: PathBuf, file: fs::File, pack: Pack, buf: Vec<u8>, flushed: f64, stats: Vec<[f64; 4]>, marks: Vec<(&'static str, f64)>, pub frames: Frames, info: J, pub secs: f64 }
pub fn clean(s: &str) -> String { s.chars().filter(|c| !c.is_control()).take(60).collect::<String>().trim().to_string() }
impl Rec {
    pub fn start(t: f64, name: &str, kind: &str, auto: bool, info: J) -> std::io::Result<Rec> {
        let d = dir(); fs::create_dir_all(&d)?; let id = format!("{:.0}", t); let path = d.join(format!("{id}.oms")); let mut file = fs::OpenOptions::new().write(true).create_new(true).open(&path)?;
        let head = obj! { "aether-omen" => 1.0, "name" => name, "kind" => kind, "start" => t, "keys" => KEYS.iter().map(|k| J::from(k.0)).collect::<Vec<_>>() }.text() + "\n"; file.write_all(head.as_bytes())?;
        Ok(Rec { id, name: name.into(), kind: kind.into(), start: t, bytes: head.len(), auto, last: t, path, file, pack: Pack::default(), buf: vec![], flushed: t, stats: vec![[f64::NAN, f64::NAN, 0.0, 0.0]; N], marks: ["gpu", "cpu", "heat", "power", "memory", "nothing"].iter().map(|m| (*m, 0.0)).collect(), frames: Frames::default(), info, secs: 0.0 })
    }
    pub fn push(&mut self, t: f64, v: &[f64]) {
        let dt = (t - self.last).clamp(0.0, 10.0); self.last = t; self.secs += dt; self.pack.row(t, v, &mut self.buf);
        for (s, x) in self.stats.iter_mut().zip(v) { if x.is_finite() { s[0] = s[0].min(*x); s[1] = s[1].max(*x); s[2] += x * dt.max(0.001); s[3] += dt.max(0.001) } }
        // What held the machine back in this second, by the same plain rules every time
        let g = |k: &str| v[at(k)]; let why = if g("cpuHot") > 0.0 || g("nvHot") > 0.0 { "heat" } else if g("memWait") > 10.0 { "memory" } else if g("nv") >= 95.0 || g("amd") >= 97.0 { "gpu" } else if g("cpuCap") > 0.0 || g("nvCap") > 0.0 && g("nv") > 80.0 { "power" } else if g("coreMax") >= 95.0 { "cpu" } else { "nothing" };
        if let Some(m) = self.marks.iter_mut().find(|m| m.0 == why) { m.1 += dt }
        if t - self.flushed >= 20.0 || self.buf.len() > 32768 { self.flush(t) }
    }
    fn flush(&mut self, t: f64) { if self.file.write_all(&self.buf).is_ok() { self.bytes += self.buf.len() } self.buf.clear(); self.flushed = t; let m = self.meta(); crate::store(&self.path.with_extension("json"), &m) }
    pub fn size(&self) -> f64 { (self.bytes + self.buf.len()) as f64 }
    fn meta(&self) -> J {
        let stats = J::Obj(KEYS.iter().zip(&self.stats).filter(|(k, s)| s[3] > 0.0 && !(k.0.starts_with('c') && k.0[1..].bytes().all(|b| b.is_ascii_digit()))).map(|(k, s)| (k.0.to_string(), obj! { "min" => s[0], "max" => s[1], "avg" => s[2] / s[3] })).collect());
        obj! { "id" => self.id.as_str(), "name" => self.name.as_str(), "kind" => self.kind.as_str(), "start" => self.start, "secs" => self.secs, "bytes" => self.bytes as f64, "stats" => stats, "held" => J::Obj(self.marks.iter().map(|m| (m.0.to_string(), J::Num(m.1))).collect()), "frames" => if self.frames.n > 0 { self.frames.json() } else { J::Null }, "info" => self.info.clone(), "keep" => false }
    }
    pub fn stop(mut self) -> J { let t = self.last; self.flush(t); let _ = self.file.sync_data(); self.meta() }
}

fn good(id: &str) -> bool { !id.is_empty() && id.len() <= 24 && id.bytes().all(|b| b.is_ascii_digit() || b == b'-') }
pub fn list() -> Vec<J> { let mut v: Vec<J> = fs::read_dir(dir()).into_iter().flatten().flatten().filter(|e| e.path().extension().is_some_and(|x| x == "json")).map(|e| crate::fetch(&e.path())).filter(|j| j.get("id").str().is_some_and(good)).collect(); v.sort_by(|a, b| b.get("start").num().unwrap_or(0.0).total_cmp(&a.get("start").num().unwrap_or(0.0))); v }
fn body(p: &Path) -> Option<(J, Vec<u8>)> { let b = fs::read(p).ok()?; let n = b.iter().position(|c| *c == b'\n')?; let h = J::parse(std::str::from_utf8(&b[..n]).ok()?)?; if h.get("aether-omen").num() != Some(1.0) || h.get("keys").arr().len() != N || h.get("keys").arr().iter().zip(KEYS).any(|(a, b)| a.str() != Some(b.0)) { return None } Some((h, b[n + 1..].to_vec())) }
/// Chosen lines of a session, at most `most` points: averages of equal stretches of time
pub fn load(id: &str, want: &[&str], most: usize) -> Result<J, &'static str> {
    if !good(id) { return Err("no such session") } let (h, b) = body(&dir().join(format!("{id}.oms"))).ok_or("This session cannot be read")?; let idx: Vec<usize> = want.iter().filter_map(|k| KEYS.iter().position(|x| x.0 == *k)).take(16).collect(); let start = h.get("start").num().unwrap_or(0.0);
    let mut end = start; unpack(&b, |t, _| end = t); let step = ((end - start) / most as f64).max(1.0); let mut ts = vec![]; let mut cols = vec![vec![]; idx.len()]; let mut acc = vec![(0.0, 0.0); idx.len()]; let mut slot = -1.0;
    let mut close = |s: f64, acc: &mut Vec<(f64, f64)>| { ts.push(J::Num(((s + 0.5) * step * 10.0).round() / 10.0)); for (c, a) in cols.iter_mut().zip(acc.iter_mut()) { c.push(J::Num(if a.1 > 0.0 { (a.0 / a.1 * 100.0).round() / 100.0 } else { f64::NAN })); *a = (0.0, 0.0) } };
    unpack(&b, |t, r| { let s = ((t - start) / step).floor(); if s != slot { if slot >= 0.0 { close(slot, &mut acc) } slot = s } for (a, i) in acc.iter_mut().zip(&idx) { if r[*i].is_finite() { a.0 += r[*i]; a.1 += 1.0 } } }); if slot >= 0.0 { close(slot, &mut acc) }
    Ok(obj! { "id" => id, "step" => step, "secs" => end - start, "start" => start, "t" => ts, "cols" => J::Obj(idx.iter().zip(cols).map(|(i, c)| (KEYS[*i].0.to_string(), J::Arr(c))).collect()) })
}
pub fn edit(id: &str, what: &str, v: &J) -> Result<J, String> {
    if !good(id) { return Err("no such session".into()) } let d = dir(); let (o, m) = (d.join(format!("{id}.oms")), d.join(format!("{id}.json"))); let mut j = crate::fetch(&m); if j == J::Null { return Err("no such session".into()) }
    match what {
        "delete" => { fs::remove_file(&o).and_then(|_| fs::remove_file(&m)).map_err(|e| e.to_string())? }
        "rename" => { let n = clean(v.str().unwrap_or("")); if n.is_empty() { return Err("A name is needed".into()) } j.set("name", J::Str(n)); crate::store(&m, &j) }
        "keep" => { j.set("keep", J::Bool(v.bool().unwrap_or(true))); crate::store(&m, &j) }
        "csv" | "aether-omen" => { let to = out_dir().join(format!("aether-omen-{}-{id}.{}", j.get("name").str().unwrap_or("session").chars().map(|c| if c.is_alphanumeric() { c } else { '-' }).collect::<String>(), if what == "csv" { "csv" } else { "oms" }));
            if what == "aether-omen" { fs::copy(&o, &to).map_err(|e| e.to_string())?; } else { let (_, b) = body(&o).ok_or("This session cannot be read")?; let mut t = String::from("time"); for k in KEYS { t.push(','); t.push_str(k.0) } t.push('\n'); unpack(&b, |at, r| { t.push_str(&format!("{at:.1}")); for x in r { t.push(','); if x.is_finite() { t.push_str(&format!("{}", (x * 1000.0).round() / 1000.0)) } } t.push('\n') }); fs::write(&to, t).map_err(|e| e.to_string())? }
            return Ok(obj! { "file" => to.to_string_lossy().into_owned() }) }
        _ => return Err("no such action".into()) } Ok(J::Bool(true))
}
/// Exports go to the Documents folder; sessions to bring in are looked for in the same place
pub fn out_path() -> PathBuf { PathBuf::from(std::env::var_os("HOME").unwrap_or_default()).join("Documents/Aether Omen") }
pub fn out_dir() -> PathBuf { let d = out_path(); let _ = fs::create_dir_all(&d); d }
pub fn importable() -> J { let have = list(); J::Arr(fs::read_dir(out_path()).into_iter().flatten().flatten().filter(|e| e.path().extension().is_some_and(|x| x == "oms")).filter_map(|e| { let (h, _) = body(&e.path())?; if have.iter().any(|m| m.get("start") == h.get("start")) { return None } Some(obj! { "file" => e.file_name().to_string_lossy().into_owned(), "name" => h.get("name").clone(), "start" => h.get("start").clone() }) }).collect()) }
pub fn import(file: &str) -> Result<J, String> {
    if file.contains('/') || !file.ends_with(".oms") { return Err("not a session".into()) } let p = out_path().join(file); if fs::metadata(&p).map_or(true, |m| m.len() > 256 << 20) { return Err("This file is too large or missing".into()) } let (h, b) = body(&p).ok_or("This is not a session of Aether Omen")?;
    let start = h.get("start").num().filter(|s| *s > 1e9 && *s < 1e11).ok_or("This session has no date")?; let kind = h.get("kind").str().filter(|k| KINDS.contains(k)).unwrap_or("general").to_string(); let name = clean(h.get("name").str().unwrap_or("Imported"));
    let mut r = Rec::start(start, &name, &kind, false, obj! { "imported" => true }).map_err(|_| "This session is already here")?; unpack(&b, |t, v| r.push(t, v)); r.stop(); Ok(J::Bool(true))
}
/// The oldest go first, never those marked to keep
pub fn prune(days: f64, mb: f64, now: f64, busy: &str) -> usize {
    let mut all = list(); all.retain(|j| j.get("id").str() != Some(busy)); let size = |j: &J| j.get("bytes").num().unwrap_or(0.0); let mut sum: f64 = all.iter().map(size).sum(); let mut n = 0;
    for j in all.iter().rev() { if j.get("keep").bool() == Some(true) { continue } let old = now - j.get("start").num().unwrap_or(now) > days * 86400.0; if old || sum > mb * 1e6 { if edit(j.get("id").str().unwrap_or(""), "delete", &J::Null).is_ok() { sum -= size(j); n += 1 } } } n
}
/// The day's history over a restart, only when that is switched on
pub fn save_day(p: &Path, rows: impl Iterator<Item = (f64, Vec<f64>)>) { let mut k = Pack::default(); let mut b = b"aether-omen-day-1\n".to_vec(); for (t, v) in rows { k.row(t, &v, &mut b) } let n = p.with_extension("new"); if fs::write(&n, b).is_ok() { let _ = fs::rename(n, p); } }
pub fn load_day(p: &Path, after: f64) -> Vec<(f64, Vec<f64>)> { let mut o = vec![]; if let Ok(b) = fs::read(p) { if let Some(b) = b.strip_prefix(b"aether-omen-day-1\n") { unpack(b, |t, r| if t > after { o.push((t, r.to_vec())) }) } } o }

#[cfg(test)]
mod tests { use super::*;
    fn row(i: usize) -> Vec<f64> { (0..N).map(|k| if (i + k) % 11 == 0 { f64::NAN } else { ((i * 37 + k * 101) % 997) as f64 * KEYS[k].1 - if k == 17 { 40.0 } else { 0.0 } }).collect() }
    #[test] fn packs_and_unpacks() { let mut p = Pack::default(); let mut b = vec![]; for i in 0..500 { p.row(1.8e9 + i as f64, &row(i), &mut b) } let mut i = 0; unpack(&b, |t, r| { assert_eq!(t, 1.8e9 + i as f64); for (k, (x, y)) in r.iter().zip(row(i)).enumerate() { assert!(x.is_nan() && y.is_nan() || (x - y).abs() <= KEYS[k].1 * 0.51, "{i} {k} {x} {y}") } i += 1 }); assert_eq!(i, 500); }
    #[test] fn damaged_files_end_quietly() { let mut p = Pack::default(); let mut b = vec![]; for i in 0..20 { p.row(i as f64, &row(i), &mut b) } for cut in 0..b.len() { unpack(&b[..cut], |_, _| {}) } let junk: Vec<u8> = (0..5000u32).map(|i| (i * 7919 >> 3) as u8).collect(); unpack(&junk, |_, _| {}); }
    #[test] fn quiet_rows_are_small() { let mut p = Pack::default(); let mut b = vec![]; let v = vec![50.0; N]; p.row(1.0, &v, &mut b); let n = b.len(); p.row(2.0, &v, &mut b); assert!(b.len() - n <= 4); }
    #[test] fn lows() { let mut f = Frames::default(); for i in 0..10000 { f.add(if i % 100 == 0 { 40.0 } else { 10.0 }) } assert!((f.low(0.01).unwrap() - 25.0).abs() < 0.1); assert!((f.low(0.5).unwrap() - 100.0).abs() < 1.0); assert_eq!(f.spikes, 99); let avg = f.json().get("avg").num().unwrap(); assert!((avg - 97.09).abs() < 0.1); let mut few = Frames::default(); for _ in 0..500 { few.add(10.0) } assert!(few.low(0.01).is_none()); }
    #[test] fn names_of_sessions() { for bad in ["", "../x", "1/2", "abc"] { assert!(!good(bad)); assert!(load(bad, &["cpu"], 10).is_err()) } }
}
