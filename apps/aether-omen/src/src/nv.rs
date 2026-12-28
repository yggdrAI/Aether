//! NVIDIA through its own library (NVML), opened only while the card is awake.
//! Asking a sleeping card anything would wake it, so sleep is read from the PCI power state instead.
use std::ffi::{c_char, c_int, c_uint, c_void, CStr};
extern "C" { fn dlopen(f: *const c_char, m: c_int) -> *mut c_void; fn dlsym(h: *mut c_void, s: *const c_char) -> *mut c_void; }
type Dev = *mut c_void;
pub struct Nvml { lib: *mut c_void, dev: Dev, open: bool }
unsafe impl Send for Nvml {}
#[derive(Default, Clone)]
pub struct Nv { pub util: Option<f64>, pub mem_util: Option<f64>, pub temp: Option<f64>, pub used: Option<f64>, pub total: Option<f64>, pub core: Option<f64>, pub mem: Option<f64>, pub core_max: Option<f64>, pub mem_max: Option<f64>, pub watts: Option<f64>, pub limit: Option<f64>, pub range: Option<(f64, f64)>, pub pstate: Option<f64>, pub reasons: u64, pub fan: Option<f64>, pub slow: Option<f64>, pub enc: Option<f64>, pub dec: Option<f64>, pub gen: Option<f64>, pub gen_max: Option<f64>, pub width: Option<f64>, pub width_max: Option<f64>, pub video: Option<f64> }
impl Nvml {
    pub fn new() -> Option<Nvml> { let l = unsafe { dlopen(c"libnvidia-ml.so.1".as_ptr(), 2) }; if l.is_null() { None } else { Some(Nvml { lib: l, dev: std::ptr::null_mut(), open: false }) } }
    fn f(&self, n: &CStr) -> Option<*mut c_void> { let p = unsafe { dlsym(self.lib, n.as_ptr()) }; if p.is_null() { None } else { Some(p) } }
    pub fn open(&mut self) -> bool {
        if self.open { return true }
        unsafe {
            let (Some(i), Some(h)) = (self.f(c"nvmlInit_v2"), self.f(c"nvmlDeviceGetHandleByIndex_v2")) else { return false };
            let i: extern "C" fn() -> c_int = std::mem::transmute(i); let h: extern "C" fn(c_uint, *mut Dev) -> c_int = std::mem::transmute(h);
            if i() != 0 { return false } self.open = true; if h(0, &mut self.dev) != 0 { self.close(); return false }
        } true
    }
    pub fn close(&mut self) { if self.open { if let Some(f) = self.f(c"nvmlShutdown") { let f: extern "C" fn() -> c_int = unsafe { std::mem::transmute(f) }; f(); } self.open = false } }
    fn u(&self, n: &CStr) -> Option<f64> { let f: extern "C" fn(Dev, *mut c_uint) -> c_int = unsafe { std::mem::transmute(self.f(n)?) }; let mut v = 0; if f(self.dev, &mut v) == 0 { Some(v as f64) } else { None } }
    fn u1(&self, n: &CStr, k: c_uint) -> Option<f64> { let f: extern "C" fn(Dev, c_uint, *mut c_uint) -> c_int = unsafe { std::mem::transmute(self.f(n)?) }; let mut v = 0; if f(self.dev, k, &mut v) == 0 { Some(v as f64) } else { None } }
    fn two(&self, n: &CStr) -> Option<(f64, f64)> { let f: extern "C" fn(Dev, *mut c_uint, *mut c_uint) -> c_int = unsafe { std::mem::transmute(self.f(n)?) }; let (mut a, mut b) = (0, 0); if f(self.dev, &mut a, &mut b) == 0 { Some((a as f64, b as f64)) } else { None } }
    fn text(&self, n: &CStr, dev: bool) -> Option<String> {
        let mut b = [0 as c_char; 96]; let r = unsafe { let p = self.f(n)?; if dev { let f: extern "C" fn(Dev, *mut c_char, c_uint) -> c_int = std::mem::transmute(p); f(self.dev, b.as_mut_ptr(), 96) } else { let f: extern "C" fn(*mut c_char, c_uint) -> c_int = std::mem::transmute(p); f(b.as_mut_ptr(), 96) } };
        if r == 0 { Some(unsafe { CStr::from_ptr(b.as_ptr()) }.to_string_lossy().into()) } else { None }
    }
    pub fn name(&self) -> Option<String> { self.text(c"nvmlDeviceGetName", true) }
    pub fn driver(&self) -> Option<String> { self.text(c"nvmlSystemGetDriverVersion", false) }
    pub fn arch(&self) -> &'static str { match self.u(c"nvmlDeviceGetArchitecture").map(|v| v as i32) { Some(6) => "Turing", Some(7) => "Ampere", Some(8) => "Ada Lovelace", Some(10) => "Blackwell", _ => "" } }
    /// What each process does on the card: (percent of the last moments, bytes of its memory). None when the driver does not say.
    pub fn procs(&self) -> Option<std::collections::HashMap<i32, (f64, f64)>> {
        #[repr(C)] #[derive(Clone, Copy)] struct Info { pid: c_uint, used: u64, gi: c_uint, ci: c_uint } #[repr(C)] #[derive(Clone, Copy)] struct Use { pid: c_uint, at: u64, sm: c_uint, mem: c_uint, enc: c_uint, dec: c_uint } let mut o = std::collections::HashMap::new(); let mut any = false;
        for n in [c"nvmlDeviceGetGraphicsRunningProcesses_v3", c"nvmlDeviceGetComputeRunningProcesses_v3"] { let Some(p) = self.f(n) else { continue }; let f: extern "C" fn(Dev, *mut c_uint, *mut Info) -> c_int = unsafe { std::mem::transmute(p) }; let mut v = [Info { pid: 0, used: 0, gi: 0, ci: 0 }; 128]; let mut k = 128; if f(self.dev, &mut k, v.as_mut_ptr()) == 0 { any = true; for i in &v[..k as usize] { let e: &mut (f64, f64) = o.entry(i.pid as i32).or_default(); if i.used != u64::MAX { e.1 = e.1.max(i.used as f64) } } } }
        if let Some(p) = self.f(c"nvmlDeviceGetProcessUtilization") { let f: extern "C" fn(Dev, *mut Use, *mut c_uint, u64) -> c_int = unsafe { std::mem::transmute(p) }; let mut v = [Use { pid: 0, at: 0, sm: 0, mem: 0, enc: 0, dec: 0 }; 256]; let mut k = 256; let since = (std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap_or_default().as_micros() as u64).saturating_sub(2_500_000);
            if f(self.dev, v.as_mut_ptr(), &mut k, since) == 0 { let mut n = std::collections::HashMap::<i32, (f64, f64)>::new(); for u in v[..k as usize].iter().filter(|u| u.at >= since) { let e = n.entry(u.pid as i32).or_default(); e.0 += u.sm.min(100) as f64; e.1 += 1.0 } for (p, (s, c)) in n { o.entry(p).or_insert((0.0, 0.0)).0 = s / c } } }
        if any { Some(o) } else { None }
    }
    pub fn read(&self) -> Nv {
        let mut o = Nv::default();
        #[repr(C)] struct Pair { a: c_uint, b: c_uint } #[repr(C)] struct Mem { total: u64, free: u64, used: u64 }
        unsafe {
            if let Some(p) = self.f(c"nvmlDeviceGetUtilizationRates") { let f: extern "C" fn(Dev, *mut Pair) -> c_int = std::mem::transmute(p); let mut v = Pair { a: 0, b: 0 }; if f(self.dev, &mut v) == 0 { o.util = Some(v.a as f64); o.mem_util = Some(v.b as f64) } }
            if let Some(p) = self.f(c"nvmlDeviceGetMemoryInfo") { let f: extern "C" fn(Dev, *mut Mem) -> c_int = std::mem::transmute(p); let mut v = Mem { total: 0, free: 0, used: 0 }; if f(self.dev, &mut v) == 0 { o.used = Some(v.used as f64); o.total = Some(v.total as f64) } }
            if let Some(p) = self.f(c"nvmlDeviceGetCurrentClocksEventReasons").or(self.f(c"nvmlDeviceGetCurrentClocksThrottleReasons")) { let f: extern "C" fn(Dev, *mut u64) -> c_int = std::mem::transmute(p); let mut v = 0; if f(self.dev, &mut v) == 0 { o.reasons = v } }
        }
        o.temp = self.u1(c"nvmlDeviceGetTemperature", 0); o.slow = self.u1(c"nvmlDeviceGetTemperatureThreshold", 1);
        o.core = self.u1(c"nvmlDeviceGetClockInfo", 0); o.mem = self.u1(c"nvmlDeviceGetClockInfo", 2); o.core_max = self.u1(c"nvmlDeviceGetMaxClockInfo", 0); o.mem_max = self.u1(c"nvmlDeviceGetMaxClockInfo", 2);
        o.watts = self.u(c"nvmlDeviceGetPowerUsage").map(|v| v / 1000.0); o.limit = self.u(c"nvmlDeviceGetEnforcedPowerLimit").map(|v| v / 1000.0); o.range = self.two(c"nvmlDeviceGetPowerManagementLimitConstraints").map(|(a, b)| (a / 1000.0, b / 1000.0));
        o.pstate = self.u(c"nvmlDeviceGetPerformanceState").filter(|p| *p < 16.0); o.fan = self.u(c"nvmlDeviceGetFanSpeed"); o.video = self.u1(c"nvmlDeviceGetClockInfo", 3);
        o.enc = self.two(c"nvmlDeviceGetEncoderUtilization").map(|v| v.0); o.dec = self.two(c"nvmlDeviceGetDecoderUtilization").map(|v| v.0);
        o.gen = self.u(c"nvmlDeviceGetCurrPcieLinkGeneration"); o.gen_max = self.u(c"nvmlDeviceGetMaxPcieLinkGeneration"); o.width = self.u(c"nvmlDeviceGetCurrPcieLinkWidth"); o.width_max = self.u(c"nvmlDeviceGetMaxPcieLinkWidth"); o
    }
}
