//! Reading the hardware. Everything here is readable by a normal user; what a file does not offer stays "none".
use std::collections::HashMap; use std::fs; use std::path::{Path, PathBuf}; use std::process::{Command, Stdio}; use std::time::Instant;
use crate::json::{nums, J}; use crate::obj;

/// Tests put a made-up /sys and /proc under OMEN_ROOT.
pub fn root(p: &str) -> PathBuf { match std::env::var_os("OMEN_ROOT") { Some(r) => PathBuf::from(r).join(p.trim_start_matches('/')), None => PathBuf::from(p) } }
pub fn faked() -> bool { std::env::var_os("OMEN_ROOT").is_some() }
pub fn text(p: impl AsRef<Path>) -> Option<String> { fs::read_to_string(p).ok().map(|s| s.trim().to_string()) }
pub fn num(p: impl AsRef<Path>) -> Option<f64> { text(p)?.split_whitespace().next()?.parse().ok() }
fn dirs(p: &str) -> Vec<PathBuf> { let mut v: Vec<_> = fs::read_dir(root(p)).map(|d| d.flatten().map(|e| e.path()).collect()).unwrap_or_default(); v.sort(); v }
pub fn run(cmd: &str, args: &[&str]) -> Option<String> { let o = Command::new(cmd).args(args).stdin(Stdio::null()).stderr(Stdio::null()).output().ok()?; if o.status.success() { Some(String::from_utf8_lossy(&o.stdout).into()) } else { None } }
fn some(v: Option<f64>, d: f64) -> Option<f64> { v.map(|x| x / d) }

pub struct Hw { pub hwmon: HashMap<String, Vec<PathBuf>>, pub amd: Option<PathBuf>, pub nv_pci: Option<PathBuf>, pub bat: Option<PathBuf>, pub ac: Option<PathBuf>, pub disk: Option<String>, pub cpus: usize, pub cores: Vec<usize>, pub cpu_name: String,
    stat: Vec<(f64, f64)>, io: Option<(Instant, f64, f64, f64)>, net: HashMap<String, (Instant, f64, f64)>, ctx: Option<(Instant, f64)>, ops: (f64, f64) }
