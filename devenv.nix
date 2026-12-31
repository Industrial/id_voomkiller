# The development environment, for people and agents alike.
#
#   devenv shell              a shell with the toolchain; installs the git hooks, runs none
#   devenv shell -- CMD       one command with the toolchain, no interactive shell
#   devenv shell -- bdd       the scenarios (spec/unit, spec/e2e); `bdd GLOB` runs the ids GLOB selects
#   devenv shell -- lint      voltaic fmt --check on src, vbdd lint, and vbdd lint --docs
#   devenv shell -- docs      vbdd lint --docs on the whole tree (part of `lint` here: the docs are written)
#   devenv shell -- coverage  line coverage of the .vlt source, gated by coverage.toml
#   devenv test               the gate CI runs: `check`, then `check-nix`
#
# `check` is cargo only,
# `check-nix` builds the flake's checks (the package with its tests, and the NixOS VM test).
{pkgs, ...}: let
  # llvm-cov and llvm-profdata must read the profiles rustc writes, so they come
  # from the LLVM rustc itself was built with, not from whatever llvm is newest.
  inherit (pkgs.rustc.llvmPackages) llvm;
  # A flake input of flake.nix at its flake.lock pin (equilibrium moves the id_v*
  # ones there). flake.nix's outputs never use these inputs: they are for this file.
  pinned = name: let
    inherit ((builtins.fromJSON (builtins.readFile ./flake.lock)).nodes.${name}) locked;
  in
    builtins.getFlake "github:${locked.owner}/${locked.repo}/${locked.rev}?narHash=${locked.narHash}";
  # id_vcov and id_vbdd built by their overlays on this environment's nixpkgs.
  inherit ((pinned "id_vcov").overlays.default pkgs pkgs) id_vcov;
  inherit ((pinned "id_vbdd").overlays.default pkgs pkgs) id_vbdd;
  # The voltaic binary (fmt, and the language server for editors), at the version
  # Cargo.toml's voltaic-driver pin has: 3.1.0.
  inherit ((pinned "voltaic").packages.${pkgs.stdenv.hostPlatform.system}) voltaic;
  # The fast scenarios for the pre-commit hook: the library's (spec/unit), not the
  # binary's, under a memory cap. VBDD_HOOK_WRAP replaces the cap (`env` for none);
  # VBDD_HOOK_FAST=0 skips the hook, for people in a hurry; agents never set it.
  bddFast = pkgs.writeShellScript "bdd-fast" ''
    set -euo pipefail
    if [ "''${VBDD_HOOK_FAST:-1}" = 0 ]; then
      echo "bdd-fast: skipped (VBDD_HOOK_FAST=0)"
      exit 0
    fi
    exec ''${VBDD_HOOK_WRAP:-systemd-run --user --scope -q -p MemoryMax=8G --} cargo test --lib -q
  '';
in {
  languages.rust.enable = true;

  packages = [
    pkgs.alejandra
    pkgs.git
    pkgs.gitleaks
    pkgs.gh
    pkgs.jq
    pkgs.cargo-llvm-cov
    id_vcov
    id_vbdd
    voltaic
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
    # Every scenario: each src module's spec (spec/unit/<m>.vlt, the libtest test
    # `<m>::spec::scenarios`) and the binary's (spec/e2e, tests/e2e.rs). PASS/FAIL per
    # scenario id; JUnit per feature in target/bdd/ for CI. `bdd GLOB` runs only the
    # ids GLOB selects (`*` any run of characters): `bdd 'cli/refused/*'`.
    bdd.exec = ''
      set -euo pipefail
      mkdir -p target/bdd
      export VBDD_JUNIT="$PWD/target/bdd"
      if [ $# -gt 0 ]; then export VBDD_SCENARIO="$1"; fi
      cargo test --locked -q -- --nocapture
    '';
    # The forms the BDD rules forbid (test blocks, #[test], raw scenarios, a scenario
    # without when or then, a spec no module! wires), src formatted, a doc comment
    # on every public item, and no `<!-- fill -->` left in the docs. Specs are not
    # formatted: voltaic fmt 3.1.0 puts a whole suite on one line.
    lint.exec = ''
      set -euo pipefail
      git ls-files -z 'src/*.vlt' | xargs -0 -r voltaic fmt --check
      vbdd lint .
      vbdd lint --docs .
    '';
    # The docs gate: vbdd lint --docs over the whole tree, which also fails on every
    # `<!-- fill -->` left in Markdown. The docs are written, so `lint` runs it too.
    docs.exec = ''
      set -euo pipefail
      vbdd lint --docs .
    '';
    # Voltaic's generated Rust lives in OUT_DIR, under target/, which
    # cargo-llvm-cov's default ignore pattern hides; the report keeps it and
    # drops only the toolchain and dependencies. id_vcov then maps the
    # generated lines onto the .vlt lines and gates on coverage.toml's `min`
    # (spec/ is test code: measured as covering, never counted). The table is
    # also kept in target/cov.txt, for CI's job summary.
    coverage.exec = ''
      set -euo pipefail
      mkdir -p target
      cargo llvm-cov --locked --no-report
      cargo llvm-cov report --no-default-ignore-filename-regex \
        --ignore-filename-regex '/rustc/|/\.cargo/(registry|git)/|/nix/store/' \
        --lcov --output-path target/cov.lcov
      id_vcov check --lcov target/cov.lcov | tee target/cov.txt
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
    # The staged .vlt of src, as `voltaic fmt` leaves them (specs are exempt, see `lint`).
    vlt-fmt = {
      enable = true;
      name = "voltaic fmt";
      entry = "${voltaic}/bin/voltaic fmt --check";
      files = "^src/.*\\.vlt$";
    };
    # The BDD rules over the tree, whenever a source, spec or doc is staged.
    vbdd-lint = {
      enable = true;
      name = "vbdd lint";
      entry = "${id_vbdd}/bin/vbdd lint";
      files = "\\.(vlt|rs|md)$";
      pass_filenames = false;
    };
    # The library's scenarios, a few seconds when warm.
    bdd-fast = {
      enable = true;
      name = "bdd (spec/unit)";
      entry = "${bddFast}";
      files = "\\.(vlt|rs|toml|lock)$";
      pass_filenames = false;
    };
  };

  enterTest = ''
    check
    check-nix
  '';
}
