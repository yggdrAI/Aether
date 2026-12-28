//! Recording. gpu-screen-recorder does the work where it can: it encodes on the GPU, pauses, and keeps the replay buffer.
//! wf-recorder (NVENC, or when the first is missing) and ffmpeg (sound only) cannot pause, so for them a pause ends one part and starts the next.
use crate::{conf, db, flow, hypr, media, now, Core};
use serde_json::{json, Value};
use std::io::{BufRead, BufReader, Write};
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::sync::Arc;
use std::thread::sleep;
use std::time::Duration;
#[derive(Clone, Copy, PartialEq, Debug)]
pub enum Eng { Gsr, Wf, Ff }
pub struct Rec { pub eng: Eng, pub gif: bool, pub file: PathBuf, pub args: Vec<String>, pub parts: Vec<PathBuf>, pub child: Child, pub sock: PathBuf, pub log: PathBuf, pub info: Value, pub ran: f64, pub since: Option<f64>, pub muted: Vec<String>, pub ending: bool }
pub struct Replay { pub child: Child, pub sock: PathBuf, pub secs: f64, pub since: f64, pub info: Value }
impl Rec { pub fn elapsed(&self) -> f64 { self.ran + self.since.map_or(0.0, |t| now() - t) } }

pub fn tool(name: &str) -> Option<PathBuf> { if let Some(p) = std::env::var_os(format!("CAPTURE_{}", name.replace('-', "_").to_uppercase())) { return Some(p.into()) } std::env::var("PATH").unwrap_or("/usr/bin".into()).split(':').map(|d| Path::new(d).join(name)).find(|p| p.exists()) }
fn sources() -> Vec<Value> { out("pactl", &["-f", "json", "list", "sources"]).and_then(|t| serde_json::from_str(&t).ok()).unwrap_or_default() }
pub fn out(p: &str, a: &[&str]) -> Option<String> { let o = Command::new(p).args(a).stdin(Stdio::null()).output().ok()?; if o.status.success() { Some(String::from_utf8_lossy(&o.stdout).into_owned()) } else { None } }
/// What this computer can do. Trying NVENC wakes the RTX, so the answer is kept until a tool, a language or the driver changes.
pub fn abilities(kept: &Path) -> Value {
    let age = |p: PathBuf| std::fs::metadata(&p).ok().and_then(|m| { use std::os::unix::fs::MetadataExt; Some(format!("{}:{}:{}", p.display(), m.mtime(), m.ctime())) }).unwrap_or_default(); let mut key = std::fs::read_to_string("/proc/driver/nvidia/version").unwrap_or_default();
    for t in ["gpu-screen-recorder", "gsr-kms-server", "wf-recorder", "tesseract", "ZXingReader", "grim", "ffmpeg"] { key += &tool(t).map(age).unwrap_or_default() } key += &age("/usr/share/tessdata".into());
    if let Some(v) = std::fs::read_to_string(kept).ok().and_then(|t| serde_json::from_str::<Value>(&t).ok()).filter(|v| v["key"] == key.as_str()) { return v["caps"].clone() }
    let v = look(); let _ = std::fs::write(kept, json!({ "key": key, "caps": v }).to_string()); v
}
fn look() -> Value {
    let gsr = tool("gpu-screen-recorder"); let info = gsr.as_ref().and_then(|g| out(&g.to_string_lossy(), &["--info"])).unwrap_or_default(); let mut sec = ""; let mut codecs = vec![]; let mut vendor = "";
    for l in info.lines() { if let Some(s) = l.strip_prefix("section=") { sec = s } else if sec == "video_codecs" { codecs.push(l) } else if let Some(v) = l.strip_prefix("vendor|") { vendor = v } }
    let kms = tool("gsr-kms-server").and_then(|p| out("getcap", &[&p.to_string_lossy()])).is_some_and(|t| t.contains("cap_sys_admin")); let wf = tool("wf-recorder").is_some();
    let nv = wf && Path::new("/proc/driver/nvidia/version").exists() && Command::new("ffmpeg").args(["-hide_banner", "-loglevel", "error", "-f", "lavfi", "-i", "color=s=640x360:r=30:d=0.1", "-pix_fmt", "yuv420p", "-c:v", "h264_nvenc", "-f", "null", "-"]).stdin(Stdio::null()).stderr(Stdio::null()).status().is_ok_and(|s| s.success());
    let langs: Vec<String> = out("tesseract", &["--list-langs"]).unwrap_or_default().lines().skip(1).filter(|l| *l != "osd").map(String::from).collect();
    json!({ "gsr": gsr.is_some(), "direct": kms, "wf": wf, "nvenc": nv, "vendor": vendor, "codecs": codecs, "langs": langs, "zxing": tool("ZXingReader").is_some(), "grim": tool("grim").is_some(), "ffmpeg": tool("ffmpeg").is_some() })
}
pub fn devices() -> Value {
    let l: Vec<Value> = sources().iter().map(|s| json!({ "id": s["name"], "name": s["description"], "monitor": s["name"].as_str().unwrap_or("").ends_with(".monitor"), "muted": s["mute"], "rate": s["sample_specification"] })).collect();
    let apps: Vec<String> = tool("gpu-screen-recorder").and_then(|g| out(&g.to_string_lossy(), &["--list-application-audio"])).unwrap_or_default().lines().map(|l| l.trim().to_string()).filter(|l| !l.is_empty()).collect(); json!({ "devices": l, "apps": apps })
}
/// The name PulseAudio programs know a source by
fn pulse(d: &str) -> Result<String, String> {
    if d == "default_input" { return Ok("@DEFAULT_SOURCE@".into()) } if d.starts_with("app:") { return Err("Sound of a single program needs gpu-screen-recorder and a picture".into()) }
    if d == "default_output" { return out("pactl", &["get-default-sink"]).map(|s| format!("{}.monitor", s.trim())).ok_or("There is no sound output".into()) } Ok(d.into())
}
fn even(v: f64) -> i64 { (v.round() as i64).max(2) / 2 * 2 }

