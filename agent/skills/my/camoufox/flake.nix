{
  description = "Camoufox Test — fully Nix-packaged";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  };

  outputs =
    { nixpkgs, ... }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      lib = pkgs.lib;

      # Pinned browser release (see https://github.com/daijro/camoufox/releases)
      camoufoxVersion = "152.0.4-beta.28";
      camoufoxFullVersion = "152.0.4-beta.28-924f3109";

      # Libraries hard-required by the Camoufox browser binary (DT_NEEDED),
      # verified against `ldd libxul.so` of the fetched browser.
      runtimeLibs = with pkgs; [
        stdenv.cc.cc.lib # libstdc++.so.6 / libgcc_s.so.1

        # GTK3 stack
        gtk3
        glib
        gdk-pixbuf
        atk
        pango
        cairo

        # X11
        libx11
        libxcb
        libxcomposite
        libxcursor
        libxdamage
        libxext
        libxfixes
        libxi
        libxrandr
        libxrender

        # Media / misc
        alsa-lib
        nss
        nspr
        dbus
        fontconfig
        freetype
        mesa # OpenGL/EGL, dlopened for WebGL
        libdrm # dlopened for GPU paths
      ];

      # The `camoufox` Python package (not in nixpkgs) and its PyPI deps.
      camoufoxPkg = pkgs.python313.pkgs.buildPythonPackage rec {
        pname = "camoufox";
        version = "0.5.5";
        pyproject = true;

        src = pkgs.fetchPypi {
          inherit pname version;
          hash = "sha256-GLerf4Ry77KojnI1gmWqPrV669f4fZO9+oZW3KtwNbo=";
        };

        build-system = with pkgs.python313.pkgs; [ poetry-core ];

        dependencies = with pkgs.python313.pkgs; [
          browserforge
          geoip2 # [geoip] extra, always enabled here
          inquirer
          language-tags
          lxml
          numpy
          orjson
          platformdirs
          playwright
          pysocks
          pyyaml
          requests
          rich
          rich-click
          screeninfo
          typing-extensions
          ua-parser
        ];

        # nixpkgs has browserforge 1.2.3, upstream demands >=1.2.4,<2
        pythonRelaxDeps = [
          "browserforge"
          "playwright"
        ];

        doCheck = false;
      };

      pythonEnv = pkgs.python313.withPackages (
        ps: [
          camoufoxPkg
          ps.pytest
          ps.pytest-asyncio
          ps.hypothesis
        ]
      );

      # Every external input is pinned by content hash (no live network in
      # the build, no "latest" URLs), so the build cannot drift. To upgrade a
      # component, change its version/url and set its hash to lib.fakeHash,
      # then copy the hash from the error message.
      camoufoxZip = pkgs.fetchurl {
        url = "https://github.com/daijro/camoufox/releases/download/v${camoufoxVersion}/camoufox-${camoufoxVersion}-lin.x86_64.zip";
        hash = "sha256-kk8xCczW1HzWoDhNZ6NF+t+XXUi2MZ+Nu9WVTFiJgr0=";
      };
      ubo = pkgs.fetchurl {
        url = "https://addons.mozilla.org/firefox/downloads/file/5316374/ublock_origin-1.77.4.xpi";
        hash = "sha256-X/1SuGPVoCpjlCPpAlL3p/iGbFWZ42CXD00fad/Et0o=";
      };
      geolite2 = pkgs.fetchurl {
        url = "https://registry.npmjs.org/@ip-location-db/geolite2-city-mmdb/-/geolite2-city-mmdb-2.3.2026061719.tgz";
        hash = "sha512-kw4qlVqitwp2jJXK4/FkLvR2QEFSvi36Lw4HiouP9OIYUuKNab9DYEHAqncytvt+Gnhsj8eL+BmJEV1XNGiJ7g==";
      };

      # Assembles the layout the `camoufox` Python package expects in its
      # cache dir (browsers/, addons/, geoip/), without running its fetcher.
      camoufox-data = pkgs.stdenv.mkDerivation {
        name = "camoufox-data-${camoufoxVersion}";

        nativeBuildInputs = [ pkgs.unzip ];
        dontUnpack = true;

        buildCommand = ''
          sha=$(sha256sum ${camoufoxZip} | cut -c1-8)
          browser=$out/browsers/official/${camoufoxFullVersion}
          test "$sha" = "${lib.last (lib.splitString "-" camoufoxFullVersion)}"

          mkdir -p $browser $out/addons/UBO $out/geoip/mmdb
          unzip -q ${camoufoxZip} -d $browser
          chmod -R 755 $browser     # same as camoufox's own installer
          unzip -q ${ubo} -d $out/addons/UBO || [ $? -eq 1 ]   # 1 = warnings only

          tar xzf ${geolite2} -C . package/geolite2-city-ipv4.mmdb package/geolite2-city-ipv6.mmdb
          cp package/geolite2-city-ipv4.mmdb "$out/geoip/mmdb/maxmind geolite2-ipv4.mmdb"
          cp package/geolite2-city-ipv6.mmdb "$out/geoip/mmdb/maxmind geolite2-ipv6.mmdb"
          echo "name: MaxMind GeoLite2" > $out/geoip/config.yml

          # Same metadata `camoufox fetch` would write
          cat > $browser/version.json <<EOF
          {"version":"${lib.head (lib.splitString "-" camoufoxVersion)}","build":"${lib.last (lib.splitString "-" camoufoxVersion)}","prerelease":false,"asset_id":null,"asset_size":null,"asset_updated_at":null,"sha256":"$(sha256sum ${camoufoxZip} | cut -d' ' -f1)","created_at":"2026-07-19T07:19:16Z"}
          EOF
          touch $out/.0.5_FLAG      # compat marker, prevents auto-wipe
        '';
      };
      shellHook = ''
        # Bootstrap store data for interactive use too
        cacheDir="''${XDG_CACHE_HOME:-$HOME/.cache}/camoufox"
        mkdir -p "$cacheDir"
        for entry in browsers addons geoip .0.5_FLAG; do
          rm -rf "$cacheDir/$entry"
          ln -s "${camoufox-data}/$entry" "$cacheDir/$entry"
        done
        if [ ! -f "$cacheDir/config.json" ]; then
          printf '{"active_version": "browsers/official/${camoufoxFullVersion}"}\n' \
            > "$cacheDir/config.json"
        fi
      '';

      # Runnable applications: bootstraps ~/.cache/camoufox with symlinks to
      # the store data (the Python package hardcodes that path), then runs
      # the CLI / server module from this repo.
      mkWrapper = name: module:
        pkgs.writeShellScriptBin name ''
          set -eu
          export LD_LIBRARY_PATH="${lib.makeLibraryPath runtimeLibs}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
          ${shellHook}
          export PYTHONPATH="${./.}''${PYTHONPATH:+:$PYTHONPATH}"
          exec "${pythonEnv}/bin/python" -m ${module} "$@"
        '';
      cam = mkWrapper "cam" "camoufox_tool.cli";
      camoufox-server = mkWrapper "camoufox-server" "camoufox_tool.server";
    in
    {
      packages.${system} = {
        default = cam;
        inherit cam camoufox-server camoufox-data;
      };
      apps.${system}.default = {
        type = "app";
        program = "${cam}/bin/cam";
      };
      devShells.${system}.default = pkgs.mkShell {
        packages = [ pythonEnv ] ++ runtimeLibs;
        env.LD_LIBRARY_PATH = lib.makeLibraryPath runtimeLibs;
        shellHook = shellHook;
      };
    };
}
