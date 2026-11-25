{
  pkgs,
  lib,
  inputs,
  config,
  ...
}: let 
  inherit (builtins) elemAt;
in {
  imports = [inputs.nixos-wsl.nixosModules.wsl];

  config = {
    wsl = {
      enable = true;
      wslConf.automount.root = "/mnt";
      defaultUser = elemAt config.generalOptions.users 0;
      # Disabled: this rsyncs every .desktop file into /usr/share/applications,
      # which WSLg's rdprail-shell enumerates. Its app-list code segfaults on
      # this distro (weston dies in free_app_entry(), 11 times in under a
      # second, after which WSLGd stops retrying and ALL GUI apps are dead).
      # The Ghostty shortcut in modules/home-manager/windows.nix is written
      # independently, so nothing is lost by turning this off.
      startMenuLaunchers = false;

      # Enable native Docker support
      # docker-native.enable = true;

      # Enable integration with Docker Desktop (needs to be installed)
      # docker-desktop.enable = true;
    };
  };
}
