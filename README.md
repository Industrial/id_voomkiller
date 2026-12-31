# id_voomkiller

A Linux daemon that SIGKILLs its user's largest process once system memory use
reaches 90%, before the machine freezes and long before the kernel's own OOM
killer would act. The binary is `oomkiller`.

- Checks memory once a second (one read of `/proc/meminfo`); only past the
  threshold does it walk the process table.
- Kills only processes owned by the user it runs as. Run it as the desktop user
  whose builds and browsers you want kept in check, never as root.
- Logs every decision to stdout/stderr (the journal under systemd).

Written in [Voltaic](https://github.com/Industrial/voltaic) on
[id_effect](https://github.com/Industrial/id_effect): the decisions
(`src/policy.vlt`) are pure, the machine is behind capabilities (`src/ports.vlt`,
`src/live.vlt`), and every behaviour is an [id_vbdd](https://github.com/Industrial/id_vbdd)
scenario. How it fits together: [docs/design.md](docs/design.md).

## Install

### NixOS

```nix
{
  inputs.id_voomkiller = {
    url = "github:Industrial/id_voomkiller/v0.1.6";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = {nixpkgs, id_voomkiller, ...}: {
    nixosConfigurations.host = nixpkgs.lib.nixosSystem {
      modules = [
        id_voomkiller.nixosModules.default
        {
          services.id_voomkiller = {
            enable = true;
            user = "alice";
          };
        }
      ];
    };
  };
}
```

The unit is `oomkiller.service`, hardened (no capabilities, network, devices or
writable paths). The flake also has `packages.<system>.default` and
`overlays.default` (`pkgs.id_voomkiller`).

### Nix, without the module

```sh
nix run github:Industrial/id_voomkiller -- status
```

### Cargo

```sh
cargo install id_voomkiller
```

## Usage

### Command line

```sh
oomkiller             # the daemon: what the unit runs
oomkiller status      # print the threshold and current memory use once; changes nothing
oomkiller --check     # the same as status
oomkiller --version   # also -V
oomkiller --help      # also -h
```

Any other argument, or more than one, exits 2 with the reason and the usage on
stderr, and starts nothing.

| Exit | When |
|------|------|
| 0 | `status`, `--help`, `--version` |
| 1 | the daemon or `status` stopped on an unusable reading (a zero total), or the owner is unknown |
| 2 | a command line it does not take |
| 101 | a defect (a panic) |
| 130 | the daemon was interrupted (SIGINT) |

### Library

The crate is the binary's library; its API is the daemon's parts, documented on
[docs.rs](https://docs.rs/id_voomkiller):

- `policy`: pure decisions: `threshold_exceeded`, `pick_victim`, `format_bytes`,
  `journal` (a check's outcome as log lines), `status_line`.
- `cli`: `parse_args`, `Command`, `USAGE`.
- `ports`: the capabilities (`MemoryProbe`, `ProcessTable`, `Killer`, `Journal`),
  `DaemonError`, `DaemonEnv` and `env`.
- `daemon`: `tick` (one check), `step` (one check, journalled), `run_on`
  (`step` on any id_effect `Schedule`), `status`, `daemon`.
- `live`: the real capabilities as `layer`, and `start`, the binary's entry point.

## Configuration

The threshold (90%, `policy::MEMORY_THRESHOLD_PERCENT`) and the interval (1 s,
`daemon::INTERVAL_SECS`) are constants: there is no config file and no option.

NixOS module `services.id_voomkiller`:

| Option | Default | What |
|--------|---------|------|
| `enable` | `false` | Run `oomkiller.service` |
| `user` | (required) | The user it runs as, and so the only user whose processes it kills; `root` is refused |
| `package` | this flake's | The package (binary `oomkiller`) |

Environment: `TOKIO_WORKER_THREADS=1 RAYON_NUM_THREADS=1 MALLOC_ARENA_MAX=2` keep
it at a few threads and a few MB; the module sets them. Outside the module set
them yourself, or it starts a thread per core for each pool.

## Examples

Check what the daemon would do now, without it doing anything:

```console
$ oomkiller status
threshold=90% used=21.42 GiB total=61.79 GiB usage=34.7% exceeded=no
```

What the journal shows when it acts:

```console
$ journalctl -u oomkiller
Memory threshold exceeded (90%): used=55.70 GiB / total=61.79 GiB (90.1%)
Killed process name=rustc pid=81234 rss=18.30 GiB cmdline=rustc --crate-name big ...
```

A kill that fails, or nothing of the user's to kill, is a warning on stderr
(`Failed to kill pid=… name=… rss=…: <reason>`, `Memory threshold exceeded but no
killable process found`), and the daemon keeps checking.

Run it by hand, kept small:

```sh
TOKIO_WORKER_THREADS=1 RAYON_NUM_THREADS=1 MALLOC_ARENA_MAX=2 oomkiller
```

## Development

[devenv](https://devenv.sh): `devenv shell`, then `check` (fmt, clippy, tests,
packaging) and `check-nix` (the flake's checks, including a NixOS VM test).
`devenv test` runs both, as CI does. `bdd` runs the scenarios, `lint` the BDD and
docs rules, `coverage` the coverage gate. How the tests are written:
[docs/scenarios.md](docs/scenarios.md); the rest: [AGENTS.md](AGENTS.md).

Each of these is a [moon](https://moonrepo.dev) task (`moon.yml`). A gate whose inputs have
not changed since a run in this checkout, or in any git worktree of it, is replayed from moon's
cache instead of run again.

## License

MIT
