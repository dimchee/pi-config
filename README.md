# pi-config

My [pi](https://github.com/badlogic/pi-mono) coding-agent configuration, synced
across machines. Only declarative config and skills live here — everything the
runtime generates is ignored.

## Layout

| Path | What it is |
| --- | --- |
| `agent/settings.json` | Theme, default provider/model, package list, compaction |
| `agent/APPEND_SYSTEM.md` | Extra system prompt (workspace/tmp-file rules) |
| `agent/extensions/guardrails.json` | Permission-gate + path-access config |
| `agent/hyperresearch-models.json` | Model tier mapping for the hyperresearch agents |
| `agent/micme.json` | Voice-input extension settings |
| `agent/skills/` | Skills: `my/` (own), plus vendored third-party skill repos |
| `agent/git/.gitignore` | Scratch dir pi uses for git worktrees |

## Install on a new machine

```sh
git clone https://github.com/dimchee/pi-config.git ~/.pi
cd ~/.pi && pi          # resolves packages from agent/settings.json
```

Then supply secrets locally (never committed): `agent/auth.json`, or the
matching environment variables.

## Intentionally ignored

`agent/install/`, `agent/npm/`, `agent/bin/`, `agent/sessions/`,
`agent/models-store.json`, `agent/opencode-free.json`, `agent/auth.json`,
`tmp/`.

## Vendored skills

`agent/skills/claude-skill-typst`, `agent/skills/nixos`, and
`agent/skills/pi-skills` are copies of upstream repos rather than git
submodules, so a plain clone works with no `--recursive` and no dangling
gitlinks. `agent/skills/nixos` comes from
[`marceloeatworld/nixos-ai-skill`](https://github.com/marceloeatworld/nixos-ai-skill);
update it by copying a fresh checkout over the directory.
