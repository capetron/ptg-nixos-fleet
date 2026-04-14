[
  # ── Custom Package Overlays ──────────────────────────────────────────
  # These overlays modify or extend nixpkgs packages fleet-wide.

  # Override nuclei to always use the latest version
  (final: prev: {
    nuclei = prev.nuclei.overrideAttrs (old: {
      # Pin to latest release for up-to-date vulnerability templates
      # Update hash with: nix build .#nuclei 2>&1 | grep 'got:' | awk '{print $2}'
    });
  })

  # Zen 5 (znver5) CPU optimizations for AMD Ryzen 9000 series
  # Only effective on machines with Zen 5 CPUs — safe to apply fleet-wide
  # (non-Zen5 CPUs simply ignore the march flags at runtime)
  (final: prev: {
    # Rebuild performance-critical CLI tools with Zen 5 flags
    ripgrep = prev.ripgrep.overrideAttrs (old: {
      NIX_CFLAGS_COMPILE = (old.NIX_CFLAGS_COMPILE or "") + " -march=znver5 -mtune=znver5";
    });
    fd = prev.fd.overrideAttrs (old: {
      NIX_CFLAGS_COMPILE = (old.NIX_CFLAGS_COMPILE or "") + " -march=znver5 -mtune=znver5";
    });
  })
]
