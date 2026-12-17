"""Self-update the pinned Camoucat/Camoufox versions in ``camoufox.nix``.

Resolves the newest *stable* PyPI ``camoucat`` release, the exact
``camoucore`` it pins, the browser release paired with that wrapper
(``camoucat_pin/browser-pin.json``), the GeoIP database and fpgen model, plus
the pinned Python dependencies (cursory/myuri/fpgen/playwright) matched against
camoucore's own version constraints. Hashes are computed from PyPI/GitHub
metadata (no build needed).

Usage via the CLI::

    cam update            # rewrite pins in camoufox.nix
    cam update --check    # exit 1 if an update is available, without writing

Only the marked block in camoufox.nix is touched; the build logic and patches
stay put. All network calls use stdlib urllib.
"""

from __future__ import annotations

import base64
import io
import json
import os
import re
import sys
import tarfile
import urllib.request
import zipfile
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
NIX_FILE = REPO / "camoufox.nix"

BEGIN_MARK = "  # >>> pinned versions (managed by `cam update`) >>>"
END_MARK = "  # <<< pinned versions <<<"
BLOCK_RE = re.compile(
    re.escape(BEGIN_MARK) + r"\n(.*?)\n" + re.escape(END_MARK) + r"\n", re.S
)

USER_AGENT = "camoufox-skill-updater/1.0"
STABLE_RE = re.compile(r"^\d+(?:\.\d+)*$")
SPEC_RE = re.compile(r"^(==|~=|!=|<=|>=|<|>)\s*([0-9][0-9A-Za-z.*+!-]*)$")

class UpdateError(RuntimeError):
    pass


# --------------------------------------------------------------------------- net


def _headers() -> dict:
    headers = {"User-Agent": USER_AGENT, "Accept": "application/json"}
    token = os.environ.get("GITHUB_TOKEN")
    if token:
        headers["Authorization"] = f"Bearer {token}"
    return headers


def fetch_bytes(url: str, timeout: float = 120) -> bytes:
    req = urllib.request.Request(url, headers=_headers())
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.read()


def fetch_json(url: str):
    return json.loads(fetch_bytes(url).decode("utf-8"))


def stream_sha256(url: str) -> str:
    """Hash a remote file without holding it in memory (fallback path)."""
    import hashlib

    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    digest = hashlib.sha256()
    with urllib.request.urlopen(req, timeout=300) as resp:
        while chunk := resp.read(1 << 20):
            digest.update(chunk)
    return digest.hexdigest()


def sri_sha256(hex_digest: str) -> str:
    return "sha256-" + base64.b64encode(bytes.fromhex(hex_digest)).decode("ascii")


# ----------------------------------------------------------------------- versions


def vkey(version: str) -> tuple[int, ...]:
    return tuple(int(part) for part in version.split("."))


def is_stable(version: str) -> bool:
    return bool(STABLE_RE.match(version))


def _upper_bound(version: str) -> tuple[int, ...]:
    """Upper bound for compatible release ``~=``."""
    parts = vkey(version)
    if len(parts) <= 1:
        return parts[:-1] + (parts[-1] + 1,)
    return parts[:-2] + (parts[-2] + 1,)


def satisfies(version: str, spec: str) -> bool:
    if not is_stable(version):
        return False
    have = vkey(version)
    for raw in spec.split(","):
        clause = raw.strip()
        if not clause:
            continue
        m = SPEC_RE.match(clause)
        if not m:
            continue  # ignore environment markers / non-version clauses
        op, wanted = m.groups()
        if wanted.endswith(".*"):
            prefix = vkey(wanted.rstrip(".*"))
            if op == "==":
                if have[: len(prefix)] != prefix:
                    return False
                continue
            if op == "!=":
                if have[: len(prefix)] == prefix:
                    return False
                continue
        want = vkey(wanted.rstrip(".*"))
        if op == "==" and have != want:
            return False
        if op == "!=" and have == want:
            return False
        if op == "<" and not have < want:
            return False
        if op == "<=" and not have <= want:
            return False
        if op == ">" and not have > want:
            return False
        if op == ">=" and not have >= want:
            return False
        if op == "~=" and (have < want or have >= _upper_bound(wanted)):
            return False
    return True


def dep_spec(requires_dist: list[str] | None, name: str) -> str:
    """The version specifier for dependency ``name`` from PyPI requires_dist."""
    wanted = name.lower().replace("_", "-")
    for entry in requires_dist or []:
        if ";" in entry:
            continue  # extra/environment-gated dependency
        m = re.match(r"^([A-Za-z0-9_.-]+)(?:\[[^\]]+\])?\s*(.*)$", entry.strip())
        if m and m.group(1).lower().replace("_", "-") == wanted:
            return m.group(2).strip()
    return ""


# --------------------------------------------------------------------------- PyPI


def pypi_json(name: str, version: str | None = None) -> dict:
    suffix = f"/{version}" if version else ""
    return fetch_json(f"https://pypi.org/pypi/{name}{suffix}/json")


