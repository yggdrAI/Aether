//! The few system calls the standard library does not offer. No third-party code: the C library is there anyway.
use std::ffi::{c_int, c_void};
use std::io;
use std::os::fd::{AsRawFd, FromRawFd, OwnedFd};

mod c {
    use super::*;
    extern "C" {
        pub fn getuid() -> u32;
        pub fn kill(pid: c_int, sig: c_int) -> c_int;
        pub fn setpriority(which: c_int, who: u32, prio: c_int) -> c_int;
        pub fn sched_setaffinity(pid: c_int, size: usize, mask: *const u64) -> c_int;
        pub fn sched_getaffinity(pid: c_int, size: usize, mask: *mut u64) -> c_int;
        pub fn socket(domain: c_int, kind: c_int, proto: c_int) -> c_int;
        pub fn send(fd: c_int, buf: *const c_void, len: usize, flags: c_int) -> isize;
        pub fn recv(fd: c_int, buf: *mut c_void, len: usize, flags: c_int) -> isize;
        pub fn setsockopt(fd: c_int, level: c_int, name: c_int, val: *const c_void, len: u32) -> c_int;
        pub fn ioctl(fd: c_int, req: u64, arg: *mut c_void) -> c_int;
    }
}
fn done(r: c_int) -> io::Result<()> { if r == 0 { Ok(()) } else { Err(io::Error::last_os_error()) } }

pub fn uid() -> u32 { unsafe { c::getuid() } }
pub fn signal(pid: i32, sig: i32) -> io::Result<()> {
    if pid <= 1 { return Err(io::ErrorKind::InvalidInput.into()) } // 0 and negative numbers mean whole groups
    done(unsafe { c::kill(pid, sig) })
}
pub fn set_nice(pid: i32, nice: i32) -> io::Result<()> { done(unsafe { c::setpriority(0, pid as u32, nice) }) }
pub fn affinity(pid: i32) -> Option<u64> { let mut m = [0u64; 16]; if unsafe { c::sched_getaffinity(pid, 128, m.as_mut_ptr()) } > 0 || m[0] != 0 { Some(m[0]) } else { None } }
pub fn set_affinity(tid: i32, mask: u64) -> io::Result<()> { let mut m = [0u64; 16]; m[0] = mask; done(unsafe { c::sched_setaffinity(tid, 128, m.as_ptr()) }) }

/// Switches copy-on-write off for a new, empty file. Btrfs only writes directly to the drive then.
pub fn no_cow(f: &std::fs::File) { let mut v: i64 = 0x0080_0000; unsafe { c::ioctl(f.as_raw_fd(), 0x4008_6602, &mut v as *mut i64 as *mut c_void); } }

/// Bytes sent and received by every TCP connection: (socket inode, received, acknowledged by the other side).
/// The kernel's own counters (what `ss -ti` shows), readable without administrator rights.
pub fn tcp() -> Option<Vec<(u64, u64, u64)>> {
    let fd = unsafe { c::socket(16, 3 | 0o2000000, 4) }; // AF_NETLINK, SOCK_RAW | CLOEXEC, NETLINK_SOCK_DIAG
    if fd < 0 { return None }
    let fd = unsafe { OwnedFd::from_raw_fd(fd) };
    let wait = [1i64, 0]; unsafe { c::setsockopt(fd.as_raw_fd(), 1, 20, wait.as_ptr() as *const c_void, 16); }
    let mut out = vec![]; let mut buf = vec![0u8; 65536];
    for family in [2u8, 10] {
        let mut q = [0u8; 72];
        q[0..4].copy_from_slice(&72u32.to_ne_bytes()); q[4..6].copy_from_slice(&20u16.to_ne_bytes()); q[6..8].copy_from_slice(&0x301u16.to_ne_bytes());
        q[16] = family; q[17] = 6; q[18] = 2; // TCP, with INET_DIAG_INFO
        q[20..24].copy_from_slice(&0x1ffu32.to_ne_bytes()); // everything except listening sockets
        if unsafe { c::send(fd.as_raw_fd(), q.as_ptr() as *const c_void, 72, 0) } != 72 { return None }
        'dump: loop {
            let n = unsafe { c::recv(fd.as_raw_fd(), buf.as_mut_ptr() as *mut c_void, buf.len(), 0) };
            if n <= 0 { return None }
            let (b, mut at) = (&buf[..n as usize], 0);
            while at + 16 <= b.len() {
                let len = u32at(b, at) as usize; let kind = u16::from_ne_bytes([b[at + 4], b[at + 5]]);
                if kind == 3 { break 'dump } if kind == 2 { return None } if len < 16 || at + len > b.len() { break }
                if len >= 88 {
                    let m = &b[at + 16..at + len]; let inode = u32at(m, 68) as u64; let mut a = 72;
                    while a + 4 <= m.len() {
                        let (l, t) = (u16::from_ne_bytes([m[a], m[a + 1]]) as usize, u16::from_ne_bytes([m[a + 2], m[a + 3]]));
                        if l < 4 || a + l > m.len() { break }
                        if t == 2 && l >= 4 + 136 && inode != 0 { out.push((inode, u64at(m, a + 4 + 128), u64at(m, a + 4 + 120))) }
                        a += (l + 3) & !3;
                    }
                }
                at += (len + 3) & !3;
            }
        }
    }
    Some(out)
}
fn u32at(b: &[u8], i: usize) -> u32 { u32::from_ne_bytes(b[i..i + 4].try_into().unwrap()) }
fn u64at(b: &[u8], i: usize) -> u64 { u64::from_ne_bytes(b[i..i + 8].try_into().unwrap()) }
