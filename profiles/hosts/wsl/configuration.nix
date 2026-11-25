# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).
{
  config,
  pkgs,
  inputs,
  lib,
  user,
  host,
  pkgs-unstable,
  ...
}: {
  imports = [
    # Include the results of the hardware scan.
    ../../../modules/nixos/wsl.nix
    ./hardware-configuration.nix
    #../../nixos/modules/graphics/nvidia.nix
    #../../nixos/modules/security/fail2ban.nix
    #../../nixos/modules/networking/ssh.nix
    ../../../modules/nixos/networking/general.nix
    ../../../globalCustomOptions.nix
    ../../../modules/nixos/work/dev.nix
  ];

  config = {
    generalOptions.users = [user];

    # Home Manager as a NixOS module: `nixos-rebuild switch` manages system + user dotfiles
    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
      extraSpecialArgs = {inherit inputs pkgs-unstable user host;};
      users.${user} = import ../../users/${user}.nix;
      backupFileExtension = "bak";
    };

    # Bootloader.
    #boot.loader.systemd-boot.enable = true;
    #boot.loader.systemd-boot.configurationLimit = 5;
    #boot.loader.efi.canTouchEfiVariables = true;

    # Nixos
    nix.settings.experimental-features = ["nix-command" "flakes"];

    # The store had never been collected here (the desktop host had this, the
    # WSL copy dropped it), reaching 109 GB / 14 generations and filling the
    # D: volume that backs the VHD. See docs/project-mgmt/bugs.md.
    nix.optimise.automatic = true;

    nix.gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 14d";
    };

    nixpkgs.config.allowUnfree = true;

    # Set your time zone.
    time.timeZone = "Europe/Paris";

    # Select internationalisation properties.
    i18n.defaultLocale = "fr_FR.UTF-8";

    i18n.extraLocaleSettings = {
      LC_ADDRESS = "fr_FR.UTF-8";
      LC_IDENTIFICATION = "fr_FR.UTF-8";
      LC_MEASUREMENT = "fr_FR.UTF-8";
      LC_MONETARY = "fr_FR.UTF-8";
      LC_NAME = "fr_FR.UTF-8";
      LC_NUMERIC = "fr_FR.UTF-8";
      LC_PAPER = "fr_FR.UTF-8";
      LC_TELEPHONE = "fr_FR.UTF-8";
      LC_TIME = "fr_FR.UTF-8";
    };

    # No display server, desktop environment or printing in this host: WSLg
    # supplies the Wayland/X display and the PulseAudio sink from the Windows
    # side (PULSE_SERVER=unix:/mnt/wslg/PulseServer), so GUI apps launched from
    # the distro render through it directly. The Plasma/SDDM/X11/CUPS/pipewire
    # stack below was inherited from the desktop host and was pure closure
    # weight — SDDM was "active" with zero Xorg processes and pipewire was not
    # running at all.

    # Console keymap still applies to the (rarely used) Linux console.
    console.keyMap = "fr";

    # Define a user account. Don't forget to set a password with 'passwd'.
    users.users.quentin-pro = {
      isNormalUser = true;
      description = " quentin-pro";
      shell = pkgs.zsh;
      extraGroups = ["wheel"];
    };

    # Firefox is NOT installed in the distro: interactive auth flows go through
    # the Windows Firefox, which works well and avoids a second browser profile.
    programs.zsh.enable = true;

    # List packages installed in system profile. To search, run:
    # $ nix search wget
    environment.systemPackages = with pkgs; [
      home-manager
    ];

    # Fonts are provided per-user via home-manager's fonts.fontconfig in
    # profiles/users/quentin-pro.nix. The identical nerd-fonts set used to be
    # declared here as well, doubling it in the closure for no benefit.

    programs.neovim.defaultEditor = true;
    # Some programs need SUID wrappers, can be configured further or are
    # started in user sessions.
    # programs.mtr.enable = true;
    # programs.gnupg.agent = {
    #   enable = true;
    #   enableSSHSupport = true;
    # };

    # List services that you want to enable:

    # Enable the OpenSSH daemon.
    # services.openssh.enable = true;

    # Open ports in the firewall.
    # networking.firewall.allowedTCPPorts = [ ... ];
    # networking.firewall.allowedUDPPorts = [ ... ];
    # Or disable the firewall altogether.
    # networking.firewall.enable = false;

    # This value determines the NixOS release from which the default
    # settings for stateful data, like file locations and database versions
    # on your system were taken. It‘s perfectly fine and recommended to leave
    # this value at the release version of the first install of this system.
    # Before changing this value read the documentation for this option
    # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
    system.stateVersion = "24.11"; # Did you read the comment?
  };
}
