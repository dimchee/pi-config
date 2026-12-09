---
name: python-scratch
description: Run quick Python scripts using Nix-provided packages. Use for one-off automation, data extraction, API calls, file transformations, data processing, experiments, and temporary utilities.
---

# Python Scratch Scripts

## Purpose

Use Python as a fast automation tool.

This skill is for:
- quick scripts
- temporary data processing
- API calls
- file manipulation
- format conversion
- small experiments
- system automation

Do not turn small tasks into full Python projects unless explicitly requested!

## Core Rules

- Prefer the Python standard library when possible.
- Use Nix to provide external Python packages.
- Do not install packages globally.
- Do not modify the user's Python environment.
- Keep scripts small and disposable.

## Script Workflow

Before writing code:

1. Decide if Python is the right tool.
2. Check whether the standard library is enough.
3. If dependencies are needed, find matching Nix packages.
4. Create the smallest script that solves the task.
5. Run it and verify the output.

## Running Scripts (sandboxed — no system Python)

There is no `python3` on the jail's PATH. Its interpreter is the `~/.pi` flake
package `python-tools`, with the packages below already importable:

```bash
cat > script.py <<'EOF'
import requests
print(requests.get("https://example.com").status_code)
EOF
nix shell ~/.pi#python-tools -c python3 script.py
```

Need another library? Add it to `tools.nix` next to this SKILL.md (`ps.<name>`),
`git add` it (nix ignores untracked files), and rerun — nixpkgs is pinned by
`~/.pi/flake.lock`, nothing is installed globally.

One-off stdlib script without the skill flake also works:

```bash
nix run nixpkgs#python3 -- script.py
```

## Common Package Mapping

Already included in `~/.pi#python-tools`:

| Task                | Package        |
| ------------------- | -------------- |
| HTTP requests       | requests       |
| JSON APIs           | requests       |
| Data tables         | pandas         |
| Excel files         | openpyxl       |
| Images              | pillow         |
| HTML parsing        | beautifulsoup4 |
| YAML files          | pyyaml         |
| Terminal formatting | rich           |

## Script Style

Prefer:

* one file
* clear inputs and outputs
* command-line arguments when useful
* readable error messages
* no unnecessary frameworks

Example:

```python
from pathlib import Path

for file in Path(".").glob("*.txt"):
    print(file)
```

## Data Safety

Before modifying files:

* inspect input files first
* avoid destructive operations
* create backups when changing user data
* confirm before deleting or overwriting important files
* all intermediate files should be in `tmp/`
* never write to `~` outside `~/.pi` — it is an ephemeral tmpfs in the jail

## When Not To Use

Do not use this skill for:

* production applications
* libraries intended for publishing
* large repositories
* long-running services
* complex Python environments

Use a dedicated development workflow instead.
