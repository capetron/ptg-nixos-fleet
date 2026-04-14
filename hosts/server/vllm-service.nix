{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.ptg.vllm;
in
{
  options.ptg.vllm = {
    enable = mkEnableOption "vLLM high-throughput LLM serving engine";

    model = mkOption {
      type = types.str;
      default = "meta-llama/Meta-Llama-3.1-8B-Instruct";
      description = "HuggingFace model ID to serve.";
      example = "mistralai/Mixtral-8x7B-Instruct-v0.1";
    };

    port = mkOption {
      type = types.port;
      default = 8000;
      description = "Port for OpenAI-compatible API endpoint.";
    };

    tensorParallelSize = mkOption {
      type = types.int;
      default = 1;
      description = "Number of GPUs for tensor parallelism. Set to number of available GPUs.";
    };

    maxModelLen = mkOption {
      type = types.nullOr types.int;
      default = null;
      description = "Maximum sequence length. null = use model default.";
      example = 32768;
    };

    gpuMemoryUtilization = mkOption {
      type = types.float;
      default = 0.90;
      description = "Fraction of GPU memory to use (0.0-1.0).";
    };

    quantization = mkOption {
      type = types.nullOr (types.enum [ "awq" "gptq" "squeezellm" "fp8" ]);
      default = null;
      description = "Quantization method. null = no quantization (full precision).";
    };

    shmSize = mkOption {
      type = types.str;
      default = "16g";
      description = "Shared memory size for the container.";
    };

    autoStart = mkOption {
      type = types.bool;
      default = false;
      description = "Start vLLM automatically on boot.";
    };

    extraArgs = mkOption {
      type = types.listOf types.str;
      default = [];
      description = "Extra command-line arguments for vLLM.";
      example = [ "--enforce-eager" "--enable-prefix-caching" ];
    };
  };

  config = mkIf cfg.enable {
    # ── vLLM Docker Container ──────────────────────────────────────────
    # Uses nvidia-container-toolkit for GPU passthrough
    virtualisation.oci-containers.containers.vllm = {
      image = "vllm/vllm-openai:latest";
      autoStart = cfg.autoStart;
      extraOptions = [
        "--gpus=all"
        "--shm-size=${cfg.shmSize}"
        "--ipc=host"
      ];
      ports = [ "${toString cfg.port}:8000" ];
      volumes = [
        "/home/petronella/.cache/huggingface:/root/.cache/huggingface"
        "/data/models:/data/models"
      ];
      environment = {
        HUGGING_FACE_HUB_TOKEN = ""; # Set via sops-nix or environment file
      };
      cmd = [
        "--model" cfg.model
        "--tensor-parallel-size" (toString cfg.tensorParallelSize)
        "--gpu-memory-utilization" (toString cfg.gpuMemoryUtilization)
        "--host" "0.0.0.0"
        "--port" "8000"
      ] ++ optionals (cfg.maxModelLen != null) [
        "--max-model-len" (toString cfg.maxModelLen)
      ] ++ optionals (cfg.quantization != null) [
        "--quantization" cfg.quantization
      ] ++ cfg.extraArgs;
    };

    # Ensure Docker is the backend (nvidia-container-toolkit requires Docker)
    virtualisation.oci-containers.backend = "docker";

    # ── Health Check Service ───────────────────────────────────────────
    systemd.services.vllm-healthcheck = {
      description = "vLLM Health Check";
      after = [ "docker-vllm.service" ];
      wants = [ "docker-vllm.service" ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = pkgs.writeShellScript "vllm-healthcheck" ''
          ${pkgs.curl}/bin/curl -sf http://localhost:${toString cfg.port}/health || exit 1
        '';
      };
    };

    systemd.timers.vllm-healthcheck = {
      description = "Periodic vLLM Health Check";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "*:0/5";  # Every 5 minutes
        Persistent = true;
      };
    };

    # ── Firewall ───────────────────────────────────────────────────────
    networking.firewall.allowedTCPPorts = [ cfg.port ];
  };
}
