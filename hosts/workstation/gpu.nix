{ config, lib, pkgs, ... }:

{
  # ── NVIDIA RTX GPU Configuration ─────────────────────────────────────
  # Override the driver package to pin a specific version if needed.
  # Example for RTX 5090 (Blackwell architecture):
  #
  #   hardware.nvidia.package = let
  #     mkDriver = config.boot.kernelPackages.nvidiaPackages.mkDriver;
  #   in mkDriver {
  #     version = "580.126.18";
  #     sha256_64bit = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
  #     openSha256 = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
  #     settingsSha256 = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
  #     persistencedSha256 = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
  #   };

  # Use open kernel modules (Ampere+ / Ada Lovelace / Blackwell)
  ptg.nvidia.openKernelModules = true;

  # ── Kernel Parameters for NVIDIA ─────────────────────────────────────
  boot.kernelParams = [
    "nvidia-drm.modeset=1"
    "nvidia-drm.fbdev=1"
  ];

  # ── GPU Monitoring Packages ──────────────────────────────────────────
  environment.systemPackages = with pkgs; [
    nvtopPackages.nvidia
  ];

  # ── llama.cpp with CUDA ──────────────────────────────────────────────
  # Override llama-cpp to build with CUDA support for local inference
  nixpkgs.overlays = [
    (final: prev: {
      llama-cpp = prev.llama-cpp.override { cudaSupport = true; };
    })
  ];
}
