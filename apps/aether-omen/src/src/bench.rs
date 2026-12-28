//! Measurements and load. Runs as a program of its own (`aether-omen worker ...`), so that the service stays small and the
//! stop button only has to end it. One JSON line for each step; the last one has "done".
use crate::json::{nums, J};
use crate::{obj, os};
use std::fs;
use std::hint::black_box;
use std::io::Write;
use std::os::unix::fs::{FileExt, OpenOptionsExt};
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering::Relaxed};
use std::sync::Arc;
use std::time::{Duration, Instant};

/// id, name, how it is measured, about how many seconds, unit of the main figure
pub const TESTS: [(&str, &str, &str, f64, &str); 11] = [
    ("cpu1", "Processor, one thread", "Integer mixing, 48x48 matrix products and sorting, in equal turns. Three rounds of 4 seconds on one thread; the middle one counts.", 12.0, "units/s"),
    ("cpuN", "Processor, all threads", "The same work on every thread at once. Three rounds of 4 seconds; the middle one counts.", 12.0, "units/s"),
    ("sustain", "Processor, sustained", "All threads for 90 seconds. Compares the last 15 seconds with the first 5: how much speed is left once it is hot.", 90.0, "% kept"),
    ("gpuNv", "RTX", "An offscreen OpenGL scene of 1920x1080 with 96 rounds of arithmetic for each pixel, on the NVIDIA card. Every frame is finished before it counts.", 12.0, "frames/s"),
    ("gpuAmd", "Radeon", "The same scene on the Radeon 780M. It also draws your desktop, so close other windows for a steady figure.", 12.0, "frames/s"),
    ("memory", "Memory bandwidth and delay", "Reads, writes and copies 256 MiB blocks with 8 threads; the best of 5 passes. The delay comes from jumping through 128 MiB in random order.", 10.0, "GB/s"),
    ("memcheck", "Memory under pressure", "Fills up to 40 % of the available memory, at most 4 GiB, with patterns, reads them back and watches the kernel's pressure figures.", 15.0, "GiB checked"),
    ("disk", "Storage", "A 1 GiB file in your cache folder, past the page cache (O_DIRECT). In order: 1 MiB blocks, 4 at a time. Random: 4 KiB blocks, 1 and 32 at a time. Writes about 2 GB and removes the file.", 25.0, "MB/s"),
    ("ping", "Network delay and loss", "60 pings each to your router and to 1.1.1.1 (Cloudflare). Lost ones are waited for, 1.5 seconds each.", 15.0, "ms"),
    ("speed", "Network throughput", "Downloads from and uploads to speed.cloudflare.com for up to 8 seconds each with curl.", 18.0, "Mbit/s"),
    ("stress", "Load test", "Keeps the processor, the RTX or both busy for the time you choose.", 0.0, "")];

fn say(j: J) { let mut o = std::io::stdout().lock(); if o.write_all((j.text() + "\n").as_bytes()).and_then(|_| o.flush()).is_err() { std::process::exit(0) } }
fn step(p: f64, note: &str, v: Option<f64>, unit: &str) { say(obj! { "progress" => p.clamp(0.0, 1.0), "note" => note, "value" => v, "unit" => unit }) }
fn fail(e: &str) -> i32 { say(obj! { "done" => true, "error" => e }); 1 }
fn threads() -> usize { std::thread::available_parallelism().map_or(8, |n| n.get()) }
fn part(name: &str, v: f64, unit: &str) -> J { obj! { "name" => name, "value" => v, "unit" => unit } }

