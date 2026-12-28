//! Compile `src/*.vlt` into `OUT_DIR` and `tests/vlt/*.vlt` into `OUT_DIR/tests`,
//! with Voltaic as a library: no `voltaic` binary at build time, so crate2nix's
//! buildRustCrate builds this like any crate. Adapted from Voltaic's
//! `examples/cargo-project/build.rs`.

use std::path::Path;

fn compile(from: &str, to: &Path) {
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
    std::fs::create_dir_all(out.join("tests")).expect("OUT_DIR is writable");
    compile("src", out);
    compile("tests/vlt", &out.join("tests"));
}
