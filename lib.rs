//! بروتوكول LightSpeed v3 (بدون FEC). Powered by LightSpeed
//! (https://github.com/ShibbityShwab/lightspeed) — استخدام غير تجاري فقط.
use std::ffi::{c_char, c_int, CStr};
use std::net::{Ipv4Addr, UdpSocket};
use std::sync::atomic::{AtomicI32, AtomicU16, Ordering};
use std::time::{Duration, Instant};

const HEADER: usize = 24;
const VERSION: u8 = 3;
const KEEPALIVE: u8 = 1;
const RELAY_PORT: u16 = 4434;

static SEQ: AtomicU16 = AtomicU16::new(0);
static LATENCY: AtomicI32 = AtomicI32::new(-1);

/// يُضبط وقت البناء: SH_TOKEN=8 خانات hex، نفس القيمة على السيرفر
fn token() -> u32 {
    option_env!("SH_TOKEN")
        .and_then(|t| u32::from_str_radix(t, 16).ok())
        .unwrap_or(0)
}

fn header(flags: u8, dst_ip: [u8; 4], dst_port: u16) -> [u8; HEADER] {
    let mut h = [0u8; HEADER];
    h[0] = (VERSION << 4) | flags;
    h[1..5].copy_from_slice(&token().to_be_bytes());
    h[5..7].copy_from_slice(&SEQ.fetch_add(1, Ordering::Relaxed).to_be_bytes());
    // 7..11 الطابع الزمني، 11..15 عنوان المصدر: لا يحتاجهما الريلاي
    h[15..19].copy_from_slice(&dst_ip);
    h[21..23].copy_from_slice(&dst_port.to_be_bytes());
    h
}

fn ping(ip: Ipv4Addr) -> std::io::Result<Option<i32>> {
    let s = UdpSocket::bind("0.0.0.0:0")?;
    s.connect((ip, RELAY_PORT))?;
    s.set_read_timeout(Some(Duration::from_millis(500)))?;
    for _ in 0..2 {
        let t = Instant::now();
        s.send(&header(KEEPALIVE, [0; 4], 0))?;
        let mut buf = [0u8; 64];
        if let Ok(n) = s.recv(&mut buf) {
            if n >= HEADER && buf[0] == (VERSION << 4 | KEEPALIVE) {
                return Ok(Some(t.elapsed().as_millis() as i32));
            }
        }
    }
    Ok(None)
}

/// # Safety
/// relay_ip يجب أن يكون نص C صالحاً أو NULL.
#[no_mangle]
pub unsafe extern "C" fn lightspeed_start(relay_ip: *const c_char) -> c_int {
    LATENCY.store(-1, Ordering::Relaxed);
    if relay_ip.is_null() || token() == 0 {
        return -1;
    }
    let ip = CStr::from_ptr(relay_ip).to_str().ok().and_then(|s| s.parse().ok());
    let Some(ip) = ip else { return -1 };
    match ping(ip) {
        Ok(Some(ms)) => {
            LATENCY.store(ms, Ordering::Relaxed);
            0
        }
        _ => -3,
    }
}

#[no_mangle]
pub extern "C" fn lightspeed_stop() -> c_int {
    LATENCY.store(-1, Ordering::Relaxed);
    0
}

#[no_mangle]
pub extern "C" fn lightspeed_current_latency_ms() -> c_int {
    LATENCY.load(Ordering::Relaxed)
}

/// # Safety
/// dst_ip = 4 بايت، data = len بايت، out = cap بايت.
#[no_mangle]
pub unsafe extern "C" fn lightspeed_wrap(
    dst_ip: *const u8,
    dst_port: u16,
    data: *const u8,
    len: usize,
    out: *mut u8,
    cap: usize,
) -> c_int {
    if dst_ip.is_null() || data.is_null() || out.is_null() || cap < HEADER || len > cap - HEADER {
        return -1;
    }
    let ip = [*dst_ip, *dst_ip.add(1), *dst_ip.add(2), *dst_ip.add(3)];
    let out = std::slice::from_raw_parts_mut(out, cap);
    out[..HEADER].copy_from_slice(&header(0, ip, dst_port));
    out[HEADER..HEADER + len].copy_from_slice(std::slice::from_raw_parts(data, len));
    (HEADER + len) as c_int
}

/// # Safety
/// pkt = len بايت.
#[no_mangle]
pub unsafe extern "C" fn lightspeed_unwrap(pkt: *const u8, len: usize) -> c_int {
    if pkt.is_null() || len < HEADER {
        return -1;
    }
    // نقبل فقط حزم البيانات v3 التي تحمل رمزنا
    let h = std::slice::from_raw_parts(pkt, HEADER);
    if h[0] != VERSION << 4 || h[1..5] != token().to_be_bytes() {
        return -1;
    }
    HEADER as c_int
}
