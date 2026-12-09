/**
 * Devshell environment for the bash tool.
 *
 * The jail clears the environment (`--clearenv`) and only exposes a fixed PATH,
 * so a project's devShell never reaches the shell the model uses. This
 * extension closes that gap: on the first bash call it loads the project
 * environment with `nix develop` and merges it into every subsequent command.
 *
 * Everything a devShell references lives in /nix/store, which the jail already
 * mounts read-only, so no extra mounts are needed. The devshell PATH is
 * prepended and the jail PATH kept as fallback, so `nix`, `git`, and `node`
 * stay reachable.
 *
 * The flake inputs are fingerprinted on every bash call, so editing `flake.nix`
 * or `flake.lock` reloads the environment before the next command. Local
 * `path:` inputs outside those two files are not tracked. `/devshell` reloads
 * unconditionally.
 */

import { spawnSync } from "node:child_process";
import { existsSync, statSync } from "node:fs";
import { join } from "node:path";

import { createBashToolDefinition, type ExtensionAPI } from "@earendil-works/pi-coding-agent";

type Env = Record<string, string>;

const NIX_TIMEOUT_MS = 300_000;

/** Variables the sandbox and pi session own; a devShell must not replace them. */
const PROTECTED = new Set([
	"HOME",
	"PWD",
	"OLDPWD",
	"SHLVL",
	"_",
	"LANG",
	"TERM",
	"USER",
	"LOGNAME",
	"SHELL",
	"TMPDIR",
]);

function parseNulDelimited(output: string): Env {
	const env: Env = {};
	for (const entry of output.split("\0")) {
		const eq = entry.indexOf("=");
		if (eq > 0) env[entry.slice(0, eq)] = entry.slice(eq + 1);
	}
	return env;
}

/** @returns the environment of the project's flake devShell, if any. */
function loadFlake(cwd: string): Env | undefined {
	if (!existsSync(join(cwd, "flake.nix"))) return undefined;

	// `nix develop` rather than `nix print-dev-env` so `shellHook` side effects
	// (the common place for `export FOO=...`) are captured as well.
	const res = spawnSync("nix", ["develop", "--command", "env", "-0"], {
		cwd,
		encoding: "utf8",
		timeout: NIX_TIMEOUT_MS,
		maxBuffer: 16 * 1024 * 1024,
		stdio: ["ignore", "pipe", "ignore"],
	});
	if (res.status !== 0 || !res.stdout) return undefined;
	return parseNulDelimited(res.stdout);
}

/** Cheap change detector: mtime and size of the files that define the devShell. */
function flakeFingerprint(cwd: string): string | undefined {
	const parts: string[] = [];
	for (const name of ["flake.nix", "flake.lock"]) {
		try {
			const stat = statSync(join(cwd, name));
			parts.push(`${name}:${stat.mtimeMs}:${stat.size}`);
		} catch {
			if (name === "flake.nix") return undefined; // No flake, no devShell.
		}
	}
	return parts.join("|");
}

type Loaded = { cwd: string; fingerprint: string | undefined; env: Env | undefined };

export default function (pi: ExtensionAPI) {
	let cache: Loaded | undefined;

	function getEnv(cwd: string, reload = false): Loaded {
		const fingerprint = flakeFingerprint(cwd);
		if (!reload && cache?.cwd === cwd && cache.fingerprint === fingerprint) return cache;

		const env = fingerprint ? loadFlake(cwd) : undefined;
		// `nix develop` may create or update flake.lock. Record the post-run state
		// so the next command does not reload immediately.
		cache = { cwd, fingerprint: env ? flakeFingerprint(cwd) : fingerprint, env };
		return cache;
	}

	pi.on("session_start", async (_event, ctx) => {
		cache = undefined;

		const definition = createBashToolDefinition(ctx.cwd, {
			// Resolved lazily on the first command so a session that never runs a
			// shell does not pay for `nix develop`, and re-checked here so an edited
			// flake is picked up by the command that follows the edit.
			spawnHook: ({ command, cwd, env }) => {
				const { env: devEnv } = getEnv(cwd);
				if (!devEnv) return { command, cwd, env };

				const merged: Record<string, string | undefined> = { ...env };
				for (const [key, value] of Object.entries(devEnv)) {
					if (PROTECTED.has(key) || key.startsWith("PI_")) continue;
					merged[key] = value;
				}

				// Devshell first, jail second: project tools win, nix/git/node stay usable.
				merged.PATH = [devEnv.PATH, env.PATH].filter(Boolean).join(":");
				return { command, cwd, env: merged };
			},
		});

		pi.registerTool(definition);
	});

	pi.registerCommand("devshell", {
		description: "Reload this project's flake devShell environment",
		handler: async (_args, ctx) => {
			const { env } = getEnv(ctx.cwd, true);
			if (!env) {
				ctx.ui.notify(`No flake.nix in ${ctx.cwd}; bash env unchanged.`, "warning");
			} else {
				ctx.ui.notify(`Loaded ${Object.keys(env).length} variables from flake.nix.`, "info");
			}
		},
	});
}
