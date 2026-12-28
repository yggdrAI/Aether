//! API keys. A running keyring (Secret Service) is used when there is one. Otherwise each key is a file that
//! systemd-creds seals for this user, with this computer's TPM and host key: copied elsewhere, it is worthless.
//! Keys never appear in settings, logs, process lists or answers to the window.
use crate::util::*;
use std::{fs, path::PathBuf};
fn keyring() -> bool { have("secret-tool") && run(&["busctl", "--user", "call", "org.freedesktop.DBus", "/", "org.freedesktop.DBus", "NameHasOwner", "s", "org.freedesktop.secrets"], None, 1500).is_ok_and(|t| t.trim() == "b true") }
fn file(n: &str) -> PathBuf { conf_dir().join("secrets").join(format!("{n}.cred")) }
fn good(n: &str) -> Result<(), String> { if !n.is_empty() && n.len() < 80 && n.chars().all(|c| c.is_ascii_alphanumeric() || "-_".contains(c)) { Ok(()) } else { Err("That is not a name for a key".into()) } }
pub fn place() -> &'static str { if keyring() { "your keyring" } else { "a file sealed to this computer and user (systemd-creds)" } }
pub fn set(n: &str, v: &str) -> Result<(), String> {
    good(n)?; let v = v.trim(); if v.is_empty() || v.len() > 4000 || v.chars().any(|c| c.is_control() || c.is_whitespace()) { return Err("That does not look like a key".into()) }
    if keyring() { run(&["secret-tool", "store", "--label", &format!("Aether Nexus: {n}"), "application", "aether-nexus", "name", n], Some(v.as_bytes()), 60000)?; let _ = fs::remove_file(file(n)); return Ok(()) }
    let sealed = run(&["systemd-creds", "--user", "encrypt", &format!("--name=aether-nexus-{n}"), "-", "-"], Some(v.as_bytes()), 20000).map_err(|e| format!("The key could not be sealed, so it was not saved: {e}"))?;
    private_dir(&conf_dir().join("secrets")); save(&file(n), &sealed)
}
pub fn get(n: &str) -> Option<String> {
    good(n).ok()?;
    if file(n).exists() { return run(&["systemd-creds", "--user", "decrypt", &format!("--name=aether-nexus-{n}"), &file(n).display().to_string(), "-"], None, 20000).ok().filter(|v| !v.is_empty()) }
    if keyring() { return run(&["secret-tool", "lookup", "application", "aether-nexus", "name", n], None, 30000).ok().filter(|v| !v.is_empty()) } None
}
/// Whether there is one, without opening it
pub fn has(n: &str) -> bool { good(n).is_ok() && (file(n).exists() || keyring() && run(&["secret-tool", "search", "application", "aether-nexus", "name", n], None, 5000).is_ok_and(|t| !t.trim().is_empty())) }
pub fn del(n: &str) -> Result<(), String> { good(n)?; let _ = fs::remove_file(file(n)); if keyring() { let _ = run(&["secret-tool", "clear", "application", "aether-nexus", "name", n], None, 10000); } Ok(()) }
