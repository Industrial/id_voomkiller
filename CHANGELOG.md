# Changelog

## 0.1.0

First release as its own repository (it lived in Industrial/nixos-dotfiles as
`rust/tools/oomkiller`, whose history this repository carries).

- Crate `id_voomkiller`, binary `oomkiller`: behaviour unchanged (90%, 1 s, the
  running user's largest process, SIGKILL through kill(1)).
- Flake: package, overlay, NixOS module `services.id_voomkiller` (unit
  `oomkiller.service`, hardened), checks with a NixOS VM test.
