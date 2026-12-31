# Design

oomkiller is one check, repeated: read memory; under 90% do nothing; past it,
kill the largest process the daemon's own user owns, and say so in the journal.

## What it decides

`src/policy.vlt`, with no I/O:

- `threshold_exceeded used total`: `used * 100 >= total * 90`, in u128, so it is
  exact for any u64 reading. A zero total is an error, not an idle machine: the
  daemon stops on it (exit 1) rather than act on a broken reading.
- `pick_victim processes uid`: the largest RSS among the processes `uid` owns.
  Other users' processes, root's included, are never candidates.
- `journal tick`: what a check's outcome looks like in the log. Integer
  arithmetic throughout (Voltaic has no `as`, so no float casts): half-up
  rounding for the figures.

## What it touches

Every effect goes through a capability in `src/ports.vlt`, a trait behind a
newtype in the id_effect environment (`DaemonEnv`):

| Capability | Live (`src/live.vlt`) |
|------------|------------------------|
| `MemoryProbe` | sysinfo's memory totals (one `/proc/meminfo` read) |
| `ProcessTable` | sysinfo's process table, owners from `/proc/<pid>`, command lines |
| `Killer` | `kill -9 <pid>` through kill(1) |
| `Journal` | stdout (Info) and stderr (Warn) |
| `Owner` | the uid of `/proc/self`, read once |

`src/daemon.vlt` is the program over those: `tick` (one check), `step` (a check,
journalled), `run_on schedule` (steps on an id_effect `Schedule`) and `daemon`,
`run_on` every `INTERVAL_SECS` until a check fails, which is journalled before
the daemon exits. `status` is one reading, journalled, that walks nothing and
kills nothing.

`src/live.vlt`'s `start` parses the command line (`src/cli.vlt`) and runs the
daemon or `status` on the live layer through id_effect_cli's `run_main`, which
owns the exit code (0, 1 typed failure, 101 defect, 130 interrupted).

## What it refuses

- Any command line but none, `status`/`--check`, `--help`/`-h`,
  `--version`/`-V`: exit 2 before any environment is built, so a typo never
  starts a second watcher (#17).
- Running as root under the NixOS module (an assertion): it would make every
  root process a candidate.
- A refused kill is not a failure: it is logged as a warning and the next check
  goes on.
