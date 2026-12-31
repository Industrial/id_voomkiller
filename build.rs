//! Compile `src/*.vlt` into `OUT_DIR`, the unit specs `spec/unit/*.vlt` into
//! `OUT_DIR/spec/unit` and the binary's specs `spec/e2e/*.vlt` into `OUT_DIR/spec/e2e`,
//! with Voltaic as a library: no `voltaic` binary at build time.
//! `id_vbdd::module!(m)` in src/lib.rs includes both halves of module `m`; tests/e2e.rs
//! includes the e2e spec. Adapted from Voltaic's `examples/cargo-project/build.rs`.

use std::path::Path;

fn compile(from: &str, to: &Path) {
    std::fs::create_dir_all(to).expect("OUT_DIR is writable");
    match voltaic_driver::compile_dir(from.as_ref(), to) {
        Ok(compiled) => {
            for directive in compiled.rerun_directives() {
                println!("{directive}");
            }
            // A `.vlt` added or removed is not covered by the per-file directives.
            println!("cargo::rerun-if-changed={from}");
        }
        Err(diagnostics) => {
            eprint!("{}", voltaic_diag::render(&diagnostics, true));
            // Fail here, with the Voltaic error, not later at a missing include!.
            std::process::exit(1);
        }
    }
}

fn main() {
    let out = std::env::var("OUT_DIR").expect("cargo sets OUT_DIR for a build script");
    let out = Path::new(&out);
    compile("src", out);
    // The specs are test code, but a build script cannot tell a test build from another;
    // compiling them always is cheap, and module! includes them only under cfg(test).
    compile("spec/unit", &out.join("spec").join("unit"));
    compile("spec/e2e", &out.join("spec").join("e2e"));
}
