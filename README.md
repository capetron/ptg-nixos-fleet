# Petronella Technology Group NixOS Fleet Management

Declarative, reproducible infrastructure configurations for AI development workstations, GPU inference servers, and cybersecurity assessment stations. Built on NixOS 26.05 (Yarara) with Nix flakes.

## Why NixOS for AI Infrastructure

Traditional Linux distributions make GPU driver management, CUDA toolkit installation, and Python ML dependency resolution a fragile, manual process. A working PyTorch + CUDA + cuDNN stack that took hours to configure can break silently after a kernel update. NixOS eliminates this class of problems entirely.

**Reproducible builds.** Every package, driver version, and kernel module is pinned in a lockfile. The exact same NVIDIA driver + CUDA toolkit + PyTorch combination that works on one machine is guaranteed to work on every machine in the fleet. No more "works on my machine" for ML workloads.

**Atomic upgrades and rollbacks.** NixOS builds the entire system configuration as an immutable unit. If a new NVIDIA driver breaks GPU passthrough, roll back to the previous working configuration in seconds with `nixos-rebuild switch --rollback`. Zero downtime for inference servers.

**Declarative GPU configuration.** NVIDIA drivers, CUDA, container toolkit, and GPU passthrough for Docker are all defined in a single Nix module. Adding a new GPU server to the fleet means copying a host configuration and running one command.

**Fleet-wide deployment.** Colmena pushes configuration changes to all machines in parallel over SSH. Update the CUDA version fleet-wide, deploy a security patch to every node, or roll out a new vLLM model --- all from a single `colmena apply`.

## Why NixOS for Security

Cybersecurity infrastructure demands strong guarantees about system state. You need to know exactly what software is running, prove that configurations match your hardening baselines, and maintain audit trails for compliance frameworks like CMMC and NIST 800-171.

**Immutable infrastructure.** NixOS systems are built from source declarations. There is no configuration drift --- the running system always matches the code in this repository. This is a fundamental requirement for CMMC Level 2 and NIST 800-53 compliance.

**Declarative firewall and hardening.** Firewall rules, SSH configurations, kernel parameters, and audit policies are defined in code, version-controlled, and reviewed in pull requests. The `hardening.nix` module implements CIS benchmark controls (SSH hardening, kernel sysctl, audit rules, PAM policies) at three configurable levels.

**Audit trail.** Every change to the system configuration is a Git commit. You can trace exactly when a firewall rule was added, who approved it, and roll it back if needed. This is the audit trail that compliance frameworks require.

**Reproducible assessment environments.** Security assessment stations have identical tool installations. When a vulnerability scan runs on one station, you know the exact same tool versions and configurations are available on every other station.

## Repository Structure

```
ptg-nixos-fleet/
├── flake.nix                        # Fleet-wide flake with host definitions
├── hosts/
│   ├── workstation/                 # AI development workstation
│   │   ├── default.nix              #   Host configuration
│   │   ├── hardware.nix             #   Hardware-specific (replace UUIDs)
│   │   └── gpu.nix                  #   NVIDIA GPU overrides
│   ├── server/                      # GPU inference server
│   │   ├── default.nix              #   Headless server configuration
│   │   ├── hardware.nix             #   Server hardware (multi-disk)
│   │   └── vllm-service.nix         #   vLLM as a systemd-managed Docker service
│   └── security-audit/              # Security assessment station
│       ├── default.nix              #   Hardened desktop with assessment tools
│       └── tools.nix                #   CMMC/NIST/cloud security tools
├── modules/
│   ├── common.nix                   # Shared base: Nix settings, SSH, Docker, packages
│   ├── nvidia-gpu.nix               # NVIDIA driver, CUDA, container toolkit
│   ├── ai-development.nix           # Python ML stack, Ollama, JupyterLab
│   ├── security-tools.nix           # Pentesting: nmap, metasploit, nuclei, wireshark
│   ├── hardening.nix                # CIS/STIG hardening (3 levels)
│   └── monitoring.nix               # Prometheus, Grafana, NVIDIA GPU exporter
├── overlays/
│   └── default.nix                  # Package overrides (Zen 5 optimizations)
└── LICENSE
```

## Modules

### nvidia-gpu.nix

NVIDIA driver configuration with full CUDA support. Handles kernel module loading, Wayland session variables, `nvidia-container-toolkit` for Docker GPU passthrough, and graphics acceleration. Supports open-source kernel modules for Ampere and newer architectures.

Options: `ptg.nvidia.enable`, `ptg.nvidia.cudaSupport`, `ptg.nvidia.containerToolkit`, `ptg.nvidia.driverPackage`, `ptg.nvidia.openKernelModules`.

### ai-development.nix

Complete Python ML environment using `python3.withPackages` --- PyTorch, Transformers, Accelerate, HuggingFace Hub, JupyterLab, and scientific computing libraries. Includes Ollama configuration with GPU backend selection (CUDA/ROCm/CPU) and a systemd service for JupyterLab.

Options: `ptg.ai.enable`, `ptg.ai.ollamaAcceleration`, `ptg.ai.jupyterPort`, `ptg.ai.ollamaEnable`.

### security-tools.nix

Cybersecurity assessment toolkit: network scanning (nmap, masscan, rustscan), vulnerability scanning (nuclei, nikto), traffic analysis (wireshark, tcpdump), exploitation frameworks (metasploit with PostgreSQL backend), password testing (john, hashcat, hydra), web proxying (burpsuite, mitmproxy), and compliance auditing (lynis). Optional forensics and wireless assessment tool sets.

Options: `ptg.security.enable`, `ptg.security.enableForensics`, `ptg.security.enableWireless`.

### hardening.nix

Three-level security hardening aligned with CIS Benchmarks and DISA STIGs:

