use std::env;
use std::io::{Read, Write};
use std::net::{TcpListener, TcpStream};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::Arc;
use std::thread;
use std::time::Duration;

const MAX_CONN: usize = 8;
const WORKER_STACK_BYTES: usize = 128 * 1024; // 128 KB per thread (aman untuk RAM 64 MB)

struct ConnGuard(Arc<AtomicUsize>);

impl Drop for ConnGuard {
    fn drop(&mut self) {
        self.0.fetch_sub(1, Ordering::AcqRel);
    }
}

fn main() {
    let bind = env::var("MIKROWRT_BIND").unwrap_or_else(|_| "192.168.1.1:8080".into());
    let token = env::var("MIKROWRT_TOKEN").unwrap_or_default();
    if token.len() < 16 {
        eprintln!("MIKROWRT_TOKEN wajib diisi, minimal 16 karakter");
        std::process::exit(1);
    }

    let listener = TcpListener::bind(&bind).unwrap_or_else(|e| {
        eprintln!("gagal bind {bind}: {e}");
        std::process::exit(1);
    });
    println!("mikrowrt-daemon dengar di {bind}");

    let active = Arc::new(AtomicUsize::new(0));
    let token = Arc::new(token);

    for stream in listener.incoming() {
        let Ok(stream) = stream else { continue };

        // Atomic check-and-increment agar tidak pernah melewati MAX_CONN
        let prev = active.fetch_add(1, Ordering::AcqRel);
        if prev >= MAX_CONN {
            active.fetch_sub(1, Ordering::AcqRel);
            drop(stream);
            continue;
        }

        let guard = ConnGuard(Arc::clone(&active));
        let token = Arc::clone(&token);

        let spawned = thread::Builder::new()
            .name("api-worker".into())
            .stack_size(WORKER_STACK_BYTES)
            .spawn(move || {
                let _guard = guard;
                handle(stream, &token);
            });

        if spawned.is_err() {
            // guard sudah di-drop jika spawn gagal -> active otomatis berkurang
            continue;
        }
    }
}

fn handle(mut stream: TcpStream, token: &str) {
    let _ = stream.set_read_timeout(Some(Duration::from_secs(3)));
    let _ = stream.set_write_timeout(Some(Duration::from_secs(3)));

    let mut buf = [0u8; 8192];
    let Ok(n) = stream.read(&mut buf) else { return };
    if n == 0 {
        return;
    }

    let req = String::from_utf8_lossy(&buf[..n]);
    let mut lines = req.lines();
    let first = lines.next().unwrap_or("");
    let mut parts = first.split_whitespace();
    let method = parts.next().unwrap_or("");
    let raw_path = parts.next().unwrap_or("");
    let path = raw_path.split('?').next().unwrap_or(raw_path);

    let auth_ok = req.lines().skip(1).any(|l| {
        let l = l.trim();
        l.len() > 22
            && l.is_char_boundary(22)
            && l[..22].eq_ignore_ascii_case("authorization: bearer ")
            && constant_time_eq(l[22..].trim(), token)
    });

    let (code, reason, body) = match (method, path) {
        ("GET", "/health") => (200, "OK", "{\"status\":\"ok\"}".to_string()),
        ("GET", "/metrics") if auth_ok => (200, "OK", metrics_json()),
        ("GET", "/metrics") => (401, "Unauthorized", "{\"error\":\"unauthorized\"}".to_string()),
        ("GET", "/status/summary") if auth_ok => (200, "OK", status_summary_json()),
        ("GET", "/status/summary") => {
            (401, "Unauthorized", "{\"error\":\"unauthorized\"}".to_string())
        }
        _ => (404, "Not Found", "{\"error\":\"not found\"}".to_string()),
    };

    let resp = format!(
        "HTTP/1.1 {code} {reason}\r\nContent-Type: application/json\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{body}",
        body.len()
    );
    let _ = stream.write_all(resp.as_bytes());
    let _ = stream.flush();
}

fn constant_time_eq(a: &str, b: &str) -> bool {
    let (a, b) = (a.as_bytes(), b.as_bytes());
    if a.len() != b.len() {
        return false;
    }
    a.iter().zip(b).fold(0u8, |acc, (x, y)| acc | (x ^ y)) == 0
}

