# go-standard-template — Minimal flake.nix using the go-standard module
#
# Only 3 flake inputs needed! treefmt-nix and systems are bundled internally.
# Copy this file as flake.nix, replace YOUR-PROJECT-NAME and vendorHash.
# Run: nix build && nix flake check
{
  description = "YOUR-PROJECT-NAME — One-line description";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    go-nix-helpers = {
      url = "git+ssh://git@github.com/LarsArtmann/go-nix-helpers?ref=master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Optional: private deps (must be `flake = false`)
    # `deps` is `attrsOf path`: a flake=true input is an attrset and fails the
    # type check, so every dep input carries `flake = false`.
    # go-cqrs-lite = {
    #   url = "git+ssh://git@github.com/LarsArtmann/go-cqrs-lite?ref=master";
    #   flake = false;
    # };
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ inputs.go-nix-helpers.flakeModules.go-standard ];

      go-standard = {
        pname = "YOUR-PROJECT-NAME";
        vendorHash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="; # nix build to compute
        description = "One-line description of the project";

        # Optional: private Go deps (LarsArtmann repos).
        # When set, GOPRIVATE is auto-injected into devShells and
        # mkPreparedSource wires local replace directives automatically.
        # Add matching flake inputs (see below) with `flake = false`.
        # deps = {
        #   "github.com/larsartmann/go-cqrs-lite" = inputs.go-cqrs-lite;
        # };

        # Optional: repos that match the private pattern but are actually
        # public (served by proxy.golang.org). Excludes them from validation.
        # publicDeps = [ "github.com/larsartmann/go-atomic-write" ];

        # Optional: enable templ support
        # enableTempl = true;

        # Optional: custom ldflags
        # ldflags = [ "-s" "-w" ];

        # Optional: extra build attrs (preBuild, etc.)
        # extraBuildAttrs.preBuild = "templ generate";

        # Optional: custom Go toolchain (e.g. newer patch than nixpkgs ships)
        # goPkgOverride = pkg: pkg.overrideAttrs (finalAttrs: _prev: {
        #   version = "1.26.4";
        #   src = pkgs.fetchurl {
        #     url = "https://go.dev/dl/go${finalAttrs.version}.src.tar.gz";
        #     hash = "sha256-...";
        #   };
        # });

        # Optional: also expose golangci-lint as checks.lint (for CI that
        # requires a hermetic lint derivation, not just the apps.lint app)
        # lintAsCheck = true;

        # Optional: extra devShell packages
        # devShellExtraPackages = pkgs: [ pkgs.delve pkgs.gotools ];

        # Optional: extra shell env vars (GOPRIVATE is auto-set when deps is set)
        # shellExtraEnv = { GOTOOLCHAIN = "local"; };

        # Optional: monorepo — build extra binaries sharing the same source
        # and vendorHash (each with its own subPackages and description).
        # packages = {
        #   server = {
        #     subPackages = [ "./cmd/server" ];
        #     description = "HTTP server";
        #   };
        #   worker = {
        #     subPackages = [ "./cmd/worker" ];
        #     description = "Background worker";
        #   };
        # };

        # Optional: ship an OCI image (nix2container, bundled — still 3 inputs).
        # nix run .#YOUR-PROJECT-NAME-image-load | local docker; -image-push | registry.
        # Non-root user, cacert, auto OCI labels, content-hash tag by default.
        # container = {
        #   enable = true;
        #   cmd = [ "run" "--addr" "0.0.0.0:8080" ];
        #   exposedPorts = [ "8080/tcp" ];
        #   volumes = [ "/data" ];
        # };
      };
    };
}
