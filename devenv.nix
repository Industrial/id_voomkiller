# The development environment, for people and agents alike.
#
#   devenv shell             a shell with the toolchain; installs the git hooks, runs none
#   devenv shell -- CMD      one command with the toolchain, no interactive shell
#   devenv shell -- coverage line coverage of the .vlt source, gated by coverage.toml
#   devenv test              the gate CI runs: `check`, then `check-nix`
#
# The gate is split so a quick loop needs no VM: `check` is cargo only,
# `check-nix` builds the flake's checks (the package and the NixOS VM test).
{pkgs, ...}: let
  # llvm-cov and llvm-profdata must read the profiles rustc writes, so they come
  # from the LLVM rustc itself was built with, not from whatever llvm is newest.
  inherit (pkgs.rustc.llvmPackages) llvm;
  # id_vcov at the pin of flake.nix's `id_vcov` input (equilibrium moves it
  # there), built by its overlay on this environment's nixpkgs.
  vcovLock = (builtins.fromJSON (builtins.readFile ./flake.lock)).nodes.id_vcov.locked;
  vcov = builtins.getFlake "github:${vcovLock.owner}/${vcovLock.repo}/${vcovLock.rev}?narHash=${vcovLock.narHash}";
  inherit (vcov.overlays.default pkgs pkgs) id_vcov;
in {
  languages.rust.enable = true;

  packages = [
    pkgs.alejandra
    pkgs.gitleaks
    pkgs.gh
    pkgs.cargo-llvm-cov
    id_vcov
  ];

  env = {
    LLVM_COV = "${llvm}/bin/llvm-cov";
    LLVM_PROFDATA = "${llvm}/bin/llvm-profdata";
  };

  scripts = {
    check.exec = ''
      set -euo pipefail
      cargo fmt --check
      cargo clippy --locked --all-targets -- -D warnings
      cargo test --locked
      cargo package --locked --allow-dirty --quiet
    '';
    check-nix.exec = ''
      set -euo pipefail
      git ls-files -z "*.nix" | xargs -0 alejandra --check --quiet
      nix flake check -L
    '';
    # Voltaic's generated Rust lives in OUT_DIR, under target/, which
    # cargo-llvm-cov's default ignore pattern hides; the report keeps it and
    # drops only the toolchain and dependencies. id_vcov then maps the
    # generated lines onto the .vlt lines and gates on coverage.toml's `min`.
    coverage.exec = ''
      set -euo pipefail
      cargo llvm-cov --locked --no-report
      cargo llvm-cov report --no-default-ignore-filename-regex \
        --ignore-filename-regex '/rustc/|/\.cargo/(registry|git)/|/nix/store/' \
        --lcov --output-path target/cov.lcov
      id_vcov check --lcov target/cov.lcov
    '';
  };

  # Hooks run at commit time only; entering the shell installs them and runs nothing.
  git-hooks.hooks = {
    rustfmt.enable = true;
    alejandra.enable = true;
    gitleaks = {
      enable = true;
      name = "gitleaks";
      # gitleaks shells out to git, which the hook environment does not have.
      entry = "${pkgs.writeShellScript "gitleaks-staged" ''
        export PATH=${pkgs.git}/bin:$PATH
        exec ${pkgs.gitleaks}/bin/gitleaks git --pre-commit --staged --redact --no-banner
      ''}";
      pass_filenames = false;
    };
  };

  enterTest = ''
    check
    check-nix
  '';
}
