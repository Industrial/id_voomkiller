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
(`src/policy.vlt`) are pure and tested against fakes, the machine is behind
capabilities (`src/ports.vlt`, `src/live.vlt`).

## NixOS

```nix
{
  inputs.id_voomkiller = {
    url = "github:Industrial/id_voomkiller/v0.1.0";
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

## Cargo

```sh
cargo install id_voomkiller
TOKIO_WORKER_THREADS=1 RAYON_NUM_THREADS=1 MALLOC_ARENA_MAX=2 oomkiller
```

The variables keep it at a few threads and a few MB; the NixOS module sets them.

## Command line

```sh
oomkiller             # the daemon: what the unit runs
oomkiller status      # print threshold and current memory use once (also --check); changes nothing
oomkiller --version
oomkiller --help
```

Any other argument exits 2 with the usage on stderr and starts nothing.

## Development

[devenv](https://devenv.sh): `devenv shell`, then `check` (fmt, clippy, tests,
packaging) and `check-nix` (the flake's checks, including a NixOS VM test).
`devenv test` runs both, as CI does. See [AGENTS.md](AGENTS.md).

## License

MIT
