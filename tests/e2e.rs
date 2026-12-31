//! The binary end to end: `spec/e2e/cli.vlt`'s scenarios, compiled by `build.rs`, run by
//! `cargo test --test e2e`. A test target without libtest (`harness = false` in Cargo.toml):
//! `main` runs the suite and panics, failing the test, when a scenario fails.
//! `VBDD_SCENARIO=<glob>` runs only the ids it selects.

// Lints on the shape of Voltaic's emitted Rust, as in src/lib.rs.
#![allow(clippy::needless_borrow, clippy::needless_borrows_for_generic_args)]

mod spec {
    #[allow(unused_imports)]
    use id_vbdd::unit::*;

    include!(concat!(env!("OUT_DIR"), "/spec/e2e/cli.rs"));

    // id_vbdd::module!'s step shims, typed to this spec's world: module! is for src modules.
    #[allow(dead_code)]
    fn having(title: &str, f: impl 'static + Fn(W) -> W) -> Step<W> {
        id_vbdd::unit::having(title, f)
    }

    fn when(title: &str, f: impl 'static + Fn(W) -> W) -> Step<W> {
        id_vbdd::unit::when(title, f)
    }

    fn then(title: &str, f: impl 'static + Fn(&W) -> Check) -> Step<W> {
        id_vbdd::unit::then(title, f)
    }
}

fn main() {
    id_vbdd::unit::check(&spec::suite());
}
