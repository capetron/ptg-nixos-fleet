{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.ptg.ai;

  # Python environment with ML/AI packages
  pythonML = pkgs.python3.withPackages (ps: with ps; [
    # Core scientific stack
    numpy
    scipy
    pandas
    matplotlib
    scikit-learn

    # Deep learning
    torch
    torchvision
    torchaudio

    # LLM / NLP
    transformers
    tokenizers
    datasets
    accelerate
    peft
    bitsandbytes
    sentencepiece

    # Inference
    # vllm  # Installed separately as a Docker service (see vllm-service.nix)

    # Jupyter
    jupyter
    jupyterlab
    ipython
    notebook

    # Data & utilities
    pillow
    requests
    tqdm
    pyyaml
    jsonlines
    rich

    # HuggingFace ecosystem
    huggingface-hub
    safetensors

    # Model evaluation
    rouge-score

    # API clients
    openai
    anthropic
  ]);
in
{
  options.ptg.ai = {
    enable = mkEnableOption "AI/ML development environment";

    jupyterPort = mkOption {
      type = types.port;
      default = 8888;
      description = "Port for JupyterLab server.";
    };

    ollamaEnable = mkOption {
      type = types.bool;
      default = true;
      description = "Enable Ollama for local LLM inference.";
    };

    ollamaAcceleration = mkOption {
      type = types.enum [ "cuda" "rocm" "cpu" ];
      default = "cuda";
      description = "Ollama GPU acceleration backend.";
    };
  };

  config = mkIf cfg.enable {
    # ── Python ML Environment ──────────────────────────────────────────
    environment.systemPackages = with pkgs; [
      pythonML

      # Fast Python package manager (for venvs outside Nix)
      uv

      # llama.cpp — local inference with CPU/GPU
      llama-cpp

      # Model management
      python3Packages.huggingface-hub

      # AI CLI agents
      # claude-code: install via npm (npm i -g @anthropic-ai/claude-code)
      codex

      # Notebook conversion
      python3Packages.nbconvert
      pandoc
    ];

    # ── Ollama ─────────────────────────────────────────────────────────
    services.ollama = mkIf cfg.ollamaEnable {
      enable = true;
      host = "0.0.0.0";
      openFirewall = true;
      package = {
        cuda = pkgs.ollama-cuda;
        rocm = pkgs.ollama-rocm;
        cpu  = pkgs.ollama;
      }.${cfg.ollamaAcceleration};
      environmentVariables = {
        OLLAMA_FLASH_ATTENTION = "1";
        OLLAMA_KEEP_ALIVE = "-1";
        OLLAMA_CONTEXT_LENGTH = "16384";
      };
    };

    # ── JupyterLab Systemd Service ────────────────────────────────────
    systemd.services.jupyterlab = {
      description = "JupyterLab ML Development Server";
      after = [ "network.target" ];
      wantedBy = []; # Start manually: systemctl start jupyterlab
      serviceConfig = {
        Type = "simple";
        User = "petronella";
        Group = "users";
        WorkingDirectory = "/home/petronella";
        ExecStart = "${pythonML}/bin/jupyter-lab --ip=0.0.0.0 --port=${toString cfg.jupyterPort} --no-browser";
        Restart = "on-failure";
        RestartSec = 10;
      };
    };
  };
}
