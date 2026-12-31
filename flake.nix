{
  description = "id_voomkiller: SIGKILL a user's largest process once system memory use reaches 90%";

  # Consumers set `inputs.nixpkgs.follows`, so this pin only matters for
  # building the repository on its own. The flake takes nothing from devenv:
  # devenv.nix is the development environment, this file is what consumers get.
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  # The coverage gate's tool, for devenv.nix's `coverage` script, which reads
  # this input's pin from flake.lock. It is here, tag-pinned, so equilibrium
  # moves it like any other id_v* pin; the outputs below never use it.
  inputs.id_vcov = {
    url = "github:Industrial/id_vcov/v0.2.0";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  # The scenarios' tool, `vbdd` (lint, convert, mutants), for devenv.nix's `lint` and
  # the git hooks, the same way. The crate itself comes from crates.io (Cargo.toml).
  inputs.id_vbdd = {
    url = "github:Industrial/id_vbdd/v0.4.1";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  # The `voltaic` binary (fmt, the language server), at the version of Cargo.toml's
  # voltaic-driver pin, for devenv.nix. Moved by hand with that pin, never alone.
  inputs.voltaic = {
    url = "github:Industrial/voltaic/v3.1.0";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = {
    self,
    nixpkgs,
    ...
  }: let
    # /proc and kill(2): Linux only.
    systems = ["x86_64-linux" "aarch64-linux"];
    forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
  in {
    packages = forAllSystems (pkgs: rec {
      id_voomkiller = pkgs.callPackage ./nix/package.nix {};
      default = id_voomkiller;
    });

    overlays.default = final: _prev: {
      id_voomkiller = final.callPackage ./nix/package.nix {};
    };

    nixosModules.default = import ./nix/module.nix self;

    checks = forAllSystems (pkgs: {
      # The package builds with its tests on (nix/package.nix: doCheck).
      package = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      # The module on a VM: the unit runs as its user and kills that user's hog.
      module = pkgs.testers.runNixOSTest (import ./nix/test.nix self);
    });

    formatter = forAllSystems (pkgs: pkgs.alejandra);
  };
}
