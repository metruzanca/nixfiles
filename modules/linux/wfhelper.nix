{ lib, pkgs, ... }:
let
  # WFHelper (https://github.com/WFHelper/WFHelper) — unofficial Warframe
  # companion: inventory, warframe.market prices, foundry/mastery tracking and
  # relic/riven/arbitration overlays. Upstream ships only a Windows installer
  # and a Linux AppImage, so wrapType2 repacks the image for NixOS. We write the
  # desktop entry ourselves (the image's one is the template) so the launcher
  # always runs the wrapped binary with the flags below, and install the image's
  # 974x974 icon so GNOME shows a proper app.
  version = "2.1.1";
  wfhelper-src = pkgs.fetchurl {
    url = "https://github.com/WFHelper/WFHelper/releases/download/v${version}/WFHelper-${version}.AppImage";
    hash = "sha256-04lf525fLcWC9yI6Bw4PZn0MUZNUfKrypvVqfoCvRdM=";
  };
  wrapped = pkgs.appimageTools.wrapType2 {
    pname = "wfhelper";
    inherit version;
    src = wfhelper-src;
    meta = {
      description = "Unofficial Warframe companion with inventory, market and overlay tools";
      homepage = "https://wfhelper.com";
      license = lib.licenses.mit;
      platforms = [ "x86_64-linux" ];
      mainProgram = "wfhelper";
    };
  };
  contents = pkgs.appimageTools.extract {
    pname = "wfhelper";
    inherit version;
    src = wfhelper-src;
  };
in
{
  environment.systemPackages = [
    (pkgs.runCommand "wfhelper-${version}" { } ''
      mkdir -p $out/bin $out/share/applications $out/share/icons/hicolor/512x512/apps
      cp -d ${wrapped}/bin/* $out/bin/
      # --no-sandbox: Electron's SUID sandbox cannot work from the read-only
      # store (upstream's own entry passes it for the same reason).
      # --password-store=gnome-libsecret: makes the warframe.market sign-in
      # stick across restarts by using gnome-keyring's Secret Service instead of
      # Electron's basic store (README: only needed if sign-in keeps getting
      # lost, harmless otherwise).
      sed -e 's|^Exec=.*|Exec=wfhelper --no-sandbox --password-store=gnome-libsecret %U|' \
        ${contents}/wfhelper.desktop > $out/share/applications/wfhelper.desktop
      install -Dm644 ${contents}/wfhelper.png \
        $out/share/icons/hicolor/512x512/apps/wfhelper.png
    '')
  ];

  # --no-sandbox only drops Chromium's own sandbox; the app still runs as the
  # normal user. Screen capture (relic/riven scans) goes through the
  # xdg-desktop-portal-gnome PipeWire portal, which services.desktopManager.gnome
  # already provides; GNOME has no layer-shell, so overlays stay on XWayland
  # (the app picks it), and Warframe has to run in Borderless mode.

  # "Read from the running game" (inventory) and mission tracking read the
  # running game's memory. Yama, enabled by default with ptrace_scope=1, only
  # lets a process trace its own descendants, so without this the app cannot
  # attach to Warframe under Proton. Upstream's Linux instructions ask for the
  # same setting. Tradeoff: ptrace_scope=0 lets *any* program you run read the
  # memory of your other processes (ssh-agent, browsers, ...), not just
  # WFHelper; there is no per-application way to lift it because the AppImage
  # runs inside buildFHSEnv's user namespace, where CAP_SYS_PTRACE does not
  # apply to the game. Revert this line if that is not acceptable and use one
  # of WFHelper's other inventory sources (JSON or AlecaFrame import), which
  # never touch game memory.
  boot.kernel.sysctl."kernel.yama.ptrace_scope" = 0;
}