def pypi_pick_latest(name: str, spec: str = "") -> str:
    data = pypi_json(name)
    candidates = [
        ver
        for ver, files in data.get("releases", {}).items()
        if files and is_stable(ver) and satisfies(ver, spec)
    ]
    if not candidates:
        raise UpdateError(f"no stable PyPI release of {name!r} matches {spec or 'any version'}")
    return max(candidates, key=vkey)


def pypi_files(name: str, version: str) -> list[dict]:
    return pypi_json(name, version)["urls"]


def pypi_sdist(name: str, version: str) -> tuple[str, str]:
    for f in pypi_files(name, version):
        if f.get("packagetype") == "sdist":
            return f["url"], f["digests"]["sha256"]
    raise UpdateError(f"{name} {version} has no sdist on PyPI")


def pypi_wheel(name: str, version: str, *, match=None) -> tuple[str, str]:
    wheels = [f for f in pypi_files(name, version) if f.get("packagetype") == "bdist_wheel"]
    if match is not None:
        wheels = [f for f in wheels if match(f["filename"])]
    if not wheels:
        raise UpdateError(f"{name} {version} has no matching wheel on PyPI")
    # Prefer a broadly compatible manylinux tag when several match.
    wheels.sort(key=lambda f: ("manylinux1_x86_64" not in f["filename"], f["filename"]))
    chosen = wheels[0]
    return chosen["url"], chosen["digests"]["sha256"]


# ------------------------------------------------------------------------- GitHub


def github_json(path: str):
    return fetch_json(f"https://api.github.com/{path}")


def _asset_sha256(asset: dict) -> str:
    digest = asset.get("digest") or ""
    if digest.startswith("sha256:"):
        return digest.split(":", 1)[1]
    url = asset["browser_download_url"]
    print(f"  hashing {asset['name']} (no digest in GitHub API)...", file=sys.stderr)
    return stream_sha256(url)


def resolve_browser(camoucat_wheel_url: str) -> dict[str, str]:
    data = fetch_bytes(camoucat_wheel_url)
    with zipfile.ZipFile(io.BytesIO(data)) as zf:
        pin = json.loads(zf.read("camoucat_pin/browser-pin.json"))
    repo, tag = pin["repo"], pin["tag"]
    version, build = pin["version"], pin["build"]

    release = github_json(f"repos/{repo}/releases/tags/{tag}")
    suffix = f"-{version}-{build}-lin.x86_64.zip"
    asset = next((a for a in release.get("assets", []) if a["name"].endswith(suffix)), None)
    if asset is None:
        raise UpdateError(f"{repo} {tag}: no x86_64 Linux asset matching *{suffix}")
    sha = _asset_sha256(asset)
    return {
        "browserRepo": repo,
        "browserTag": tag,
        "browserVersion": version,
        "browserBuild": build,
        "browserSha256Hex": sha,
        "browserHash": sri_sha256(sha),
    }


def resolve_fpgen_model(camoucore_sdist_url: str) -> dict[str, str]:
    data = fetch_bytes(camoucore_sdist_url)
    with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as tf:
        member = next(
            (
                m
                for m in tf.getmembers()
                if m.name.endswith("/core/src/fpgen-model.json")
            ),
            None,
        )
        if member is None:
            raise UpdateError("camoucore sdist has no core/src/fpgen-model.json")
        pin = json.loads(tf.extractfile(member).read())
    sha = pin["sha256"]
    return {
        "fpgenModelUrl": pin["url"],
        "fpgenModelSha256Hex": sha,
        "fpgenModelHash": sri_sha256(sha),
    }


def resolve_geoip() -> dict[str, str]:
    release = github_json("repos/daijro/geoip-all-in-one/releases/latest")
    asset = next(
        (a for a in release.get("assets", []) if a["name"] == "geoip-aio-all.mmdb.zip"),
        None,
    )
    if asset is None:
        raise UpdateError("geoip-all-in-one latest release has no geoip-aio-all.mmdb.zip")
    sha = _asset_sha256(asset)
    return {
        "geoipTag": release["tag_name"],
        "geoipUrl": asset["browser_download_url"],
        "geoipHash": sri_sha256(sha),
    }


# ---------------------------------------------------------------------- resolve


