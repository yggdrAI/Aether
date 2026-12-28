//! Which profile should be active. Pure logic, so that it can be tested without hardware.
//! `base` is what the person chose. A rule only lays something over it, and the base comes back when the
//! rule's reason ends. Choosing a profile by hand while rules hold switches those off until their reasons end.
use crate::json::J; use crate::obj;
#[derive(Clone, Debug, PartialEq, Default)]
pub struct Auto { pub base: String, pub last: String, pub muted: Vec<String>, pub over: String }
/// The most important first
pub struct Rule<'a> { pub id: &'a str, pub on: bool, pub want: &'a str }
impl Auto {
    pub fn step(&mut self, current: &str, rules: &[Rule]) -> Option<String> {
        if self.base.is_empty() { self.base = current.into(); self.last = current.into() }
        if current != self.last { self.base = current.into(); self.last = current.into(); self.muted = rules.iter().filter(|r| r.on).map(|r| r.id.to_string()).collect() }
        self.muted.retain(|m| rules.iter().any(|r| r.on && r.id == m));
        let first = rules.iter().find(|r| r.on).filter(|r| !self.muted.iter().any(|m| m == r.id)); let (over, want) = first.map_or(("", self.base.clone()), |r| (r.id, r.want.to_string()));
        self.over = over.into(); if want != current { self.last = want.clone(); Some(want) } else { None }
    }
    pub fn save(&self) -> J { obj! { "base" => self.base.as_str(), "last" => self.last.as_str(), "over" => self.over.as_str() } }
    pub fn load(j: &J, current: &str) -> Auto { let s = |k: &str| j.get(k).str().unwrap_or("").to_string(); let mut a = Auto { base: s("base"), last: s("last"), over: s("over"), ..Default::default() }; if a.last != current { a = Auto { base: current.into(), last: current.into(), ..Default::default() } } a }
}

