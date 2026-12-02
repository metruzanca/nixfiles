{ lib, ... }: {

  # ~/.config/monitors.xml — monitor layout & primary display. The AORUS
  # FI27Q on HDMI-1 (<primary>yes</primary>) is the primary display, the LG
  # HDR QHD sits above it on DP-1. Fully managed by nix: layout/resolution
  # changes have to be edited here (GNOME can't persist to the read-only
  # link). force: replaces the GNOME-written file without a backup.
  xdg.configFile."monitors.xml" = {
    source = ../../home/.config/monitors.xml;
    force = true;
  };

  # GNOME settings written to the user dconf database (authoritative, unlike
  # NixOS-level system defaults which lose to user-stored values). Written at
  # activation; removed keys are reset to defaults.
  dconf.enable = true;

  dconf.settings = {
    # Enable the AppIndicator extension (installed system-wide in gnome.nix) so
    # the Tailscale systray renders in the top bar.
    "org/gnome/shell" = {
      enabled-extensions = [
        # AppIndicator: renders the Tailscale systray in the top bar.
        "appindicatorsupport@rgcjonas.gmail.com"
        # GSConnect: KDE Connect protocol for Android pairing.
        "gsconnect@andyholmes.github.io"
        # Blur My Shell is installed (gnome.nix) but deliberately NOT enabled.
        # It grows gnome-shell's VRAM over a session: measured 556 MiB with it
        # loaded vs 314 MiB right after a reload, so ~240 MiB of offscreen
        # blur buffers accumulate from ordinary use (overview, app grid,
        # menus, window previews). On an 8 GiB card that is the difference
        # between Enshrouded (4.1 GiB on its own) hitching and not. Its idle
        # cost is only ~10 MiB, so re-add this line if the looks matter more
        # than the headroom; a logout/login or extension reload reclaims the
        # buffers either way.
        # Multi Monitor Bar: copies the top panel to every monitor.
        "multi-monitors-bar@frederykabryan"
        # Glean: clipboard history and quick notes.
        "glean@gunwald.gitlab.com"
      ];
    };

    "org/gnome/desktop/interface" = {
      color-scheme = "prefer-dark";
    };

    # GNOME Software is the updater for the Flatpaks installed by hand (see
    # modules/linux/flatpak.nix): it checks the remotes in the background,
    # installs updates, and notifies when done. Declared here so automatic
    # updates are a stated preference rather than just the schema default.
    "org/gnome/software" = {
      download-updates = true;
      download-updates-notify = true;
    };

    # Mouse acceleration off (matches what was set in GNOME Settings).
    "org/gnome/desktop/peripherals/mouse" = {
      accel-profile = "flat";
    };

    # Never auto-sleep when idle (this desktop should stay on).
    "org/gnome/settings-daemon/plugins/power" = {
      sleep-inactive-ac-timeout = lib.hm.gvariant.mkUint32 0;
      sleep-inactive-battery-timeout = lib.hm.gvariant.mkUint32 0;
      sleep-inactive-ac-type = "nothing";
      sleep-inactive-battery-type = "nothing";
    };

    # Handy's global dictation hotkey (its README "Global keyboard shortcuts
    # (Wayland)"): GNOME owns system-wide shortcuts on Wayland, so a GNOME
    # custom shortcut runs Handy's remote-control CLI instead of an in-app grab.
    # Single Mutter-owned grab — fires once per press, unlike the old
    # triggerhappy evdev watcher. Ctrl+\ chosen over Ctrl+Space (games grab the
    # latter). Pressing it with Handy closed launches the app (README command).
    "org/gnome/settings-daemon/plugins/media-keys" = {
      custom-keybindings = [
        "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0/"
      ];
    };

    "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0" = {
      name = "Toggle Handy Transcription";
      command = "/run/current-system/sw/bin/handy --toggle-transcription";
      binding = "<Control>backslash";
    };

    # Foliate reading preferences (schema com.github.johnfactotum.Foliate).
    # `default` selects the body font: 0 = serif, 1 = sans-serif. On its own
    # that only affects text the book's own CSS leaves unspecified, so
    # `override-font` also injects a font-family override and makes every
    # chapter use the sans face. The sans family is deliberately not set: it
    # stays at Foliate's schema default 'Sans', which Pango resolves through
    # fontconfig to the system generic sans (DejaVu Sans here). These keys are
    # the same ones the in-app Preferences window writes; editing them there
    # lasts until the next `make switch`.
    "com/github/johnfactotum/Foliate/viewer/font" = {
      default = lib.hm.gvariant.mkUint32 1;
      default-size = lib.hm.gvariant.mkUint32 18;
    };

    "com/github/johnfactotum/Foliate/viewer/view" = {
      override-font = true;
    };
  };
}
