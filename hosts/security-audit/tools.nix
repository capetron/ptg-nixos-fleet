{ config, lib, pkgs, ... }:

{
  # ── Additional Security Assessment Tools ─────────────────────────────
  # Tools specific to the security audit workstation beyond the base
  # security-tools.nix module.

  environment.systemPackages = with pkgs; [
    # CMMC / NIST compliance assessment tools
    openscap          # SCAP security content automation
    oscap-scanner     # OpenSCAP scanner

    # Active Directory assessment
    enum4linux-ng
    smbclient
    crackmapexec

    # Cloud security
    awscli2
    azure-cli
    google-cloud-sdk

    # Container security
    trivy             # Container vulnerability scanner
    grype             # Container image scanner
    syft              # SBOM generator

    # Code analysis
    semgrep           # Static analysis for security patterns
    trufflehog        # Secret detection in repos

    # Network monitoring
    iftop
    nethogs
    bmon
    iptraf-ng

    # Log analysis
    goaccess          # Web log analyzer

    # Hex editors and binary tools
    hexedit
    xxd
  ];

  # ── Python Security Packages ─────────────────────────────────────────
  environment.systemPackages = let
    pythonSecurity = pkgs.python3.withPackages (ps: with ps; [
      impacket          # Network protocol attack toolkit
      scapy             # Packet manipulation
      pwntools          # CTF and exploit development
      requests
      beautifulsoup4
      paramiko          # SSH scripting
      cryptography
      pycryptodome
    ]);
  in [
    pythonSecurity
  ];
}
