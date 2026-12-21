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
      camoucat = import ./agent/skills/my/camoucat/camoucat.nix { inherit pkgs; };

      permissions =
        { editPiConfig ? false, editNvimConfig ? false }:
        combinators:
        with combinators;
        let
          projectMode = !editPiConfig && !editNvimConfig;
          nvimConfigBind = if editNvimConfig then "--bind" else "--ro-bind";
        in
        pkgs.lib.optionals projectMode [
          # Mount the physical cwd so a symlink into the Neovim config can't
          # leave a writable alias after the config is mounted read-only.
          (add-runtime "cd -P -- .")
          mount-cwd
        ]
        ++ [
          network # LLM API access (also brings TLS certs, resolv.conf, timezone).
          no-new-session # full-screen TUI, --new-session would break terminal input.
          (readwrite (noescape "\"$HOME/.pi\"")) # sessions/, auth.json, models-store.json, npm
          (try-readonly (noescape "\"$HOME/.gitconfig\"")) # Let agents run git inside the jail without binding all of $HOME.
          (add-pkg-deps [
            pkgs.neovim
            pkgs.direnv
            pkgs.nix
            pkgs.nodejs
            pkgs.git
            pkgs.bashInteractive # only /bin/sh is bound otherwise, so pi falls back to POSIX sh for the bash tool.
            python-tools # python3 with requests, pandas, openpyxl, pillow, bs4, pyyaml, rich.
            pkgs.curl
            pkgs.jq
            pkgs.gnugrep
            pkgs.gnused
            pkgs.gawk
            pkgs.findutils
            pkgs.diffutils
            pkgs.file
            pkgs.unzip
            pkgs.gnutar
            pkgs.which
            pkgs.procps
            pkgs.xxd
            pkgs.snip
          ])
          (set-env "NIX_REMOTE" "daemon")
          (readonly "/nix/store")
          (try-readwrite "/nix/var/nix/daemon-socket")
          (try-readwrite "/nix/var/nix/gc-socket")
          (try-readonly "/etc/nix")
          (try-readonly "/etc/static/nix")
          (set-env "SNIP_CONFIG" (noescape "\"$HOME/.pi/snip/config.toml\""))
          (set-env "SNIP_TEE_DIR" (noescape "\"$HOME/.pi/snip/tee\""))
          (set-env "EDITOR" "nvim")
          (add-path "/run/pi/bin") # Prefer the host's Neovim over the bundled fallback.
          (add-runtime ''
            if host_nvim=$(type -P nvim); then
              host_nvim=$(realpath -- "$host_nvim")
              # The Nix store is already visible, including this install's runtime.
              if [[ "$host_nvim" == /nix/store/* ]]; then
                RUNTIME_ARGS+=(--dir /run/pi/bin --symlink "$host_nvim" /run/pi/bin/nvim)
              fi
            fi

            nvim_config_home="''${XDG_CONFIG_HOME:-$HOME/.config}"
            nvim_appname="''${NVIM_APPNAME:-nvim}"
            nvim_config="$nvim_config_home/$nvim_appname"
            if [[ -d "$nvim_config" ]]; then
              nvim_config_source=$(realpath -- "$nvim_config")
              ${pkgs.lib.optionalString editNvimConfig ''
                if [[ "$nvim_config_source" == /nix/store || "$nvim_config_source" == /nix/store/* ]]; then
                  printf 'Neovim config is managed by Nix; edit its source instead: %s\n' "$nvim_config" >&2
                  exit 1
                fi
              ''}
              # Mount the real path even if the cwd already exposes it.
              RUNTIME_ARGS+=(${nvimConfigBind} "$nvim_config_source" "$nvim_config_source")
              if [[ "$nvim_config_source" != "$nvim_config" ]]; then
                # Bubblewrap won't bind over a symlink exposed by another mount.
                # Give Neovim a sandbox-local link without mounting host parents.
                nvim_config_home=/run/pi/nvim-config
                RUNTIME_ARGS+=(--symlink "$nvim_config_source" "$nvim_config_home/$nvim_appname")
              fi
            fi
            RUNTIME_ARGS+=(--setenv XDG_CONFIG_HOME "$nvim_config_home" --setenv NVIM_APPNAME "$nvim_appname")
            ${pkgs.lib.optionalString editNvimConfig ''
              if [[ ! -d "$nvim_config" ]]; then
                printf 'Neovim config directory not found: %s\n' "$nvim_config" >&2
                exit 1
              fi
              RUNTIME_ARGS+=(--chdir "$nvim_config_source")
            ''}
            ${pkgs.lib.optionalString editPiConfig ''
              RUNTIME_ARGS+=(--chdir "$HOME/.pi")
            ''}
          '')
        ]
        ++ pkgs.lib.optionals (!editPiConfig) [
          # Keep these read-only even if the Neovim config overlaps ~/.pi.
          (add-runtime ''
            RUNTIME_ARGS+=(
              --ro-bind "$HOME/.pi/flake.nix" "$HOME/.pi/flake.nix"
              --ro-bind "$HOME/.pi/flake.lock" "$HOME/.pi/flake.lock"
              --ro-bind "$HOME/.pi/agent/extensions" "$HOME/.pi/agent/extensions"
            )
          '')
        ];
    in
    {
      packages.${system} = {
        default = jail "pi" pi (permissions { });
        config = jail "pi-config" pi (permissions { editPiConfig = true; });
        nvim-config = jail "pi-nvim-config" pi (permissions { editNvimConfig = true; });
        gui = jail "pi-gui" pi (
          combinators:
          permissions { } combinators
          ++ (with combinators; [
            xwayland # Private X server for X11 apps on the host Wayland desktop.
            (try-readonly "/etc/fonts")
          ])
        );

        inherit typst-tools python-tools lean4-tools;
        lean4-elan = pkgs.elan; # projects with their own lean-toolchain
        inherit (camoucat) cam camoucat-server camoucat-data;
        camoucat-tools = camoucat.tools;

        # Everything in one shell. `python3` resolves to python-tools; use the
        # per-skill packages when a script needs that skill's python packages.
        tools = pkgs.buildEnv {
          name = "pi-skills-tools";
          paths = [
            python-tools
            typst-tools
            lean4-tools
            camoucat.tools
          ];
          ignoreCollisions = true;
        };
      };

      devShells.${system}.camoucat = camoucat.shell;
    };
}
