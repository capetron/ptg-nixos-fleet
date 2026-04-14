{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.ptg.nvidia;
in
{
  options.ptg.nvidia = {
    enable = mkEnableOption "NVIDIA GPU support with CUDA";

    openKernelModules = mkOption {
      type = types.bool;
      default = true;
      description = "Use open-source NVIDIA kernel modules (requires Ampere+ GPU).";
    };

    cudaSupport = mkOption {
      type = types.bool;
      default = true;
      description = "Install CUDA toolkit and cuDNN for ML/AI workloads.";
    };

    containerToolkit = mkOption {
      type = types.bool;
      default = true;
      description = "Enable nvidia-container-toolkit for Docker GPU passthrough.";
    };

    driverPackage = mkOption {
      type = types.package;
      default = config.boot.kernelPackages.nvidiaPackages.latest;
      description = "NVIDIA driver package. Override to pin a specific driver version.";
    };
  };

  config = mkIf cfg.enable {
    # ── NVIDIA Driver ──────────────────────────────────────────────────
    services.xserver.videoDrivers = [ "nvidia" ];

    hardware.nvidia = {
      open = cfg.openKernelModules;
      modesetting.enable = true;
      powerManagement.enable = mkDefault false;
      powerManagement.finegrained = mkDefault false;
      nvidiaSettings = true;
      package = cfg.driverPackage;
    };

    # ── Container GPU Passthrough ──────────────────────────────────────
    hardware.nvidia-container-toolkit.enable = cfg.containerToolkit;

    # ── Graphics / OpenGL ──────────────────────────────────────────────
    hardware.graphics = {
      enable = true;
      enable32Bit = true;
    };

    # ── Wayland Session Variables ──────────────────────────────────────
    environment.sessionVariables = {
      LIBVA_DRIVER_NAME = "nvidia";
      GBM_BACKEND = "nvidia-drm";
      __GLX_VENDOR_LIBRARY_NAME = "nvidia";
      NVD_BACKEND = "direct";
      WLR_NO_HARDWARE_CURSORS = "1";
    };

    # ── Kernel Parameters ──────────────────────────────────────────────
    boot.kernelParams = [
      "nvidia-drm.modeset=1"
      "nvidia-drm.fbdev=1"
    ];

    # ── CUDA Toolkit ───────────────────────────────────────────────────
    environment.systemPackages = with pkgs; [
      # GPU monitoring (nvidia-smi comes with the driver)
      nvtopPackages.nvidia

      # Video acceleration
      nvidia-vaapi-driver
      egl-wayland
      libva
      libva-utils

      # Vulkan / OpenGL
      vulkan-tools
      vulkan-loader
      mesa-demos

      # OpenCL
      ocl-icd
    ] ++ optionals cfg.cudaSupport [
      # CUDA compiler and runtime
      cudaPackages.cudatoolkit
      cudaPackages.cudnn

      # cuBLAS, cuSPARSE, cuFFT (bundled with cudatoolkit)
      # NCCL for multi-GPU communication
      cudaPackages.nccl
    ];
  };
}
