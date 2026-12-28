//! Power profiles: what each one sets, putting it back afterwards, and what every stretch on battery used.
//! Everything goes through what the system offers (power-profiles-daemon, logind, Hyprland), so there is one owner for each setting.
use crate::json::J;
use crate::{backlight, conf, hw, hypr, obj, platform, set_bright, set_power};
use std::collections::VecDeque;

/// Which profile is on, and what was changed for it that has to be put back
#[derive(Default)]
pub struct Active { pub id: String, pub hz: bool, pub bright: Option<f64>, pub put: f64, pub looks: Option<[bool; 3]>, pub panel: bool }
/// Brightness to set, if any. A ceiling only ever lowers; what the person set by hand afterwards counts as their wish.
pub fn ceiling(cur: f64, limit: f64, before: Option<f64>, put: f64) -> Option<f64> {
    let wish = if before.is_some() && (cur - put).abs() < 2.0 { before.unwrap_or(cur) } else { cur }; let to = wish.min(limit); if (to - cur).abs() < 1.0 { None } else { Some(to) }
}
/// Full: as the person configured it. Calm: without blur and shadows. Off: also without animations. Nothing is ever switched on that was off.
pub fn looks(level: f64, was: [bool; 3]) -> [bool; 3] { if level >= 2.0 { [false; 3] } else if level >= 1.0 { [false, false, was[2]] } else { was } }
pub fn drifted(level: f64, now: [bool; 3]) -> bool { level >= 1.0 && looks(level, now) != now }
impl Active {
    pub fn load(j: &J) -> Active { let l = j.get("looksWas").arr(); Active { id: j.get("id").str().unwrap_or("").into(), hz: j.get("hzLow").bool().unwrap_or(false), bright: j.get("brightWas").num(), put: j.get("brightPut").num().unwrap_or(0.0), looks: if l.len() == 3 { Some([0, 1, 2].map(|i| l[i].bool().unwrap_or(true))) } else { None }, panel: j.get("panelOn").bool().unwrap_or(false) } }
    pub fn save(&self, o: &mut J) { for (k, v) in [("id", J::from(self.id.as_str())), ("hzLow", self.hz.into()), ("brightWas", self.bright.into()), ("brightPut", self.put.into()), ("looksWas", self.looks.map_or(J::Null, |l| J::Arr(l.iter().map(|b| J::Bool(*b)).collect()))), ("panelOn", self.panel.into())] { o.set(k, v) } }
    /// The chosen profile, unless the power mode was changed elsewhere, for example in the status menu
    pub fn now(&mut self, hw: &hw::Hw, c: &J) -> String { let p = platform(hw); if conf::profile(c, &self.id).is_none_or(|x| x.power != p) { self.id = if p == "power-saver" { "silent".into() } else { p }; self.restore(&conf::Profile::default()) } self.id.clone() }
    fn restore(&mut self, to: &conf::Profile) {
        if self.hz && to.hz != 60.0 { hypr::set_rate(999.0); self.hz = false } if to.fx == 0.0 { if let Some(l) = self.looks.take() { hypr::looks_back(l); } } if self.panel && !to.panel { set_panel(false); self.panel = false }
        if to.bright == 0.0 { if let Some(b) = self.bright.take() { let still = backlight().is_some_and(|(_, v, m)| (100.0 * v / m - self.put).abs() < 2.0); if self.put == 0.0 || still { set_bright(b); } self.put = 0.0 } }
    }
    pub fn set(&mut self, hw: &hw::Hw, c: &J, id: &str) -> bool {
        let Some(p) = conf::profile(c, id) else { return false }; if platform(hw) != p.power && !set_power(&p.power) { return false } self.id = id.into(); self.restore(&p); if p.panel && !self.panel && panel() == Some(false) { self.panel = set_panel(true) }
        self.glow(&p); self.screen(&p); true
    }
    pub fn limit(&mut self, c: &J) { if let Some(p) = conf::profile(c, &self.id) { self.glow(&p) } }
    fn glow(&mut self, p: &conf::Profile) {
        if p.bright > 0.0 { if let Some((_, v, m)) = backlight() { let cur = 100.0 * v / m; let to = if p.cap { ceiling(cur, p.bright, self.bright, self.put) } else { Some(p.bright) }; if let Some(to) = to { if self.bright.is_none() || (cur - self.put).abs() >= 2.0 { self.bright = Some(cur) } set_bright(to); self.put = to } } }
    }
    fn screen(&mut self, p: &conf::Profile) { if p.hz > 0.0 { hypr::set_rate(p.hz); self.hz = p.hz == 60.0 } if p.fx > 0.0 { if self.looks.is_none() { self.looks = hypr::looks() } if let Some(w) = self.looks { hypr::set_looks(looks(p.fx, w)); } } }
    /// The theme, the motion settings and a charger that comes or goes can bring effects back without telling anybody
    pub fn hold(&self, c: &J) { if self.looks.is_none() { return } if let Some(p) = conf::profile(c, &self.id) { if hypr::looks().is_some_and(|l| drifted(p.fx, l)) { hypr::set_looks(looks(p.fx, hypr::looks().unwrap_or([true; 3]))); } } }
    /// Hyprland read its files again and forgot the screen rate and effects of this profile
    pub fn again(&mut self, c: &J) { if let Some(p) = conf::profile(c, &self.id) { if self.looks.is_some() { self.looks = hypr::looks() } self.screen(&p) } }
}

