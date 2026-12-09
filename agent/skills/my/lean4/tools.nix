# Toolbox for the lean4 skill (`lean` + `lake` + helper-script deps).
# Imported by ~/.pi/flake.nix as `packages.<system>.lean4-tools`.
# Toolchain-pinned projects: use `packages.<system>.lean4-elan` instead.
{ pkgs }:
pkgs.symlinkJoin {
  name = "lean4-tools";
  paths = [
    pkgs.lean4
    pkgs.python3 # helper scripts
    pkgs.ripgrep
    pkgs.curl # elan / lake cache downloads
  ];
}