fn read_meminfo() -> (u64, u64, u64) {
    let mut total = 0u64;
    let mut free = 0u64;
    let mut available = 0u64;

    if let Ok(text) = std::fs::read_to_string("/proc/meminfo") {
        for line in text.lines() {
            let mut parts = line.split_whitespace();
            let Some(key) = parts.next() else { continue };
            let Some(val) = parts.next().and_then(|v| v.parse::<u64>().ok()) else {
                continue;
            };
            match key {
                "MemTotal:" => total = val,
                "MemFree:" => free = val,
                "MemAvailable:" => available = val,
                _ => {}
            }
        }
    }

    (total, free, available)
}

fn metrics_json() -> String {
    let (mem_total, mem_free, mem_avail) = read_meminfo();

    let mut ifaces = String::new();
    if let Ok(text) = std::fs::read_to_string("/proc/net/dev") {
        for line in text.lines().skip(2) {
            let Some((name, rest)) = line.split_once(':') else {
                continue;
            };
            let f: Vec<&str> = rest.split_whitespace().collect();
            if f.len() < 16 {
                continue;
            }
            let rx_bytes: u64 = f[0].parse().unwrap_or(0);
            let tx_bytes: u64 = f[8].parse().unwrap_or(0);
            let clean_name: String = name
                .trim()
                .chars()
                .filter(|c| c.is_ascii_alphanumeric() || matches!(c, '-' | '_' | '.'))
                .collect();

            if !ifaces.is_empty() {
                ifaces.push(',');
            }
            ifaces.push_str(&format!(
                "{{\"name\":\"{clean_name}\",\"rx_bytes\":{rx_bytes},\"tx_bytes\":{tx_bytes}}}"
            ));
        }
    }

    format!(
        "{{\"mem_total_kb\":{mem_total},\"mem_free_kb\":{mem_free},\"mem_available_kb\":{mem_avail},\"interfaces\":[{ifaces}]}}"
    )
}

fn read_uptime_sec() -> u64 {
    std::fs::read_to_string("/proc/uptime")
        .ok()
        .and_then(|t| t.split_whitespace().next().map(str::to_string))
        .and_then(|first| first.split('.').next().and_then(|s| s.parse::<u64>().ok()))
        .unwrap_or(0)
}

fn sanitize_decimal(tok: Option<&str>) -> String {
    let Some(s) = tok else {
        return "0.00".to_string();
    };
    let valid = !s.is_empty()
        && s.bytes().all(|b| b.is_ascii_digit() || b == b'.')
        && s.bytes().filter(|&b| b == b'.').count() <= 1
        && !s.starts_with('.')
        && !s.ends_with('.');
    if valid {
        s.to_string()
    } else {
        "0.00".to_string()
    }
}

fn read_loadavg() -> (String, String, String) {
    if let Ok(text) = std::fs::read_to_string("/proc/loadavg") {
        let mut parts = text.split_whitespace();
        let l1 = sanitize_decimal(parts.next());
        let l5 = sanitize_decimal(parts.next());
        let l15 = sanitize_decimal(parts.next());
        return (l1, l5, l15);
    }
    ("0.00".into(), "0.00".into(), "0.00".into())
}

fn read_dhcp_lease_count() -> usize {
    std::fs::read_to_string("/tmp/dhcp.leases")
        .map(|t| t.lines().filter(|l| !l.trim().is_empty()).count())
        .unwrap_or(0)
}

fn status_summary_json() -> String {
    let uptime_sec = read_uptime_sec();
    let (l1, l5, l15) = read_loadavg();
    let (mem_total, mem_free, mem_avail) = read_meminfo();
    let dhcp_leases = read_dhcp_lease_count();

    format!(
        "{{\"uptime_sec\":{uptime_sec},\"loadavg\":[{l1},{l5},{l15}],\"mem_total_kb\":{mem_total},\"mem_free_kb\":{mem_free},\"mem_available_kb\":{mem_avail},\"dhcp_leases\":{dhcp_leases}}}"
    )
}
