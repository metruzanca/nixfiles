{ ... }: {

  # Flatpak: the OS layer only.
  #
  # nix declares the daemon, the Flathub remote, and system-wide overrides.
  # Which apps exist is the user's call, installed imperatively:
  #
  #   flatpak install flathub <app-id>
  #   flatpak uninstall <app-id>
  #   flatpak remote-add --if-not-exists <name> <url>   # third-party repo
  #
  # Apps live in /var/lib/flatpak, not the nix store. Their versions float and
  # GNOME Software pulls updates (org.gnome.software download-updates = true),
  # with no rebuild or switch involved.
  #
  # Do NOT add apps to services.flatpak.packages: nix-flatpak records declared
  # apps in /nix/var/nix/gcroots/flatpak-state.json and uninstalls any app that
  # leaves the list on the next activation. Leaving packages empty (and
  # uninstallUnmanaged false, the default) keeps CLI-installed apps untouched.
  #
  # Third-party remotes are set up by hand, not here:
  #   flatpak remote-add --if-not-exists nvidia-geforcenow \
  #     https://international.download.nvidia.com/GFNLinux/flatpak/geforcenow.flatpakrepo
  #   flatpak remote-add --if-not-exists audiobooklet \
  #     https://gdr-aislop.github.io/audiobooklet/io.github.gdr_aislop.audiobooklet.flatpakrepo
  services.flatpak = {
    enable = true;

    remotes = [
      {
        name = "flathub";
        location = "https://flathub.org/flatpakrepo";
      }
    ];

    # OBS under Wayland: Twitch/YouTube "Connect Account" and the browser docks
    # (Chat, Stream Information, Custom Browser Docks) are disabled because CEF
    # has no Wayland support (obs-browser#279); forcing the xcb backend under
    # XWayland restores them. Flatpak in a Wayland session only grants
    # fallback-x11 and leaves DISPLAY unset, so QT_QPA_PLATFORM=xcb alone fails
    # with "could not connect to display", hence also pinning the X11 socket
    # and DISPLAY=:0. Tradeoff: the whole OBS UI runs through XWayland.
    #
    # This is system policy, so it stays in nix even though the app itself is
    # installed imperatively. Other overrides belong in Flatseal or
    # `flatpak override --user`.
    overrides."com.obsproject.Studio" = {
      Context.sockets = [ "x11" ];
      Environment = {
        DISPLAY = ":0";
        QT_QPA_PLATFORM = "xcb";
      };
    };
  };
}
