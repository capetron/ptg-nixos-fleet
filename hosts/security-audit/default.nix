{ config, lib, pkgs, ... }:

{
  imports = [
    ./tools.nix
  ];

  networking.hostName = "security-audit";

  # ── Enable PTG modules ──────────────────────────────────────────────
  ptg.security.enable = true;
  ptg.security.enableForensics = true;
  ptg.security.enableWireless = false;  # Enable only when needed for wireless assessments

  ptg.hardening.enable = true;
  ptg.hardening.level = "strict";

  ptg.monitoring.enable = true;

  # ── Desktop Environment ──────────────────────────────────────────────
  # Lightweight desktop for security tools that need a GUI (Wireshark, Burp)
  services.xserver.enable = true;
  services.displayManager.sddm.enable = true;
  services.desktopManager.plasma6.enable = true;

  # ── VPN Configuration ────────────────────────────────────────────────
  # OpenVPN and WireGuard for connecting to client networks during assessments
  services.openvpn.servers = {
    # Configure per-engagement VPN profiles here
    # example = {
    #   config = builtins.readFile ./vpn/example.ovpn;
    #   autoStart = false;
    # };
  };

  networking.wg-quick.interfaces = {
    # Configure WireGuard tunnels for secure assessment connectivity
    # wg-assessment = {
    #   address = [ "10.100.0.2/24" ];
    #   privateKeyFile = "/etc/wireguard/private.key";
    #   peers = [ ... ];
    # };
  };

  # ── Network Isolation ────────────────────────────────────────────────
  # Strict firewall — only allow outbound, block all inbound except SSH
  networking.firewall = {
    enable = true;
    allowedTCPPorts = [ 22 ];
    allowedUDPPorts = [ ];
    # Drop all inbound by default — security station should not accept connections
    rejectPackets = true;
  };

  # ── Assessment Report Generation ─────────────────────────────────────
  environment.systemPackages = with pkgs; [
    # Report writing
    libreoffice
    pandoc
    texliveFull

    # Screenshots and documentation
    flameshot
    obs-studio

    # Browsers for web app testing
    firefox
    chromium

    # Password manager for engagement credentials
    keepassxc

    # Note-taking
    obsidian
  ];

  # ── Isolated Docker Network for Lab Work ─────────────────────────────
  virtualisation.docker.enable = true;

  system.stateVersion = "25.05";
}