/// `q`: target full, output, region, all, portal or audio; output; rect; gif
pub fn start(core: &Arc<Core>, q: &Value) -> Result<Value, String> {
    { let mut s = core.st(); if s.rec.is_some() || s.phase != "idle" { return Err("A recording is already running".into()) } s.phase = "counting".into(); }
    let r = begin(core, q); if r.is_err() { { let mut s = core.st(); s.phase = "idle".into(); s.count = 0; } core.publish(); } r
}
fn begin(core: &Arc<Core>, q: &Value) -> Result<Value, String> {
    let c = core.conf(); let caps = core.caps(); let gif = q["gif"] == true; let target = q["target"].as_str().unwrap_or("full"); let audio_only = target == "audio"; let outs = hypr::outputs(); let me = outs.iter().find(|o| q["output"] == o.name.as_str()).or(outs.iter().find(|o| o.focused)).or(outs.first()).cloned().ok_or("There is no screen")?;
    let folder = if gif { core.shot_dir()? } else { core.rec_dir()? }; let free = crate::free(&folder); if free < c["diskFloor"].as_f64().unwrap_or(2.0) * 1e9 { return Err(format!("Only {:.1} GB are free on this disk", free / 1e9)) }
    let (lines, mut fps) = if gif { (0, c["gifFps"].as_f64().unwrap_or(15.0).max(15.0) as i64) } else { conf::preset(&c) }; let rect = q["rect"].as_array().map(|r| { let v: Vec<f64> = r.iter().filter_map(|x| x.as_f64()).collect(); v }).filter(|r| r.len() == 4);
    let o = rect.as_ref().and_then(|r| outs.iter().find(|o| r[0] + r[2] / 2.0 >= o.x as f64 && r[0] + r[2] / 2.0 < (o.x + o.w) as f64 && r[1] + r[3] / 2.0 >= o.y as f64 && r[1] + r[3] / 2.0 < (o.y + o.h) as f64).cloned()).unwrap_or(me); fps = fps.min(o.hz.round().max(5.0) as i64);
    if target == "region" && rect.is_none() { return Err("Nothing is selected".into()) }
    let rect = rect.map(|r| { let x = r[0].clamp(o.x as f64, (o.x + o.w - 2) as f64).round(); let y = r[1].clamp(o.y as f64, (o.y + o.h - 2) as f64).round(); [x as i64, y as i64, even(r[2].min((o.x + o.w) as f64 - x)), even(r[3].min((o.y + o.h) as f64 - y))] });
    let (sys, mic) = if gif { (false, false) } else { (c["system"] == true, c["mic"] == true) }; if audio_only && !sys && !mic { return Err("Switch on the system sound or the microphone first".into()) }
    let (sd, md) = (c["systemDev"].as_str().unwrap_or("default_output").to_string(), c["micDev"].as_str().unwrap_or("default_input").to_string()); let enc = c["encoder"].as_str().unwrap_or("auto"); let kbps = c["kbps"].as_f64().unwrap_or(12000.0) as i64; let by_rate = c["rate"] == "bitrate";
    let eng = if audio_only { Eng::Ff } else if enc == "nvenc" && !gif && target != "portal" { Eng::Wf } else if caps["gsr"] == true && (caps["direct"] == true || target == "portal") { Eng::Gsr } else if caps["wf"] == true && target != "portal" { Eng::Wf } else if caps["gsr"] == true { return Err("Recording a screen directly needs the installed gpu-screen-recorder package; only the system's picker works now".into()) } else { return Err("Install gpu-screen-recorder first: sudo pacman -S gpu-screen-recorder".into()) };
    let container = if audio_only { match c["audioFormat"].as_str().unwrap_or("opus") { "opus" => "ogg", x => x } } else if gif { "mkv" } else { c["container"].as_str().unwrap_or("mp4") }; let mut a: Vec<String> = vec![]; macro_rules! add { ($($x:expr),*) => {{ $( a.push($x.to_string()); )* }} }
    let full = rect.map_or((o.pw, o.ph), |r| ((r[2] as f64 * o.scale) as i64, (r[3] as f64 * o.scale) as i64)); let fit = if lines > 0 && full.1 > lines { (even(full.0 as f64 * lines as f64 / full.1 as f64), lines) } else { (even(full.0 as f64), even(full.1 as f64)) }; let small = fit.1 < full.1 - 1;
    match eng {
        Eng::Gsr => {
            match target { "portal" => add!("-w", "portal"), "region" => { let r = rect.unwrap(); add!("-w", "region", "-region", format!("{}x{}+{}+{}", r[2], r[3], r[0], r[1])) } "all" if outs.len() > 1 => { let x0 = outs.iter().map(|o| o.x).min().unwrap_or(0); let y0 = outs.iter().map(|o| o.y).min().unwrap_or(0); add!("-w", outs.iter().map(|o| format!("{};x={};y={}", o.name, o.x - x0, o.y - y0)).collect::<Vec<_>>().join("|")) } _ => add!("-w", o.name) }
            add!("-f", fps, "-fm", if gif { "cfr" } else { "vfr" }, "-cursor", if c["recCursor"] == true { "yes" } else { "no" }, "-v", "no", "-c", container, "-exclude-metadata", "yes", "-fallback-cpu-encoding", "yes"); if small || target == "portal" && lines > 0 { add!("-s", format!("{}x{}", if target == "portal" { lines * 32 / 9 } else { fit.0 }, if target == "portal" { lines } else { fit.1 })) }
            match enc { "cpu" => add!("-encoder", "cpu", "-k", "h264"), "hevc" | "av1" if !gif => add!("-k", enc), _ => add!("-k", "h264") } if by_rate && !gif { add!("-bm", "vbr", "-q", kbps) } else { add!("-bm", "qp", "-q", if gif { "very_high" } else { c["level"].as_str().unwrap_or("high") }) }
            let l: Vec<String> = [(sys, &sd), (mic, &md)].iter().filter(|x| x.0).map(|x| if x.1.starts_with("default_") || x.1.starts_with("app:") { x.1.clone() } else { format!("device:{}", x.1) }).collect(); if c["tracks"] == true { for d in &l { add!("-a", d) } } else if !l.is_empty() { add!("-a", l.join("|")) } if !l.is_empty() { add!("-ac", "aac") }
        }
        Eng::Wf => {
            if sys && mic { return Err("This encoder records one sound source at a time. Switch one off, or choose another encoder".into()) } let g = rect.unwrap_or([o.x, o.y, o.w, o.h]); add!("-o", o.name, "-g", format!("{},{} {}x{}", g[0], g[1], g[2], g[3]), "-r", fps, "-y"); if c["recCursor"] != true { add!("--no-cursor") }
            let qp = match c["level"].as_str().unwrap_or("") { "medium" => 30, "very_high" => 21, "ultra" => 17, _ => 25 };
            match enc { "nvenc" => { add!("-c", "h264_nvenc", "-x", "yuv420p", "-p", "preset=p4"); if by_rate { add!("-p", format!("b={kbps}k")) } else { add!("-p", "rc=vbr", "-p", format!("cq={qp}"), "-p", "b=0") } if small { add!("-F", format!("scale={}:{}", fit.0, fit.1)) } }
                "cpu" => { add!("-c", "libx264", "-x", "yuv420p", "-p", "preset=veryfast"); if by_rate { add!("-p", format!("b={kbps}k")) } else { add!("-p", format!("crf={}", qp - 2)) } if small { add!("-F", format!("scale={}:{}", fit.0, fit.1)) } }
                _ => { let k = if enc == "hevc" || enc == "av1" { enc } else { "h264" }; add!("-c", format!("{k}_vaapi"), "-d", media::radeon(), "-b", 0); if by_rate { add!("-p", format!("b={kbps}k")) } else { add!("-p", "rc_mode=CQP", "-p", format!("qp={qp}")) } if small { add!("-F", format!("scale_vaapi=w={}:h={}:format=nv12", fit.0, fit.1)) } } }
            if sys || mic { add!(format!("--audio={}", pulse(if sys { &sd } else { &md })?), "-C", "aac") }
        }
        Eng::Ff => {
            add!("-hide_banner", "-loglevel", "error", "-nostdin", "-y"); let l: Vec<String> = [(sys, &sd), (mic, &md)].iter().filter(|x| x.0).map(|x| pulse(x.1)).collect::<Result<_, _>>()?; for d in &l { add!("-f", "pulse", "-i", d) } if l.len() == 2 { add!("-filter_complex", "amix=inputs=2:normalize=0:dropout_transition=0") }
            let rate = c["sampleRate"].as_str().unwrap_or("48000"); add!("-ar", if container == "ogg" { "48000" } else { rate }, "-ac", c["channels"].as_str().unwrap_or("2")); match container { "ogg" => add!("-c:a", "libopus", "-b:a", "160k"), "flac" => add!("-c:a", "flac"), "mp3" => add!("-c:a", "libmp3lame", "-q:a", "2"), _ => add!("-c:a", "pcm_s16le") } add!("-flush_packets", 1)
        }
    }
    let from = crate::shot::origin(rect.map(|r| r.map(|x| x as f64)), None); let audio = [(sys, "System"), (mic, "Microphone")].iter().filter(|x| x.0).map(|x| x.1).collect::<Vec<_>>().join(" + ");
    let mut info = json!({ "target": target, "gif": gif, "w": if audio_only { 0 } else { fit.0 }, "h": if audio_only { 0 } else { fit.1 }, "fps": if audio_only { 0 } else { fps }, "system": sys, "mic": mic, "audio": audio, "engine": format!("{eng:?}"), "encoder": match (eng, enc) { (Eng::Ff, _) => "sound", (Eng::Wf, "nvenc") => "NVENC on the RTX", (_, "cpu") => "x264 on the processor", _ => "Radeon" }, "output": o.name, "rect": rect, "app": from["app"], "workspace": from["workspace"], "display": o.name, "max": if gif { c["gifMax"].clone() } else { json!(0) } });
    // Countdown, shown by the small program that also draws the toolbar
    let n = q["countdown"].as_f64().or(c["countdown"].as_f64()).unwrap_or(0.0) as i64; { let mut s = core.st(); s.count = n; s.info = info.clone(); } core.live(); core.publish();
    for k in (1..=n).rev() { core.st().count = k; core.publish(); for _ in 0..10 { sleep(Duration::from_millis(100)); if core.st().phase != "counting" { return Err("Cancelled".into()) } } } { let mut s = core.st(); s.count = 0; s.phase = if target == "portal" { "asking" } else { "starting" }.into(); } core.publish(); if n > 0 { sleep(Duration::from_millis(120)) }
    info["type"] = json!(if gif { "GIF" } else if audio_only { "Audio" } else { "Recording" }); let final_name = crate::unused(&folder, &crate::name(c["recName"].as_str().unwrap_or(""), &info), container);
    let work = core.cache.join("parts"); let _ = std::fs::create_dir_all(&work); let id = format!("{:.0}", now() * 1000.0); let file = if gif { work.join(format!("{id}.mkv")) } else { final_name }; let sock = core.rt.join(format!("gsr-{id}.sock")); let log = core.rt.join(format!("rec-{id}.log"));
    let first = if eng == Eng::Gsr { file.clone() } else { work.join(format!("{id}-0.{container}")) }; if eng == Eng::Gsr { a.extend(["-ipc".into(), sock.to_string_lossy().into_owned()]) }
    let mut child = spawn(eng, &a, &first, &log)?; let t = now(); let wait = if target == "portal" { 120.0 } else { 8.0 };
    loop { // it runs once the file grows
        sleep(Duration::from_millis(40)); if begun(eng, &first, &log) { break } if let Ok(Some(_)) = child.try_wait() { return Err(why(&log)) }
        if core.st().phase == "cancel" || now() - t > wait { let _ = child.kill(); let _ = child.wait(); let _ = std::fs::remove_file(&first); return Err(if now() - t > wait { "The recorder did not start".into() } else { "Cancelled".into() }) }
    }
    if sys || mic { heard(child.id()) }
    { let mut s = core.st(); s.phase = "recording".into(); s.info = info.clone(); s.rec = Some(Rec { eng, gif, file, args: a, parts: vec![first], child, sock, log, info: info.clone(), ran: 0.0, since: Some(now()), muted: vec![], ending: false }); } core.publish(); let k = core.clone(); std::thread::spawn(move || watch(k)); Ok(info)
}
fn spawn(eng: Eng, a: &[String], file: &Path, log: &Path) -> Result<Child, String> {
    let l = std::fs::File::create(log).map_err(|e| e.to_string())?; let mut c = Command::new(tool(match eng { Eng::Gsr => "gpu-screen-recorder", Eng::Wf => "wf-recorder", Eng::Ff => "ffmpeg" }).ok_or("The recorder is not installed")?); c.args(a); match eng { Eng::Gsr => { c.arg("-o").arg(file); } Eng::Wf => { c.arg("-f").arg(file); } Eng::Ff => { c.arg(file); } }
    if eng == Eng::Wf { c.env("LIBVA_DRIVER_NAME", "radeonsi"); } c.env("PULSE_PROP", UNKEPT).stdin(Stdio::null()).stdout(Stdio::null()).stderr(l).spawn().map_err(|e| format!("The recorder does not start: {e}"))
}
/// A still picture can stay in the buffer for seconds, so wf-recorder's own word counts too
fn begun(eng: Eng, f: &Path, log: &Path) -> bool { std::fs::metadata(f).is_ok_and(|m| m.len() > 0) || eng == Eng::Wf && std::fs::read_to_string(log).is_ok_and(|t| t.contains("Output #0")) }
fn why(log: &Path) -> String { let t = std::fs::read_to_string(log).unwrap_or_default(); let l = t.lines().rev().find(|l| l.to_lowercase().contains("error") || l.to_lowercase().contains("fail")).or(t.lines().rev().find(|l| !l.trim().is_empty())).unwrap_or("The recorder ended without a reason"); l.trim_start_matches("gsr ").trim_start_matches("error: ").chars().take(300).collect() }
fn end(c: &mut Child, secs: f64) { unsafe { libc::kill(c.id() as i32, libc::SIGINT) }; let t = now(); while now() - t < secs { if let Ok(Some(_)) = c.try_wait() { return } sleep(Duration::from_millis(25)) } let _ = c.kill(); let _ = c.wait(); }
pub fn tell(sock: &Path, name: &str, data: Value) -> Result<Value, String> {
    let mut s = std::os::unix::net::UnixStream::connect(sock).map_err(|_| "The recorder does not answer")?; let _ = s.set_read_timeout(Some(Duration::from_secs(20))); writeln!(s, "{}", json!({ "id": 1, "name": name, "data": data })).map_err(|e| e.to_string())?;
    let mut l = String::new(); BufReader::new(s).read_line(&mut l).map_err(|e| e.to_string())?; let v: Value = serde_json::from_str(&l).map_err(|e| e.to_string())?; if v["result"] == "ok" { Ok(v["data"].clone()) } else { Err(v["data"].as_str().unwrap_or("The recorder refused").into()) }
}
/// Once a second while recording: is it alive, how large is the file, is there room left
fn watch(core: Arc<Core>) {
    loop {
        sleep(Duration::from_millis(1000)); let mut s = core.st(); let Some(r) = s.rec.as_mut() else { return }; if r.ending { return } let gone = r.since.is_some() && matches!(r.child.try_wait(), Ok(Some(_))); let long = r.gif && r.elapsed() >= r.info["max"].as_f64().unwrap_or(30.0); let dir = r.file.parent().map(PathBuf::from).unwrap_or_default(); drop(s);
        let low = crate::free(&dir) < 3e8; if gone || long || low { if low { core.fail("Recording stopped", "The disk is nearly full. What was recorded is saved") } else if gone { core.fail("The recorder ended by itself", "What it wrote until then is saved") } let _ = stop(&core, false); return } core.publish();
    }
}
pub fn pause(core: &Arc<Core>, on: Option<bool>) -> Result<Value, String> {
    let mut s = core.st(); let paused = s.phase == "paused"; let r = s.rec.as_mut().ok_or("Nothing is being recorded")?; let want = on.unwrap_or(!paused); if want == paused { return Ok(json!(want)) }
    if r.eng == Eng::Gsr { tell(&r.sock, "set-paused", json!(want))? ; }
    else if want { end(&mut r.child, 10.0) }
    else { let f = r.file.with_file_name(""); let _ = f; let p = r.parts[0].to_string_lossy().replace("-0.", &format!("-{}.", r.parts.len())); let p = PathBuf::from(p); r.child = spawn(r.eng, &r.args, &p, &r.log)?; let t = now(); while !begun(r.eng, &p, &r.log) { if now() - t > 6.0 { return Err(why(&r.log)) } sleep(Duration::from_millis(30)) } r.parts.push(p) }
    if want { r.ran = r.elapsed(); r.since = None } else { r.since = Some(now()) } s.phase = if want { "paused" } else { "recording" }.into(); let m: Vec<String> = s.rec.as_ref().unwrap().muted.clone(); drop(s); if !want { for w in m { let _ = mute(core, &w, Some(true)); } } core.publish(); Ok(json!(want))
}
fn family(pid: u32) -> Vec<String> { let mut l = vec![pid.to_string()]; let mut i = 0; while i < l.len() { if let Ok(t) = std::fs::read_to_string(format!("/proc/{0}/task/{0}/children", l[i])) { l.extend(t.split_whitespace().map(String::from)) } i += 1 } l }
/// PipeWire remembers a mute for each program and would start its next recording silent. It must not learn ours, and what it
/// already knows is lifted when a recorder starts.
const UNKEPT: &str = "state.restore-props=false state.restore-target=false";
fn heard(pid: u32) { std::thread::spawn(move || for _ in 0..12 { let l: Vec<Value> = out("pactl", &["-f", "json", "list", "source-outputs"]).and_then(|t| serde_json::from_str(&t).ok()).unwrap_or_default(); let mine = family(pid); let l: Vec<&Value> = l.iter().filter(|o| o["properties"]["application.process.id"].as_str().is_some_and(|p| mine.iter().any(|m| m == p))).collect(); if !l.is_empty() { for o in l { if o["mute"] == true { let _ = out("pactl", &["set-source-output-mute", &o["index"].to_string(), "0"]); } } return } sleep(Duration::from_millis(60)) }); }
/// Silences only what the recorder hears, never the device itself
pub fn mute(core: &Arc<Core>, what: &str, on: Option<bool>) -> Result<Value, String> {
    if !["mic", "system"].contains(&what) { return Err("mic or system?".into()) } let (pid, was) = { let s = core.st(); let r = s.rec.as_ref().ok_or("Nothing is being recorded")?; if r.info[what] != true { return Err("This source is not part of the recording".into()) } (r.child.id(), r.muted.iter().any(|m| m == what)) }; let on = on.unwrap_or(!was);
    let src = sources(); let l: Vec<Value> = out("pactl", &["-f", "json", "list", "source-outputs"]).and_then(|t| serde_json::from_str(&t).ok()).unwrap_or_default(); let mine = family(pid); let mut n = 0;
    for o in l.iter().filter(|o| o["properties"]["application.process.id"].as_str().is_some_and(|p| mine.iter().any(|m| m == p))) { let name = src.iter().find(|s| s["index"] == o["source"]).and_then(|s| s["name"].as_str()).unwrap_or(""); if name.ends_with(".monitor") == (what == "system") { if out("pactl", &["set-source-output-mute", &o["index"].to_string(), if on { "1" } else { "0" }]).is_some() { n += 1 } } }
    if n == 0 { return Err("The recorder's sound stream was not found".into()) } { let mut s = core.st(); if let Some(r) = s.rec.as_mut() { r.muted.retain(|m| m != what); if on { r.muted.push(what.into()) } } } core.publish(); Ok(json!(on))
}
pub fn stop(core: &Arc<Core>, cancel: bool) -> Result<Value, String> {
    { let mut s = core.st(); if s.phase == "counting" { s.phase = "cancel".into(); return Ok(Value::Null) } if s.phase == "asking" || s.phase == "starting" { s.phase = "cancel".into(); return Ok(Value::Null) } let r = s.rec.as_mut().ok_or("Nothing is being recorded")?; if r.ending { return Err("It is already being saved".into()) } r.ending = true; r.ran = r.elapsed(); r.since = None; s.phase = "saving".into(); } core.publish();
    let mut r = core.st().rec.take().unwrap(); end(&mut r.child, 40.0); let _ = std::fs::remove_file(&r.sock); let done = |core: &Arc<Core>| { { let mut s = core.st(); s.phase = "idle".into(); s.info = Value::Null; } core.publish() };
    if cancel { for p in r.parts.iter().chain([&r.file]) { let _ = std::fs::remove_file(p); } done(core); return Ok(Value::Null) }
    let res = (|| -> Result<Value, String> {
        if r.eng != Eng::Gsr { let good: Vec<&PathBuf> = r.parts.iter().filter(|p| std::fs::metadata(p).is_ok_and(|m| m.len() > 0)).collect(); if good.is_empty() { return Err(why(&r.log)) } if good.len() == 1 { media::shift(good[0], &r.file)? } else { media::join(&good, &r.file)? } for p in &r.parts { let _ = std::fs::remove_file(p); } }
        if !std::fs::metadata(&r.file).is_ok_and(|m| m.len() > 0) { return Err(why(&r.log)) } if r.gif { let v = media::gif(core, &r.file, &json!({}), &r.info); if v.is_ok() { let _ = std::fs::remove_file(&r.file); } return v } add(core, &r.file, "record", &r.info)
    })(); let _ = std::fs::remove_file(&r.log); done(core);
    match res { Ok(v) => { core.last(&v); let id = v["id"].as_i64().unwrap_or(0); core.done(if r.gif { "GIF saved" } else { "Recording saved" }, &format!("{}, {}", crate::clock(v["duration"].as_f64().unwrap_or(0.0)), crate::bytes(v["size"].as_f64().unwrap_or(0.0))), Some(id), &[("open", "Open"), ("library", "In the library"), ("reveal", "Show in folder")]); let k = core.clone(); let w = if r.gif { "gif" } else { "record" }; std::thread::spawn(move || flow::fire(&k, w, id)); Ok(v) } Err(e) => { core.fail("The recording could not be saved", &e); Err(e) } }
}
pub fn add(core: &Arc<Core>, f: &Path, kind: &str, i: &Value) -> Result<Value, String> {
    let m = media::probe(f)?; let kind = if kind == "record" && m["w"].is_null() { "audio" } else { kind };
    let v = json!({ "path": f, "kind": kind, "created": now(), "w": m["w"], "h": m["h"], "duration": m["duration"], "fps": m["fps"], "size": m["size"], "audio": i["audio"], "app": i["app"], "workspace": i["workspace"], "display": i["display"] });
    let id = { let d = core.db(); db::insert(&d, &v).map_err(|e| e.to_string())? }; let _ = media::thumb(core, id); core.changed(); db::one(&core.db(), id).ok_or("lost".into())
}

