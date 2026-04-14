{ config, lib, pkgs, ... }:

{
  # ── Base System Configuration ────────────────────────────────────────
  # Shared by every host in the PTG fleet.

  # Allow unfree packages (NVIDIA drivers, CUDA, Chrome, Zoom, etc.)
  nixpkgs.config.allowUnfree = true;

  # ── Nix Settings ─────────────────────────────────────────────────────
  nix = {
    settings = {
      experimental-features = [ "nix-command" "flakes" ];
      trusted-users = [ "root" "@wheel" ];
      auto-optimise-store = true;

      substituters = [
        "https://cache.nixos.org"
        "https://nix-community.cachix.org"
      ];
      trusted-public-keys = [
        "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      ];
    };

    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 14d";
    };
  };

  # ── Boot ─────────────────────────────────────────────────────────────
  boot.loader.systemd-boot.enable = lib.mkDefault true;
  boot.loader.efi.canTouchEfiVariables = lib.mkDefault true;
  boot.loader.systemd-boot.configurationLimit = 10;

  # ── Locale & Time ────────────────────────────────────────────────────
  time.timeZone = "America/New_York";
  i18n.defaultLocale = "en_US.UTF-8";
  console.keyMap = "us";

  # ── Networking ───────────────────────────────────────────────────────
  networking.networkmanager.enable = true;
  networking.nameservers = [ "1.1.1.1" "8.8.8.8" ];

  networking.firewall = {
    enable = true;
    allowedTCPPorts = [ 22 ];
    # Tailscale traffic is trusted
    trustedInterfaces = [ "tailscale0" ];
  };

  services.tailscale.enable = true;

  # ── SSH Server ───────────────────────────────────────────────────────
  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
    # Only allow ed25519 and RSA host keys
    hostKeys = [
      { path = "/etc/ssh/ssh_host_ed25519_key"; type = "ed25519"; }
      { path = "/etc/ssh/ssh_host_rsa_key"; type = "rsa"; bits = 4096; }
    ];
  };

  # ── Docker & Containers ──────────────────────────────────────────────
  virtualisation.docker = {
    enable = true;
    enableOnBoot = true;
  };

  # ── Core Packages ────────────────────────────────────────────────────
  environment.systemPackages = with pkgs; [
    # Shells & terminal
    fish
    bash
    tmux
    zellij
    starship

    # Core CLI
    git
    gh
    neovim
    ripgrep
    fzf
    fd
    jq
    yq
    bat
    eza
    tree

    # File utilities
    rsync
    unzip
    p7zip
    file
    pv

    # System monitoring
    btop
    htop
    glances

    # Hardware diagnostics
    pciutils
    usbutils
    lsof
    dmidecode
    smartmontools
    nvme-cli

    # Networking
    wget
    dnsutils
    inetutils

    # Languages & build tools
    python3
    nodejs_22
    gcc
    gnumake
    cmake

    # Containers
    docker-compose

    # Infrastructure
    ansible

    # Nix tooling
    nix-output-monitor
    nvd
  ];

  # ── Shell Configuration ──────────────────────────────────────────────
  programs.fish.enable = true;
  programs.bash.completion.enable = true;
  environment.variables.EDITOR = "nvim";

  # ── Firmware & Services ──────────────────────────────────────────────
  services.fwupd.enable = true;
  services.dbus.enable = true;
  security.polkit.enable = true;

  # ── System Version ──────────────────────────────────────────────────
  system.stateVersion = lib.mkDefault "25.05";
}
