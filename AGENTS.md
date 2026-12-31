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
| `src/daemon.vlt` | The check and its schedule, as effects |
| `src/live.vlt` | The real machine (sysinfo, /proc, kill(1)) and `run_main`; the only file that touches it |
| `src/lib.rs`, `src/main.rs` | `id_vbdd::module!` per module (its code and its spec), and the entry point |
| `spec/unit/<m>.vlt` | Module `m`'s scenarios, compiled inside `m`: `import super::{…}` reaches private items |
| `spec/e2e/cli.vlt`, `tests/e2e.rs` | The binary's scenarios (the daemon until SIGINT, every flag), and the test target that runs them |
| `build.rs` | Compiles `src/`, `spec/unit/` and `spec/e2e/` into `OUT_DIR` with `voltaic-driver` |
| `coverage.toml` | `min = N`, the coverage gate's minimum; nothing else is allowed in it |
| `nix/package.nix` | The package, from `Cargo.lock` alone (no generated Cargo.nix) |
| `nix/module.nix` | `services.id_voomkiller`: unit `oomkiller.service` and its hardening |
| `nix/test.nix` | NixOS VM test: runs as its user, kills that user's hog past 90% |
| `devenv.nix` | The development environment; `flake.nix` never imports it |
| `moon.yml`, `.moon/workspace.yml` | The gates as moon tasks with their inputs; the cache shared across worktrees |
| `bin/onboard` | GitHub settings, topic and the `main` ruleset (`.github/rulesets/main.json`) |
| `bin/same-codegen` | Whether src's generated Rust, test code left out, is the same as at a base commit |
| `docs/` | The documentation; `docs/README.md` is its index |

## Commands

Run everything through devenv; nothing else is assumed on PATH.

```sh
devenv shell -- check       # fmt, clippy -D warnings, tests, cargo package
devenv shell -- check-nix   # alejandra, nix flake check (package + VM test)
devenv shell -- bdd         # every scenario; `bdd 'daemon/tick/*'` runs the ids a glob selects
devenv shell -- lint        # voltaic fmt --check on src, vbdd lint, vbdd lint --docs
devenv shell -- coverage    # cargo llvm-cov, then id_vcov check against coverage.toml
devenv shell -- bin/same-codegen [BASE]   # src's generated Rust unchanged since BASE?
devenv test                 # check and check-nix: the CI gate
```

CI runs seven jobs, all required on `main`: devenv, flake, reproduce, gitleaks,
coverage, bdd, lint.

The gates are moon tasks (`moon.yml`, project `repo`); the devenv scripts above only run
`moon run repo:<gate>`. A gate whose inputs match a run in this checkout or in any git
worktree of it (`.moon/workspace.yml` shares the cache) is replayed, output included,
instead of run again. A gate that reads a file its `inputs` do not list can pass stale:
add the file to `moon.yml` when you add such a read. `moon run repo:<gate> --force`
re-runs one regardless.

## Tests

Every test is an [id_vbdd](https://github.com/Industrial/id_vbdd) scenario, written as
having / when / then over a world `W` (see [docs/scenarios.md](docs/scenarios.md)). There
are no `test "…"` blocks and no `#[test]`: `vbdd lint` fails on them, on a `raw`
scenario, on a scenario without a `when` or a `then`, and on a spec no `module!` wires.

The git hooks (installed by `devenv shell`) run at commit time: rustfmt, alejandra,
gitleaks, `vlt-fmt` (staged `src/*.vlt` as `voltaic fmt` leaves them), `vbdd-lint`, and
`bdd-fast` (`moon run repo:test`, that is `cargo test --lib -q`, the unit specs, under
`systemd-run --user --scope -p
MemoryMax=8G`; `VBDD_HOOK_WRAP` replaces that wrapper). Specs are not formatted:
`voltaic fmt` 3.1.0 puts a whole suite on one line.

## Coverage

Line coverage of the `.vlt` source is gated in CI (the `coverage` job, run by
[id_vcov](https://github.com/Industrial/id_vcov) at the pin of flake.nix's
`id_vcov` input) at the ratchet value in `coverage.toml` (`min = N`, nothing else).
`spec/` is test code: it covers `src/`, and is never counted itself.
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
- Behaviour changes need a scenario in the module's spec, and a VM test change
  when the unit's behaviour on a host changes.
- Keep the binary and unit name `oomkiller`: hosts and journals depend on it.
- Commits are conventional (`feat:`, `fix:`, `chore:` …): equilibrium picks the
  next release version from them.
- Agents never switch a host to a new build: the unit runs on real hosts, and
  releases reach them through equilibrium and the fleet's own deploys.

## Gotchas

- The live scenarios run on the real machine: `spec/unit/live.vlt`'s probe and
  process table read this host, and `spec/e2e/cli.vlt` starts the real daemon
  until it is interrupted. If memory use is past 90% while they run, it kills your largest
  process, as the host's own oomkiller would.
- kill(1)'s outcomes cannot all happen on a working host, so `outcome` takes the
  `Output` as a value and its scenarios make those up.
- sysinfo 0.33's `refresh_all` keeps dead processes, and a plain process refresh
  leaves command lines empty (#2): `refreshed` names memory and the command line.
- After changing build.rs in a shared CARGO_TARGET_DIR, cargo may keep running the
  old build script (an `include!` of `spec/unit/<m>.rs` not found): `cargo clean -p
  id_voomkiller`.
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
