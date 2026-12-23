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
nix run ~/.pi             # normal use: starts in the current project
nix run ~/.pi#config      # starts in ~/.pi and allows editing the flake and extensions
nix run ~/.pi#nvim-config  # starts in the Neovim config directory with write access
nix run ~/.pi#gui         # GUI mode: Wayland and a private Xwayland server
```

Pi uses the `nvim` on the host's `PATH` when it resolves to a Nix store
executable; otherwise it uses the bundled Neovim. Its config directory
(default `~/.config/nvim`, respecting `XDG_CONFIG_HOME` and `NVIM_APPNAME`)
is mounted read-only except in `#nvim-config`. Neovim data, state, and cache
are not mounted separately. If the config itself points into `/nix/store`,
edit its source outside the jail instead.

The jail gives Pi network access, `~/.pi`, a Nix daemon socket, and
`/nix/store`. Normal and GUI sessions also mount the current project.
`~/.pi/flake.nix`, `~/.pi/flake.lock`, and `~/.pi/agent/extensions` are
read-only outside `#config`. Unmounted parts of `$HOME` and `/tmp` are
ephemeral. The jail rules are in `agent/APPEND_SYSTEM.md`.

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

## HTML authoring and previews

Pi loads the [HTML Web skill](agent/skills/my/html-web/SKILL.md) and the
[preview extension](agent/extensions/pi-editor/) automatically. Run `/reload`
in an open session, then use `/skill:html-web` to invoke the skill explicitly
or `/web-preview path/to/index.html` to start a local editing preview. Pi can
also use `visual_question` to ask you to choose between rendered designs.
See the [preview guide](agent/skills/my/html-web/references/pi-editor.md).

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
