# Changelog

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