- **Baseline**: SSH hardening (strong ciphers, key-only auth, rate limiting), audit framework with file integrity monitoring, fail2ban, password complexity via PAM, automatic security updates.
- **Moderate**: Kernel hardening (ASLR, ptrace restrictions, sysctl network protections), disabled unused kernel modules, restricted su access.
- **Strict**: AppArmor mandatory access control, kernel lockdown, memory initialization, BPF hardening.

Options: `ptg.hardening.enable`, `ptg.hardening.level`.

### monitoring.nix

Prometheus + Grafana observability stack. Every host runs a node exporter. GPU hosts optionally run NVIDIA DCGM exporter. The server host runs Prometheus (with fleet-wide scrape targets), Grafana (with auto-provisioned datasources), and Alertmanager (disk space, CPU, memory, service down alerts).

Options: `ptg.monitoring.enable`, `ptg.monitoring.nvidiaExporter`, `ptg.monitoring.prometheus.*`, `ptg.monitoring.grafana.*`, `ptg.monitoring.alertmanager.*`.

### vllm-service.nix (hosts/server/)

vLLM high-throughput LLM serving engine as a Docker container with full GPU passthrough. Configurable model, tensor parallelism (multi-GPU), quantization (AWQ, GPTQ, FP8), GPU memory utilization, and health checking via systemd timer.

Options: `ptg.vllm.enable`, `ptg.vllm.model`, `ptg.vllm.tensorParallelSize`, `ptg.vllm.quantization`, `ptg.vllm.gpuMemoryUtilization`, `ptg.vllm.autoStart`.

## Deployment Guide

### Prerequisites

- [NixOS](https://nixos.org/) 25.05+ installed on target machines
- SSH access with key-based authentication to all fleet hosts
- [Colmena](https://github.com/zhaofengli/colmena) installed (`nix profile install github:zhaofengli/colmena`)

### Initial Setup

1. Clone this repository:
   ```bash
   git clone https://github.com/capetron/ptg-nixos-fleet.git
   cd ptg-nixos-fleet
   ```

2. Edit host hardware configurations. Replace `REPLACE-WITH-*-UUID` placeholders in each `hosts/*/hardware.nix` with actual disk UUIDs from `blkid`.

3. Generate `hardware-configuration.nix` on each target machine:
   ```bash
   nixos-generate-config --show-hardware-config
   ```

4. Update `flake.nix` with actual target host IPs in the Colmena section.

### Local Rebuild (single machine)

```bash
# Build and switch to new configuration
sudo nixos-rebuild switch --flake .#workstation

# Build without switching (test that it compiles)
sudo nixos-rebuild build --flake .#workstation

# Roll back to previous configuration
sudo nixos-rebuild switch --rollback
```

### Fleet Deployment (all machines via Colmena)

```bash
# Deploy to all hosts
colmena apply

# Deploy to a specific host
colmena apply --on workstation

# Deploy to hosts with a specific tag
colmena apply --on @nvidia

# Build only (verify compilation without deploying)
colmena build

# Show what would change
colmena apply --evaluator streaming --show-trace
```

### Adding a New Host

1. Create `hosts/<hostname>/default.nix` and `hosts/<hostname>/hardware.nix`
2. Add the host to `nixosConfigurations` and `colmena` in `flake.nix`
3. Choose which modules to include (`nvidia-gpu`, `ai-development`, `security-tools`, etc.)
4. Run `colmena apply --on <hostname>`

### Secrets Management

This fleet uses [sops-nix](https://github.com/Mic92/sops-nix) for secrets (API keys, certificates, VPN configs). Secrets are encrypted with SSH ed25519 host keys and stored in YAML files under `secrets/`.

```bash
# Create a new secret
sops secrets/api-keys.yaml

# Reference in NixOS modules
sops.secrets."huggingface-token" = {
  sopsFile = ./secrets/api-keys.yaml;
  owner = "petronella";
};
```

## Hardware Reference

This configuration is designed for the following Petronella Technology Group infrastructure:

| Role | CPU | GPU | RAM | Purpose |
|------|-----|-----|-----|---------|
| Workstation | AMD Ryzen 9950X3D | NVIDIA RTX 5090 32GB | 128GB DDR5 | AI development, model fine-tuning |
| Server | AMD EPYC / Ryzen | Multi-GPU NVIDIA | 256GB+ DDR5 | vLLM inference, model serving |
| Security Audit | AMD Ryzen | Integrated / Discrete | 64GB DDR5 | Penetration testing, compliance |

## Related Resources

- [AI Development Systems](https://petronellatech.com/hardware/ai-development-systems/) --- Custom-built AI workstations with NVIDIA GPU configurations
- [NVIDIA DGX Solutions](https://petronellatech.com/hardware/nvidia-dgx/) --- Enterprise GPU infrastructure for large-scale AI training
- [AI Services](https://petronellatech.com/ai/ai-services/) --- AI integration, automation, and consulting services
- [CMMC Compliance Guide](https://petronellatech.com/compliance/cmmc-compliance-guide/) --- CMMC Level 2 compliance for defense contractors
- [Cybersecurity Services](https://petronellatech.com/cybersecurity/) --- Penetration testing, vulnerability assessments, and security hardening

## Who We Are

[Petronella Technology Group](https://petronellatech.com) (PTG) is a Raleigh, NC-based cybersecurity and AI infrastructure firm. We build hardened AI development environments, manage GPU compute infrastructure, and help organizations achieve compliance with CMMC, NIST 800-171, HIPAA, and SOC 2 frameworks. Our team holds CMMC-RP, CCNA, CWNE, and DFE certifications.

This repository represents how we manage our own internal infrastructure --- the same NixOS patterns we use for client deployments.

## License

MIT License. See [LICENSE](LICENSE).