/// One unit of work; the result depends on all of it, so the compiler cannot leave any out
fn unit(seed: u64) -> u64 {
    let mut x = seed | 1; let mut h = 0u64; for i in 0..60_000u64 { x ^= x << 13; x ^= x >> 7; x ^= x << 17; h = h.rotate_left(23).wrapping_mul(0x9e37_79b9_7f4a_7c15) ^ x.wrapping_add(i) }
    const N: usize = 48; let mut a = [0f64; N * N]; let mut b = [0f64; N * N]; for i in 0..N * N { a[i] = ((i as u64 ^ h) & 255) as f64 / 64.0; b[i] = ((i as u64 + h) & 127) as f64 / 32.0 } let mut c = [0f64; N * N]; for i in 0..N { for k in 0..N { let v = a[i * N + k]; for j in 0..N { c[i * N + j] += v * b[k * N + j] } } }
    let mut v: Vec<u32> = (0..4096u32).map(|i| (h.wrapping_mul(i as u64 + 1) >> 32) as u32).collect(); v.sort_unstable(); h ^ (c.iter().sum::<f64>() as u64) ^ v[2048] as u64
}
/// Units per second on `n` threads
fn work(n: usize, secs: f64, mut each: impl FnMut(f64, f64)) -> f64 {
    let stop = Arc::new(AtomicBool::new(false)); let count = Arc::new(AtomicU64::new(0)); let h: Vec<_> = (0..n).map(|i| { let (s, c) = (stop.clone(), count.clone()); std::thread::spawn(move || { let mut k = i as u64 * 7919 + 1; while !s.load(Relaxed) { k = black_box(unit(black_box(k))); c.fetch_add(1, Relaxed); } }) }).collect();
    let t = Instant::now(); let (mut at, mut was) = (0.0, 0); while t.elapsed().as_secs_f64() < secs { std::thread::sleep(Duration::from_millis(500)); let (a, c) = (t.elapsed().as_secs_f64(), count.load(Relaxed)); each(a, (c - was) as f64 / (a - at)); at = a; was = c } let r = count.load(Relaxed) as f64 / t.elapsed().as_secs_f64(); stop.store(true, Relaxed); for h in h { let _ = h.join(); } r
}
fn cpu(n: usize) -> i32 {
    let mut r: Vec<f64> = (0..3).map(|i| work(n, 4.0, |t, v| step((i as f64 * 4.0 + t) / 12.0, &format!("Round {} of 3", i + 1), Some(v), "units/s"))).collect(); let all = r.clone(); r.sort_by(f64::total_cmp);
    say(obj! { "done" => true, "value" => r[1], "spread" => 100.0 * (r[2] - r[0]) / r[1], "parts" => all.iter().enumerate().map(|(i, v)| part(&format!("Round {}", i + 1), *v, "units/s")).collect::<Vec<_>>(), "threads" => n as f64 }); 0
}
fn sustain(secs: f64) -> i32 {
    let mut v = vec![]; work(threads(), secs, |t, r| { v.push((t, r)); step(t / secs, "All threads busy", Some(r), "units/s") }); let mean = |a: f64, b: f64| { let l: Vec<f64> = v.iter().filter(|x| x.0 >= a && x.0 <= b).map(|x| x.1).collect(); l.iter().sum::<f64>() / l.len().max(1) as f64 }; let (first, last) = (mean(0.0, 5.0), mean(secs - 15.0, secs + 1.0));
    say(obj! { "done" => true, "value" => 100.0 * last / first, "parts" => vec![part("First 5 seconds", first, "units/s"), part("Last 15 seconds", last, "units/s")], "curve" => nums(&v.iter().map(|x| x.1).collect::<Vec<_>>()) }); 0
}