/// The power service's own switch for AMD panel power saving. It then sets a level by power mode and charge, in balanced too; only performance means none.
/// Switching it off leaves the last level in force, so that is done in performance, for a moment.
pub fn panel() -> Option<bool> {
    if hw::faked() { return hw::num(hw::root("/panel")).map(|v| v > 0.0) } let t = hw::run("busctl", &["--system", "--json=short", "--timeout=3", "get-property", "org.freedesktop.UPower.PowerProfiles", "/org/freedesktop/UPower/PowerProfiles", "org.freedesktop.UPower.PowerProfiles", "ActionsInfo"])?;
    J::parse(t.trim())?.get("data").arr().iter().find(|a| a.get("Name").get("data").str() == Some("amdgpu_panel_power"))?.get("Enabled").get("data").bool()
}
pub fn set_panel(on: bool) -> bool { if hw::faked() { return std::fs::write(hw::root("/panel"), if on { "1" } else { "0" }).is_ok() } let was = if on { None } else { hw::run("powerprofilesctl", &["get"]).map(|s| s.trim().to_string()).filter(|s| s != "performance") };
    if was.is_some() { set_power("performance"); } let ok = hw::run("powerprofilesctl", &["configure-action", "amdgpu_panel_power", if on { "--enable" } else { "--disable" }]).is_some(); if let Some(w) = was { set_power(&w); } ok }

/// The charger's plug can bounce: believe a change only when it has lasted
pub struct Plug { pub is: bool, seems: bool, since: f64 }
impl Plug { pub fn new(on: bool) -> Plug { Plug { is: on, seems: on, since: 0.0 } } pub fn see(&mut self, t: f64, on: bool) -> bool { if on != self.seems { self.seems = on; self.since = t } if self.seems != self.is && t - self.since >= 3.0 { self.is = self.seems } self.is } }
/// Low battery: once below the limit it stays "low" until it is 5 points above it or the charger is back
pub fn low(was: bool, on: bool, plugged: bool, percent: f64, limit: f64) -> bool { on && !plugged && percent.is_finite() && (percent <= limit || (was && percent < limit + 5.0)) }

