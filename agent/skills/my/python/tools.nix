# Toolbox for the python-scratch skill.
# Imported by ~/.pi/flake.nix as `packages.<system>.python-tools`.
{ pkgs }:
pkgs.python3.withPackages (
  ps: with ps; [
    requests
    pandas
    openpyxl
    pillow
    beautifulsoup4
    pyyaml
    rich
  ]
)
