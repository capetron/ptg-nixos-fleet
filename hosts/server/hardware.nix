{ config, lib, modulesPath, ... }:

{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "ahci"
    "megaraid_sas"
    "sd_mod"
  ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [ "kvm-amd" ];
  boot.extraModulePackages = [ ];

  # ── Filesystems ──────────────────────────────────────────────────────
  fileSystems."/" = {
    device = "/dev/disk/by-uuid/REPLACE-WITH-ROOT-UUID";
    fsType = "ext4";
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/REPLACE-WITH-BOOT-UUID";
    fsType = "vfat";
    options = [ "fmask=0077" "dmask=0077" ];
  };

  # Large model storage — dedicated NVMe or NFS mount
  fileSystems."/data/models" = {
    device = "/dev/disk/by-uuid/REPLACE-WITH-MODELS-UUID";
    fsType = "ext4";
    options = [ "noatime" "nodiratime" ];
  };

  swapDevices = [ ];

  zramSwap = {
    enable = true;
    memoryPercent = 25;  # Lower on servers — prefer real RAM for models
    algorithm = "zstd";
  };

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}
