# Toolbox for the typst skill.
# Imported by ~/.pi/flake.nix as `packages.<system>.typst-tools`.
{ pkgs }:
pkgs.symlinkJoin {
  name = "typst-tools";
  paths = [
    pkgs.typst
    pkgs.poppler-utils # pdftotext, for text-level verification
    pkgs.jq
    # scripts/ need markdown-it-py.
    (pkgs.python3.withPackages (ps: [ ps.markdown-it-py ]))
  ];
}
