# The development environment, for people and agents alike.
#
#   devenv shell          a shell with the toolchain; installs the git hooks, runs none
#   devenv shell -- CMD   one command with the toolchain, no interactive shell
#   devenv test           the gate CI runs: `check`, then `check-nix`
#
# The gate is split so a quick loop needs no VM: `check` is cargo only,
# `check-nix` builds the flake's checks (the package and the NixOS VM test).
{pkgs, ...}: {
  languages.rust.enable = true;

  packages = [
    pkgs.alejandra
    pkgs.gitleaks
    pkgs.gh
  ];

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
