# Agent instructions

id_voomkiller is one small tool in its own repository: a crate (`id_voomkiller`,
binary `oomkiller`) and a flake (package, overlay, NixOS module, checks). It is
part of a set of `id_v*` tools kept on each other's latest releases by
[equilibrium](https://github.com/Industrial/equilibrium).

## Layout

| Path | What |
|------|------|
| `src/cli.vlt` | The command line: no arguments is the daemon; `status`, `--help`, `--version`; anything else exits 2 |
| `src/policy.vlt` | Pure decisions: the threshold, the victim, the log lines |
| `src/ports.vlt` | Capabilities, errors, the environment |
| `src/daemon.vlt` | The check and its schedule, as effects; tested against fakes |
| `src/live.vlt` | The real machine (sysinfo, /proc, kill(1)) and `run_main`; the only file that touches it |
| `src/lib.rs`, `src/main.rs` | `include!`s of the generated Rust, and the entry point |
| `tests/vlt/binary.vlt`, `tests/suite.rs` | The binary itself, run until interrupted (exit 130); `suite.rs` `include!`s it |
| `build.rs` | Compiles `src/*.vlt` into `OUT_DIR` and `tests/vlt/*.vlt` into `OUT_DIR/tests` with `voltaic-driver` |
| `coverage.toml` | `min = N`, the coverage gate's minimum; nothing else is allowed in it |
| `nix/package.nix` | The package, from `Cargo.lock` alone (no generated Cargo.nix) |
| `nix/module.nix` | `services.id_voomkiller`: unit `oomkiller.service` and its hardening |
| `nix/test.nix` | NixOS VM test: runs as its user, kills that user's hog past 90% |
| `devenv.nix` | The development environment; `flake.nix` never imports it |

## Commands

Run everything through devenv; nothing else is assumed on PATH.

```sh
devenv shell -- check       # fmt, clippy -D warnings, tests, cargo package
devenv shell -- check-nix   # alejandra, nix flake check (package + VM test)
devenv test                 # both: the CI gate
devenv shell -- coverage    # cargo llvm-cov, then id_vcov check against coverage.toml
```

## Coverage

Line coverage of the `.vlt` source is gated in CI (the `coverage` job, run by
[id_vcov](https://github.com/Industrial/id_vcov) at the pin of flake.nix's
`id_vcov` input) at the ratchet value in `coverage.toml` (`min = N`, nothing else).
There are no exclusions and none may be added: no ignore comments, no exclude list,
no path filter. A path without a test seam gets a capability with a live and an
in-memory implementation, not an exception. The value may only rise.

## Rules

- Source is Voltaic (`.vlt`) on id_effect. Do not add hand-written Rust beyond
  the `include!`s, and no hand-rolled threads, loops or retries: use id_effect's
  `Schedule` and effects.
- Voltaic and id_effect are pinned exactly (`=x.y.z`). Bump them deliberately and
  run the full gate: the compiler decides what this daemon kills.
- `Cargo.lock` is committed and is what Nix builds from. After any dependency
  change, `cargo metadata` (or a build) updates it; never hand-edit it.
- Behaviour changes need a test in the `.vlt` file they touch, and a VM test
  change when the unit's behaviour on a host changes.
- Keep the binary and unit name `oomkiller`: hosts and journals depend on it.
- Commits are conventional (`feat:`, `fix:`, `chore:` …): equilibrium picks the
  next release version from them.

## Releases

A tag `vX.Y.Z` is a release. equilibrium cuts them: after its own work merges, it
opens a release pull request (`chore(release): vX.Y.Z`: Cargo.toml's version,
Cargo.lock, CHANGELOG.md), and once that merges it pushes the tag. `publish.yml`
then checks the tag against Cargo.toml's version, creates the GitHub Release,
attaches the binary, .crate and SBOM, and publishes to crates.io. Tags are not
signed. Flake consumers pin the tag (`github:Industrial/id_voomkiller/vX.Y.Z`), and
equilibrium moves that pin.