struct Block { p: *mut u8, l: std::alloc::Layout } unsafe impl Send for Block {} unsafe impl Sync for Block {}
impl Block { fn new(n: usize) -> Block { let l = std::alloc::Layout::from_size_align(n, 4096).unwrap(); let p = unsafe { std::alloc::alloc_zeroed(l) }; if p.is_null() { std::process::exit(3) } Block { p, l } }
    #[allow(clippy::mut_from_ref)] fn words(&self) -> &mut [u64] { unsafe { std::slice::from_raw_parts_mut(self.p as *mut u64, self.l.size() / 8) } } #[allow(clippy::mut_from_ref)] fn bytes(&self) -> &mut [u8] { unsafe { std::slice::from_raw_parts_mut(self.p, self.l.size()) } } }
impl Drop for Block { fn drop(&mut self) { unsafe { std::alloc::dealloc(self.p, self.l) } } }
fn noise(b: &mut [u64], mut x: u64) { for w in b { x ^= x << 13; x ^= x >> 7; x ^= x << 17; *w = x } }
fn available() -> f64 { crate::hw::text("/proc/meminfo").and_then(|t| t.lines().find_map(|l| l.strip_prefix("MemAvailable:")?.trim().split(' ').next()?.parse::<f64>().ok())).unwrap_or(0.0) * 1024.0 }
fn memory() -> i32 {
    const T: usize = 8; const M: usize = 256 << 20; if available() < 1.6e9 { return fail("Too little free memory for a fair measurement: about 1.5 GB is needed") } let (a, b) = (Block::new(M), Block::new(M)); noise(a.words(), 88172645463325252); noise(b.words(), 1234567); let mut best = [0f64; 3]; let names = ["Reading", "Writing", "Copying"];
    for round in 0..5 { for (k, name) in names.iter().enumerate() { let t = Instant::now(); std::thread::scope(|s| { for (x, y) in a.words().chunks(M / 8 / T).zip(b.words().chunks_mut(M / 8 / T)) { s.spawn(move || match k { 0 => { let mut l = [0u64; 8]; for c in x.chunks_exact(8) { for i in 0..8 { l[i] = l[i].wrapping_add(c[i]) } } black_box(l); } 1 => { y.fill(black_box(round as u64 + 1)); black_box(&y[0]); } _ => { y.copy_from_slice(x); black_box(&y[0]); } }); } });
        let v = M as f64 / t.elapsed().as_secs_f64() / 1e9; best[k] = best[k].max(v); step((round * 3 + k) as f64 / 20.0, name, Some(v), "GB/s") } } drop(b);
    // A single random ring through the block, one 64-byte line at a time
    let n = (128 << 20) / 64; let w = a.words(); let mut order: Vec<u32> = (0..n as u32).collect(); let mut x = 0x2545f4914f6cdd1du64; for i in (1..n).rev() { x ^= x << 13; x ^= x >> 7; x ^= x << 17; order.swap(i, (x % (i as u64 + 1)) as usize) } for i in 0..n { w[order[i] as usize * 8] = order[(i + 1) % n] as u64 * 8 } drop(order);
    step(0.85, "Delay", None, "ns"); let t = Instant::now(); let mut p = 0usize; for _ in 0..12_000_000 { p = w[p] as usize } black_box(p); let ns = t.elapsed().as_secs_f64() * 1e9 / 12e6;
    say(obj! { "done" => true, "value" => best[0], "parts" => vec![part("Reading", best[0], "GB/s"), part("Writing", best[1], "GB/s"), part("Copying", best[2], "GB/s"), part("Delay", ns, "ns")] }); 0
}
fn psi() -> f64 { crate::hw::text("/proc/pressure/memory").and_then(|t| t.lines().next()?.split("total=").nth(1)?.parse::<f64>().ok()).unwrap_or(f64::NAN) }
fn memcheck() -> i32 {
    let size = ((available() * 0.4).min(4.0 * 1073741824.0) as usize) & !((64 << 20) - 1); if size < 256 << 20 { return fail("Too little free memory to test without disturbing you") } let before = psi(); let t = Instant::now(); let n = size / (64 << 20); let mut blocks = vec![]; let mut wrong = 0u64;
    for i in 0..n { if available() < 700e6 { break } let b = Block::new(64 << 20); noise(b.words(), i as u64 * 7919 + 3); blocks.push(b); step(0.5 * i as f64 / n as f64, "Filling", Some(blocks.len() as f64 / 16.0), "GiB") } let k = blocks.len();
    for (i, b) in blocks.iter().enumerate() { let mut x = i as u64 * 7919 + 3; for w in b.words().iter() { x ^= x << 13; x ^= x >> 7; x ^= x << 17; if *w != x { wrong += 1 } } step(0.5 + 0.5 * i as f64 / k as f64, "Reading back", Some(i as f64 / 16.0), "GiB") }
    say(obj! { "done" => true, "value" => k as f64 / 16.0, "parts" => vec![part("Wrong values", wrong as f64, ""), part("Time others waited for memory", (psi() - before) / 1000.0, "ms"), part("Took", t.elapsed().as_secs_f64(), "s")] }); 0
}
fn disk() -> i32 {
    const SIZE: u64 = 1 << 30; const BIG: usize = 1 << 20; let d = crate::home("XDG_CACHE_HOME", ".cache"); let _ = fs::create_dir_all(&d); let p = d.join("benchmark.tmp"); let _ = fs::remove_file(&p); struct Gone(std::path::PathBuf); impl Drop for Gone { fn drop(&mut self) { let _ = fs::remove_file(&self.0); } }
    if crate::hw::space(&d.to_string_lossy()).is_none_or(|s| s.1 < 6e9) { return fail("At least 6 GB of free space are needed") } let make = fs::OpenOptions::new().create_new(true).write(true).open(&p); let Ok(f) = make else { return fail("The test file cannot be written") }; let _g = Gone(p.clone()); os::no_cow(&f); drop(f);
    let Ok(f) = fs::OpenOptions::new().read(true).write(true).custom_flags(0o40000).open(&p) else { return fail("This file system does not allow direct access, so the figures would be those of the memory") }; let bad = AtomicBool::new(false);
    // (name, block, how many at once, seconds at most, writing, random)
    let run = |k: usize, name: &str, block: usize, n: u64, secs: f64, write: bool, random: bool| -> (f64, f64, Vec<f64>) { let ops = AtomicU64::new(0); let most = SIZE / block as u64; let t = Instant::now(); let mut lat: Vec<f64> = std::thread::scope(|s| { let h: Vec<_> = (0..n).map(|i| { let (f, ops, bad) = (&f, &ops, &bad); s.spawn(move || { let b = Block::new(block); noise(b.words(), i + 99); let mut x = i * 104729 + 7; let mut l = vec![]; loop { let c = ops.fetch_add(1, Relaxed); if (!random && c >= most) || t.elapsed().as_secs_f64() > secs || bad.load(Relaxed) { ops.fetch_sub(1, Relaxed); break } x ^= x << 13; x ^= x >> 7; x ^= x << 17; let at = if random { x % most } else { c } * block as u64; let q = Instant::now(); let r = if write { f.write_all_at(b.bytes(), at) } else { f.read_exact_at(b.bytes(), at) }; if r.is_err() { bad.store(true, Relaxed) } l.push(q.elapsed().as_secs_f64() * 1e6) } l }) }).collect(); h.into_iter().flat_map(|h| h.join().unwrap_or_default()).collect() }); if write { let _ = f.sync_data(); } let e = t.elapsed().as_secs_f64(); let c = ops.load(Relaxed) as f64; lat.sort_by(f64::total_cmp); let r = (c * block as f64 / e / 1e6, c / e, lat); step((k + 1) as f64 / 6.0, name, Some(if random { r.1 } else { r.0 }), if random { "IOPS" } else { "MB/s" }); r };
    step(0.02, "Writing in order", None, ""); let sw = run(0, "Writing in order", BIG, 4, 20.0, true, false); let sr = run(1, "Reading in order", BIG, 4, 10.0, false, false); let r1 = run(2, "Random reading, one at a time", 4096, 1, 4.0, false, true); let rn = run(3, "Random reading, 32 at a time", 4096, 32, 4.0, false, true); let w1 = run(4, "Random writing, one at a time", 4096, 1, 3.0, true, true); let wn = run(5, "Random writing, 32 at a time", 4096, 32, 3.0, true, true);
    if bad.load(Relaxed) { return fail("The drive returned an error while reading or writing the test file") } let mid = |l: &Vec<f64>, q: f64| l.get((l.len() as f64 * q) as usize).copied().unwrap_or(f64::NAN);
    say(obj! { "done" => true, "value" => sr.0, "parts" => vec![part("Reading in order", sr.0, "MB/s"), part("Writing in order", sw.0, "MB/s"), part("Random reading, 1 at a time", r1.1, "IOPS"), part("Random reading, 32 at a time", rn.1, "IOPS"), part("Random writing, 1 at a time", w1.1, "IOPS"), part("Random writing, 32 at a time", wn.1, "IOPS"), part("Reading delay, typical", mid(&r1.2, 0.5), "µs"), part("Reading delay, slowest 1 %", mid(&r1.2, 0.99), "µs")] }); 0
}
fn ping() -> i32 {
    let gw = crate::hw::gateway(); let to = [("Router", gw), ("1.1.1.1", Some(std::net::Ipv4Addr::new(1, 1, 1, 1)))]; let mut parts = vec![]; let mut main = f64::NAN; let n = 60;
    for (k, (name, ip)) in to.iter().enumerate() { let Some(ip) = ip else { continue }; let mut v = vec![]; for i in 0..n { let r = crate::hw::ping(*ip); if let Some(ms) = r { v.push(ms) } step((k * n + i) as f64 / (2 * n) as f64, &format!("Asking {name}"), r, "ms"); std::thread::sleep(Duration::from_millis(80)) }
        let lost = 100.0 * (n - v.len()) as f64 / n as f64; let jit = v.windows(2).map(|w| (w[1] - w[0]).abs()).sum::<f64>() / v.len().saturating_sub(1).max(1) as f64; v.sort_by(f64::total_cmp); let mid = v.get(v.len() / 2).copied().unwrap_or(f64::NAN); main = mid; parts.push(part(&format!("{name}, typical"), mid, "ms")); parts.push(part(&format!("{name}, varies by"), jit, "ms")); parts.push(part(&format!("{name}, lost"), lost, "%")) }
    if parts.is_empty() { return fail("There is no network connection") } say(obj! { "done" => true, "value" => main, "parts" => parts }); 0
}
fn speed() -> i32 {
    let curl = |a: &[&str], input: bool| -> Option<f64> { let mut c = std::process::Command::new("curl"); c.args(["-q", "-sS", "--max-time", "8", "-o", "/dev/null", "-w", "%{speed_download} %{speed_upload} %{size_download} %{size_upload}"]).args(a).stderr(std::process::Stdio::null()).stdout(std::process::Stdio::piped()); c.stdin(if input { std::process::Stdio::from(fs::File::open("/dev/zero").ok()?) } else { std::process::Stdio::null() }); let o = c.output().ok()?; let t = String::from_utf8_lossy(&o.stdout).into_owned(); let v: Vec<f64> = t.split(' ').filter_map(|x| x.parse().ok()).collect(); let i = input as usize; if *v.get(i + 2)? < 1e5 { return None } Some(v[i] * 8.0 / 1e6) };
    step(0.05, "Downloading", None, "Mbit/s"); let Some(d) = curl(&["https://speed.cloudflare.com/__down?bytes=1000000000"], false).or_else(|| curl(&["https://speed.cloudflare.com/__down?bytes=50000000"], false)) else { return fail("speed.cloudflare.com did not answer") }; step(0.5, "Uploading", Some(d), "Mbit/s"); let u = curl(&["-X", "POST", "-H", "Content-Type: application/octet-stream", "-H", "Expect:", "-T", "-", "https://speed.cloudflare.com/__up"], true);
    let mut parts = vec![part("Download", d, "Mbit/s")]; if let Some(u) = u { parts.push(part("Upload", u, "Mbit/s")) } say(obj! { "done" => true, "value" => d, "parts" => parts }); 0
}

pub fn worker(a: &[&str]) -> i32 {
    match a { ["cpu1"] => cpu(1), ["cpuN"] => cpu(threads()), ["sustain"] => sustain(90.0), ["gpuNv"] => gpu(true, 12.0, true), ["gpuAmd"] => gpu(false, 12.0, true), ["memory"] => memory(), ["memcheck"] => memcheck(), ["disk"] => disk(), ["ping"] => ping(), ["speed"] => speed(),
        ["stress", what, secs] => { let s = secs.parse::<f64>().unwrap_or(60.0).clamp(10.0, 1800.0); let g = matches!(*what, "gpu" | "both").then(|| std::thread::spawn(move || gpu(true, s, false))); if matches!(*what, "cpu" | "both") { work(threads(), s, |t, r| step(t / s, "Processor busy", Some(r), "units/s")); } let r = g.map_or(0, |g| g.join().unwrap_or(1)); if r == 0 { say(obj! { "done" => true, "value" => s, "parts" => Vec::<J>::new() }) } r }
        _ => { eprintln!("no such test"); 2 } }
}
fn gpu(nv: bool, secs: f64, score: bool) -> i32 {
    match crate::gl::Scene::new(nv) { Err(e) => fail(&e), Ok(mut s) => { let warm = Instant::now(); while warm.elapsed().as_secs_f64() < 1.0 { s.frame() } let t = Instant::now(); let mut n = 0u64; let mut times = vec![]; let mut said = 0.0; let mut was = 0; let mut rounds = vec![];
        loop { let q = Instant::now(); s.frame(); n += 1; if score { times.push(q.elapsed().as_secs_f64() * 1000.0) } let e = t.elapsed().as_secs_f64(); if e - said >= 0.5 { let r = (n - was) as f64 / (e - said); if score { rounds.push(r) } step(e / secs, s.name(), Some(r), "frames/s"); said = e; was = n } if e >= secs { break } }
        if score { let v = n as f64 / t.elapsed().as_secs_f64(); times.sort_by(f64::total_cmp); let third = rounds.len() / 3; let m: Vec<f64> = rounds.chunks(third.max(1)).take(3).map(|c| c.iter().sum::<f64>() / c.len() as f64).collect(); let (lo, hi) = m.iter().fold((f64::MAX, 0.0f64), |a, x| (a.0.min(*x), a.1.max(*x)));
            say(obj! { "done" => true, "value" => v, "spread" => 100.0 * (hi - lo) / v, "device" => s.name(), "parts" => vec![part("Typical frame", times[times.len() / 2], "ms"), part("Slowest 1 %", times[(times.len() as f64 * 0.99) as usize], "ms"), part("Frames", n as f64, "")] }) } 0 } }
}
