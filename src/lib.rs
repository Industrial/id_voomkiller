//! id_voomkiller (binary `oomkiller`): a daemon that SIGKILLs the current user's largest process once
//! system memory use reaches 90%.
//!
//! The source is Voltaic on id_effect:
//! - `src/cli.vlt`: the command line, parsed.
//! - `src/policy.vlt`: the pure decisions.
//! - `src/ports.vlt`: the capabilities, error and environment.
//! - `src/daemon.vlt`: the check and its Schedule, as effects.
//! - `src/live.vlt`: the real capabilities and the run_main edge.
//!
//! `build.rs` compiles them into `OUT_DIR`, and these `include!`s are the only Rust in the library.

// Every public item is documented (`-- |` in the .vlt); CI's clippy -D warnings makes it a gate.
#![warn(missing_docs)]

/// The pure decisions: the threshold, the victim, and what the journal says.
pub mod policy {
    include!(concat!(env!("OUT_DIR"), "/policy.rs"));
}

/// The command line, read without touching anything.
pub mod cli {
    include!(concat!(env!("OUT_DIR"), "/cli.rs"));
}

/// The capabilities: memory, the process table, the killer, the journal and the owner.
pub mod ports {
    include!(concat!(env!("OUT_DIR"), "/ports.rs"));
}

/// The check and its schedule, as effects over the capabilities.
pub mod daemon {
    include!(concat!(env!("OUT_DIR"), "/daemon.rs"));
}

/// The real capabilities and the program's entry point.
pub mod live {
    include!(concat!(env!("OUT_DIR"), "/live.rs"));
}
