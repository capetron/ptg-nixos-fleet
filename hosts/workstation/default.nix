{ config, lib, pkgs, inputs, ... }:

{
  imports = [
    ./hardware.nix
    ./gpu.nix
  ];

  networking.hostName = "workstation";

  # ── AMD Ryzen CPU ────────────────────────────────────────────────────
  hardware.cpu.amd.updateMicrocode = true;

  # ── Enable PTG modules ──────────────────────────────────────────────
  ptg.nvidia.enable = true;
  ptg.nvidia.cudaSupport = true;
  ptg.nvidia.containerToolkit = true;

  ptg.ai.enable = true;
  ptg.ai.ollamaAcceleration = "cuda";

  ptg.hardening.enable = true;
  ptg.hardening.level = "moderate";

  ptg.monitoring.enable = true;
  ptg.monitoring.nvidiaExporter = true;

  # ── Fleet Binary Cache ──────────────────────────────────────────────
  # Serve built packages to other fleet machines over LAN
  services.nix-serve = {
    enable = true;
    port = 8080;
    secretKeyFile = "/etc/nix/signing-key";
  };

  # ── Wayland Desktop (Niri tiling compositor) ─────────────────────────
  programs.niri.enable = true;

  # ── Audio (PipeWire) ─────────────────────────────────────────────────
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };
  security.rtkit.enable = true;

  # ── Workstation Packages ─────────────────────────────────────────────
  environment.systemPackages = with pkgs; [
    # Browsers
    firefox
    chromium

    # Communication
    slack
    zoom-us

    # Media
    obs-studio
    vlc

    # Design
    gimp
    inkscape
  ];

  # ── Firewall ─────────────────────────────────────────────────────────
  networking.firewall.allowedTCPPorts = [
    8080   # nix-serve binary cache
  ];
  networking.firewall.allowedUDPPorts = [
    4242   # lan-mouse software KVM
  ];

  system.stateVersion = "25.05";
}
