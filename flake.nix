{
  description = "PTG NixOS Fleet — AI development, GPU inference, and security assessment infrastructure";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Fleet deployment tool — push configs to all machines in parallel
    colmena = {
      url = "github:zhaofengli/colmena";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Secrets management (YAML/JSON/.env, uses SSH ed25519 keys)
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Hardware-specific NixOS modules (auto-detected quirks for common hardware)
    nixos-hardware.url = "github:NixOS/nixos-hardware";

    # Declarative disk partitioning
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, home-manager, colmena, sops-nix, nixos-hardware, disko, ... }@inputs:
  let
    system = "x86_64-linux";

    # ── Common system modules shared by ALL hosts ──────────────────────
    commonModules = [
      ./modules/common.nix
      ./modules/hardening.nix
      ./modules/monitoring.nix

      # Secrets management
      sops-nix.nixosModules.sops

      # Declarative disk partitioning
      disko.nixosModules.disko

      # Custom package overlays
      { nixpkgs.overlays = import ./overlays; }
    ];

    # ── Per-host extra modules ─────────────────────────────────────────
    workstationModules = [
      ./modules/nvidia-gpu.nix
      ./modules/ai-development.nix
      nixos-hardware.nixosModules.common-cpu-amd
    ];

    serverModules = [
      ./modules/nvidia-gpu.nix
      ./modules/ai-development.nix
      ./hosts/server/vllm-service.nix
    ];

    securityAuditModules = [
      ./modules/security-tools.nix
    ];

    # ── Host configuration builder ─────────────────────────────────────
    mkHost = { hostName, extraModules ? [], stateVersion ? "25.05" }:
      nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = { inherit inputs; };
        modules = commonModules ++ extraModules ++ [
          ./hosts/${hostName}
          home-manager.nixosModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.extraSpecialArgs = { inherit inputs; };
          }
        ];
      };

    # ── Colmena deployment builder ─────────────────────────────────────
    mkColmenaHost = { hostName, targetHost, tags, extraModules, stateVersion ? "25.05" }:
      { name, nodes, ... }: {
        deployment.targetHost = targetHost;
        deployment.tags = tags;
        deployment.buildOnTarget = true;
        imports = commonModules ++ extraModules ++ [
          ./hosts/${hostName}
          home-manager.nixosModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.extraSpecialArgs = { inherit inputs; };
          }
        ];
      };

  in {

    # ── NixOS Configurations (local rebuild) ──────────────────────────
    nixosConfigurations = {

      # AI development workstation — Ryzen + NVIDIA RTX (desktop)
      workstation = mkHost {
        hostName = "workstation";
        extraModules = workstationModules;
      };

      # GPU inference server — NVIDIA multi-GPU, vLLM serving
      server = mkHost {
        hostName = "server";
        extraModules = serverModules;
      };

      # Security assessment station — hardened, pentesting tools
      security-audit = mkHost {
        hostName = "security-audit";
        extraModules = securityAuditModules;
      };
    };

    # ── Colmena Fleet Deployment ──────────────────────────────────────
    # Deploy all:    colmena apply
    # Deploy one:    colmena apply --on workstation
    # Build only:    colmena build
    # Diff changes:  colmena apply --evaluator streaming --show-trace

    colmena = {
      meta = {
        nixpkgs = import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        };
        specialArgs = { inherit inputs; };
      };

      defaults = { name, ... }: {
        deployment.buildOnTarget = true;
      };

      workstation = mkColmenaHost {
        hostName = "workstation";
        targetHost = "192.168.0.28";
        tags = [ "desktop" "nvidia" "ai" "primary" ];
        extraModules = workstationModules;
      };

      server = mkColmenaHost {
        hostName = "server";
        targetHost = "192.168.0.50";
        tags = [ "server" "nvidia" "inference" ];
        extraModules = serverModules;
      };

      security-audit = mkColmenaHost {
        hostName = "security-audit";
        targetHost = "192.168.0.60";
        tags = [ "desktop" "security" "audit" ];
        extraModules = securityAuditModules;
      };
    };
  };
}
