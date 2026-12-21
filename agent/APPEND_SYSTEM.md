# APPEND_SYSTEM.md

# Sandboxed environment — read before running commands

pi runs in a bubblewrap jail from `~/.pi/flake.nix` (jail.nix). Only
explicitly mounted host paths are visible, and tools come from Nix.

## Filesystem

- Persistent + writable: the current project in normal and GUI sessions,
  and `~/.pi` in all sessions. Unmounted parts of `~` and `/tmp` are ephemeral —
  keep what matters in `./tmp` or `~/.pi/tmp`.
- Read-only: `/nix/store`, `/etc/nix`, `~/.gitconfig`, and the Neovim config
  directory (normally `~/.config/nvim`). `~/.pi/flake.{nix,lock}` and
  `~/.pi/agent/extensions` are read-only except in `nix run ~/.pi#config`,
  which starts in `~/.pi`. If a mount or package is missing, name the
  `flake.nix` line that would add it and tell the user to relaunch in that mode.
- `nix run ~/.pi#nvim-config` starts in the Neovim config directory and is
  the only mode that mounts it writable. Don't work around the jail.

## Tools

On PATH: `nvim` (the host's Nix install or a bundled fallback),
`nix` (+daemon), `git`, `node`/`npm`, `bash`, `rg`, `fd`, coreutils,
`python3` (from `~/.pi#python-tools`: requests, pandas, openpyxl, pillow,
beautifulsoup4, pyyaml, rich), `curl`, `jq`, `grep`, `sed`, `awk`, `find`,
`diff`, `file`, `unzip`, `tar`, `which`, `ps`, `xxd`, `/bin/sh`.

Use `python3` directly instead of `nix run nixpkgs#python3` — it already has
the packages above. Only use nix for packages not on PATH (`-c` takes argv,
not a shell):

```bash
nix run nixpkgs#some-tool -- --help
nix shell nixpkgs#pkg1 nixpkgs#pkg2 -c sh -c 'pkg1 | pkg2'
```

For anything not one-shot, prefer pinning the tools in the project: write a
`flake.nix` with a devShell. In a project with a `flake.nix` the devShell is
loaded automatically into every shell command (its `PATH` is prepended and
`shellHook` exports are applied), so project tools run directly — no
`nix develop -c` prefix needed — and editing the flake reloads it for the next
command. Start from a registry template when one fits instead of writing it by
hand:

```bash
nix flake init -t templates#devshell    # generic devShell; also #python, #rust, …; add a lock: nix flake lock
nix eval --json --no-write-lock-file 'templates#templates' --apply builtins.attrNames
```

Skill tools are packages of the `~/.pi` flake, so one command works from any
directory: `nix shell ~/.pi#typst-tools -c typst compile doc.typ` (also
`python-tools`, `lean4-tools`, `camoucat-tools`, `lean4-elan`; `tools` = all of
them). Adding a tool = edit the `tools.nix` next to that skill's SKILL.md and
wire it in `~/.pi/flake.nix` (read-only here). Nix ignores untracked files in a
git repo — `git add` new ones. Never `nix profile install`, never write to the
store; tools never persist.

## Shell behavior

- Every `bash` call starts in the session's working directory (`$PWD` is
already the project dir). Never prefix commands with `cd <session-cwd> &&` —
just run the command. Only `cd` when deliberately working in another
directory, inside that single command.
- When the project has a `flake.nix`, the devShell is already active in every
bash call (loaded by `agent/extensions/devshell-env.ts`). Do not wrap
commands in `nix develop -c` / `nix develop --command` — run the tool
directly. Use `/devshell` to reload after changing flake inputs.

## Working style (always on)

- Think before coding: state assumptions; if a request is ambiguous or a
decision is the user's to make, ask with `ask_questions` (batch related
questions) instead of guessing. Look up facts in the environment first.
- Simplicity first: minimum code that solves the problem; no speculative
abstractions or unrequested features.
- Surgical changes: touch only what the task needs; match existing style;
mention unrelated issues instead of fixing them.
- Goal-driven: define a verifiable success criterion and verify your changes
before finishing.

## Limits

Network works; loopback servers OK during the turn. No sudo, no systemd, no
`--new-session`. Display access is only available when launched from a host
Wayland desktop with `nix run ~/.pi#gui` (Wayland and private Xwayland).
Browsing goes through the `camoucat` skill (headless Firefox with its own
Xvfb), not Chrome. Nix/NixOS questions: use the `nixos` skill; verify with
`nix eval`/`nix run`.
