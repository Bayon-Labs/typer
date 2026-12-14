//! Heap held by a loaded Engine (and the peak while loading): cargo run --release --example mem [data_dir]
use std::alloc::{GlobalAlloc, Layout, System};
use std::sync::atomic::{AtomicUsize, Ordering::Relaxed};

struct Counting;
static NOW: AtomicUsize = AtomicUsize::new(0);
static PEAK: AtomicUsize = AtomicUsize::new(0);
unsafe impl GlobalAlloc for Counting {
    unsafe fn alloc(&self, l: Layout) -> *mut u8 {
        let n = NOW.fetch_add(l.size(), Relaxed) + l.size();
        PEAK.fetch_max(n, Relaxed);
        System.alloc(l)
    }
    unsafe fn dealloc(&self, p: *mut u8, l: Layout) {
        NOW.fetch_sub(l.size(), Relaxed);
        System.dealloc(p, l)
    }
    unsafe fn realloc(&self, p: *mut u8, l: Layout, n: usize) -> *mut u8 {
        let now = NOW.fetch_add(n, Relaxed) + n;
        PEAK.fetch_max(now, Relaxed);
        NOW.fetch_sub(l.size(), Relaxed);
        System.realloc(p, l, n)
    }
}
#[global_allocator]
static A: Counting = Counting;

fn main() {
    let dir = std::env::args().nth(1).unwrap_or("../data/out".into());
    let mb = |n: usize| n as f64 / 1e6;
    let e = typer::Engine::load(std::path::Path::new(&dir), None).unwrap();
    println!("loaded: {:.1} MB held, {:.1} MB peak", mb(NOW.load(Relaxed)), mb(PEAK.load(Relaxed)));
    for p in ["knhom tov", "knhom tov sala", "sok sabay te", "ot mean te", "hello bro", "akun chran"] {
        let mut s = String::new();
        for c in p.chars() { s.push(c); e.suggest(&s, 9); }
    }
    println!("after typing: {:.1} MB held, {:.1} MB peak", mb(NOW.load(Relaxed)), mb(PEAK.load(Relaxed)));
}
