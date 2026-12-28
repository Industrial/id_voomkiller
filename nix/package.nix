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
      fileset = lib.fileset.unions [../Cargo.toml ../Cargo.lock ../build.rs ../src ../tests];
    };
    cargoLock.lockFile = ../Cargo.lock;
    # The tests are the Voltaic `test` blocks: policy and daemon against fakes,
    # live.vlt against the build machine's /proc, and tests/vlt/binary.vlt runs
    # the binary itself until it is interrupted.
    doCheck = true;
    meta = {
      inherit (manifest) description;
      homepage = manifest.repository;
      license = lib.licenses.mit;
      platforms = lib.platforms.linux;
      mainProgram = "oomkiller";
    };
  }
