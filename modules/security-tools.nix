{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.ptg.security;
in
{
  options.ptg.security = {
    enable = mkEnableOption "cybersecurity assessment tool suite";

    enableForensics = mkOption {
      type = types.bool;
      default = false;
      description = "Include disk/memory forensics tools (volatility, sleuthkit, etc.).";
    };

    enableWireless = mkOption {
      type = types.bool;
      default = false;
      description = "Include wireless security assessment tools (aircrack-ng, etc.).";
    };
  };

  config = mkIf cfg.enable {
    # ── Network Scanning & Enumeration ─────────────────────────────────
    environment.systemPackages = with pkgs; [
      # Port scanning & service discovery
      nmap
      masscan
      rustscan

      # DNS enumeration
      dnsrecon
      dnsx

      # Web application scanning
      nikto
      gobuster
      feroxbuster
      httpx

      # Vulnerability scanning
      nuclei

      # Traffic analysis
      wireshark
      tcpdump
      tshark
      ngrep

      # SSL/TLS testing
      testssl
      sslscan

      # Password & credential tools
      john
      hashcat
      hydra
      thc-hydra

      # Exploitation frameworks
      metasploit

      # Network utilities
      netcat-gnu
      socat
      proxychains-ng
      tor

      # OSINT
      whois
      theharvester

      # Packet crafting
      hping

      # Web proxying
      mitmproxy
      burpsuite

      # Reverse engineering
      radare2
      binwalk
      file

      # Compliance & audit
      lynis
      chkrootkit

      # Reporting
      python3Packages.markdown
      python3Packages.jinja2
      pandoc
    ] ++ optionals cfg.enableForensics [
      # Disk forensics
      sleuthkit
      autopsy
      foremost
      testdisk
      photorec

      # Memory forensics
      volatility3

      # File carving
      scalpel
    ] ++ optionals cfg.enableWireless [
      # Wireless assessment
      aircrack-ng
      kismet
      wifite2
      pixiewps
      reaver
    ];

    # ── Wireshark Permissions ──────────────────────────────────────────
    # Allow non-root users in the wireshark group to capture packets
    programs.wireshark = {
      enable = true;
      package = pkgs.wireshark;
    };

    # ── Metasploit Database ────────────────────────────────────────────
    services.postgresql = {
      enable = true;
      ensureDatabases = [ "msf" ];
      ensureUsers = [
        {
          name = "msf";
          ensureDBOwnership = true;
        }
      ];
    };
  };
}
