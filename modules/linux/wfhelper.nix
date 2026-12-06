{ lib, pkgs, ... }:
let
  # WFHelper (https://github.com/WFHelper/WFHelper) — unofficial Warframe
  # companion: inventory, warframe.market prices, foundry/mastery tracking and
  # relic/riven/arbitration overlays. Upstream ships only a Windows installer
  # and a Linux AppImage, so we unpack the image and repack the Electron app
  # natively instead of wrapping it with appimageTools.wrapType2.
  #
  # Why not wrapType2: it runs the app inside buildFHSEnv, which is a
  # bubblewrap sandbox. Unprivileged bubblewrap always creates a user namespace,
  # and /proc/<pid>/mem of a process outside that namespace cannot be opened
  # from inside it (EACCES) even with kernel.yama.ptrace_scope=0. That is exactly
  # how WFHelper reads the login token from the running game, so the sandboxed
  # build reports "Linux blocks WFHelper from reading Warframe's memory" no
  # matter what the sysctl says. Running the same Electron payload without
  # bwrap reads the game's memory fine, so this derivation just installs the
  # AppImage's own tree under $out/share/wfhelper and patches its ELF files.
  version = "2.1.1";
  wfhelper-src = pkgs.fetchurl {
    url = "https://github.com/WFHelper/WFHelper/releases/download/v${version}/WFHelper-${version}.AppImage";
    hash = "sha256-04lf525fLcWC9yI6Bw4PZn0MUZNUfKrypvVqfoCvRdM=";
  };
  contents = pkgs.appimageTools.extract {
    pname = "wfhelper";
    inherit version;
    src = wfhelper-src;
  };

  wfhelper = pkgs.stdenv.mkDerivation {
    pname = "wfhelper";
    inherit version;

    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;

    nativeBuildInputs = with pkgs; [
      autoPatchelfHook
      makeWrapper
    ];

    # Electron's runtime dependencies; autoPatchelfHook points the AppImage's
    # prebuilt binary, .node modules and helper ELF files at these.
    buildInputs = with pkgs; [
      alsa-lib
      at-spi2-atk
      at-spi2-core
      cairo
      cups
      dbus
      expat
      gdk-pixbuf
      glib
      gtk3
      libdrm
      libgbm
      libGL
      libnotify
      libsecret
      libxkbcommon
      nspr
      nss
      pango
      systemd
      udev
      stdenv.cc.cc.lib
      libx11
      libxcomposite
      libxdamage
      libxext
      libxfixes
      libxrandr
      libxrender
      libxtst
      libxscrnsaver
    ];

    runtimeDependencies = with pkgs; [ libnotify ];

    installPhase = ''
      mkdir -p $out/share/wfhelper $out/bin
      cp -a ${contents}/. $out/share/wfhelper/
      chmod -R u+w $out/share/wfhelper
      # koffi (used for native calls) ships binaries for every OS and libc; the
      # non-glibc ones are useless here and their ELF headers make
      # autoPatchelfHook fail on unresolved libc/musl symbols.
      find $out/share/wfhelper/resources/app.asar.unpacked/node_modules/koffi/build/koffi \
        -mindepth 1 -maxdepth 1 -type d ! -name linux_x64 -exec rm -rf {} +
      # Ubuntu-era GTK 2 tray/gconf libraries the AppImage builder bundled.
      # Nothing here links them (Electron's tray uses the GTK 3 appindicator
      # when present), and GTK 2 is gone from nixpkgs, so they can only make
      # autoPatchelfHook fail on libgtk-x11-2.0.so.0.
      rm -f $out/share/wfhelper/usr/lib/libappindicator.so.1 \
            $out/share/wfhelper/usr/lib/libindicator.so.7 \
            $out/share/wfhelper/usr/lib/libgconf-2.so.4
      # Electron's SUID sandbox helper cannot work from the read-only store, so
      # we pass --no-sandbox (upstream's own entry does the same).
      # --password-store=gnome-libsecret: keeps the warframe.market sign-in in
      # gnome-keyring instead of Electron's basic store (README: only needed if
      # sign-in keeps getting lost, harmless otherwise).
      makeWrapper $out/share/wfhelper/wfhelper $out/bin/wfhelper \
        --add-flags "--no-sandbox --password-store=gnome-libsecret"
    '';

    meta = {
      description = "Unofficial Warframe companion with inventory, market and overlay tools";
      homepage = "https://wfhelper.com";
      license = lib.licenses.mit;
      platforms = [ "x86_64-linux" ];
      mainProgram = "wfhelper";
    };
  };
in
{
  environment.systemPackages = [
    (pkgs.runCommand "wfhelper-desktop-${version}" { } ''
      mkdir -p $out/bin $out/share/applications $out/share/icons/hicolor/512x512/apps
      cp -d ${wfhelper}/bin/* $out/bin/
      # The flags live in the wrapper, so the entry is the image's own one with
      # Exec pointed at it.
      sed -e 's|^Exec=.*|Exec=wfhelper %U|' ${contents}/wfhelper.desktop \
        > $out/share/applications/wfhelper.desktop
      install -Dm644 ${contents}/wfhelper.png \
        $out/share/icons/hicolor/512x512/apps/wfhelper.png
    '')
  ];

  # Screen capture (relic/riven scans) goes through the xdg-desktop-portal-gnome
  # PipeWire portal, which services.desktopManager.gnome already provides; GNOME
  # has no layer-shell, so overlays stay on XWayland (the app picks it), and
  # Warframe has to run in Borderless mode.

  # "Read from the running game" (inventory) and mission tracking read the
  # running game's memory. Yama, enabled by default with ptrace_scope=1, only
  # lets a process trace its own descendants, so without this the app cannot
  # attach to Warframe under Proton. Upstream's Linux instructions ask for the
  # same setting. Tradeoff: ptrace_scope=0 lets *any* program you run read the
  # memory of your other processes (ssh-agent, browsers, ...), not just
  # WFHelper. Revert this line if that is not acceptable and use one of
  # WFHelper's other inventory sources (JSON or AlecaFrame import), which never
  # touch game memory.
  boot.kernel.sysctl."kernel.yama.ptrace_scope" = 0;
}