impl Hw {
    pub fn find() -> Hw {
        let mut hwmon: HashMap<String, Vec<PathBuf>> = HashMap::new(); for d in dirs("/sys/class/hwmon") { if let Some(n) = text(d.join("name")) { hwmon.entry(n).or_default().push(d) } }
        let vendor = |d: &PathBuf, v: &str| text(d.join("vendor")).as_deref() == Some(v);
        let amd = dirs("/sys/class/drm").into_iter().map(|d| d.join("device")).find(|d| vendor(d, "0x1002") && d.join("gpu_busy_percent").exists());
        let nv_pci = dirs("/sys/bus/pci/devices").into_iter().find(|d| vendor(d, "0x10de") && text(d.join("class")).is_some_and(|c| c.starts_with("0x03")));
        let kind = |k: &str| dirs("/sys/class/power_supply").into_iter().find(|d| text(d.join("type")).as_deref() == Some(k) && text(d.join("scope")).as_deref() != Some("Device"));
        let disk = dirs("/sys/block").into_iter().filter_map(|d| d.file_name().map(|n| n.to_string_lossy().into_owned())).find(|n| n.starts_with("nvme"));
        let info = text(root("/proc/cpuinfo")).unwrap_or_default(); let cpus = info.matches("processor\t").count().max(1);
        let cores = (0..cpus).map(|i| num(root(&format!("/sys/devices/system/cpu/cpu{i}/topology/core_id"))).unwrap_or(i as f64) as usize).collect();
        let cpu_name = info.lines().find(|l| l.starts_with("model name")).and_then(|l| l.split(": ").nth(1)).unwrap_or("Processor").to_string();
        Hw { hwmon, amd, nv_pci, bat: kind("Battery"), ac: kind("Mains"), disk, cpus, cores, cpu_name, stat: vec![], io: None, net: HashMap::new(), ctx: None, ops: (0.0, 0.0) }
    }
    pub fn mon(&self, n: &str, f: &str) -> Option<f64> { self.hwmon.get(n)?.first().and_then(|d| num(d.join(f))) }
    /// Radeon telemetry block. Only the layout of this chip family (2.1 to 2.4 start the same way) is understood.
    fn metrics(&self) -> Option<Vec<u8>> { let b = fs::read(self.amd.as_ref()?.join("gpu_metrics")).ok()?; if b.len() >= 112 && b[2] == 2 && b[3] >= 1 { Some(b) } else { None } }
    pub fn cpu(&mut self) -> J {
        let s = text(root("/proc/stat")).unwrap_or_default(); let mut use_ = vec![]; let mut now = vec![];
        for l in s.lines().filter(|l| l.starts_with("cpu")) { let v: Vec<f64> = l.split_whitespace().skip(1).filter_map(|x| x.parse().ok()).collect(); if v.len() < 8 { continue } now.push((v[..8].iter().sum::<f64>(), v[3] + v[4])) }
        for (i, n) in now.iter().enumerate() { let (t, d) = self.stat.get(i).map_or((0.0, 0.0), |o| (n.0 - o.0, n.1 - o.1)); use_.push(if t > 0.0 { (100.0 * (1.0 - d / t)).clamp(0.0, 100.0) } else { 0.0 }) }
        self.stat = now; let at = Instant::now(); let ctx = s.lines().find_map(|l| l.strip_prefix("ctxt ")?.trim().parse::<f64>().ok()); let sw = ctx.zip(self.ctx).map(|(c, (t, o))| (c - o).max(0.0) / at.duration_since(t).as_secs_f64().max(0.05)); self.ctx = ctx.map(|c| (at, c)); if use_.is_empty() { use_.push(0.0) }
        let freq: Vec<f64> = (0..self.cpus).map(|i| num(root(&format!("/sys/devices/system/cpu/cpu{i}/cpufreq/scaling_cur_freq"))).unwrap_or(0.0) / 1000.0).collect();
        let g = self.metrics(); let u = |b: &Vec<u8>, o: usize| u16::from_le_bytes([b[o], b[o + 1]]);
        let heat = g.as_ref().map(|b| (0..8).map(|i| u(b, 8 + i * 2)).filter(|v| *v != 0xffff).map(|v| v as f64 / 100.0).collect::<Vec<_>>()).unwrap_or_default();
        let bits = g.as_ref().map(|b| u32::from_le_bytes([b[108], b[109], b[110], b[111]])); let temp = some(self.mon("k10temp", "temp1_input"), 1000.0);
        // Seen on this machine: bits 0-3 are power limits (it holds 45 W then), 4-6 heat limits. Tctl 100 is the chip's own ceiling.
        let hot = bits.is_some_and(|b| b & 0x70 != 0) || temp.is_some_and(|t| t >= 99.0); let capped = bits.is_some_and(|b| b & 0x0f != 0);
        let l = text(root("/proc/loadavg")).unwrap_or_default(); let l: Vec<&str> = l.split_whitespace().collect(); let run = l.get(3).unwrap_or(&"0/0").split('/').filter_map(|x| x.parse().ok()).collect::<Vec<f64>>();
        obj! { "util" => use_[0], "threads" => nums(&use_[1..]), "freq" => nums(&freq), "top" => freq.iter().cloned().fold(0.0, f64::max), "avg" => freq.iter().sum::<f64>() / freq.len().max(1) as f64, "switches" => sw, "temp" => temp, "heat" => nums(&heat), "watts" => some(self.mon("amdgpu", "power1_average"), 1e6),
            "load" => nums(&l.iter().take(3).filter_map(|x| x.parse().ok()).collect::<Vec<_>>()), "running" => run.first().copied(), "tasks" => run.get(1).copied(), "hot" => hot, "capped" => capped }
    }
    pub fn amd(&self) -> J {
        let Some(d) = &self.amd else { return J::Null }; let clock = |f: &str| text(d.join(f)).and_then(|t| t.lines().find(|l| l.ends_with('*')).and_then(|l| l.split(':').nth(1).and_then(|v| v.trim().trim_end_matches(" *").to_lowercase().trim_end_matches("mhz").parse::<f64>().ok())));
        let b = |f: &str| num(d.join(f));
        obj! { "util" => b("gpu_busy_percent"), "video" => b("vcn_busy_percent"), "used" => b("mem_info_vram_used"), "total" => b("mem_info_vram_total"), "shared" => b("mem_info_gtt_used"), "sharedTotal" => b("mem_info_gtt_total"),
            "temp" => some(self.mon("amdgpu", "temp1_input"), 1000.0), "core" => some(self.mon("amdgpu", "freq1_input"), 1e6), "mem" => clock("pp_dpm_mclk"), "volt" => some(self.mon("amdgpu", "in0_input"), 1000.0) }
    }
    pub fn nv_awake(&self) -> bool { self.nv_pci.as_ref().and_then(|d| text(d.join("power/runtime_status"))).as_deref() == Some("active") }
    pub fn fans(&self) -> Vec<Option<f64>> { vec![self.mon("hp", "fan1_input"), self.mon("hp", "fan2_input")] }
    pub fn fan_mode(&self) -> &'static str { match self.mon("hp", "pwm1_enable").map(|v| v as i32) { Some(0) => "max", Some(1) => "manual", Some(2) => "auto", _ => "" } }
    pub fn mem(&self) -> J {
        let t = text(root("/proc/meminfo")).unwrap_or_default(); let m: HashMap<&str, f64> = t.lines().filter_map(|l| { let (k, v) = l.split_once(':')?; Some((k, v.split_whitespace().next()?.parse::<f64>().ok()? * 1024.0)) }).collect(); let g = |k: &str| m.get(k).copied();
        let z: Vec<f64> = text(root("/sys/block/zram0/mm_stat")).unwrap_or_default().split_whitespace().filter_map(|x| x.parse().ok()).collect(); let algo = text(root("/sys/block/zram0/comp_algorithm")).and_then(|s| s.split('[').nth(1).and_then(|s| s.split(']').next().map(String::from)));
        let psi_ = |f: &str, k: &str, w: &str| text(root(&format!("/proc/pressure/{f}"))).and_then(|t| t.lines().find(|l| l.starts_with(k)).and_then(|l| l.split(w).nth(1)?.split(' ').next()?.parse::<f64>().ok()));
        let psi = |f: &str, k: &str| psi_(f, k, "avg10="); let used = g("MemTotal").zip(g("MemAvailable")).map(|(a, b)| a - b); let dimm: Vec<f64> = self.hwmon.get("spd5118").map(|v| v.iter().filter_map(|d| num(d.join("temp1_input")).map(|t| t / 1000.0)).collect()).unwrap_or_default();
        obj! { "total" => g("MemTotal"), "avail" => g("MemAvailable"), "used" => used, "util" => used.zip(g("MemTotal")).map(|(u, t)| 100.0 * u / t), "free" => g("MemFree"), "buffers" => g("Buffers"), "cache" => g("Cached"), "slab" => g("SReclaimable"), "shmem" => g("Shmem"), "anon" => g("AnonPages"), "dirty" => g("Dirty"), "swapTotal" => g("SwapTotal"), "swapUsed" => g("SwapTotal").zip(g("SwapFree")).map(|(a, b)| a - b),
            "zData" => z.first().copied(), "zPacked" => z.get(1).copied(), "zRam" => z.get(2).copied(), "zAlgo" => algo.map_or(J::Null, J::Str), "some" => psi("memory", "some"), "some60" => psi_("memory", "some", "avg60="), "full" => psi("memory", "full"), "cpuSome" => psi("cpu", "some"), "ioSome" => psi("io", "some"), "dimm" => nums(&dimm) }
    }
    pub fn disk(&mut self) -> J {
        let Some(n) = self.disk.clone() else { return J::Null }; let v: Vec<f64> = text(root(&format!("/sys/block/{n}/stat"))).unwrap_or_default().split_whitespace().filter_map(|x| x.parse().ok()).collect(); if v.len() < 10 { return J::Null }
        let (r, w, b, now) = (v[2] * 512.0, v[6] * 512.0, v[9], Instant::now()); let mut o = (0.0, 0.0, 0.0); let (ro, wo) = (v[0], v[4]); let mut ops = (0.0, 0.0); if let Some((t, a, c, d)) = self.io { let s = now.duration_since(t).as_secs_f64().max(0.05); o = (((r - a) / s).max(0.0), ((w - c) / s).max(0.0), ((b - d) / s / 10.0).clamp(0.0, 100.0)); ops = (((ro - self.ops.0) / s).max(0.0), ((wo - self.ops.1) / s).max(0.0)) } self.ops = (ro, wo); self.io = Some((now, r, w, b));
        obj! { "read" => o.0, "write" => o.1, "busy" => o.2, "riops" => ops.0, "wiops" => ops.1, "temp" => some(self.mon("nvme", "temp1_input"), 1000.0), "warn" => some(self.mon("nvme", "temp1_max"), 1000.0), "crit" => some(self.mon("nvme", "temp1_crit"), 1000.0) }
    }
    pub fn net(&mut self) -> (J, f64, f64) {
        let gw = text(root("/proc/net/route")).unwrap_or_default(); let main = gw.lines().skip(1).filter_map(|l| { let f: Vec<&str> = l.split_whitespace().collect(); if f.get(1) == Some(&"00000000") { Some((f[0].to_string(), f.get(6)?.parse::<u32>().ok()?)) } else { None } }).min_by_key(|x| x.1).map(|x| x.0);
        let (mut list, mut down, mut up) = (vec![], 0.0, 0.0);
        for d in dirs("/sys/class/net") { if !d.join("device").exists() { continue } let n = d.file_name().unwrap().to_string_lossy().into_owned(); let (rx, tx) = (num(d.join("statistics/rx_bytes")).unwrap_or(0.0), num(d.join("statistics/tx_bytes")).unwrap_or(0.0)); let now = Instant::now();
            let (a, b) = self.net.get(&n).map_or((0.0, 0.0), |(t, r, x)| { let s = now.duration_since(*t).as_secs_f64().max(0.05); (((rx - r) / s).max(0.0), ((tx - x) / s).max(0.0)) }); self.net.insert(n.clone(), (now, rx, tx)); down += a; up += b;
            let wifi = d.join("wireless").exists(); let sig = if wifi { text(root("/proc/net/wireless")).and_then(|t| t.lines().find(|l| l.trim_start().starts_with(&n)).and_then(|l| l.split_whitespace().nth(3)?.trim_end_matches('.').parse::<f64>().ok())) } else { None };
            list.push(obj! { "name" => n.as_str(), "wifi" => wifi, "up" => text(d.join("operstate")).as_deref() == Some("up"), "state" => text(d.join("operstate")).unwrap_or_default(), "mac" => text(d.join("address")).unwrap_or_default(), "main" => main.as_deref() == Some(&n), "down" => a, "upload" => b, "rx" => rx, "tx" => tx, "signal" => sig, "speed" => if wifi { None } else { num(d.join("speed")).filter(|s| *s > 0.0) }, "errors" => num(d.join("statistics/rx_errors")).zip(num(d.join("statistics/tx_errors"))).map(|(a, b)| a + b) }) }
        (obj! { "down" => down, "up" => up, "list" => list }, down, up)
    }
    pub fn plugged(&self) -> bool { self.ac.as_ref().and_then(|d| num(d.join("online"))).map_or(true, |v| v > 0.0) }
    pub fn battery(&self) -> J {
        let Some(d) = &self.bat else { return J::Null }; let g = |f: &str| num(d.join(f)); let (full, design, now) = (some(g("energy_full"), 1e6), some(g("energy_full_design"), 1e6), some(g("energy_now"), 1e6)); let st = text(d.join("status")).unwrap_or_default();
        let w = some(g("power_now"), 1e6).map(|w| if st == "Discharging" { -w } else if st == "Charging" { w } else { 0.0 });
        obj! { "percent" => g("capacity"), "status" => st, "plugged" => self.plugged(), "watts" => w, "full" => full, "design" => design, "now" => now, "health" => full.zip(design).filter(|x| x.1 > 0.0).map(|(a, b)| 100.0 * a / b), "volt" => some(g("voltage_now"), 1e6),
            // This firmware writes 0 when it does not count
            "cycles" => g("cycle_count").filter(|c| *c > 0.0), "temp" => some(g("temp"), 10.0), "limit" => g("charge_control_end_threshold"), "model" => text(d.join("model_name")).unwrap_or_default(), "tech" => text(d.join("technology")).unwrap_or_default() }
    }
    /// The settings the kernel really has in force now
    pub fn power(&self) -> J {
        let c = |f: &str| text(root(&format!("/sys/devices/system/cpu/cpu0/cpufreq/{f}"))).unwrap_or_default(); let n = |f: &str| num(root(&format!("/sys/devices/system/cpu/cpu0/cpufreq/{f}"))).map(|v| v / 1000.0);
        obj! { "platform" => text(root("/sys/firmware/acpi/platform_profile")).unwrap_or_default(), "choices" => text(root("/sys/firmware/acpi/platform_profile_choices")).unwrap_or_default(), "driver" => c("scaling_driver"), "governor" => c("scaling_governor"), "epp" => c("energy_performance_preference"), "boost" => num(root("/sys/devices/system/cpu/cpufreq/boost")).map(|v| v > 0.0).map_or(J::Null, J::Bool), "min" => n("scaling_min_freq"), "max" => n("scaling_max_freq") }
    }
    /// Programs of this user that hold the NVIDIA card open. Nobody can while it sleeps, so then nothing is searched.
    pub fn nv_users(&self) -> Vec<String> {
        let mut o = vec![]; if faked() || !self.nv_awake() { return o }
        for d in fs::read_dir("/proc").into_iter().flatten().flatten() { if d.file_name().to_str().is_none_or(|s| s.parse::<i32>().is_err()) { continue } let Ok(f) = fs::read_dir(d.path().join("fd")) else { continue };
            if f.flatten().any(|e| fs::read_link(e.path()).is_ok_and(|l| l.as_os_str() == "/dev/nvidia0")) { let n = text(d.path().join("comm")).unwrap_or_default(); if n != "Hyprland" && n != "aether-omen" && !o.contains(&n) { o.push(n) } } }
        o
    }
    pub fn volumes(&self) -> J {
        let Some(n) = &self.disk else { return J::Null }; let mounts = text(root("/proc/self/mounts")).unwrap_or_default(); let mut o = vec![];
        for d in dirs(&format!("/sys/block/{n}")) { let Some(num_) = num(d.join("partition")) else { continue }; let name = d.file_name().unwrap().to_string_lossy().into_owned(); let dev = text(d.join("dev")).unwrap_or_default(); let udev = text(root(&format!("/run/udev/data/b{dev}"))).unwrap_or_default(); let tag = |k: &str| udev.lines().find_map(|l| l.strip_prefix(&format!("E:{k}=")).map(String::from)).unwrap_or_default();
            let at = mounts.lines().filter(|l| l.starts_with(&format!("/dev/{name} "))).filter_map(|l| l.split(' ').nth(1)).min_by_key(|m| m.len()).map(String::from); let sp = at.as_deref().and_then(space);
            o.push(obj! { "n" => num_, "name" => name, "fs" => tag("ID_FS_TYPE"), "label" => tag("ID_FS_LABEL"), "size" => num(d.join("size")).map(|s| s * 512.0), "mount" => at.map_or(J::Null, J::Str), "total" => sp.map(|s| s.0), "free" => sp.map(|s| s.1) }) }
        J::Arr(o)
    }
    /// Health of the SSD through UDisks, which answers normal users
    pub fn smart(&self) -> J {
        let Some(n) = &self.disk else { return J::Null }; if faked() { return J::Null } let bus = |a: &[&str]| -> Option<J> { let mut v = vec!["--system", "--json=short", "--timeout=8"]; v.extend(a); J::parse(run("busctl", &v)?.trim()) };
        // UDisks does not always tie an NVMe drive to its block device: ask each drive it knows
        let list = run("busctl", &["--system", "--timeout=8", "--list", "tree", "org.freedesktop.UDisks2"]).unwrap_or_default(); let model = text(root(&format!("/sys/block/{n}/device/model"))).unwrap_or_default();
        let Some(p) = list.lines().map(str::trim).filter(|l| l.contains("/drives/")).find(|p| bus(&["get-property", "org.freedesktop.UDisks2", p, "org.freedesktop.UDisks2.Drive", "Model"]).is_some_and(|j| j.get("data").str() == Some(&model))).map(String::from) else { return J::Null };
        let i = "org.freedesktop.UDisks2.NVMe.Controller"; let prop = |i: &str, k: &str| bus(&["get-property", "org.freedesktop.UDisks2", &p, i, k]).map_or(J::Null, |j| j.get("data").clone());
        let Some(a) = bus(&["call", "org.freedesktop.UDisks2", &p, i, "SmartGetAttributes", "a{sv}", "0"]) else { return J::Null }; let a = a.get("data").arr().first().cloned().unwrap_or(J::Null); let v = |k: &str| a.get(k).get("data").clone();
        let dr = "org.freedesktop.UDisks2.Drive"; obj! { "model" => prop(dr, "Model"), "firmware" => prop(dr, "Revision"), "size" => prop(dr, "Size"), "warnings" => prop(i, "SmartCriticalWarning"), "hours" => prop(i, "SmartPowerOnHours"), "used" => v("percent_used"), "spare" => v("avail_spare"), "spareMin" => v("spare_thresh"), "read" => v("total_data_read"), "written" => v("total_data_written"), "cycles" => v("power_cycles"), "unsafe" => v("unsafe_shutdowns"), "errors" => v("media_errors"), "hotMinutes" => v("warning_temp_time"), "checked" => prop(i, "SmartUpdated") }
    }
}
pub fn space(p: &str) -> Option<(f64, f64)> { // struct statvfs of 64-bit Linux
    extern "C" { fn statvfs(p: *const std::ffi::c_char, b: *mut u64) -> i32; } let c = std::ffi::CString::new(p).ok()?; let mut b = [0u64; 32]; if unsafe { statvfs(c.as_ptr(), b.as_mut_ptr()) } != 0 { return None } Some((b[1] as f64 * b[2] as f64, b[1] as f64 * b[4] as f64))
}
pub fn gateway() -> Option<std::net::Ipv4Addr> { text(root("/proc/net/route"))?.lines().skip(1).find_map(|l| { let f: Vec<&str> = l.split_whitespace().collect(); if f.get(1)? == &"00000000" { Some(std::net::Ipv4Addr::from(u32::from_str_radix(f.get(2)?, 16).ok()?.to_le_bytes())) } else { None } }) }
/// Addresses of every interface
pub fn addresses() -> J {
    let mut o: Vec<(String, Vec<J>)> = vec![]; for l in run("ip", &["-o", "addr", "show", "scope", "global"]).unwrap_or_default().lines() { let f: Vec<&str> = l.split_whitespace().collect(); if let (Some(n), Some(a)) = (f.get(1), f.get(3)) { match o.iter_mut().find(|x| x.0 == *n) { Some(e) => e.1.push(J::from(*a)), None => o.push((n.to_string(), vec![J::from(*a)])) } } }
    J::Obj(o.into_iter().map(|(n, a)| (n, J::Arr(a))).collect())
}
/// One ping without root, in milliseconds
pub fn ping(to: std::net::Ipv4Addr) -> Option<f64> {
    use std::os::fd::FromRawFd; extern "C" { fn socket(a: i32, b: i32, c: i32) -> i32; } let fd = unsafe { socket(2, 2 | 0o2000000, 1) }; if fd < 0 { return None } let s = unsafe { std::net::UdpSocket::from_raw_fd(fd) };
    s.set_read_timeout(Some(std::time::Duration::from_millis(1500))).ok()?; s.connect((to, 0)).ok()?; let mut p = [8u8, 0, 0, 0, 0, 0, 0, 1, b'o', b'm', b'e', b'n']; let mut c: u32 = p.chunks(2).map(|x| u16::from_be_bytes([x[0], x[1]]) as u32).sum(); while c >> 16 != 0 { c = (c & 0xffff) + (c >> 16) } let c = !(c as u16); p[2..4].copy_from_slice(&c.to_be_bytes());
    let t = Instant::now(); s.send(&p).ok()?; let mut b = [0u8; 64]; let n = s.recv(&mut b).ok()?; if n >= 1 && b[0] == 0 { Some(t.elapsed().as_secs_f64() * 1000.0) } else { None }
}
pub fn wifi(n: &str) -> J { let Some(t) = run("iw", &["dev", n, "link"]) else { return J::Null }; let g = |k: &str| t.lines().find_map(|l| l.trim().strip_prefix(k).map(|v| v.trim().to_string())); let rate = |k: &str| g(k).and_then(|v| v.split(' ').next()?.parse::<f64>().ok()); obj! { "ssid" => g("SSID:").unwrap_or_default(), "freq" => rate("freq:"), "rx" => rate("rx bitrate:"), "tx" => rate("tx bitrate:") } }
/// The number of the day where the person is
pub fn day(t: f64) -> f64 { extern "C" { fn localtime_r(t: *const i64, b: *mut i64) -> *mut i64; } let s = t as i64; let mut b = [0i64; 8]; let off = if unsafe { localtime_r(&s, b.as_mut_ptr()) }.is_null() { 0 } else { b[5] }; ((s + off) as f64 / 86400.0).floor() } // b[5]: seconds east of UTC
