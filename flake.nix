{
  description = "pi agent configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs";
    llm-agents.url = "github:numtide/llm-agents.nix";
    jail-nix.url = "sourcehut:~alexdavid/jail.nix";
  };

  outputs =
    { nixpkgs, llm-agents, jail-nix, ... }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      pi = llm-agents.packages.${system}.pi;
      jail = jail-nix.lib.extend {
        inherit pkgs;
        # overlay-tmp (used below) is marked experimental upstream.
        suppressExperimentalWarnings = true;
      };
    in
    {
      packages.${system}.default = jail "pi" pi (
        combinators: with combinators; [
          # LLM API access (also brings TLS certs, resolv.conf, timezone).
          network

          # pi is a full-screen TUI; --new-session would break terminal input.
          no-new-session

          # Read-write access to the project pi was started in.
          mount-cwd

          # Let pi read its config, auth, skills and sessions, but keep the
          # real ~/.pi read-only: writes (trust/lock files, sessions, settings)
          # land in an ephemeral tmpfs overlay and are discarded on exit.
          # Must come after mount-cwd so the overlay also wins when pi is
          # started inside ~/.pi itself.
          # (overlay-tmp [ (noescape "\"$HOME/.pi\"") ] (noescape "\"$HOME/.pi\""))

          # --- Nix, so agents can build/develop inside the jail ---
          # nix CLI on $PATH (its closure is bound by the base permissions).
          (add-pkg-deps [ pkgs.nix pkgs.nodejs ])

          # Inside the user namespace bwrap makes us euid 0, so Nix's "auto"
          # store detection would pick the (read-only) local store. Force the
          # daemon, which does all builds/store writes on the host.
          (set-env "NIX_REMOTE" "daemon")

          # Read access to the whole store: agents' builds create new paths
          # after the jail starts, so the pi-only closure isn't enough.
          (readonly "/nix/store")

          # Talk to the host nix-daemon for all store writes/builds.
          (try-readwrite "/nix/var/nix/daemon-socket")
          (try-readwrite "/nix/var/nix/gc-socket")

          # nix.conf (flakes, substituters, trusted keys). /etc/static is the
          # NixOS-generated target of the /etc/nix symlinks.
          (try-readonly "/etc/nix")
          (try-readonly "/etc/static/nix")
        ]
      );
    };
}
