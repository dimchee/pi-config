{
  description = "pi agent configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs";
    llm-agents.url = "github:numtide/llm-agents.nix";
    jail-nix.url = "sourcehut:~alexdavid/jail.nix";
  };

  outputs =
    {
      nixpkgs,
      llm-agents,
      jail-nix,
      ...
    }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      pi = llm-agents.packages.${system}.pi;
      jail = jail-nix.lib.extend {
        inherit pkgs;
        # overlay-tmp (used below) is marked experimental upstream.
        suppressExperimentalWarnings = true;
      };

      # Skill toolboxes are plain nix files next to their SKILL.md; this flake
      # is the single entry point: `nix shell ~/.pi#typst-tools -c …`.
      typst-tools = import ./agent/skills/claude-skill-typst/typst/tools.nix { inherit pkgs; };
      python-tools = import ./agent/skills/my/python/tools.nix { inherit pkgs; };
      lean4-tools = import ./agent/skills/my/lean4/tools.nix { inherit pkgs; };
      camoufox = import ./agent/skills/my/camoufox/camoufox.nix { inherit pkgs; };

      permissions =
        allowConfigEdits: combinators:
        with combinators;
        [
          network # LLM API access (also brings TLS certs, resolv.conf, timezone).
          no-new-session # full-screen TUI, --new-session would break terminal input.
          mount-cwd # Read-write access to the project pi was started in.
          (readwrite (noescape "\"$HOME/.pi\"")) # sessions/, auth.json, models-store.json, npm
          (try-readonly (noescape "\"$HOME/.gitconfig\"")) # Let agents run git inside the jail without binding all of $HOME.
          (add-pkg-deps [
            pkgs.nix
            pkgs.nodejs
            pkgs.git
            pkgs.bashInteractive # only /bin/sh is bound otherwise, so pi falls back to POSIX sh for the bash tool.
          ])
          (set-env "NIX_REMOTE" "daemon")
          (readonly "/nix/store")
          (try-readwrite "/nix/var/nix/daemon-socket")
          (try-readwrite "/nix/var/nix/gc-socket")
          (try-readonly "/etc/nix")
          (try-readonly "/etc/static/nix")
        ]
        ++ pkgs.lib.optionals (!allowConfigEdits) [
          (readonly (noescape "\"$HOME/.pi/flake.nix\""))
          (readonly (noescape "\"$HOME/.pi/flake.lock\""))
          (readonly (noescape "\"$HOME/.pi/agent/extensions\""))
          # agent/extensions is JS run outside the jail on the next launch.
        ]; # Mounted after the rw bind above, so they win for these paths.
    in
    {
      packages.${system} = {
        default = jail "pi" pi (permissions false);
        config = jail "pi-config" pi (permissions true);

        inherit typst-tools python-tools lean4-tools;
        lean4-elan = pkgs.elan; # projects with their own lean-toolchain
        inherit (camoufox) cam camoufox-server camoufox-data;
        camoufox-tools = camoufox.tools;

        # Everything in one shell. `python3` resolves to python-tools; use the
        # per-skill packages when a script needs that skill's python packages.
        tools = pkgs.buildEnv {
          name = "pi-skills-tools";
          paths = [
            python-tools
            typst-tools
            lean4-tools
            camoufox.tools
          ];
          ignoreCollisions = true;
        };
      };

      devShells.${system}.camoufox = camoufox.shell;
    };
}
