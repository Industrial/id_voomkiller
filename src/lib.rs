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
//! Every test is an id_vbdd scenario: `spec/unit/<m>.vlt` is module `m`'s spec, compiled inside
//! it by `id_vbdd::module!` (so it reaches m's private items) and run by `cargo test` as one
//! libtest test, `m::spec::scenarios`. `build.rs` compiles `src/` and `spec/unit/` into
//! `OUT_DIR`; these macro calls are the only Rust in the library.

// Every public item is documented (`-- |` in the .vlt); CI's clippy -D warnings makes it a gate.
#![warn(missing_docs)]
// Lints on the shape of Voltaic's emitted Rust (the specs' included), not on decisions in the source.
#![allow(
    clippy::collapsible_if,
    clippy::collapsible_else_if,
    clippy::needless_borrow,
    clippy::needless_borrows_for_generic_args,
    clippy::needless_return,
    clippy::no_effect,
    clippy::question_mark,
    clippy::redundant_closure,
    clippy::redundant_pattern_matching,
    clippy::unused_unit,
    clippy::while_let_on_iterator
)]

id_vbdd::module! {
    /// The pure decisions: the threshold, the victim, and what the journal says.
    pub policy
}

id_vbdd::module! {
    /// The command line, read without touching anything.
    pub cli
}

id_vbdd::module! {
    /// The capabilities: memory, the process table, the killer, the journal and the owner.
    pub ports
}

id_vbdd::module! {
    /// The check and its schedule, as effects over the capabilities.
    pub daemon
}

id_vbdd::module! {
    /// The real capabilities and the program's entry point.
    pub live
}
