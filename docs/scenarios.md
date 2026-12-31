# Scenarios

Every test of id_voomkiller is an [id_vbdd](https://github.com/Industrial/id_vbdd)
scenario: no `test "…"` blocks, no `#[test]`. `vbdd lint` (the `lint` CI job and the
`vbdd-lint` hook) fails on either.

## Where they live

| Path | What | Run by |
|------|------|--------|
| `spec/unit/policy.vlt` | The decisions, fed chosen readings and processes | `policy::spec::scenarios` |
| `spec/unit/cli.vlt` | The command line | `cli::spec::scenarios` |
| `spec/unit/ports.vlt` | What `DaemonError` says to the operator | `ports::spec::scenarios` |
| `spec/unit/daemon.vlt` | `tick`, `step`, `run_on`, `status`, `daemon` on recording fakes, on virtual time | `daemon::spec::scenarios` |
| `spec/unit/live.vlt` | The real capabilities on this machine; kill(1)'s outcomes made up | `live::spec::scenarios` |
| `spec/e2e/cli.vlt` | The binary as a host runs it, the daemon until SIGINT included | `tests/e2e.rs` (`cargo test --test e2e`) |

`id_vbdd::module!(m)` in `src/lib.rs` compiles `spec/unit/m.vlt` inside module `m`, so
`import super::{…}` reaches its private items (`KIB`, `outcome`, `LiveKiller`, …):
nothing is made public for a test. Both trees are test code for coverage: they cover
`src/`, and are never counted.

## How one reads

```voltaic
-- | What a policy scenario looks at.
@derive Debug Clone Default
pub data W
  -- | Used and total memory, in bytes.
  pub used u64
  pub total u64
  -- | Whether the threshold is exceeded.
  pub exceeded (Option (Result bool String))

suite = feature "policy" "The decisions, with no I/O" ([
  rule "threshold" "memory past 90% of total is exceeded; a zero total is broken" ([
    outline "exceeded" "at or past 90% is exceeded, under it is not" ([(89, 100, false), (90, 100, true)]) (\row -> [
      having "a reading" (move \w -> W { used = row.0, total = row.1, ...w }),
      when "the threshold is checked" (\w -> W { exceeded = Some (threshold_exceeded w.used w.total), ...w }),
      then "it is exceeded or not" (move \w -> eq (w.exceeded.clone ()) (Some (Ok row.2)))
    ]),
  ]),
])
```

- Every scenario starts from `W::default ()`: `having` sets the scene, `when` is the one
  step that calls the code under test, `then` checks with `eq`, `is_true`, `none`, `len`,
  `err_has`, `all` and the rest, which name what they expected and what they found.
- `outline` runs the same steps over typed rows (`policy/threshold/exceeded#1`, `#2`, …).
- The daemon's world holds what a run settled to (`ticked`, `finished`), what the
  recording killer killed and what the recording journal wrote, so a `then` reads
  values, not mutexes.

## Running them

```sh
devenv shell -- bdd                        # all of them; JUnit per feature in target/bdd/
devenv shell -- bdd 'daemon/schedule/*'    # the ids a glob selects (VBDD_SCENARIO)
cargo test --lib -q                        # the unit specs alone: the bdd-fast hook
```

`spec/e2e/cli.vlt` runs the real daemon until it is interrupted: if memory use is past
90% at that moment it acts, as the host's own oomkiller would. Its `help/readme`
scenario fails when README.md stops naming a flag or command that `--help` names.

`voltaic fmt` is not run on specs: at 3.1.0 it puts a whole suite on one line. `src/`
is formatted (`lint`, the `vlt-fmt` hook).
