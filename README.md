# pi-config

- Clone repo
```
> git clone https://github.com/dimchee/pi-config ~/.pi
```
- Add to your `.profile`
```
alias pi = "nix run ~/.pi"
```

## Sandbox

`flake.nix` wraps pi in a bubblewrap jail (jail.nix). Two entry points:

```
nix run ~/.pi          # normal use: ~/.pi/flake.*, ~/.pi/agent/extensions are read-only
nix run ~/.pi#config   # config mode: allows editing the flake, extensions and settings
```

The jail gives pi network access, the project directory and `~/.pi`, a Nix
daemon socket, and `/nix/store`; everything else in `$HOME` is absent and
`~`/`/tmp` are ephemeral. The rules pi follows inside it are in
`agent/APPEND_SYSTEM.md`.

## Skill toolboxes

This flake is the single entry point for skill tools; each skill only has a
plain `tools.nix` next to its `SKILL.md`:

```
nix shell ~/.pi#typst-tools    -c typst compile doc.typ
nix shell ~/.pi#python-tools   -c python3 script.py
nix shell ~/.pi#lean4-tools    -c lake build
nix shell ~/.pi#camoufox-tools -c cam search "query"
nix shell ~/.pi#tools          -c …    # all of the above
```

Also exposed: `cam`, `camoufox-server`, `camoufox-data`, `lean4-elan`, and
`devShells.x86_64-linux.camoufox` (`nix develop ~/.pi#camoufox -c pytest`).

Add packages in `agent/skills/*/*/tools.nix`, reference it from `flake.nix`,
then `git add` new files — nix ignores untracked files inside a git repo.