pub fn replay(core: &Arc<Core>, on: bool) -> Result<Value, String> {
    if !on { let r = core.st().replay.take(); if let Some(mut r) = r { end(&mut r.child, 5.0); let _ = std::fs::remove_file(&r.sock); core.publish() } return Ok(Value::Null) }
    if core.st().replay.is_some() { return Err("Instant replay is already on".into()) } let c = core.conf(); if core.caps()["gsr"] != true || core.caps()["direct"] != true { return Err("Instant replay needs the installed gpu-screen-recorder package".into()) } let g = tool("gpu-screen-recorder").unwrap();
    let (secs, kbps) = (c["replaySecs"].as_f64().unwrap_or(30.0), c["replayKbps"].as_f64().unwrap_or(12000.0)); let mb = secs * (kbps + 160.0) / 8000.0; let most = c["replayMb"].as_f64().unwrap_or(500.0); if mb > most { return Err(format!("{secs:.0} seconds at this quality need {mb:.0} MB of memory; your limit is {most:.0} MB")) }
    let o = hypr::outputs().into_iter().find(|o| o.focused).ok_or("There is no screen")?; let dir = core.rec_dir()?; let id = format!("{:.0}", now() * 1000.0); let sock = core.rt.join(format!("replay-{id}.sock")); let log = core.rt.join("replay.log");
    let fps = (c["replayFps"].as_f64().unwrap_or(60.0)).min(o.hz.round()); let mut a: Vec<String> = ["-w", &o.name, "-f", &fps.to_string(), "-r", &format!("{secs:.0}"), "-c", "mp4", "-k", "h264", "-bm", "cbr", "-q", &format!("{kbps:.0}"), "-replay-storage", "ram", "-v", "no", "-exclude-metadata", "yes", "-ipc", &sock.to_string_lossy()].iter().map(|s| s.to_string()).collect();
    let h = c["replayHeight"].as_f64().unwrap_or(0.0) as i64; if h > 0 && h < o.ph { a.extend(["-s".into(), format!("{}x{h}", even(o.pw as f64 * h as f64 / o.ph as f64))]) } let l: Vec<&str> = [(c["replaySystem"] == true, "default_output"), (c["replayMic"] == true, "default_input")].iter().filter(|x| x.0).map(|x| x.1).collect(); if !l.is_empty() { a.extend(["-a".into(), l.join("|"), "-ac".into(), "aac".into()]) }
    let mut child = Command::new(g).args(&a).arg("-o").arg(&dir).env("PULSE_PROP", UNKEPT).stdin(Stdio::null()).stdout(Stdio::null()).stderr(std::fs::File::create(&log).map_err(|e| e.to_string())?).spawn().map_err(|e| e.to_string())?; let t = now(); while !sock.exists() { if let Ok(Some(_)) = child.try_wait() { return Err(why(&log)) } if now() - t > 8.0 { let _ = child.kill(); let _ = child.wait(); return Err("The recorder did not start".into()) } sleep(Duration::from_millis(40)) }
    if !l.is_empty() { heard(child.id()) } core.st().replay = Some(Replay { child, sock, secs, since: now(), info: json!({ "secs": secs, "mb": mb, "system": c["replaySystem"], "mic": c["replayMic"], "display": o.name, "audio": l.join(" + ").replace("default_output", "System").replace("default_input", "Microphone") }) }); core.publish(); let k = core.clone();
    std::thread::spawn(move || loop { sleep(Duration::from_secs(2)); let mut s = k.st(); let Some(r) = s.replay.as_mut() else { return }; if r.sock != k.rt.join(format!("replay-{id}.sock")) { return } if let Ok(Some(_)) = r.child.try_wait() { s.replay = None; drop(s); k.fail("Instant replay stopped", &why(&k.rt.join("replay.log"))); k.publish(); return } }); Ok(json!(true))
}
pub fn save(core: &Arc<Core>, secs: Option<f64>) -> Result<Value, String> {
    let (sock, info, have, all) = { let s = core.st(); let r = s.replay.as_ref().ok_or("Instant replay is off. Switch it on first")?; (r.sock.clone(), r.info.clone(), now() - r.since, r.secs) }; if have < 1.0 { return Err("The replay has only just started".into()) }
    let d = match secs { Some(s) if s < all && s >= 1.0 => json!({ "seconds": s.round() }), _ => json!({}) }; let p = tell(&sock, "save-replay", d)?; let old = PathBuf::from(p.as_str().ok_or("The recorder did not say where the replay is")?); let c = core.conf(); let mut i = info; i["type"] = json!("Replay"); let n = crate::name(&c["recName"].as_str().unwrap_or("").replace("Recording", "Replay"), &i); let new = crate::unused(&core.rec_dir()?, &n, "mp4"); let f = if std::fs::rename(&old, &new).is_ok() { new } else { old };
    let v = add(core, &f, "replay", &i)?; core.last(&v); let id = v["id"].as_i64().unwrap_or(0); core.done("Replay saved", &format!("The last {}", crate::clock(v["duration"].as_f64().unwrap_or(0.0))), Some(id), &[("open", "Open"), ("reveal", "Show in folder")]); let k = core.clone(); std::thread::spawn(move || flow::fire(&k, "replay", id)); Ok(v)
}
