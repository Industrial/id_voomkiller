# Changelog

## 0.1.10

### Fixes and other changes

- chore(deps): bump 6 dependencies to their latest releases (#39) (0273567)

## 0.1.9

### Fixes and other changes

- chore(deps): bump 5 dependencies to their latest releases (#36) (ad7d29f)

## 0.1.8

### Fixes and other changes

- chore(deps): bump 3 dependencies to their latest releases (#33) (664ea39)
- build: the gates are moon tasks, cached across worktrees (#31) (587704d)

## 0.1.7

### Fixes and other changes

- fix(deps): back to id_effect 0.13.0 (#28) (3e76883)
- docs: README sections, a doc comment on every public item, AGENTS.md and docs/ (#27) (f50677d)
- style: voltaic fmt 3.1.0 on src, and bin/same-codegen (#26) (07007f9)

## 0.1.6

### Fixes and other changes

- chore(deps): bump id_vcov to v0.2.0 (#24) (8f36649)

## 0.1.5

### Fixes and other changes

- fix(cli): --help, --version and a read-only status; refuse unknown arguments (#17) (#20) (0e66b25).
  `oomkiller` with no arguments is the daemon, as before. `--help`/`-h` and `--version`/`-V` print
  and exit 0. `status` (also `--check`) prints the threshold and current memory use once and
  changes nothing. Any other argument exits 2 with the usage and starts no watcher.
- chore(deps): bump 3 dependencies to their latest releases (#19) (d1a18de)
- test: cover live.vlt and the binary; raise the coverage gate to 95 (#15) (434e7fe)
- ci: gate .vlt line coverage with id_vcov at the 85% baseline (#14) (0596215)

## 0.1.4

### Fixes and other changes

- chore(deps): bump 2 dependencies to their latest releases (#12) (7685592)

## 0.1.3

### Fixes and other changes

- ci: release from a tag push; no signed tags (#9) (6527822)
- chore(deps): bump 2 dependencies to their latest releases (#8) (0ab756e)

## 0.1.2

- The repository's `.envrc` loads devenv's direnvrc before `use devenv`, so
  direnv enters the development shell (#4). No change to the daemon.

## 0.1.1

- Few threads, little memory: the NixOS module runs the daemon with one tokio worker,
  one rayon thread and two malloc arenas. 0.1.0 started one of each pool per core:
  65 threads and 125 MB on a 32-core host (#1). Outside the module, set
  `TOKIO_WORKER_THREADS=1 RAYON_NUM_THREADS=1 MALLOC_ARENA_MAX=2` yourself.
- The kill log line names the command again: the process walk asks sysinfo for
  command lines, which a plain refresh leaves empty (`cmdline=(no cmdline)`, #2).
- The VM test runs on 4 cores and asserts both.

## 0.1.0

First release as its own repository (it lived in Industrial/nixos-dotfiles as
`rust/tools/oomkiller`, whose history this repository carries).

- Crate `id_voomkiller`, binary `oomkiller`: behaviour unchanged (90%, 1 s, the
  running user's largest process, SIGKILL through kill(1)).
- Flake: package, overlay, NixOS module `services.id_voomkiller` (unit
  `oomkiller.service`, hardened), checks with a NixOS VM test.
