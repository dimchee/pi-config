"""Real Camoucat (formerly Camoufox) browser spawning.

`redirect_home` must run BEFORE importing/launching camoucat (the browser
derives state dirs from $HOME and would otherwise drop ~/camoucat and
~/.camoucat into the real home). Kept separate from pool.py so tests can
inject fake spawners and never import camoucat at all.
"""

import os
from pathlib import Path


def redirect_home(state_dir: str | os.PathLike | None = None) -> Path:
    """Point $HOME at a dedicated state dir; keep the real cache reachable.

    XDG_CACHE_HOME must keep pointing at the REAL cache: that's where the
    nix-managed browser binaries, fonts, GeoIP DBs and fpgen model live (see
    camoufox.nix shellHook).
    """
    real_home = Path.home()
    state = Path(
        state_dir
        or os.environ.get("CAMOUCAT_SERVER_HOME")
        or os.environ.get("CAMOUFOX_SERVER_HOME")
        or real_home / ".local/state/camoufox-server"
    )
    state.mkdir(parents=True, exist_ok=True)
    os.environ["HOME"] = str(state)
    os.environ.setdefault("XDG_CACHE_HOME", str(real_home / ".cache"))
    return state


async def spawn_browser() -> dict:
    """Launch one Camoucat instance. Returns {"browser", "close"}."""
    from camoucat.async_api import AsyncCamoucat  # lazy: after redirect_home()

    cm = AsyncCamoucat(headless=True)
    browser = await cm.__aenter__()

    async def close():
        await cm.__aexit__(None, None, None)

    return {"browser": browser, "close": close}