/// One stretch on battery
#[derive(Clone, Default)]
pub struct Trip { start: f64, t: f64, from: f64, to: f64, wh: f64, secs: f64, rtx: f64, slept: f64 }
#[derive(Default)]
pub struct Trips { pub open: Option<Trip>, pub past: VecDeque<J> }
impl Trip { fn json(&self) -> J { obj! { "start" => self.start, "end" => self.t, "from" => self.from, "to" => self.to, "wh" => self.wh, "secs" => self.secs, "watts" => if self.secs > 0.0 { self.wh * 3600.0 / self.secs } else { 0.0 }, "rtx" => self.rtx, "slept" => self.slept } } }
impl Trips {
    pub fn load(j: &J) -> Trips { let o = j.get("tripOpen"); let g = |k: &str| o.get(k).num().unwrap_or(0.0); Trips { past: j.get("trips").arr().iter().take(60).cloned().collect(), open: o.get("start").num().map(|s| Trip { start: s, t: g("end"), from: g("from"), to: g("to"), wh: g("wh"), secs: g("secs"), rtx: g("rtx"), slept: g("slept") }) } }
    /// `watts` below zero: out of the battery. Time in which nobody measured (sleep, service off) is not counted as use.
    pub fn see(&mut self, t: f64, dt: f64, plugged: bool, percent: f64, watts: f64, rtx: bool) {
        if plugged || !percent.is_finite() { if let Some(o) = self.open.take() { if o.secs >= 120.0 { self.past.push_front(o.json()); self.past.truncate(60) } } return }
        let o = self.open.get_or_insert_with(|| Trip { start: t, t, from: percent, ..Default::default() }); let gap = t - o.t - dt; if gap > 60.0 { o.slept += gap } o.t = t; o.to = percent; if watts < 0.0 { o.secs += dt; o.wh += -watts * dt / 3600.0; if rtx { o.rtx += dt } }
    }
    pub fn save(&self, o: &mut J) { o.set("trips", J::Arr(self.past.iter().cloned().collect())); o.set("tripOpen", self.now()) }
    pub fn now(&self) -> J { self.open.as_ref().map_or(J::Null, Trip::json) }
}
#[cfg(test)]
mod tests { use super::*;
    #[test] fn brightness_only_goes_down() { assert_eq!(ceiling(99.0, 60.0, None, 0.0), Some(60.0)); assert_eq!(ceiling(40.0, 60.0, None, 0.0), None); assert_eq!(ceiling(60.0, 30.0, Some(99.0), 60.0), Some(30.0)); assert_eq!(ceiling(30.0, 60.0, Some(99.0), 30.0), Some(60.0)); assert_eq!(ceiling(45.0, 60.0, Some(99.0), 30.0), None); assert_eq!(ceiling(20.0, 60.0, Some(25.0), 20.0), Some(25.0)); }
    #[test] fn effects_never_come_on() { assert_eq!(looks(1.0, [true, true, true]), [false, false, true]); assert_eq!(looks(1.0, [true, false, false]), [false, false, false]); assert_eq!(looks(2.0, [true; 3]), [false; 3]); assert_eq!(looks(0.0, [true, false, true]), [true, false, true]); assert!(drifted(2.0, [false, false, true]) && drifted(1.0, [true, false, true]) && !drifted(1.0, [false, false, true]) && !drifted(0.0, [true; 3])); }
    #[test] fn plug_bounces() { let mut p = Plug::new(true); assert!(p.see(1.0, false)); assert!(p.see(2.0, true)); assert!(p.see(3.0, false)); assert!(p.see(5.0, false)); assert!(!p.see(6.0, false)); assert!(!p.see(7.0, true)); assert!(p.see(10.0, true)); }
    #[test] fn low_has_a_margin() { assert!(low(false, true, false, 20.0, 20.0)); assert!(low(true, true, false, 24.0, 20.0)); assert!(!low(false, true, false, 24.0, 20.0)); assert!(!low(true, true, false, 25.0, 20.0)); assert!(!low(true, true, true, 10.0, 20.0)); assert!(!low(true, false, false, 10.0, 20.0)); assert!(!low(false, true, false, f64::NAN, 20.0)); }
    #[test] fn trips() { let mut x = Trips::default(); let mut t = 1000.0; for i in 0..600 { t += 1.0; x.see(t, 1.0, false, 80.0 - i as f64 / 60.0, -12.0, i < 60) } t += 3600.0; x.see(t, 1.0, false, 69.0, -12.0, false); let o = x.now(); assert!((o.get("watts").num().unwrap() - 12.0).abs() < 0.01); assert_eq!(o.get("rtx").num(), Some(60.0)); assert!(o.get("slept").num().unwrap() > 3500.0); assert!((o.get("secs").num().unwrap() - 601.0).abs() < 0.1);
        let mut j = obj! { "a" => 1.0 }; x.save(&mut j); let mut y = Trips::load(&J::parse(&j.text()).unwrap()); y.see(t + 1.0, 1.0, true, 69.0, 5.0, false); assert!(y.open.is_none()); assert_eq!(y.past.len(), 1); y.see(t + 2.0, 1.0, false, 69.0, -5.0, false); y.see(t + 3.0, 1.0, true, 69.0, 5.0, false); assert_eq!(y.past.len(), 1); }
}
