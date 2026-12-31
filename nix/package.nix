# The oomkiller binary, built from Cargo.lock alone: no generated Cargo.nix,
# so a dependency bump (equilibrium's, or anyone's) needs no regeneration step.
{
  lib,
  rustPlatform,
}: let
  manifest = (lib.importTOML ../Cargo.toml).package;
in
  rustPlatform.buildRustPackage {
    pname = manifest.name;
    inherit (manifest) version;
    src = lib.fileset.toSource {
      root = ../.;
      # README.md: e2e/help/readme checks that it names every flag of --help.
      fileset = lib.fileset.unions [../Cargo.toml ../Cargo.lock ../README.md ../build.rs ../src ../spec ../tests];
    };
    cargoLock.lockFile = ../Cargo.lock;
    # The tests are the scenarios: each module's (spec/unit; policy and daemon on
    # in-memory capabilities, live on the build machine's /proc) and the binary's
    # (spec/e2e, which runs it until it is interrupted).
    doCheck = true;
    meta = {
      inherit (manifest) description;
      homepage = manifest.repository;
      license = lib.licenses.mit;
      platforms = lib.platforms.linux;
      mainProgram = "oomkiller";
    };
  }
