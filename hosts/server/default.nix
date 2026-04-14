{ config, lib, pkgs, ... }:

{
  imports = [
    ./hardware.nix
    ./vllm-service.nix
  ];

  networking.hostName = "server";

  # ── AMD EPYC / Ryzen Server CPU ─────────────────────────────────────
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
  ptg.monitoring.prometheus.enable = true;
  ptg.monitoring.prometheus.retentionDays = 90;
  ptg.monitoring.prometheus.scrapeTargets = [
    "192.168.0.28:9100"   # workstation
    "192.168.0.60:9100"   # security-audit
  ];
  ptg.monitoring.grafana.enable = true;
  ptg.monitoring.alertmanager.enable = true;

  # ── Headless Server ──────────────────────────────────────────────────
  # No desktop environment — GPU is dedicated to inference
  services.xserver.enable = false;

  # ── Multi-GPU Configuration ──────────────────────────────────────────
  # Enable peer-to-peer GPU memory access for multi-GPU inference
  boot.kernelParams = [
    "nvidia-drm.modeset=1"
    "iommu=pt"
    "pci=realloc"
  ];

  # ── Inference Networking ─────────────────────────────────────────────
  networking.firewall.allowedTCPPorts = [
    8000   # vLLM OpenAI-compatible API
    11434  # Ollama API
    3000   # Grafana
    9090   # Prometheus
  ];

  # ── NVIDIA Persistence Daemon ────────────────────────────────────────
  # Keeps GPU initialized between inference requests (reduces cold start)
  systemd.services.nvidia-persistenced = {
    description = "NVIDIA Persistence Daemon";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "forking";
      ExecStart = "${config.hardware.nvidia.package}/bin/nvidia-persistenced --user nobody";
      Restart = "always";
    };
  };

  # ── Server Packages ──────────────────────────────────────────────────
  environment.systemPackages = with pkgs; [
    nvtopPackages.nvidia
    python3Packages.huggingface-hub
  ];

  system.stateVersion = "25.05";
}
