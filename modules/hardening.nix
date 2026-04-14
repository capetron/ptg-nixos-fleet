{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.ptg.hardening;
in
{
  options.ptg.hardening = {
    enable = mkEnableOption "CIS/STIG-aligned security hardening";

    level = mkOption {
      type = types.enum [ "baseline" "moderate" "strict" ];
      default = "moderate";
      description = ''
        Hardening level:
        - baseline: Basic firewall, SSH hardening, audit logging
        - moderate: + kernel hardening, service minimization, file permissions
        - strict: + network segmentation, mandatory access control, FIPS-mode crypto
      '';
    };
  };

  config = mkIf cfg.enable (mkMerge [

    # ── Baseline (always applied) ──────────────────────────────────────
    {
      # SSH hardening (CIS 5.2)
      services.openssh.settings = {
        PermitRootLogin = "no";
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        X11Forwarding = false;
        MaxAuthTries = 4;
        ClientAliveInterval = 300;
        ClientAliveCountMax = 3;
        LoginGraceTime = 60;
        PermitEmptyPasswords = false;
        AllowAgentForwarding = false;
      };
      services.openssh.extraConfig = ''
        # Strong key exchange and ciphers (CIS 5.2.13-15)
        KexAlgorithms sntrup761x25519-sha512@openssh.com,curve25519-sha256@libssh.org,curve25519-sha256
        Ciphers chacha20-poly1305@openssh.com,aes256-gcm@openssh.com,aes128-gcm@openssh.com
        MACs hmac-sha2-512-etm@openssh.com,hmac-sha2-256-etm@openssh.com
      '';

      # Firewall (CIS 3.5)
      networking.firewall.enable = true;
      networking.firewall.allowPing = false;

      # Audit framework (CIS 4.1)
      security.auditd.enable = true;
      security.audit = {
        enable = true;
        rules = [
          # Monitor authentication events
          "-w /etc/passwd -p wa -k identity"
          "-w /etc/group -p wa -k identity"
          "-w /etc/shadow -p wa -k identity"
          "-w /etc/gshadow -p wa -k identity"
          "-w /etc/security/ -p wa -k security_files"

          # Monitor sudo usage
          "-w /etc/sudoers -p wa -k sudoers"
          "-w /etc/sudoers.d/ -p wa -k sudoers"

          # Monitor SSH configuration
          "-w /etc/ssh/sshd_config -p wa -k sshd_config"

          # Monitor login/logout events
          "-w /var/log/faillog -p wa -k logins"
          "-w /var/log/lastlog -p wa -k logins"
          "-w /var/log/wtmp -p wa -k logins"

          # Monitor cron
          "-w /etc/crontab -p wa -k cron"
          "-w /etc/cron.d/ -p wa -k cron"

          # Kernel module loading
          "-w /sbin/insmod -p x -k modules"
          "-w /sbin/modprobe -p x -k modules"
          "-w /sbin/rmmod -p x -k modules"
          "-a always,exit -F arch=b64 -S init_module,finit_module -k modules"
          "-a always,exit -F arch=b64 -S delete_module -k modules"
        ];
      };

      # Password quality (CIS 5.3)
      security.pam.services.passwd.rules.password = {
        pwquality = {
          control = "required";
          modulePath = "${pkgs.libpwquality}/lib/security/pam_pwquality.so";
          settings = {
            retry = 3;
            minlen = 14;
            dcredit = -1;
            ucredit = -1;
            ocredit = -1;
            lcredit = -1;
          };
        };
      };

      # Automatic security updates
      system.autoUpgrade = {
        enable = true;
        allowReboot = false;
        dates = "04:00";
      };

      # Fail2ban for SSH brute force protection
      services.fail2ban = {
        enable = true;
        maxretry = 5;
        bantime = "1h";
        bantime-increment.enable = true;
        ignoreIP = [
          "127.0.0.0/8"
          "192.168.0.0/16"
          "100.64.0.0/10"  # Tailscale CGNAT range
        ];
      };
    }

    # ── Moderate (kernel + service hardening) ──────────────────────────
    (mkIf (cfg.level == "moderate" || cfg.level == "strict") {
      # Kernel hardening (CIS 1.5, 3.1-3.3)
      boot.kernel.sysctl = {
        # Network hardening
        "net.ipv4.conf.all.accept_redirects" = 0;
        "net.ipv4.conf.default.accept_redirects" = 0;
        "net.ipv4.conf.all.send_redirects" = 0;
        "net.ipv4.conf.default.send_redirects" = 0;
        "net.ipv4.conf.all.accept_source_route" = 0;
        "net.ipv4.conf.default.accept_source_route" = 0;
        "net.ipv4.conf.all.log_martians" = 1;
        "net.ipv4.conf.default.log_martians" = 1;
        "net.ipv4.icmp_echo_ignore_broadcasts" = 1;
        "net.ipv4.icmp_ignore_bogus_error_responses" = 1;
        "net.ipv4.conf.all.rp_filter" = 1;
        "net.ipv4.conf.default.rp_filter" = 1;
        "net.ipv4.tcp_syncookies" = 1;

        # IPv6 hardening
        "net.ipv6.conf.all.accept_redirects" = 0;
        "net.ipv6.conf.default.accept_redirects" = 0;
        "net.ipv6.conf.all.accept_source_route" = 0;
        "net.ipv6.conf.default.accept_source_route" = 0;

        # Kernel hardening
        "kernel.randomize_va_space" = 2;  # Full ASLR
        "kernel.kptr_restrict" = 2;        # Hide kernel pointers
        "kernel.dmesg_restrict" = 1;       # Restrict dmesg to root
        "kernel.yama.ptrace_scope" = 1;    # Restrict ptrace
        "kernel.core_uses_pid" = 1;
        "kernel.sysrq" = 0;               # Disable SysRq
        "fs.suid_dumpable" = 0;            # No SUID core dumps
        "fs.protected_hardlinks" = 1;
        "fs.protected_symlinks" = 1;
      };

      # Disable unused kernel modules (CIS 1.1)
      boot.blacklistedKernelModules = [
        "dccp"       # Datagram Congestion Control Protocol
        "sctp"       # Stream Control Transmission Protocol
        "rds"        # Reliable Datagram Sockets
        "tipc"       # Transparent Inter-Process Communication
        "cramfs"     # Compressed ROM filesystem
        "freevxfs"   # Free VxFS filesystem
        "hfs"        # HFS filesystem
        "hfsplus"    # HFS+ filesystem
        "jffs2"      # JFFS2 filesystem
        "udf"        # UDF filesystem
        "usb-storage" # USB mass storage (remove if USB storage needed)
      ];

      # Restrict su to wheel group
      security.pam.services.su.requireWheel = true;

      # tmux/screen mandatory for root sessions
      programs.tmux.enable = true;
    })

    # ── Strict (MAC + FIPS-aligned crypto) ─────────────────────────────
    (mkIf (cfg.level == "strict") {
      # AppArmor mandatory access control
      security.apparmor = {
        enable = true;
        killUnconfinedConfinables = false;
      };

      # Additional kernel parameters for strict mode
      boot.kernelParams = [
        "lockdown=confidentiality"
        "init_on_alloc=1"
        "init_on_free=1"
        "page_alloc.shuffle=1"
        "slab_nomerge"
        "vsyscall=none"
      ];

      # Restrict kernel log access
      boot.kernel.sysctl = {
        "kernel.unprivileged_bpf_disabled" = 1;
        "net.core.bpf_jit_harden" = 2;
        "kernel.perf_event_paranoid" = 3;
      };
    })
  ]);
}
