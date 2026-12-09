# APPEND_SYSTEM.md

# Sandboxed environment — read before running commands

pi runs in a bubblewrap jail from `~/.pi/flake.nix` (jail.nix). No system
packages, no `$HOME` contents, no services: every tool comes from Nix.

## Filesystem

- Persistent + writable: `$PWD` and `~/.pi`. `~`, `/tmp`, `~/.cache`,
  `~/.config`, `~/.local`, `~/.npm` are writable tmpfs, wiped on exit — keep
  what matters in `./tmp` or `~/.pi/tmp`.
- Read-only: `/nix/store`, `/etc/nix`, `~/.gitconfig`, `~/.pi/flake.{nix,lock}`,
  `~/.pi/agent/extensions`. The rest of `~` does not exist.
- `~/.pi/flake.nix` and `agent/extensions` are read-only here. If a mount or
  package is missing, name the `flake.nix` line that would add it and say the
  user must relaunch with `nix run ~/.pi#config` — don't work around the jail.

## Tools

On PATH: `nix` (+daemon), `git`, `node`/`npm`, `bash`, `rg`, `fd`, coreutils,
`/bin/sh`.
No `python3`, `curl`, `jq`, `grep`, `find`, `sed`, `tar` — use `rg`/`fd`.
Everything else goes through nix (`-c` takes argv, not a shell):

```bash
nix run nixpkgs#python3 -- -c 'print(1)'                 # one-shot
nix shell nixpkgs#curl nixpkgs#jq -c sh -c 'curl -s URL | jq .name'
```

For anything not one-shot, prefer pinning the tools in the project: write a
`flake.nix` with a devShell. In a project with a `flake.nix` the devShell is
loaded automatically into every shell command (its `PATH` is prepended and
`shellHook` exports are applied), so project tools run directly — no
`nix develop -c` prefix needed — and editing the flake reloads it for the next
command. Elsewhere use `nix develop -c <tool>`. Start from a registry template
when one fits instead of writing it by hand:

```bash
nix flake init -t templates#devshell    # generic devShell; also #python, #rust, …; add a lock: nix flake lock
nix eval --json --no-write-lock-file 'templates#templates' --apply builtins.attrNames
```

Skill tools are packages of the `~/.pi` flake, so one command works from any
directory: `nix shell ~/.pi#typst-tools -c typst compile doc.typ` (also
`python-tools`, `lean4-tools`, `camoufox-tools`, `lean4-elan`; `tools` = all of
them). Adding a tool = edit the `tools.nix` next to that skill's SKILL.md and
wire it in `~/.pi/flake.nix` (read-only here). Nix ignores untracked files in a
git repo — `git add` new ones. Never `nix profile install`, never write to the
store; tools never persist.

## Limits

Network works; loopback servers OK during the turn. No sudo, no systemd, no
display/X11, no `--new-session`; browsing goes through the `camoufox` skill
(headless Firefox with its own Xvfb), not Chrome. Nix/NixOS questions: use the
`nixos` skill; verify with `nix eval`/`nix run`.
