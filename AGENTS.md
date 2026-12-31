# Agent instructions

id_voomkiller is one small tool in its own repository: a crate (`id_voomkiller`,
binary `oomkiller`) and a flake (package, overlay, NixOS module, checks). It is
part of a set of `id_v*` tools kept on each other's latest releases by
[equilibrium](https://github.com/Industrial/equilibrium).

## What the tool is for

A desktop host's last line before a memory freeze: once system memory use reaches
90%, SIGKILL the largest process of the user the daemon runs as. It runs as a
hardened systemd unit (`oomkiller.service`) on the fleet's hosts, as the desktop
user. It must never kill another user's process (root's included), never act on a
broken reading (a zero total stops it), and never start a watcher for a command
line it does not know.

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
| `bin/same-codegen` | Whether src's generated Rust, test code left out, is the same as at a base commit |
| `docs/` | The documentation; `docs/README.md` is its index |

## Commands

Run everything through devenv; nothing else is assumed on PATH.

```sh
devenv shell -- check       # fmt, clippy -D warnings, tests, cargo package
devenv shell -- check-nix   # alejandra, nix flake check (package + VM test)
devenv test                 # both: the CI gate
devenv shell -- coverage    # cargo llvm-cov, then id_vcov check against coverage.toml
devenv shell -- bin/same-codegen [BASE]   # src's generated Rust unchanged since BASE?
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
- Every public item, field, variant and trait method has a `-- |` doc comment:
  `#![warn(missing_docs)]` in `src/lib.rs`, made an error by clippy `-D warnings`.
- Voltaic and id_effect are pinned exactly (`=x.y.z`). Bump them deliberately and
  run the full gate: the compiler decides what this daemon kills.
- `Cargo.lock` is committed and is what Nix builds from. After any dependency
  change, `cargo metadata` (or a build) updates it; never hand-edit it.
- Behaviour changes need a test, and a VM test change when the unit's behaviour
  on a host changes.
- Keep the binary and unit name `oomkiller`: hosts and journals depend on it.
- Commits are conventional (`feat:`, `fix:`, `chore:` …): equilibrium picks the
  next release version from them.
- Agents never switch a host to a new build: the unit runs on real hosts, and
  releases reach them through equilibrium and the fleet's own deploys.

## Gotchas

- The live tests run on the real machine: `live.vlt`'s probe and process table
  read this host, and the binary test starts the real daemon until it is
  interrupted. If memory use is past 90% while they run, it kills your largest
  process, as the host's own oomkiller would.
- kill(1)'s outcomes cannot all happen on a working host, so `outcome` takes the
  `Output` as a value and its tests make those up.
- sysinfo 0.33's `refresh_all` keeps dead processes, and a plain process refresh
  leaves command lines empty (#2): `refreshed` names memory and the command line.
- A `voltaic fmt` run, doc comments and moved tests must not change the program:
  prove it with `bin/same-codegen origin/main` (and, for a formatting commit,
  `voltaic hash --normalised src/*.vlt` before and after).

## Releases

A tag `vX.Y.Z` is a release. equilibrium cuts them: after its own work merges, it
opens a release pull request (`chore(release): vX.Y.Z`: Cargo.toml's version,
Cargo.lock, CHANGELOG.md), and once that merges it pushes the tag. `publish.yml`
then checks the tag against Cargo.toml's version, creates the GitHub Release,
attaches the binary, .crate and SBOM, and publishes to crates.io. Tags are not
signed. Flake consumers pin the tag (`github:Industrial/id_voomkiller/vX.Y.Z`), and
equilibrium moves that pin. CHANGELOG.md is written by those release pull requests
from the conventional commits; do not add an `Unreleased` section by hand.
