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

`flake.nix` wraps pi in a bubblewrap jail (jail.nix). Launch modes:

```
nix run ~/.pi          # normal use: ~/.pi/flake.*, ~/.pi/agent/extensions are read-only
nix run ~/.pi#config   # config mode: allows editing the flake, extensions and settings
nix run ~/.pi#gui      # GUI mode: Wayland and a private Xwayland server
```

The jail gives pi network access, the project directory and `~/.pi`, a Nix
daemon socket, and `/nix/store`; everything else in `$HOME` is absent and
`~`/`/tmp` are ephemeral. The rules pi follows inside it are in
`agent/APPEND_SYSTEM.md`.

Start `nix run ~/.pi#gui` in a terminal on the host Wayland desktop, from the
project directory. For Red View, use its X11 backend inside that pi session:

```sh
GDK_BACKEND=x11 nix run .#red-view -- src/gui.red
```

## Project devShells

The jail clears the environment, so a project's devShell is not inherited from
the launching shell. `agent/extensions/devshell-env.ts` loads it inside the
jail instead: on the first bash command of a session it runs
`nix develop --command env -0` in the project root and merges the result into
every command, with the devShell `PATH` prepended and the jail `PATH` kept as
fallback.

- `shellHook` exports are captured (that's why `nix develop` is used rather
  than `nix print-dev-env`).
- Editing `flake.nix` or `flake.lock` reloads the environment before the next
  command. Local `path:` inputs elsewhere are not tracked.
- `/devshell` reloads unconditionally, e.g. after changing an input.
- `.envrc`/direnv is not supported.

Only projects with a `flake.nix` are affected, and the first command in such a
project pays for one `nix develop` (well under a second once cached). Use
`nix run ~/.pi#config` to edit the extension or the flake.

## Skill toolboxes

This flake is the single entry point for skill tools; each skill only has a
plain `tools.nix` next to its `SKILL.md`:

```
nix shell ~/.pi#typst-tools    -c typst compile doc.typ
nix shell ~/.pi#python-tools   -c python3 script.py
nix shell ~/.pi#lean4-tools    -c lake build
nix shell ~/.pi#camoucat-tools -c cam search "query"
nix shell ~/.pi#tools          -c …    # all of the above
```

Also exposed: `cam`, `camoucat-server`, `camoucat-data`, `lean4-elan`, and
`devShells.x86_64-linux.camoucat` (`nix develop ~/.pi#camoucat -c pytest`).

Add packages in `agent/skills/*/*/tools.nix`, reference it from `flake.nix`,
then `git add` new files — nix ignores untracked files inside a git repo.
