{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.ptg.monitoring;
in
{
  options.ptg.monitoring = {
    enable = mkEnableOption "Prometheus + Grafana monitoring stack";

    nodeExporterPort = mkOption {
      type = types.port;
      default = 9100;
      description = "Port for Prometheus node exporter.";
    };

    nvidiaExporter = mkOption {
      type = types.bool;
      default = false;
      description = "Enable NVIDIA GPU metrics exporter for Prometheus.";
    };

    grafana = {
      enable = mkEnableOption "Grafana dashboard server";

      port = mkOption {
        type = types.port;
        default = 3000;
        description = "Port for Grafana web UI.";
      };

      domain = mkOption {
        type = types.str;
        default = "grafana.local";
        description = "Domain for Grafana.";
      };
    };

    prometheus = {
      enable = mkEnableOption "Prometheus time-series database";

      port = mkOption {
        type = types.port;
        default = 9090;
        description = "Port for Prometheus web UI and API.";
      };

      retentionDays = mkOption {
        type = types.int;
        default = 90;
        description = "Number of days to retain metrics data.";
      };

      scrapeTargets = mkOption {
        type = types.listOf types.str;
        default = [];
        description = "Additional scrape targets as host:port strings.";
        example = [ "192.168.0.28:9100" "192.168.0.50:9100" ];
      };
    };

    alertmanager = {
      enable = mkEnableOption "Alertmanager for Prometheus alerts";

      slackWebhookFile = mkOption {
        type = types.nullOr types.path;
        default = null;
        description = "Path to file containing Slack webhook URL for alerts.";
      };
    };
  };

  config = mkIf cfg.enable (mkMerge [

    # ── Node Exporter (every host) ─────────────────────────────────────
    {
      services.prometheus.exporters.node = {
        enable = true;
        port = cfg.nodeExporterPort;
        enabledCollectors = [
          "systemd"
          "processes"
          "filesystem"
          "diskstats"
          "netdev"
          "meminfo"
          "cpu"
          "loadavg"
          "thermal_zone"
        ];
      };

      networking.firewall.allowedTCPPorts = [ cfg.nodeExporterPort ];
    }

    # ── NVIDIA GPU Exporter ────────────────────────────────────────────
    (mkIf cfg.nvidiaExporter {
      # dcgm-exporter via Docker container for GPU metrics
      virtualisation.oci-containers.containers.dcgm-exporter = {
        image = "nvcr.io/nvidia/k8s/dcgm-exporter:3.3.5-3.4.1-ubuntu22.04";
        autoStart = true;
        extraOptions = [
          "--gpus=all"
          "--cap-add=SYS_ADMIN"
        ];
        ports = [ "9400:9400" ];
      };

      networking.firewall.allowedTCPPorts = [ 9400 ];
    })

    # ── Prometheus Server ──────────────────────────────────────────────
    (mkIf cfg.prometheus.enable {
      services.prometheus = {
        enable = true;
        port = cfg.prometheus.port;
        retentionTime = "${toString cfg.prometheus.retentionDays}d";

        globalConfig = {
          scrape_interval = "15s";
          evaluation_interval = "15s";
        };

        scrapeConfigs = [
          {
            job_name = "node";
            static_configs = [
              {
                targets = [
                  "localhost:${toString cfg.nodeExporterPort}"
                ] ++ cfg.prometheus.scrapeTargets;
                labels = {
                  fleet = "ptg";
                };
              }
            ];
          }
        ] ++ optional cfg.nvidiaExporter {
          job_name = "gpu";
          static_configs = [
            {
              targets = [ "localhost:9400" ];
              labels = {
                fleet = "ptg";
                type = "gpu";
              };
            }
          ];
        };

        # Alert rules
        rules = [
          (builtins.toJSON {
            groups = [
              {
                name = "system";
                rules = [
                  {
                    alert = "HighCPUUsage";
                    expr = ''100 - (avg by(instance) (rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100) > 90'';
                    for = "10m";
                    labels.severity = "warning";
                    annotations.summary = "High CPU usage on {{ $labels.instance }}";
                  }
                  {
                    alert = "DiskSpaceLow";
                    expr = ''(node_filesystem_avail_bytes{mountpoint="/"} / node_filesystem_size_bytes{mountpoint="/"}) * 100 < 10'';
                    for = "5m";
                    labels.severity = "critical";
                    annotations.summary = "Disk space below 10% on {{ $labels.instance }}";
                  }
                  {
                    alert = "HighMemoryUsage";
                    expr = ''(1 - (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)) * 100 > 90'';
                    for = "10m";
                    labels.severity = "warning";
                    annotations.summary = "Memory usage above 90% on {{ $labels.instance }}";
                  }
                  {
                    alert = "ServiceDown";
                    expr = "up == 0";
                    for = "2m";
                    labels.severity = "critical";
                    annotations.summary = "{{ $labels.instance }} is down";
                  }
                ];
              }
            ];
          })
        ];
      };

      networking.firewall.allowedTCPPorts = [ cfg.prometheus.port ];
    })

    # ── Grafana ────────────────────────────────────────────────────────
    (mkIf cfg.grafana.enable {
      services.grafana = {
        enable = true;
        settings = {
          server = {
            http_port = cfg.grafana.port;
            domain = cfg.grafana.domain;
          };
          security = {
            admin_user = "admin";
            # Set password via: grafana-cli admin reset-admin-password <new-password>
          };
          analytics.reporting_enabled = false;
        };

        provision = {
          enable = true;
          datasources.settings.datasources = [
            {
              name = "Prometheus";
              type = "prometheus";
              url = "http://localhost:${toString cfg.prometheus.port}";
              isDefault = true;
              access = "proxy";
            }
          ];
        };
      };

      networking.firewall.allowedTCPPorts = [ cfg.grafana.port ];
    })

    # ── Alertmanager ───────────────────────────────────────────────────
    (mkIf cfg.alertmanager.enable {
      services.prometheus.alertmanager = {
        enable = true;
        port = 9093;
        configuration = {
          route = {
            receiver = "default";
            group_wait = "30s";
            group_interval = "5m";
            repeat_interval = "4h";
          };
          receivers = [
            {
              name = "default";
              webhook_configs = mkIf (cfg.alertmanager.slackWebhookFile != null) [
                {
                  url_file = cfg.alertmanager.slackWebhookFile;
                  send_resolved = true;
                }
              ];
            }
          ];
        };
      };

      networking.firewall.allowedTCPPorts = [ 9093 ];
    })
  ]);
}