def resolve_pins() -> dict[str, str]:
    camoucat_ver = pypi_pick_latest("camoucat")
    camoucat_sdist_url, camoucat_sha = pypi_sdist("camoucat", camoucat_ver)
    camoucat_wheel_url, _ = pypi_wheel(
        "camoucat", camoucat_ver, match=lambda f: f.endswith("-py3-none-any.whl")
    )
    camoucat_meta = pypi_json("camoucat", camoucat_ver)["info"]

    camoucore_spec = dep_spec(camoucat_meta.get("requires_dist"), "camoucore")
    if not camoucore_spec:
        raise UpdateError(f"camoucat {camoucat_ver} metadata doesn't pin camoucore")
    camoucore_ver = pypi_pick_latest("camoucore", camoucore_spec)
    camoucore_sdist_url, camoucore_sha = pypi_sdist("camoucore", camoucore_ver)
    camoucore_meta = pypi_json("camoucore", camoucore_ver)["info"]

    fpgen_spec = dep_spec(camoucore_meta.get("requires_dist"), "fpgen")
    fpgen_ver = pypi_pick_latest("fpgen", fpgen_spec)
    _, fpgen_sha = pypi_sdist("fpgen", fpgen_ver)

    playwright_ver = pypi_pick_latest(
        "playwright",
        dep_spec(camoucore_meta.get("requires_dist"), "playwright"),
    )
    playwright_url, playwright_sha = pypi_wheel(
        "playwright",
        playwright_ver,
        match=lambda f: "x86_64" in f and "manylinux" in f,
    )

    myuri_spec = dep_spec(camoucore_meta.get("requires_dist"), "myuri")
    myuri_ver = pypi_pick_latest("myuri", myuri_spec)
    _, myuri_sha = pypi_sdist("myuri", myuri_ver)
    myuri_meta = pypi_json("myuri", myuri_ver)["info"]

    cursory_spec = dep_spec(myuri_meta.get("requires_dist"), "cursory")
    cursory_ver = pypi_pick_latest("cursory", cursory_spec)
    _, cursory_sha = pypi_sdist("cursory", cursory_ver)

    pins = {
        "camoucatVersion": camoucat_ver,
        "camoucatHash": sri_sha256(camoucat_sha),
        "camoucoreVersion": camoucore_ver,
        "camoucoreHash": sri_sha256(camoucore_sha),
        "fpgenVersion": fpgen_ver,
        "fpgenHash": sri_sha256(fpgen_sha),
    }
    pins.update(resolve_fpgen_model(camoucore_sdist_url))
    pins.update(
        {
            "myuriVersion": myuri_ver,
            "myuriHash": sri_sha256(myuri_sha),
            "cursoryVersion": cursory_ver,
            "cursoryHash": sri_sha256(cursory_sha),
            "playwrightVersion": playwright_ver,
            "playwrightHash": sri_sha256(playwright_sha),
            "playwrightUrl": playwright_url,
        }
    )
    pins.update(resolve_geoip())
    pins.update(resolve_browser(camoucat_wheel_url))

    order = [
        "camoucatVersion", "camoucatHash",
        "camoucoreVersion", "camoucoreHash",
        "fpgenVersion", "fpgenHash",
        "fpgenModelUrl", "fpgenModelSha256Hex", "fpgenModelHash",
        "myuriVersion", "myuriHash",
        "cursoryVersion", "cursoryHash",
        "playwrightVersion", "playwrightHash", "playwrightUrl",
        "geoipTag", "geoipUrl", "geoipHash",
        "browserRepo", "browserTag", "browserVersion", "browserBuild",
        "browserSha256Hex", "browserHash",
    ]
    missing = [k for k in order if k not in pins]
    if missing:
        raise UpdateError(f"internal error: missing pin(s) {missing}")
    return {k: pins[k] for k in order}


# -------------------------------------------------------------------------- nix


def _parse_block(block: str) -> dict[str, str]:
    return dict(re.findall(r'^\s*(\w+)\s*=\s*"([^"]*)";\s*$', block, re.M))


def _render_block(pins: dict[str, str]) -> str:
    lines = [BEGIN_MARK]
    lines.extend(f'  {key} = "{value}";' for key, value in pins.items())
    lines.append(END_MARK)
    return "\n".join(lines) + "\n"


def run_update(check: bool = False) -> int:
    nix_file = NIX_FILE
    if not nix_file.exists():
        print(f"error: {nix_file} not found", file=sys.stderr)
        return 1
    text = nix_file.read_text()
    m = BLOCK_RE.search(text)
    if not m:
        print(f"error: pinned-versions block not found in {nix_file}", file=sys.stderr)
        return 1
    old_pins = _parse_block(m.group(1))
    try:
        pins = resolve_pins()
    except (UpdateError, OSError, ValueError) as exc:
        print(f"error: update check failed: {exc}", file=sys.stderr)
        return 1

    new_block = _render_block(pins)
    if m.group(0) == new_block:
        print("already up to date")
        return 0

    changed = [
        (key, old_pins.get(key), value)
        for key, value in pins.items()
        if old_pins.get(key) != value
    ]
    if check:
        print("update available:")
        for key, old, new in changed:
            print(f"  {key}: {old} -> {new}")
        return 1

    nix_file.write_text(text[: m.start()] + new_block + text[m.end() :])
    print(f"updated {nix_file}:")
    for key, old, new in changed:
        print(f"  {key}: {old} -> {new}")
    print("the next `cam` call will build the new version")
    return 0


if __name__ == "__main__":
    sys.exit(run_update(check="--check" in sys.argv[1:]))
