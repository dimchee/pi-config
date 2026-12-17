# Camoufox/Camoucat toolbox for the camoufox skill (custom `camoucat` /
# `camoucore` Python packages, pinned browser zip, GeoIP data, fpgen model and
# the `cam` CLI/server wrappers).
#
# Imported by ~/.pi/flake.nix as:
#   packages.<system>.camoufox-tools / cam / camoufox-server / camoufox-data
#   devShells.<system>.camoufox
#
# The block below is rewritten by `nix run ~/.pi#cam -- update` (latest stable
# PyPI camoucat/camoucore, its paired browser release, GeoIP data and fpgen
# model). Do not edit it by hand.
{ pkgs }:
let
  inherit (pkgs) lib;

  # >>> pinned versions (managed by `cam update`) >>>
  camoucatVersion = "0.5.12";
  camoucatHash = "sha256-ZzgiaQyZKvz6gCjWLFOsKouwK/COD18PkPn7dtFw0QU=";
  camoucoreVersion = "0.8.3";
  camoucoreHash = "sha256-bKGX4uw5EUPSyqCTkpvfaAdguf1bxtpLGq9QeuUJEZs=";
  fpgenVersion = "1.3.0";
  fpgenHash = "sha256-AXzBXq83PswEEEvI49QX1KJIqcPD6TcW+UrF62QqU0w=";
  fpgenModelUrl = "https://github.com/scrapfly/fingerprint-generator/releases/download/model-2/2026/model-release.zip";
  fpgenModelSha256Hex = "6530b8322cdaa4ec042921c8d9a0369a0e6e0269ba636c01a7203e4a2f109936";
  fpgenModelHash = "sha256-ZTC4MizapOwEKSHI2aA2mg5uAmm6Y2wBpyA+Si8QmTY=";
  myuriVersion = "5.1.1";
  myuriHash = "sha256-+1TWBYn5qqilRMa7OGN1tRUOqxk0OjXcHdA2bjkDNOA=";
  cursoryVersion = "2.1.0";
  cursoryHash = "sha256-HeJtNz/D+ESzg6l+WkcvQzyYeLPJNKqAQUaAPkwmaG8=";
  playwrightVersion = "1.62.0";
  playwrightHash = "sha256-ujO65qE7PZ01THUcthivNX0g/h1Xdny8zlIHm77xetM=";
  playwrightUrl = "https://files.pythonhosted.org/packages/43/6b/b24aebc2b04bffcb342bccf96e287c78b363e1615bed5cea97500cc0393a/playwright-1.62.0-py3-none-manylinux1_x86_64.whl";
  geoipTag = "2026.12.16";
  geoipUrl = "https://github.com/daijro/geoip-all-in-one/releases/download/2026.12.16/geoip-aio-all.mmdb.zip";
  geoipHash = "sha256-8vx4hJXTxy/ukcXqQGPZRYxBBeE24IRHKR/bzWyA9qs=";
  browserRepo = "daijro/camoucat";
  browserTag = "v159.0-beta.48";
  browserVersion = "159.0";
  browserBuild = "beta.48";
  browserSha256Hex = "712e6b1c7485e040ac12b37444730c59623b79276260b99bb7c77295ac6d170b";
  browserHash = "sha256-cS5rHHSF4ECsErN0RHMMWWI7eSdiYLmbt8dylaxtFws=";
  # <<< pinned versions <<<

  browserFullVersion = "${browserVersion}-${browserBuild}";
  browserDirName = "${browserFullVersion}-${lib.substring 0 8 browserSha256Hex}";

  python = pkgs.python313;
  py = python.pkgs;

  cursory = py.buildPythonPackage rec {
    pname = "cursory";
    version = cursoryVersion;
    pyproject = true;
    src = pkgs.fetchPypi {
      inherit pname version;
      hash = cursoryHash;
    };
    build-system = [ py.setuptools ];
    dependencies = [ py.numpy ];
    doCheck = false;
  };

  myuri = py.buildPythonPackage rec {
    pname = "myuri";
    version = myuriVersion;
    pyproject = true;
    src = pkgs.fetchPypi {
      inherit pname version;
      hash = myuriHash;
    };
    build-system = [ py.hatchling ];
    dependencies = [ cursory ];
    doCheck = false;
  };

  fpgen = py.buildPythonPackage rec {
    pname = "fpgen";
    version = fpgenVersion;
    pyproject = true;
    src = pkgs.fetchPypi {
      inherit pname version;
      hash = fpgenHash;
    };
    build-system = [ py.poetry-core ];
    dependencies = with py; [
      click
      httpx
      indexed-zstd
      numpy
      orjson
      zstandard
    ];
    # fpgen hardcodes its model directory inside the (read-only) store. Let it
    # read the per-session writable copy the wrapper bootstraps instead.
    postPatch = ''
      substituteInPlace fpgen/pkgman.py \
        --replace-fail \
          "DATA_DIR = Path(__file__).parent / 'data'" \
          "DATA_DIR = Path(os.environ.get('FPGEN_DATA_DIR') or Path(__file__).parent / 'data')"
    '';
    doCheck = false;
  };

  # camoucore pins playwright<1.63 (Juggler protocol coupling); nixpkgs tracks
  # a newer one, so package the matching PyPI wheel and use nix's Node.js.
  # 1.65+ sends Browser.setDownloadOptions.legacyInterceptor, which the paired
  # Camoucat 159 browser rejects ("not described in this scheme").
  playwright = py.buildPythonPackage rec {
    pname = "playwright";
    version = playwrightVersion;
    format = "wheel";
    src = pkgs.fetchurl {
      url = playwrightUrl;
      hash = playwrightHash;
    };
    dependencies = [ py.greenlet py.pyee ];
    postInstall = ''
      rm -f "$out/${python.sitePackages}/playwright/driver/node"
    '';
    doCheck = false;
  };

  camoucore = py.buildPythonPackage rec {
    pname = "camoucore";
    version = camoucoreVersion;
    pyproject = true;
    src = pkgs.fetchPypi {
      inherit pname version;
      hash = camoucoreHash;
    };
    build-system = [ py.setuptools ];
    dependencies = with py; [
      requests
      pysocks
      rich
      rich-click
      pyyaml
      platformdirs
      typing-extensions
      screeninfo
      language-tags
      numpy
      inquirer
      ua-parser
      maxminddb
      fpgen
      playwright
      myuri
    ];
    # camoucore pins playwright<1.63 to match the browser's Juggler protocol;
    # relax so nix uses the wheel we pin above rather than nixpkgs' newer one.
    pythonRelaxDeps = [ "playwright" ];
    postPatch = ''
      # The pinned fpgen model lives in a writable per-session dir (store
      # paths are read-only). Honour the same FPGEN_DATA_DIR fpgen was patched
      # with.
      substituteInPlace core/src/fpgen_model.py \
        --replace-fail \
          "return Path(spec.origin).parent / 'data'" \
          "return Path(os.environ.get('FPGEN_DATA_DIR') or Path(spec.origin).parent / 'data')"
      # GeoIP databases are symlinked from the pinned store copy; touching a
      # read-only symlink target must not abort a launch when the refresh
      # failed or is throttled.
      substituteInPlace core/src/geolocation.py \
        --replace-fail \
          "os.utime(ipv4_path)" \
          "os.utime(ipv4_path) if os.access(ipv4_path, os.W_OK) else None"
    ''
    # playwright >= 1.65 renamed these playwright._impl._x modules; keep the
    # driver-default patches importable if upstream lifts its <1.63 pin.
    + lib.optionalString (lib.versionAtLeast playwrightVersion "1.65") ''
      substituteInPlace core/src/launcher/driver_defaults.py \
        --replace-fail \
          "from playwright._impl._element_handle import ElementHandle" \
          "from playwright._impl.element_handle import ElementHandle"
      substituteInPlace core/src/launcher/driver_defaults.py \
        --replace-fail \
          "from playwright._impl._frame import Frame" \
          "from playwright._impl.frame import Frame"
      substituteInPlace core/src/launcher/driver_defaults.py \
        --replace-fail \
          "from playwright._impl._page import Page" \
          "from playwright._impl.page import Page"
    '';
    doCheck = false;
  };

  camoucat = py.buildPythonPackage rec {
    pname = "camoucat";
    version = camoucatVersion;
    pyproject = true;
    src = pkgs.fetchPypi {
      inherit pname version;
      hash = camoucatHash;
    };
    build-system = [ py.poetry-core ];
    dependencies = [ camoucore ];
    doCheck = false;
  };

  pythonEnv = python.withPackages (
    ps: [
      camoucat
      ps.pytest
      ps.pytest-asyncio
      ps.hypothesis
    ]
  );

  # Every external input is pinned by content hash (no live network in the
  # build), so the build cannot drift. `cam update` rewrites the pins above.
  browserZip = pkgs.fetchurl {
    url = "https://github.com/${browserRepo}/releases/download/${browserTag}/camoucat-${browserFullVersion}-lin.x86_64.zip";
    hash = browserHash;
  };
  geoipZip = pkgs.fetchurl {
    url = geoipUrl;
    hash = geoipHash;
  };
  fpgenModelZip = pkgs.fetchurl {
    url = fpgenModelUrl;
    hash = fpgenModelHash;
  };

  # Assembles the layout the `camoucore.camoucat` package expects in its
  # cache dir (browsers/, plus GeoIP and fpgen data), without running its
  # fetcher.
  camoufox-data = pkgs.stdenv.mkDerivation {
    name = "camoucat-data-${browserFullVersion}";

    nativeBuildInputs = [
      pkgs.unzip
      pkgs.patchelf
    ];
    dontUnpack = true;

    buildCommand = ''
      browser=$out/browsers/official/${browserDirName}
      mkdir -p "$browser" "$out/geoip/mmdb" "$out/fpgen"

      unzip -q ${browserZip} -d "$browser"
      chmod -R 755 "$browser"     # same as camoucat's own installer

      # The prebuilt browser asks for /lib64/ld-linux-x86-64.so.2, which does
      # not exist in the jail (or on NixOS): point it at the store loader.
      for exe in "$browser/camoucat" "$browser/camoucat-bin" "$browser/vulkantest"; do
        [ -e "$exe" ] && patchelf --set-interpreter ${pkgs.glibc}/lib/ld-linux-x86-64.so.2 "$exe"
      done

      # GeoIP All-in-One (combined IPv4/IPv6), the camoucore default source.
      unzip -q ${geoipZip} -d geoip-extract
      mmdb=$(ls geoip-extract/*.mmdb | head -n1)
      cp "$mmdb" "$out/geoip/mmdb/geoip aio by daijro-combined.mmdb"
      printf 'name: GeoIP AIO by daijro\n' > "$out/geoip/config.yml"

      # fpgen's pinned model files, copied to a writable dir by the wrapper.
      unzip -q ${fpgenModelZip} -d "$out/fpgen"
      for f in fingerprint-network.json.zst values.dat.zst values.json.zst; do
        test -f "$out/fpgen/$f"
      done

      # Same metadata `camoucat fetch` would write for the paired browser.
      cat > "$browser/version.json" <<EOF
      {"version":"${browserVersion}","build":"${browserBuild}","prerelease":false,"asset_id":null,"asset_size":null,"asset_updated_at":null,"sha256":"${browserSha256Hex}","created_at":null,"interface":1}
      EOF
      touch $out/.0.5_FLAG      # compat marker, prevents auto-wipe
    '';
  };

  shellHook = ''
    cacheBase="''${XDG_CACHE_HOME:-$HOME/.cache}"
    cacheDir="$cacheBase/camoucat"
    mkdir -p "$cacheDir"

    # camoucat's cache: installed builds (side by side) + active marker.
    for entry in browsers .0.5_FLAG; do
      rm -rf "$cacheDir/$entry"
      ln -s "${camoufox-data}/$entry" "$cacheDir/$entry"
    done
    if [ ! -f "$cacheDir/config.json" ]; then
      printf '{"active_version": "browsers/official/${browserDirName}"}\n' \
        > "$cacheDir/config.json"
    fi

    # camoucore keeps GeoIP data in its own shared cache dir.
    geoDir="$cacheBase/camoucore/geoip"
    mkdir -p "$geoDir/mmdb"
    cp -f "${camoufox-data}/geoip/config.yml" "$geoDir/config.yml"
    for f in "${camoufox-data}"/geoip/mmdb/*.mmdb; do
      dest="$geoDir/mmdb/$(basename "$f")"
      if [ ! -e "$dest" ]; then
        ln -s "$f" "$dest"
      fi
    done

    # fpgen wants writable, future-dated model files; keep a per-session copy.
    export FPGEN_DATA_DIR="$cacheBase/camoucat-fpgen"
    mkdir -p "$FPGEN_DATA_DIR"
    for f in fingerprint-network.json.zst values.dat.zst values.json.zst; do
      if [ ! -f "$FPGEN_DATA_DIR/$f" ]; then
        cp "${camoufox-data}/fpgen/$f" "$FPGEN_DATA_DIR/$f"
        touch -d @2145916800 "$FPGEN_DATA_DIR/$f"
      fi
    done

    # No proxy telemetry from this jail.
    export CAMOUCAT_TELEMETRY=0
    export DO_NOT_TRACK=1
    export PLAYWRIGHT_NODEJS_PATH="${pkgs.nodejs}/bin/node"
  '';

  # Headless browsing in the jail goes through the browser's native headless
  # mode; camoucat still looks for Xvfb for headless="virtual" fallbacks.
  wrapperPath = lib.makeBinPath [ pkgs.xvfb ];

  # Runnable applications: bootstraps ~/.cache/camoucat with symlinks to the
  # store data, then runs the CLI / server module from this skill directory.
  mkWrapper =
    name: module:
    pkgs.writeShellScriptBin name ''
      set -eu
      export PATH="${wrapperPath}''${PATH:+:$PATH}"
      export LD_LIBRARY_PATH="${lib.makeLibraryPath runtimeLibs}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
      ${shellHook}
      export PYTHONPATH="${./.}''${PYTHONPATH:+:$PYTHONPATH}"
      exec "${pythonEnv}/bin/python" -m ${module} "$@"
    '';

  # Libraries hard-required by the Camoucat browser binary (DT_NEEDED).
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

  cam = mkWrapper "cam" "camoufox_tool.cli";
  camoufox-server = mkWrapper "camoufox-server" "camoufox_tool.server";
in
{
  inherit cam camoufox-server camoufox-data;

  tools = pkgs.symlinkJoin {
    name = "camoufox-tools";
    paths = [
      cam
      camoufox-server
    ];
  };

  shell = pkgs.mkShell {
    packages = [
      pythonEnv
      pkgs.xvfb
      pkgs.nodejs
    ] ++ runtimeLibs;
    env.LD_LIBRARY_PATH = lib.makeLibraryPath runtimeLibs;
    inherit shellHook;
  };
}