/// What the machine is busy with. It has to look different for a while before the answer changes, and never changes twice in quick succession.
#[derive(Default)]
pub struct Load { pub is: &'static str, seems: &'static str, since: f64, changed: f64, cpu: f64, gpu: f64, dev: f64, warm: bool }
impl Load {
    /// `cpu`, `gpu`: percent; `dev`: percent of the processor used by building tools
    pub fn see(&mut self, t: f64, dt: f64, cpu: f64, gpu: f64, dev: f64, hold: f64, idle: f64, cool: f64) -> bool {
        let k = if self.warm { (dt / 8.0).min(1.0) } else { 1.0 }; self.warm = true; self.cpu += (cpu - self.cpu) * k; self.gpu += (gpu - self.gpu) * k; self.dev += (dev - self.dev) * k; if self.is.is_empty() { self.is = "light"; self.changed = t - cool }
        // Harder to get in than to stay in
        let lim = |name: &str, enter: f64, stay: f64| if self.is == name { stay } else { enter };
        let now = if self.gpu >= lim("gpu", 60.0, 35.0) { "gpu" } else if self.dev >= lim("dev", 20.0, 8.0) { "dev" } else if self.cpu >= lim("busy", 60.0, 35.0) { "busy" } else if self.cpu <= lim("idle", 6.0, 12.0) && self.gpu <= lim("idle", 5.0, 12.0) { "idle" } else { "light" };
        // Quiet after work is light use first; "nobody there" is a second, much longer wait
        let now = if now == "idle" && !["light", "idle"].contains(&self.is) { "light" } else { now };
        if now != self.seems { self.seems = now; self.since = t } let need = if now == "idle" { idle } else { hold };
        if now != self.is && t - self.since >= need && t - self.changed >= cool { self.is = now; self.changed = t; return true } false
    }
    pub fn json(&self) -> J { obj! { "is" => self.is, "seems" => self.seems, "cpu" => self.cpu, "gpu" => self.gpu, "dev" => self.dev, "since" => self.changed } }
}
#[cfg(test)]
mod tests {
    use super::*;
    struct Sim { a: Auto, cur: String } impl Sim { fn new(p: &str) -> Sim { Sim { a: Auto::default(), cur: p.into() } }
        fn go(&mut self, game: bool, bat: bool) -> &str { for _ in 0..3 { let r = [Rule { id: "game", on: game && !bat, want: "performance" }, Rule { id: "battery", on: bat, want: "saver" }]; if let Some(p) = self.a.step(&self.cur.clone(), &r) { self.cur = p } } &self.cur } fn pick(&mut self, p: &str) { self.cur = p.into() } }
    #[test] fn silence_after_work_is_light_use_first() { let mut l = Load::default(); let mut t = 0.0; let mut go = |l: &mut Load, cpu: f64, secs: usize| for _ in 0..secs { t += 1.0; l.see(t, 1.0, cpu, 0.0, 0.0, 20.0, 300.0, 30.0); }; go(&mut l, 5.0, 40); go(&mut l, 95.0, 60); assert_eq!(l.is, "busy"); go(&mut l, 1.0, 45); assert_eq!(l.is, "light"); go(&mut l, 1.0, 320); assert_eq!(l.is, "idle"); }
    #[test] fn unplug_and_back() { let mut s = Sim::new("balanced"); assert_eq!(s.go(false, false), "balanced"); assert_eq!(s.go(false, true), "saver"); assert_eq!(s.go(false, false), "balanced"); }
    #[test] fn game_restores_choice() { let mut s = Sim::new("silent"); s.go(false, false); assert_eq!(s.go(true, false), "performance"); assert_eq!(s.go(false, false), "silent"); }
    #[test] fn own_choice_wins_during_game() { let mut s = Sim::new("balanced"); s.go(false, false); s.go(true, false); s.pick("silent"); assert_eq!(s.go(true, false), "silent"); assert_eq!(s.go(false, false), "silent"); assert_eq!(s.go(true, false), "performance"); assert_eq!(s.go(false, false), "silent"); }
    #[test] fn unplug_during_game() { let mut s = Sim::new("balanced"); s.go(false, false); s.go(true, false); assert_eq!(s.go(true, true), "saver"); assert_eq!(s.go(true, false), "performance"); assert_eq!(s.go(false, false), "balanced"); }
    #[test] fn own_choice_on_battery_stays() { let mut s = Sim::new("balanced"); s.go(false, false); s.go(false, true); s.pick("balanced"); assert_eq!(s.go(false, true), "balanced"); assert_eq!(s.go(false, false), "balanced"); }
    #[test] fn restart_in_the_middle() { let mut s = Sim::new("balanced"); s.go(false, false); s.go(true, false); let j = s.a.save(); s.a = Auto::load(&J::parse(&j.text()).unwrap(), "performance"); assert_eq!(s.go(false, false), "balanced"); }
    #[test] fn rules_off_do_nothing() { let mut a = Auto::default(); for _ in 0..3 { assert_eq!(a.step("balanced", &[Rule { id: "game", on: false, want: "x" }]), None); } }
    #[test] fn json_is_strict() { assert!(J::parse("{\"a\":[1,2,{\"b\":null}]}").is_some()); for bad in ["{", "[1,]", "{\"a\":1}x", "nul", "\"\\u12\"", &"[".repeat(99)] { assert!(J::parse(bad).is_none(), "{bad}"); } }
    fn drive(l: &mut Load, t: &mut f64, secs: usize, f: impl Fn(usize) -> (f64, f64, f64)) -> usize { let mut n = 0; for i in 0..secs { *t += 1.0; let (c, g, d) = f(i); if l.see(*t, 1.0, c, g, d, 20.0, 300.0, 90.0) { n += 1 } } n }
    #[test] fn workload_does_not_flap() { let mut l = Load::default(); let mut t = 1000.0; drive(&mut l, &mut t, 60, |_| (25.0, 0.0, 0.0)); assert_eq!(l.is, "light"); assert_eq!(drive(&mut l, &mut t, 900, |i| (if i / 6 % 2 == 0 { 90.0 } else { 10.0 }, 0.0, 0.0)), 0); let n = drive(&mut l, &mut t, 60, |_| (95.0, 0.0, 0.0)); assert_eq!((n, l.is), (1, "busy")); assert_eq!(drive(&mut l, &mut t, 300, |i| (40.0 + (i % 5) as f64 * 5.0, 0.0, 0.0)), 0); }
    #[test] fn idle_takes_minutes() { let mut l = Load::default(); let mut t = 0.0; drive(&mut l, &mut t, 200, |_| (2.0, 0.0, 0.0)); assert_eq!(l.is, "light"); drive(&mut l, &mut t, 200, |_| (2.0, 0.0, 0.0)); assert_eq!(l.is, "idle"); drive(&mut l, &mut t, 60, |_| (30.0, 90.0, 0.0)); assert_eq!(l.is, "gpu"); }
}
