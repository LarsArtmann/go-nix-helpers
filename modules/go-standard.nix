# go-standard.nix — Standard flake-parts module for LarsArtmann Go projects
#
# Bundles: treefmt-nix (via composite module in flake.nix)
#
# Provides: packages.default, apps.default/test/lint, devShells.default/ci,
#           checks.format/build, checks.templ-committed (eval-time throw when
#           any .templ lacks its committed *_templ.go sibling), checks.
#           templ-freshness (opt-in regenerate-and-diff gate), treefmt,
#           flake.overlays.default, and (opt-in, Linux) OCI container image
#           outputs via the `container` option (nix2container backend —
#           packages.<pkg>-image, image-load/image-push apps,
#           checks.container-structure)
#
# Usage (consumer's flake.nix — only 3 inputs needed!):
#
#   inputs = {
#     nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
#     flake-parts = {
#       url = "github:hercules-ci/flake-parts";
#       inputs.nixpkgs-lib.follows = "nixpkgs";
#     };
#     go-nix-helpers = {
#       url = "git+ssh://git@github.com/LarsArtmann/go-nix-helpers?ref=master";
#       inputs.nixpkgs.follows = "nixpkgs";
#     };
#   };
#
#   outputs = inputs@{ self, ... }:
#     flake-parts.lib.mkFlake { inherit inputs; } {
#       imports = [ inputs.go-nix-helpers.flakeModules.go-standard ];
#       go-standard = {
#         pname = "my-project";
#         vendorHash = "sha256-AAA...";
#         description = "What this project does";
#       };
#     };
{
  config,
  lib,
  self,
  ...
}:
let
  cfg = config.go-standard;

  # Default systems matching github:nix-systems/default, minus x86_64-darwin:
  # Nixpkgs 26.11 (current nixos-unstable) dropped x86_64-darwin support, so
  # evaluating that system fails outright. Consumers no longer need a
  # `systems` flake input (several already overrode systems for exactly
  # this reason — see go-health, go-taskqueue).
  defaultSystems = [
    "x86_64-linux"
    "aarch64-linux"
    "aarch64-darwin"
  ];
in
{
  options.go-standard = {
    pname = lib.mkOption {
      type = lib.types.str;
      description = "Package name (also used as overlay attr and mainProgram)";
    };

    vendorHash = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Vendor hash for buildGoModule (null = committed vendor/)";
    };

    vendorHashes = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      example = {
        aarch64-darwin = "sha256-...";
      };
      description = ''
        Per-system vendor hash overrides, keyed by system (e.g.
        "aarch64-darwin"). A system present here uses its entry INSTEAD
        of vendorHash; every other system falls back to vendorHash.
        Needed when the vendored FOD hashes differently per platform
        (typically proxyVendor builds, whose proxy layout embeds
        platform-specific module sets).
      '';
    };

    src = lib.mkOption {
      type = lib.types.path;
      default = self.outPath;
      defaultText = "self.outPath";
      description = "Source path for the Go module (use lib.fileset for filtering)";
    };

    description = lib.mkOption {
      type = lib.types.str;
      default = "A LarsArtmann Go project";
      description = "Short description for package meta";
    };

    subPackages = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Go subPackages to build. Empty (default) means nixpkgs'
        auto-discovery: every non-vendor directory containing Go files is
        built, so repositories with a cmd/<name>/ main package work without
        configuration. Setting [ "." ] would build ONLY the module root —
        a silent no-binary build for cmd/-layout repos (found via
        bank-sync's catalog-drift check 2026-11-18: the package built
        green with an empty bin/).
      '';
    };

    goPkgAttr = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "go_1_27";
      description = ''
        Go package attribute in nixpkgs (e.g. "go_1_27"). null (default)
        auto-selects the newest packaged go_1_XX branch from your nixpkgs,
        so a go.mod floor newer than the pinned default never breaks the
        build. Set goTarballVersion when even the newest branch is too old.
      '';
    };

    goPkgOverride = lib.mkOption {
      type = lib.types.functionTo lib.types.package;
      default = pkg: pkg;
      example = lib.literalExpression ''
        pkg: pkg.overrideAttrs (finalAttrs: _prev: {
          version = "1.26.4";
          src = pkgs.fetchurl {
            url = "https://go.dev/dl/go''${finalAttrs.version}.src.tar.gz";
            hash = "sha256-...";
          };
        });
      '';
      description = ''
        Function applied to the Go package selected by `goPkgAttr`.
        Use to build a custom Go toolchain (e.g. a newer patch version
        than nixpkgs ships) without changing the attribute name.
        Example: `goPkgOverride = pkg: pkg.overrideAttrs ...`.
      '';
    };

    # Build Go from the go.dev SOURCE tarball instead of nixpkgs — set when
    # the repo's go.mod floor is newer than every nixpkgs branch. Unlike
    # goPkgOverride this needs no `pkgs` in scope, so consumers can set it at
    # flake level. Takes precedence over goPkgOverride. Drop the setting once
    # the newest nixpkgs go_1_XX branch satisfies the go.mod floor again.
    goTarballVersion = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "1.26.6";
      description = ''
        Exact Go version to build from https://go.dev/dl/go<version>.src.tar.gz
        (e.g. "1.26.6"). Use when the go.mod floor is newer than the newest
        nixpkgs go_1_XX branch and buildGoModule's GOTOOLCHAIN=local forbids
        toolchain auto-downloads. Requires goTarballHash.
      '';
    };

    goTarballHash = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "sha256-oHIcVMaIkBRI13rZs+x+p8R0cwdV/4kTgukuy5P/LLE=";
      description = "SRI hash of the go.dev source tarball pinned by goTarballVersion.";
    };

    lintAsCheck = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Also expose golangci-lint as a `checks.lint` derivation, in addition
        to the `apps.lint` app. Useful for CI pipelines that run
        `nix flake check` and expect a hermetic lint derivation. The lint
        check runs golangci-lint against the package source (with FOD
        vendor/ when deps are set), inheriting the module's source tree.
        Only takes effect when `enableGolangciLint` is true.
      '';
    };

    enableTempl = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Include templ in devShells and treefmt";
    };

    templGenerationPolicy = lib.mkOption {
      type = lib.types.enum [
        "committed"
        "preBuild"
      ];
      default = "committed";
      description = ''
        How *_templ.go files reach the build. "committed" (default):
        every .templ file ships a committed *_templ.go sibling, enforced
        by the eval-time templ-committed check. "preBuild": the repo
        regenerates *_templ.go in the package build (generated files are
        gitignored, templ generate runs in preBuild); the templ-committed
        check is skipped.
      '';
    };

    templCliPackage = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.either lib.types.package (lib.types.functionTo lib.types.package)
      );
      default = null;
      description = ''
        Override the templ CLI everywhere the module wires it: the
        package build's nativeBuildInputs, devShells, treefmt's
        templ program, and the templ-freshness oracle. Accepts a
        package OR a `pkgs: package` function
        (recommended — mirrors extraBuildAttrs; the flake-level options
        block has no pkgs in scope, and the function form keeps the pin
        per-system correct). nixpkgs' templ trails go.mod requirements in
        templ-heavy repos — set this to a pinned overrideAttrs derivation
        (BOTH src and vendorHash) when the repo needs a newer CLI:

            templCliPackage = pkgs: pkgs.templ.overrideAttrs (_: {
              version = "0.3.1100";
              src = pkgs.fetchFromGitHub {
                owner = "a-h"; repo = "templ"; rev = "v0.3.1100";
                hash = "sha256-QViQ...";
              };
              vendorHash = "sha256-MMAo...";
            });

        Compute the hashes once via
        `nix build --impure --expr 'let pkgs = import <nixpkgs> {}; in
        pkgs.templ.overrideAttrs ...'` placeholder-then-`got:` rounds.
        Without this the module uses nixpkgs' templ everywhere.
      '';
    };

    enableTemplFreshnessCheck = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Generate `checks.templ-freshness` — a derivation that copies the
        full source, runs `templ generate`, and diffs every regenerated
        *_templ.go against the committed one. The templ-committed check
        only enforces sibling EXISTENCE; this catches a .templ edit (or a
        templ version bump) whose regeneration was never committed. The
        oracle is templBin — the templCliPackage override when set, else
        nixpkgs' templ (the same one treefmt uses),
        so a templ bump that changes generated output fails `nix flake
        check` until `templ generate` is re-run and committed. Requires
        templGenerationPolicy = "committed" (preBuild repos gitignore
        the generated files — there is nothing to diff); enabling it
        under preBuild throws at eval.
      '';
    };

    enableGovulncheck = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Include govulncheck in the default devShell";
    };

    enableGopls = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Include gopls in the default devShell";
    };

    systems = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = defaultSystems;
      defaultText = lib.literalExpression ''
        [
          "x86_64-linux"
          "aarch64-linux"
          "aarch64-darwin"
        ]
      '';
      description = ''
        Systems to build for. Defaults to the standard set from
        github:nix-systems/default minus x86_64-darwin (nixpkgs 26.11+
        dropped x86_64-darwin support). Override to restrict or extend.
        Alternatively, use a `systems` flake input and set
        `go-standard.systems = import inputs.systems;`.
      '';
    };

    enableCheck = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to run `go test` during the Nix build (doCheck)";
    };

    enableDefaultPackage = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Generate `packages.default` + `packages.<pname>` (the main binary
        build) and the outputs that ride it: `apps.default`, `checks.build`,
        `checks.lint`, `checks.test`, and `checks.vendor-hash`. Disable for
        LIBRARY workspaces with no main package — the repo declares its own
        marker/meta packages, and a forced binary build would fail on an
        empty bin dir. The eval-time guards (lock guards, go.mod floor,
        vendorHash warnings) stay forced through `checks.format` either way.
      '';
    };

    enableDevShells = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Generate `devShells.default` and `devShells.ci`. Disable when the
        repo maintains hand-tuned shells (extra tooling, wrapper hacks)
        that the generated shells would otherwise collide with.
      '';
    };

    enableTestCheck = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Generate `checks.test` — a hermetic derivation that forces `go test`
        regardless of `enableCheck`. Use when you want to skip tests during
        normal builds (`enableCheck = false`) but still run them via
        `nix flake check` in CI.
      '';
    };

    enableLockGuards = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Eval-time flake.lock guards (nix-email pattern), forced through
        the generated packages: the nixpkgs lock node must be a github
        original (the nix global registry rewrites github: URLs to tarball
        pointers that can be stale by months), every expected follows pair
        must be intact (a dropped follow smuggles a second nixpkgs rev
        into every consumer lock), and — when lockGuards.expectedNixpkgsRev
        is set — the locked rev must equal it. Guards fire on every
        outputs-forcing command (nix eval, check, build, run);
        `nix flake lock` itself never evaluates outputs.
      '';
    };

    lockGuards = lib.mkOption {
      type = lib.types.submodule {
        options = {
          expectedNixpkgsRev = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = "Exact nixpkgs rev the lock must pin (fleet pin). null skips the pin guard.";
          };
          expectedFollows = lib.mkOption {
            type = lib.types.listOf (
              lib.types.submodule {
                options = {
                  node = lib.mkOption {
                    type = lib.types.str;
                    description = "Lock node name (e.g. flake-parts).";
                  };
                  input = lib.mkOption {
                    type = lib.types.str;
                    description = "Input name on that node (e.g. nixpkgs-lib).";
                  };
                  follows = lib.mkOption {
                    type = lib.types.str;
                    description = "Followed node name (e.g. nixpkgs).";
                  };
                };
              }
            );
            default = [
              {
                node = "flake-parts";
                input = "nixpkgs-lib";
                follows = "nixpkgs";
              }
            ];
            description = "follows pairs that must be encoded as node-name lists in flake.lock.";
          };
        };
      };
      default = { };
      description = "Tunables for enableLockGuards.";
    };

    enableVendorHashCheck = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Generate `checks.vendor-hash` — a cheap derivation whose string
        context forces the goModules fixed-output derivation to realize,
        so a vendorHash that drifted from go.mod/go.sum fails
        `nix flake check` with a hash mismatch BEFORE any Go code
        compiles. Auto-disabled when vendorHash is null (committed
        vendor/ — there is no FOD to realize).
      '';
    };

    enableOverlay = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to generate flake.overlays.default";
    };

    buildFlags = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Extra build flags passed to `go build` (e.g. build tags)";
    };

    version = lib.mkOption {
      type = lib.types.str;
      default = self.rev or self.dirtyRev or "dev";
      defaultText = lib.literalExpression "self.rev or self.dirtyRev or \"dev\"";
      description = ''
        Version string for the package. Defaults to the git revision.
        Override for custom versioning.
      '';
    };

    enableGolangciLint = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Include golangci-lint in devShells and the lint app";
    };

    enableGofumpt = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable gofumpt in treefmt programs";
    };

    enableGoimports = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable goimports in treefmt programs";
    };

    enableNixfmt = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable nixfmt in treefmt programs";
    };

    enableShfmt = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Enable shfmt (shell script formatter) in treefmt programs.
        Indentation is pinned to 2 spaces with simplify enabled, matching the
        pre-2026-11-18 treefmt-nix canon; this keeps formatting stable across
        treefmt-nix bumps (upstream 0ba5d672 flipped to tab indent + no
        simplify). Override via your own treefmt block if needed.
      '';
    };

    enableCompletions = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Install shell completions (bash, zsh, fish) for the default binary.
        Requires the binary to support `--completion <shell>` (e.g. cobra,
        urfave/cli). Emits a build-time warning if the binary doesn't support
        completions instead of silently doing nothing. Each script is parsed
        by the shell that would load it: the build FAILS when the binary
        answers two shells with the same text (it ignores the shell argument)
        or when a shell rejects its script.
        See `completionStyle` for cobra-style `completion <shell>` commands.
      '';
    };

    completionStyle = lib.mkOption {
      type = lib.types.enum [
        "flag"
        "subcommand"
      ];
      default = "flag";
      description = ''
        How the binary exposes shell completions (only used when
        enableCompletions is true): "flag" invokes
        `<binary> --completion <shell>` (urfave/cli style, the default);
        "subcommand" invokes `<binary> completion <shell>` (cobra style).
      '';
    };

    enableUpdateVendorHashApp = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Emit an `apps.update-vendor-hash` helper that performs the
        vendorHash dance end-to-end: build the main package, parse the
        `got:` sha256 from the fixed-output mismatch, substitute it into
        flake.nix, and re-verify with a second build. The substitution
        targets the CURRENTLY configured hash value (baked in at eval
        time), so sibling FODs with different hashes are never touched;
        a value shared by multiple lines is refused rather than guessed.
        Targets a flat `vendorHash` line, an externalized
        `vendorHash = import ./vendorHash.nix` file, or the current system's
        `vendorHashes.<system>` map entry. Emitted whenever `vendorHash` is set
        or `vendorHashes` is non-empty, and a Go module exists.
      '';
    };

    goExperiment = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        GOEXPERIMENT setting for the package build AND devShells
        (e.g. "jsonv2"). null leaves the variable unset so the Go
        toolchain's default experiment set applies.
      '';
    };

    cgoEnabled = lib.mkOption {
      type = lib.types.nullOr lib.types.bool;
      default = null;
      description = ''
        CGO_ENABLED setting for the package build AND devShells.
        null leaves the platform/toolchain default in place.
      '';
    };

    packages = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            subPackages = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ ];
              description = "Go subPackages to build for this binary; empty means nixpkgs auto-discovery — pin explicitly (e.g. [ \"cmd/server\" ]) in monorepos so one entry cannot sweep in sibling binaries";
            };
            description = lib.mkOption {
              type = lib.types.str;
              default = "A LarsArtmann Go project";
              description = "Short description for this package's meta";
            };
            extraBuildAttrs = lib.mkOption {
              type = lib.types.either lib.types.attrs (lib.types.functionTo lib.types.attrs);
              default = { };
              description = ''
                Per-package extra attributes merged into this entry's buildGoModule.
                Same concatenation semantics as the top-level `extraBuildAttrs`:
                `nativeBuildInputs`, `buildInputs`, `checkInputs`,
                `configureFlags`, `preBuild`, `postInstall` are appended to
                top-level values; all other attrs override.

                May be a static attrset or a function `pkgs: attrs` —
                the function form is evaluated with the perSystem `pkgs`
                at render time, so it can carry perSystem-built derivations
                (buildInputs, nativeBuildInputs) that a static attrset
                cannot express.
              '';
            };
          };
        }
      );
      default = { };
      description = ''
        Additional packages for monorepo support.
        When set, generates a separate buildGoModule for each entry,
        all sharing the same source and vendor hash.
        Each entry can carry its own `extraBuildAttrs` for per-binary
        customization (build flags, inputs, phases).

        Example:
        ```
        go-standard.packages = {
          server.subPackages = [ "cmd/server" ];
          worker.subPackages = [ "cmd/worker" ];
          worker.extraBuildAttrs.ldflags = [ "-X main.workerMode=true" ];
        };
        ```
      '';
    };

    deps = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = { };
      description = ''
        Private Go deps for mkPreparedSource.
        When non-empty, the module auto-wires mkPreparedSource and
        auto-injects GOPRIVATE into devShells.
      '';
    };

    subModules = lib.mkOption {
      type = lib.types.attrsOf (lib.types.listOf lib.types.str);
      default = { };
      description = ''
        Explicit sub-modules for mkPreparedSource (merged with auto-discovered).
        Rarely needed — auto-discovery handles everything by default.
      '';
    };

    requireDeps = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      description = ''
        Manually injected require lines for mkPreparedSource.
        Keys are module paths, values are version strings.
        Used when sub-modules need explicit require entries not in go.mod.
      '';
    };

    postPatchExtra = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Extra postPatch commands for mkPreparedSource (rarely needed)";
    };

    excludeSubModuleDirs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "example"
        "examples"
        "testdata"
        ".git"
        "vendor"
        "node_modules"
      ];
      description = ''
        Directory names to skip during recursive sub-module auto-discovery
        in dep sources (passed to mkPreparedSource). Extend when a dep tree
        carries tool-specific directories with go.mod files that must not
        become replace targets (e.g. ".vendor-local").
      '';
    };

    autoGoPrivate = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        When deps are set, auto-inject GOPRIVATE into devShells to prevent
        Go from trying to reach the public proxy for private repos.
        Uses `privateGlobPattern` (default: LarsArtmann globs) so all repos
        matching the pattern are covered, including those not explicitly
        listed in deps but resolvable via SSH in the devShell.
        Can be overridden via shellExtraEnv.GOPRIVATE if needed.
      '';
    };

    privateGlobPattern = lib.mkOption {
      type = lib.types.str;
      default = "github.com/larsartmann/*,github.com/LarsArtmann/*";
      description = ''
        GOPRIVATE glob pattern used by `autoGoPrivate`.
        Defaults to LarsArtmann repos. Override for other organizations,
        e.g. `"github.com/myorg/*"` or `"github.com/myorg/*,github.com/MyOrg/*"`.
        Only effective when `autoGoPrivate = true` and `deps` is non-empty.
      '';
    };

    validatePrivateDeps = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Pass through to mkPreparedSource. When true, build fails with a clear
        error if any private require in go.mod lacks a replace directive.
        Set to false if some LarsArtmann deps are public.
      '';
    };

    privateDepPattern = lib.mkOption {
      type = lib.types.str;
      default = "github\\.com/[Ll]ars[Aa]rtmann/";
      description = ''
        ERE regex matching module paths in go.mod that must have a replace
        directive. Override for other organizations. Default matches all
        LarsArtmann repos.
      '';
    };

    publicDeps = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Module paths to exclude from private dependency validation only.
        Use for repos that match privateDepPattern but are actually public
        (served by proxy.golang.org). Versioned-path aware: listing
        "github.com/foo/bar" also excludes "github.com/foo/bar/v2", "/v3", etc.
        Example: [ "github.com/larsartmann/go-atomic-write" ]

        NOTE: This does NOT affect GOPRIVATE. All modules matching
        `privateGlobPattern` are always marked private in devShells.
        This option only suppresses false-positive "missing dep" errors
        during build-time validation.
      '';
    };

    proxyVendor = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Pass proxyVendor to buildGoModule (true = vendor via Go proxy)";
    };

    ldflags = lib.mkOption {
      type = lib.types.nullOr (lib.types.listOf lib.types.str);
      default = null;
      description = "Custom ldflags (null = default version-injection flags)";
    };

    extraMeta = lib.mkOption {
      type = lib.types.attrs;
      default = { };
      description = "Extra attributes merged into package meta";
    };

    extraBuildAttrs = lib.mkOption {
      type = lib.types.either lib.types.attrs (lib.types.functionTo lib.types.attrs);
      default = { };
      description = ''
        Extra attributes merged into buildGoModule. May be a static
        attrset or a function `pkgs: attrs` — the function form is
        evaluated with the perSystem `pkgs` at render time, so it can
        carry perSystem-built derivations (e.g. nixpkgs libraries in
        `buildInputs`) that a static attrset cannot express.
        Six attributes receive special concatenation handling:
        - `nativeBuildInputs` — appended to module's list (templ, installShellFiles)
        - `buildInputs` — appended to module's list
        - `checkInputs` — appended to module's list
        - `configureFlags` — appended to module's list
        - `preBuild` — appended after module-generated preBuild (dep-sync runs first)
        - `postInstall` — appended after module-generated postInstall (completion install runs first)
        All other attributes override module defaults via the `//` operator.
      '';
    };

    devShellExtraPackages = lib.mkOption {
      type = lib.types.functionTo (lib.types.listOf lib.types.package);
      default = _: [ ];
      description = "Extra packages for the default devShell (function of pkgs)";
    };

    shellExtraEnv = lib.mkOption {
      type = lib.types.attrs;
      default = { };
      description = "Extra env vars for devShells";
    };

    devShellHook = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = ''
        Shell script run when entering the generated devShells (default
        and ci). Use for environment probes and banners that must run at
        shell-entry time; anything reaching for the network here defeats
        the shell's reproducibility (hermeticity invariant).
      '';
    };

    # OCI container image (nix2container backend). All outputs are
    # Linux-only: packages.<package>-image, apps <package>-image-load /
    # <package>-image-push, checks.container-structure.
    container = lib.mkOption {
      type = lib.types.submodule {
        options = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = ''
              Generate an OCI container image for the configured package
              via nix2container (true OCI image spec, daemon-less — skopeo
              assembles at load/push time, store-path layers so glibc/Go
              closures are shared across every fleet image in the same
              registry). Emits (Linux only):
              `packages.<package>-image`, `apps.<package>-image-load`,
              `apps.<package>-image-push`, `checks.container-structure`.
            '';
          };

          packageName = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = ''
              Which generated package to containerize: the main package
              (null, the default) or any `go-standard.packages` monorepo
              entry by name. The image is named after it
              (`registry/packageName` by default) and the default
              entrypoint becomes `/bin/mainProgram` (the package's
              meta.mainProgram, falling back to the package name).
            '';
          };

          registry = lib.mkOption {
            type = lib.types.str;
            default = "ghcr.io/larsartmann";
            description = ''
              Registry prefix for the default image name
              (`registry/packageName`). The registry is NOT contacted at
              build time — it is a string baked into the image name and
              only used by skopeo when you run `<package>-image-push`.
              The default assumes GitHub is the project's main remote;
              when the main remote is a Forgejo instance instead, do NOT
              keep it: point `registry` at the Forgejo host
              (`"<forgejo-host>/<owner>"`) or go registry-less with
              `imageName` (local-only, nothing to push to). Nix cannot
              detect the git remote at eval time, so this is always an
              explicit consumer decision.
            '';
          };

          imageName = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = ''
              Full image name (registry/repository). null (the default)
              derives it as `registry/packageName`. nix2container
              lowercases the name, per OCI rules.
            '';
          };

          tag = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = ''
              Image tag. null (the default) uses nix2container's
              content-hash tag — the tag IS the image output hash, so
              identical closures produce identical tags (reproducible).
              Override with a version string when a registry needs one.
            '';
          };

          entrypoint = lib.mkOption {
            type = lib.types.nullOr (lib.types.listOf lib.types.str);
            default = null;
            description = ''
              OCI Entrypoint. null (the default) uses
              `[ "/bin/<mainProgram>" ]` — the package's meta.mainProgram
              (falling back to the package name), relocated to /bin by the
              image's buildEnv (symlink into /nix/store, never a duplicated
              closure).
            '';
          };

          cmd = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            description = "OCI Cmd — default arguments passed to the entrypoint.";
          };

          user = lib.mkOption {
            type = lib.types.str;
            default = "65532:65532";
            description = ''
              OCI User the container runs as. Defaults to the distroless
              nonroot uid:gid — images never run as root. Declared
              volumes are auto-provisioned with this ownership (numeric
              uid[:gid] only; named users get no auto-provisioned dirs).
            '';
          };

          exposedPorts = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            example = [ "8080/tcp" ];
            description = ''Ports the container listens on ("8080/tcp").'';
          };

          volumes = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            example = [ "/data" ];
            description = ''
              Volume paths ("/data") declared in the image config AND
              pre-created in the image with the `user`'s ownership —
              runtimes mount anonymous volumes as root, which would make
              them unwritable for a non-root User.
            '';
          };

          env = lib.mkOption {
            type = lib.types.attrsOf lib.types.str;
            default = { };
            description = ''
              Environment variables baked into the image (merged OVER the
              SSL_CERT_FILE default — cacert ships in every image, so TLS
              works out of the box). Keys are sorted for reproducible
              image hashes.
            '';
          };

          labels = lib.mkOption {
            type = lib.types.attrsOf lib.types.str;
            default = { };
            description = ''
              OCI labels, merged over the auto-generated
              org.opencontainers.image.{title,description,version,source}
              (from pname/description/version and the LarsArtmann GitHub
              URL). Consumer labels win on key collisions.
            '';
          };

          extraPackages = lib.mkOption {
            type = lib.types.either (lib.types.listOf lib.types.package) (
              lib.types.functionTo (lib.types.listOf lib.types.package)
            );
            default = [ ];
            description = ''
              Extra packages copied into the image root (e.g. pkgs.busybox
              for healthcheck tools and interactive debugging, ~1 MB). May
              be a static list or a function `pkgs: list` — the function
              form is evaluated with the perSystem `pkgs` at render time,
              so this top-level option (where `pkgs` is not in scope) can
              still carry nixpkgs packages (same dual form as
              extraBuildAttrs).
            '';
          };

          pathsToLink = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [
              "/bin"
              "/etc"
            ];
            description = ''
              Paths linked into the image root from the package closure
              (/bin for the binary, /etc for cacert's SSL certs). Extend
              when extraPackages need more (e.g. "/share" for tzdata).
            '';
          };

          maxLayers = lib.mkOption {
            type = lib.types.ints.positive;
            default = 20;
            description = ''
              Maximum number of layers (store-path closure split by
              reference popularity). 20 keeps glibc/Go-runtime layers
              stable and shared across images; nix2container's own default
              of 1 would put the whole closure in one layer.
            '';
          };

          created = lib.mkOption {
            type = lib.types.str;
            default = "0001-01-01T00:00:00Z";
            description = ''
              Image creation timestamp (RFC3339). The zero-time default
              keeps builds byte-reproducible; set a real date only if a
              registry or scanner requires one (it breaks bit-for-bit
              reproducibility).
            '';
          };

          initializeNixDatabase = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = ''
              Initialize /nix/db with every store path added to the image,
              so `nix` commands work INSIDE the container. Only useful for
              CI-runner-style images that execute Nix builds; application
              images never need it, and it enlarges the image with the
              database closure graph.
            '';
          };

          fromImage = lib.mkOption {
            type = lib.types.nullOr lib.types.path;
            default = null;
            description = ''
              Base image layered under this one (an OCI tarball path —
              e.g. `pkgs.dockerTools.pullImage` output, or nix2container's
              own `pullImageFromManifest` result for a hermetic,
              digest-pinned pull). The base image's layers stack beneath
              the image's own; of the base config ONLY `Env` entries can
              carry over, and only when `fromImageEnv = true` — user,
              entrypoint, labels, and every other field come from this
              module's options as usual. Use it to inherit a runtime the
              Nix closure cannot provide (a JVM, a distro's CA setup,
              vendor binaries), not to inherit container behavior.
            '';
          };

          fromImageEnv = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = ''
              Keep the base image's config.Env entries that this image's
              `env` does not set (PATH extensions, locale vars baked into
              the base). No effect without `fromImage`.
            '';
          };

          nix2container = lib.mkOption {
            type = lib.types.attrsOf lib.types.attrs;
            default = { };
            description = ''
              Per-system nix2container builders (the nix2container flake's
              `packages` set). Wired AUTOMATICALLY by the composite
              `flakeModules.go-standard` — only set this when importing
              modules/go-standard.nix directly:
              `go-standard.container.nix2container = inputs.nix2container.packages;`
            '';
          };
        };
      };
      default = { };
      description = "OCI container image configuration (nix2container backend).";
    };
  };

  config = {
    inherit (cfg) systems;

    # proxyVendor is only meaningful for vendorHash builds — prepared-source
    # builds force it false when rendering buildGoModule. The option's default
    # of true therefore made EVERY deps consumer emit the "ignored when deps
    # are set" warning without anyone setting anything. mkDefault keeps an
    # explicit consumer setting authoritative, and the warning still guards a
    # genuine explicit true + deps misconfiguration.
    go-standard.proxyVendor = lib.mkDefault (cfg.deps == { });

    perSystem =
      {
        config,
        pkgs,
        lib,
        ...
      }:
      let
        inherit (cfg) version;

        pure = import ../pure-functions.nix { inherit lib; };

        # Single templ CLI resolution: the option override (pinned
        # overrideAttrs derivation, package or pkgs:function form) or
        # nixpkgs' templ — consumed by the package build, devShells, and
        # treefmt alike so all three agree. The function form is checked
        # functor-aware: types.functionTo MERGES into a { __functor = ... }
        # attrset (not a lambda), so builtins.isFunction alone would miss
        # it and leak the wrapper into mkShell inputs.
        templBin =
          if cfg.templCliPackage == null then
            pkgs.templ
          else if builtins.isFunction cfg.templCliPackage || cfg.templCliPackage ? __functor then
            cfg.templCliPackage pkgs
          else
            cfg.templCliPackage;

        # Single declaration site for toolchain resolution — attr pin, auto
        # newest branch, go.dev source tarball, override hook — lives in
        # pure-functions.goBaseFrom.
        goPkg = pure.goBaseFrom {
          inherit pkgs;
          inherit (cfg)
            goPkgAttr
            goPkgOverride
            goTarballVersion
            goTarballHash
            ;
        };

        usePreparedSource = cfg.deps != { };

        # Pure-Nix repos (this library self-hosts the module) have no go.mod;
        # Go-specific behavior keys off its presence.
        goModExists = builtins.pathExists (self.outPath + "/go.mod");

        # Eval-time go.mod floor check: the `go` directive in the consumer's
        # ROOT go.mod must not exceed the resolved toolchain. GOTOOLCHAIN=local
        # (set in all devShells and enforced in the sandbox) forbids toolchain
        # downloads, so a floor above the toolchain is a guaranteed build
        # failure — surface it at eval with an actionable message instead of
        # a cryptic sandbox error at build time.
        goModFloorCheck =
          let
            goModPath = self.outPath + "/go.mod";
          in
          if !builtins.pathExists goModPath then
            null
          else
            let
              goLines = builtins.filter (l: builtins.match "go [0-9].*" l != null) (
                map lib.strings.trim (lib.splitString "\n" (builtins.readFile goModPath))
              );
              floorStr = if goLines == [ ] then null else lib.removePrefix "go " (builtins.head goLines);
              # Numeric components only: custom overrides can carry suffixes
              # ("1.26.4-custom") that would crash fromJSON.
              toNums =
                v:
                map builtins.fromJSON (builtins.filter (c: builtins.match "[0-9]+" c != null) (lib.splitVersion v));
              # -1 | 0 | 1, numeric per component; longer list wins on equal
              # prefix ("1.27" < "1.27.1"), matching Go's own comparison.
              cmp =
                a: b:
                if a == [ ] then
                  (if b == [ ] then 0 else -1)
                else if b == [ ] then
                  1
                else if builtins.head a < builtins.head b then
                  -1
                else if builtins.head a > builtins.head b then
                  1
                else
                  cmp (builtins.tail a) (builtins.tail b);
            in
            if floorStr == null then
              null
            else if cmp (toNums floorStr) (toNums goPkg.version) == 1 then
              throw (
                pure.goModFloorMessage {
                  inherit floorStr;
                  toolchainVersion = goPkg.version;
                  inherit (cfg) goPkgAttr;
                }
              )
            else
              null;

        preparedSrc =
          if usePreparedSource then
            # Import mkPreparedSource relative to this module's own file:
            # module and helper ship in the same source tree (both in this
            # repo's self-hosting eval and in consumers' locked input copy).
            # A literal path is copied to the store at eval time, unlike
            # interpolating inputs.go-nix-helpers, which forced realization
            # of a git-fetched source path mid-eval and made
            # `nix flake check --no-build` fail with "path ... is not valid".
            (import ../mkPreparedSource.nix {
              inherit pkgs lib goPkg;
            })
              {
                name = cfg.pname;
                inherit version;
                inherit (cfg) src;
                inherit (cfg)
                  deps
                  subModules
                  postPatchExtra
                  requireDeps
                  validatePrivateDeps
                  privateDepPattern
                  publicDeps
                  excludeSubModuleDirs
                  ;
              }
          else
            null;

        finalSrc = if usePreparedSource then preparedSrc else cfg.src;

        buildGoModule = pkgs.buildGoModule.override { go = goPkg; };

        # Per-system resolution: an entry in vendorHashes for the system
        # being rendered wins; everything else falls back to vendorHash.
        # hasAttr, not `?`: `a ? b.c` parses b.c as a LITERAL attrpath —
        # the dynamic system string must go through hasAttr.
        effectiveVendorHash =
          if builtins.hasAttr pkgs.stdenv.hostPlatform.system cfg.vendorHashes then
            cfg.vendorHashes.${pkgs.stdenv.hostPlatform.system}
          else
            cfg.vendorHash;

        # Warn if the effective vendorHash looks like a placeholder that
        # the consumer forgot to replace with a real hash after setup.
        vendorHashWarning =
          if
            effectiveVendorHash != null && builtins.match "sha256-(AAA[A+/]*=*)" effectiveVendorHash != null
          then
            builtins.trace "warning: go-standard.vendorHash appears to be a placeholder (${effectiveVendorHash}). Set the real hash after the first build." null
          else
            null;

        # deps (mkPreparedSource) force proxyVendor = false: vendoring must
        # resolve through the injected _local_deps replaces, not the Go proxy.
        # Say so instead of silently flipping the consumer's explicit true.
        proxyVendorWarning =
          if usePreparedSource && cfg.proxyVendor then
            builtins.trace "warning: go-standard.proxyVendor = true is ignored when deps are set — prepared-source builds vendor via the injected _local_deps replaces, never the Go proxy." null
          else
            null;

        # A pinned goPkgAttr older than the newest packaged branch is
        # usually a stale pin — the auto default would resolve newer.
        # Informational only: deliberate old pins (reproducibility) may
        # ignore it.
        stalePinWarning =
          let
            newest = pure.staleGoAttrName {
              inherit pkgs;
              inherit (cfg) goPkgAttr;
            };
          in
          if newest != null then
            builtins.trace "warning: go-standard.goPkgAttr = \"${cfg.goPkgAttr}\" is not the newest Go in your nixpkgs (\"${newest}\") — bump the pin or drop it to use the auto default." null
          else
            null;

        finalLdflags =
          if cfg.ldflags != null then
            cfg.ldflags
          else
            [
              "-s"
              "-w"
              "-X main.version=${version}"
            ];

        # When using mkPreparedSource, the local copies may introduce
        # transitive deps not in go.mod. The FOD (go-modules derivation)
        # has network access, so we run `go mod tidy` there to resolve
        # them, then propagate the tidied go.mod/go.sum to the main build.
        autoDepFodAttrs = lib.optionalAttrs usePreparedSource {
          modBuildPhase = ''
            runHook preBuild
            export GOCACHE=$TMPDIR/go-cache
            export GOPATH="$TMPDIR/go"
            cd "$modRoot"
            go mod tidy
            go mod vendor
            mkdir -p vendor
            runHook postBuild
          '';
          modInstallPhase = ''
            cp -r --reflink=auto vendor $out
            cp go.mod $out/go.mod
            cp go.sum $out/go.sum
          '';
        };

        # Sync tidied go.mod/go.sum from FOD output to main build directory.
        autoDepSyncPreBuild = lib.optionalString usePreparedSource ''
          if [ -n "''${goModules:-}" ] && [ -f "$goModules/go.mod" ]; then
            cp "$goModules/go.mod" go.mod
            cp "$goModules/go.sum" go.sum
          fi
        '';

        # Merge user's extraBuildAttrs, with special handling for attrs
        # that should be concatenated rather than overridden:
        # - preBuild/postInstall: concatenated with module-generated values
        # - nativeBuildInputs: concatenated (module adds templ, installShellFiles)
        # - buildInputs/checkInputs/configureFlags: concatenated for future-proofing
        # Keys that receive concatenation (not override) in extraBuildAttrs.
        concatKeys = [
          "preBuild"
          "postInstall"
          "nativeBuildInputs"
          "buildInputs"
          "checkInputs"
          "configureFlags"
        ];

        # extraBuildAttrs may be a static attrset or a function `pkgs: attrs`
        # (both at top level and per package). Normalize to the attrs form
        # at render time — the function form exists so consumers can carry
        # perSystem-built derivations a static attrset cannot express.
        evalExtraBuildAttrs = v: if lib.isFunction v then v pkgs else v;

        # Reusable package builder for monorepo support.
        # Builds one Go binary with the given name, subPackages, description,
        # and optional per-package extraBuildAttrs (G2).
        # Per-package attrs merge with top-level cfg.extraBuildAttrs:
        # the six concatKeys append per-package values after top-level values;
        # all other keys use per-package override of top-level.
        # joinSnippet merges two shell snippets with a newline separator so a
        # top-level snippet not ending in \n cannot merge with the first line
        # of the per-package snippet into one broken command.
        joinSnippet =
          a: b:
          if a == "" then
            b
          else if b == "" then
            a
          else
            a + "\n" + b;

        # The completion command word: urfave/cli style `--completion <shell>`
        # (flag, default) or cobra style `completion <shell>` (subcommand).
        completionWord = if cfg.completionStyle == "subcommand" then "completion" else "--completion";

        # Go env vars from typed options; empty when both are unset (null).
        # CGO_ENABLED uses Go's canonical 0/1 — NOT toString (Nix's
        # toString false is "", which Go treats as unset, silently
        # re-enabling cgo).
        optionEnv =
          (lib.optionalAttrs (cfg.goExperiment != null) { GOEXPERIMENT = cfg.goExperiment; })
          // (lib.optionalAttrs (cfg.cgoEnabled != null) {
            CGO_ENABLED = if cfg.cgoEnabled then "1" else "0";
          });

        mkGoPackage =
          pkgName: subPkgs: pkgDesc: pkgExtraBuildAttrs:
          let
            topLevel = evalExtraBuildAttrs cfg.extraBuildAttrs;
            perPkg = evalExtraBuildAttrs pkgExtraBuildAttrs;
            combinedConcat = {
              nativeBuildInputs = (topLevel.nativeBuildInputs or [ ]) ++ (perPkg.nativeBuildInputs or [ ]);
              buildInputs = (topLevel.buildInputs or [ ]) ++ (perPkg.buildInputs or [ ]);
              checkInputs = (topLevel.checkInputs or [ ]) ++ (perPkg.checkInputs or [ ]);
              configureFlags = (topLevel.configureFlags or [ ]) ++ (perPkg.configureFlags or [ ]);
              preBuild = joinSnippet (topLevel.preBuild or "") (perPkg.preBuild or "");
              postInstall = joinSnippet (topLevel.postInstall or "") (perPkg.postInstall or "");
            };
            combinedOther =
              (builtins.removeAttrs topLevel concatKeys) // (builtins.removeAttrs perPkg concatKeys);
            completionPostInstall = lib.optionalString cfg.enableCompletions ''
              # Check if the binary supports ${completionWord} before installing.
              # Falls back to a clear warning instead of silently installing
              # empty completion files.
              # timeout prevents a hanging binary from blocking the build.
              if ! timeout 10 $out/bin/${pkgName} ${completionWord} bash >/dev/null 2>&1; then
                echo "" >&2
                echo "=======================================================" >&2
                echo "go-standard: enableCompletions is enabled but ${pkgName}" >&2
                echo "does not support ${cfg.completionStyle}-style completions." >&2
                echo "Shell completions were NOT installed." >&2
                echo "Either set enableCompletions = false, pick the right" >&2
                echo "completionStyle, or ensure the binary uses a framework" >&2
                echo "that supports them (cobra, urfave/cli)." >&2
                echo "=======================================================" >&2
              else
                # Each shell's script is generated, parsed by the shell that
                # would load it and installed by completions.sh. The build
                # fails when the binary answers two shells with the same text
                # (it ignores the shell argument) or a shell rejects its script.
                source ${./completions.sh}
                go_standard_install_completions "$out/bin/${pkgName}" "${completionWord}" "${pkgName}"
              fi
            '';
            # A binary package that installed NO Go binaries is always a
            # config bug — subPackages pointed at a non-main package (go
            # install silently succeeds installing nothing) — never a valid
            # build. Fail before the completion block trips over the missing
            # binary, naming the fix.
            emptyBinGuard = ''
              if [ ! -d "$out/bin" ] || [ -z "$(ls -A "$out/bin" 2>/dev/null)" ]; then
                echo "go-standard: ${pkgName} installed NO binaries." >&2
                echo "  subPackages is: ${toString subPkgs}" >&2
                echo "  A subPackages entry that matches a non-main package builds and installs nothing." >&2
                echo "  Find main packages: grep -rl '^func main' --include='*.go' . | xargs -n1 dirname | sort -u" >&2
                exit 1
              fi
            '';
            mergedPostInstall = emptyBinGuard + completionPostInstall + combinedConcat.postInstall;
          in
          buildGoModule (
            {
              pname = pkgName;
              inherit version;
              src = finalSrc;
              vendorHash = effectiveVendorHash;
              proxyVendor = if usePreparedSource then false else cfg.proxyVendor;
              subPackages = subPkgs;
              doCheck = cfg.enableCheck;
              inherit (cfg) buildFlags;
              ldflags = finalLdflags;
              preBuild = autoDepSyncPreBuild + combinedConcat.preBuild;
              postInstall = mergedPostInstall;
              nativeBuildInputs =
                lib.optionals cfg.enableTempl [ templBin ]
                # zsh and fish parse the scripts written for them (completions.sh).
                ++ lib.optionals cfg.enableCompletions [
                  pkgs.installShellFiles
                  pkgs.zsh
                  pkgs.fish
                ]
                ++ combinedConcat.nativeBuildInputs;
              inherit (combinedConcat) buildInputs;
              inherit (combinedConcat) checkInputs;
              inherit (combinedConcat) configureFlags;
              # Expose the resolved toolchain for debugging
              # (`nix eval .#default.go.version`); consumer passthru keys
              # other than `go` are preserved.
              passthru = (combinedOther.passthru or { }) // {
                go = goPkg;
              };
              meta = {
                description = pkgDesc;
                license = lib.licenses.mit;
                mainProgram = pkgName;
                maintainers = [
                  {
                    name = "Lars Artmann";
                    github = "LarsArtmann";
                  }
                ];
              }
              // cfg.extraMeta;
            }
            // autoDepFodAttrs
            // combinedOther
            // (lib.optionalAttrs (optionEnv != { }) {
              # Typed options win inside env, but a consumer's own
              # extraBuildAttrs.env keys are preserved.
              env = (combinedOther.env or { }) // optionEnv;
            })
          );

        # Lock guards (opt-in): forced whenever packages are evaluated —
        # checks.build / checks.vendor-hash / flake check all flow through
        # here, so a drifted lock fails loudly before anything builds.
        lockGuardsValue =
          if !cfg.enableLockGuards then
            true
          else
            pure.evalLockGuards {
              lockJson = builtins.fromJSON (builtins.readFile (self.outPath + "/flake.lock"));
              inherit (cfg.lockGuards) expectedNixpkgsRev expectedFollows;
            };

        # Force-evaluate every guard around ANY value that consumes them.
        # Applied to both `package` and `checks.format`: consumers with
        # enableDefaultPackage = false have no package build, and without
        # this anchor on an always-emitted output the guards would
        # silently stop running.
        withGuards =
          v:
          builtins.seq lockGuardsValue (
            builtins.seq goModFloorCheck (
              builtins.seq proxyVendorWarning (builtins.seq vendorHashWarning (builtins.seq stalePinWarning v))
            )
          );

        package = withGuards (mkGoPackage cfg.pname cfg.subPackages cfg.description { });

        # Build extra packages when monorepo config is set
        extraPackages = lib.mapAttrs (
          name: pcfg: mkGoPackage name pcfg.subPackages pcfg.description (pcfg.extraBuildAttrs or { })
        ) cfg.packages;

        templPkg = lib.optionals cfg.enableTempl [ templBin ];
        goplsPkg = lib.optionals cfg.enableGopls [ pkgs.gopls ];
        vulncheckPkg = lib.optionals cfg.enableGovulncheck [ pkgs.govulncheck ];
        golangciLintPkg = lib.optionals cfg.enableGolangciLint [ pkgs.golangci-lint ];

        mkApp =
          name: runtimeInputs: text:
          let
            # meta.description must not embed store paths (they drag string
            # context into registry/nix UI surfaces) or raw newlines. Preview
            # only clean, short, path-free scripts.
            flat = lib.concatStringsSep " " (lib.filter (l: l != "") (lib.splitString "\n" text));
            preview =
              if lib.hasInfix "/nix/store/" flat then
                ""
              else if lib.stringLength flat > 100 then
                lib.substring 0 97 flat + "..."
              else
                flat;
          in
          {
            type = "app";
            program = lib.getExe (pkgs.writeShellApplication { inherit name runtimeInputs text; });
            meta.description = if preview == "" then "nix run .#${name}" else "nix run .#${name}: ${preview}";
          };

        autoGoPrivateEnv =
          if cfg.deps != { } && cfg.autoGoPrivate then { GOPRIVATE = cfg.privateGlobPattern; } else { };

        finalShellExtraEnv = autoGoPrivateEnv // optionEnv // cfg.shellExtraEnv;

        # The vendorHash dance, generated with the currently-configured hash
        # baked in: the substitution targets the OLD value, so sibling FODs
        # with different hashes are never collateral damage (the bank-sync
        # incident class). Targets three forms: a flat vendorHash line, an
        # externalized `vendorHash = import ./vendorHash.nix` bare hash, and a
        # per-system `vendorHashes.<system>` map entry for the current system.
        updateVendorHashScript =
          let
            attr = ".#" + cfg.pname;
            currentSystem = pkgs.stdenv.hostPlatform.system;
            oldHash =
              if builtins.hasAttr currentSystem cfg.vendorHashes then
                cfg.vendorHashes.${currentSystem}
              else
                cfg.vendorHash;
          in
          ''
            set -euo pipefail
            cd "$(git rev-parse --show-toplevel)"
            OLD='${oldHash}'
            ATTR='${attr}'
            LOG="$(mktemp)"
            trap 'rm -f "$LOG"' EXIT

            if nix build "$ATTR" --no-link >"$LOG" 2>&1; then
              echo "update-vendor-hash: $ATTR already builds green — nothing to do."
              exit 0
            fi

            GOT="$(grep -oE 'got: +sha256-[A-Za-z0-9+/=]+' "$LOG" | head -n1 | cut -d' ' -f2)"
            if [ -z "$GOT" ]; then
              echo "update-vendor-hash: build failed for a reason OTHER than a vendorHash mismatch — refusing to touch flake.nix. Tail:"
              tail -n 30 "$LOG"
              exit 1
            fi
            if [ "$GOT" = "$OLD" ]; then
              echo "update-vendor-hash: reported got: equals the configured hash — the failing FOD is not this vendorHash line. Tail:"
              tail -n 30 "$LOG"
              exit 1
            fi

            TARGET="flat"
            TARGET_FILE="flake.nix"
            SYSTEM=""
            IMPORT_PATH="$(grep -oE 'vendorHash[[:space:]]*=[[:space:]]*import[[:space:]]+\./[^;]+' flake.nix | head -n1 | sed -E 's/.*import[[:space:]]+//' || true)"
            if [ -n "$IMPORT_PATH" ]; then
              TARGET="file"
              TARGET_FILE="$(printf '%s' "$IMPORT_PATH" | sed 's|^\./||')"
              COUNT="$(grep -cF "$OLD" "$TARGET_FILE" || true)"
            else
              SYSTEM="$(nix eval --raw --impure --expr builtins.currentSystem 2>/dev/null || true)"
              PER=0
              if [ -n "$SYSTEM" ]; then
                PER="$(grep -cE "^[[:space:]]*$SYSTEM[[:space:]]*=[[:space:]]*\"$OLD\";" flake.nix || true)"
              fi
              if [ "$PER" = "1" ]; then
                TARGET="system"
                COUNT=1
              else
                COUNT="$(grep -cF "vendorHash = \"$OLD\";" flake.nix || true)"
              fi
            fi
            if [ "$COUNT" != "1" ]; then
              echo "update-vendor-hash: expected exactly one target for $OLD (flat vendorHash line, external import file, or vendorHashes.$SYSTEM entry), found $COUNT — refusing to guess. Resolve manually."
              exit 1
            fi

            case "$TARGET" in
              file) sed -i "s|$OLD|$GOT|g" "$TARGET_FILE" ;;
              system)
                sed -i -E "s|^([[:space:]]*$SYSTEM[[:space:]]*=[[:space:]]*)\"$OLD\";|\\1\"$GOT\";|" flake.nix
                ;;
              *) sed -i "s|vendorHash = \"$OLD\";|vendorHash = \"$GOT\";|" flake.nix ;;
            esac
            echo "update-vendor-hash: wrote $GOT — re-building to verify…"
            nix build "$ATTR" --no-link >"$LOG" 2>&1 || {
              echo "update-vendor-hash: verification build still failing:"
              tail -n 30 "$LOG"
              exit 1
            }
            echo "update-vendor-hash: green ($GOT)."
          '';

        # ---- OCI container image (nix2container backend) ---------------------
        # Assembly helpers live in ../container.nix (also used by the
        # self-hosted containerSmoke check, which exercises the real
        # nix2container binary end-to-end).
        container = import ../container.nix { inherit pkgs lib; };

        # Linux-only: images target linux runtimes; darwin systems simply
        # get no container outputs (fleet precedent — PapDashboard).
        containerEnabled = cfg.container.enable && pkgs.stdenv.hostPlatform.isLinux;

        # Submodule options cannot see outer config — resolve defaults here.
        containerPackageName =
          if cfg.container.packageName != null then cfg.container.packageName else cfg.pname;

        containerAvailablePackages =
          lib.optional cfg.enableDefaultPackage cfg.pname ++ lib.attrNames cfg.packages;

        containerN2c =
          (cfg.container.nix2container.${pkgs.stdenv.hostPlatform.system} or { }).nix2container or null;

        containerPkgDesc =
          if containerPackageName == cfg.pname then
            cfg.description
          else
            cfg.packages.${containerPackageName}.description or cfg.description;

        containerDefaultEnv = {
          SSL_CERT_FILE = "/etc/ssl/certs/ca-bundle.crt";
        }
        // cfg.container.env;

        containerLabels = {
          "org.opencontainers.image.title" = containerPackageName;
          "org.opencontainers.image.description" = containerPkgDesc;
          "org.opencontainers.image.version" = version;
          "org.opencontainers.image.source" = "https://github.com/LarsArtmann/${cfg.pname}";
        }
        // cfg.container.labels;

        # Binary name inside the image: the package's meta.mainProgram when
        # declared (e.g. cmd/server builds bin/server while the package is
        # named after the repo — PapDashboard), packageName otherwise.
        containerBinaryName =
          config.packages.${containerPackageName}.meta.mainProgram or containerPackageName;

        containerConfig = container.mkImageConfig {
          entrypoint =
            if cfg.container.entrypoint != null then
              cfg.container.entrypoint
            else
              [ "/bin/${containerBinaryName}" ];
          cmd = cfg.container.cmd;
          env = container.envList containerDefaultEnv;
          user = cfg.container.user;
          exposedPorts = cfg.container.exposedPorts;
          volumes = cfg.container.volumes;
          labels = containerLabels;
        };

        containerImageName =
          if cfg.container.imageName != null then
            cfg.container.imageName
          else
            "${cfg.container.registry}/${containerPackageName}";

        # Eager validation, forced whenever any container output is touched.
        # The derivation arguments assembled below stay lazy (deliberately —
        # `nix flake check --no-build` must not build anything), so a missing
        # backend or bogus packageName would otherwise surface as a cryptic
        # mid-build error instead of a clear eval-time one.
        containerValidate =
          if !containerEnabled then
            true
          else if containerN2c == null then
            throw ''
              go-standard.container is enabled but the nix2container backend is not wired.
              The composite module sets it automatically — import the module via:
                imports = [ inputs.go-nix-helpers.flakeModules.go-standard ];
              If you import modules/go-standard.nix directly, set:
                go-standard.container.nix2container = inputs.nix2container.packages;
            ''
          else if !(lib.elem containerPackageName containerAvailablePackages) then
            throw ''
              go-standard.container.packageName "${containerPackageName}" is not a generated package.
              Available: ${toString containerAvailablePackages}
            ''
          else
            true;

        # Only forced when containerEnabled (attrset laziness) — a missing
        # backend or package name must NOT fire for consumers that never
        # enable the container (containerValidate owns those errors).
        image =
          let
            vols =
              if cfg.container.volumes == [ ] then
                {
                  dirs = null;
                  perms = [ ];
                }
              else
                container.mkVolumeDirs {
                  name = cfg.pname;
                  inherit (cfg.container) volumes user;
                };
            # extraPackages may be a static list or `pkgs: list` (same dual
            # form as extraBuildAttrs) — normalize with the perSystem pkgs
            # before handing it to the image builder.
            containerExtraPackages =
              if lib.isFunction cfg.container.extraPackages then
                cfg.container.extraPackages pkgs
              else
                cfg.container.extraPackages;
          in
          container.mkContainerImage {
            n2c = containerN2c;
            imageName = containerImageName;
            tag = cfg.container.tag;
            config = containerConfig;
            mainPackage = config.packages.${containerPackageName};
            extraPackages = containerExtraPackages;
            inherit (cfg.container)
              pathsToLink
              maxLayers
              created
              initializeNixDatabase
              fromImage
              fromImageEnv
              ;
            volumeDirs = vols.dirs;
            volumePerms = vols.perms;
            meta = {
              description = "OCI container image for ${cfg.pname} — ${cfg.description} (nix2container; nix run .#${containerPackageName}-image-load to load locally)";
              platforms = [ pkgs.stdenv.hostPlatform.system ];
            };
          };

        # The output-facing image: validates eagerly, then hands over the
        # (lazy) image derivation.
        containerImage = builtins.seq containerValidate image;

        containerStructureCheck = container.mkContainerStructureCheck {
          name = cfg.pname;
          image = containerImage;
          config = containerConfig;
          arch = pkgs.go.GOARCH;
          inherit (cfg.container) created;
        };
      in
      {
        packages =
          (lib.optionalAttrs cfg.enableDefaultPackage {
            default = package;
            ${cfg.pname} = package;
          })
          // extraPackages
          // lib.optionalAttrs containerEnabled { "${containerPackageName}-image" = containerImage; };

        apps =
          # Go runners only make sense where a Go module exists; a pure-Nix
          # consumer (library self-hosting) gets no misleading test app.
          (lib.optionalAttrs goModExists {
            # mkDefault: a consumer's own apps.<name> (e.g. a test app that
            # runs templ generate first, or tests a second Go module) wins
            # over these generic runners without mkForce gymnastics.
            test = lib.mkDefault (
              mkApp "run-test" [ goPkg ] "go test -race -v -coverprofile=coverage.out ./..."
            );
          })
          // lib.optionalAttrs cfg.enableDefaultPackage {
            # Rides the main package build (runs its binary) — library
            # workspaces without one declare their own runner.
            default = lib.mkDefault {
              type = "app";
              program = lib.getExe config.packages.default;
              meta.description = "Run the ${cfg.pname} binary";
            };
          }
          // lib.optionalAttrs (cfg.enableGolangciLint && goModExists) {
            lint = lib.mkDefault (
              mkApp "run-lint" [
                goPkg
                pkgs.golangci-lint
              ] "golangci-lint run ./..."
            );
          }
          //
            lib.optionalAttrs (cfg.enableGofumpt || cfg.enableGoimports || cfg.enableNixfmt || cfg.enableTempl)
              {
                fmt = lib.mkDefault {
                  type = "app";
                  program = lib.getExe (
                    pkgs.writeShellApplication {
                      name = "run-fmt";
                      runtimeInputs = [ config.treefmt.build.wrapper ];
                      text = "treefmt";
                    }
                  );
                  meta.description = "Format the repository tree with treefmt";
                };
              }
          //
            lib.optionalAttrs
              (
                cfg.enableUpdateVendorHashApp && goModExists && (cfg.vendorHash != null || cfg.vendorHashes != { })
              )
              {
                update-vendor-hash = lib.mkDefault {
                  type = "app";
                  program = lib.getExe (
                    pkgs.writeShellApplication {
                      name = "update-vendor-hash";
                      runtimeInputs = [
                        pkgs.nix
                        pkgs.gnused
                        pkgs.git
                      ];
                      text = updateVendorHashScript;
                    }
                  );
                  meta.description = "One-command vendorHash dance: build, parse got:, substitute into flake.nix, re-verify";
                };
              }
          // lib.mapAttrs' (
            name: pkg:
            lib.nameValuePair name {
              type = "app";
              program = lib.getExe pkg;
              meta.description = "Run the ${name} helper app";
            }
          ) extraPackages
          // lib.optionalAttrs containerEnabled {
            "${containerPackageName}-image-load" = lib.mkDefault {
              type = "app";
              program = lib.getExe containerImage.copyToDockerDaemon;
              meta.description = "Load ${containerImageName} into the local Docker daemon (skopeo — no docker build)";
            };
            "${containerPackageName}-image-push" = lib.mkDefault {
              type = "app";
              program = lib.getExe containerImage.copyToRegistry;
              meta.description = "Push ${containerImageName} to its registry (skopeo — authenticate with docker login first)";
            };
          };

        devShells = lib.optionalAttrs cfg.enableDevShells {
          default = pkgs.mkShell (
            {
              packages = [
                goPkg
              ]
              ++ golangciLintPkg
              ++ templPkg
              ++ goplsPkg
              ++ vulncheckPkg
              ++ (cfg.devShellExtraPackages pkgs);
              GOWORK = "off";
              GOTOOLCHAIN = "local";
              # Parity with packages.default.passthru.go: the resolved
              # toolchain is eval-visible on devShells too
              # (`nix eval .#devShells.<system>.default.go.version`).
              passthru.go = goPkg;
            }
            // finalShellExtraEnv
            // (lib.optionalAttrs (cfg.devShellHook != "") { shellHook = cfg.devShellHook; })
          );

          ci = pkgs.mkShellNoCC (
            {
              packages = [ goPkg ] ++ golangciLintPkg ++ templPkg;
              GOWORK = "off";
              GOTOOLCHAIN = "local";
              passthru.go = goPkg;
            }
            // finalShellExtraEnv
            // (lib.optionalAttrs (cfg.devShellHook != "") { shellHook = cfg.devShellHook; })
          );
        };

        checks =
          let
            # goimports shells out to `go` for module metadata when it formats
            # files inside a module. The check sandbox has no network, so the
            # `go` on PATH must match the repo's floor exactly (goPkg) and must
            # never try a toolchain auto-download (GOTOOLCHAIN=local) — a floor
            # above the ambient toolchain otherwise fails the check with
            # "go: downloading goX.Y.Z" DNS errors. Applies to BOTH
            # go-standard's checks.format and treefmt-nix's own checks.treefmt
            # (one underlying check, registered twice).
            hermeticTreefmtCheck = (config.treefmt.build.check self).overrideAttrs (old: {
              nativeBuildInputs = [ goPkg ] ++ (old.nativeBuildInputs or [ ]);
              GOTOOLCHAIN = "local";
            });
          in
          {
            # withGuards keeps the lock guards / floor check / warnings
            # forced even when the package build is disabled (library
            # workspaces) — this check is emitted for every consumer.
            format = withGuards hermeticTreefmtCheck;
            treefmt = lib.mkForce hermeticTreefmtCheck;
          }
          // lib.optionalAttrs cfg.enableDefaultPackage {
            build = config.packages.default;
          }
          // lib.optionalAttrs (cfg.lintAsCheck && cfg.enableGolangciLint && cfg.enableDefaultPackage) {
            lint =
              let
                pkg = config.packages.default.overrideAttrs (_old: {
                  pname = "${cfg.pname}-lint";
                  nativeBuildInputs = [
                    goPkg
                    pkgs.golangci-lint
                  ];
                  buildPhase = ''
                    runHook preBuild
                    export HOME=$TMPDIR
                    golangci-lint run ./...
                    runHook postBuild
                  '';
                  doCheck = false;
                  installPhase = "touch $out";
                });
              in
              pkg;
          }
          // lib.optionalAttrs (cfg.enableTestCheck && cfg.enableDefaultPackage) {
            test = config.packages.default.overrideAttrs (_old: {
              doCheck = true;
            });
          }
          //
            lib.optionalAttrs
              (cfg.enableVendorHashCheck && effectiveVendorHash != null && cfg.enableDefaultPackage)
              {
                # The interpolated goModules derivation rides the string
                # context into this script, forcing the FOD to build when the
                # check is built — a drifted vendorHash fails here FIRST, with
                # a plain hash-mismatch error instead of mid-compile surprises.
                vendor-hash = pkgs.runCommand "${cfg.pname}-vendor-hash" { } ''
                  echo "vendor hash verified: ${config.packages.${cfg.pname}.goModules}"
                  touch $out
                '';
              }
          // (
            let
              # Every .templ file in the flake source must ship its generated
              # *_templ.go sibling. Nix builds vendor the source WITHOUT running
              # `templ generate`, so an untracked generated file breaks the build
              # with `undefined: someFragment`. The flake source contains only
              # TRACKED files, so a missing sibling here means it is not
              # committed to git.
              walkTempl =
                dir:
                lib.concatLists (
                  lib.mapAttrsToList (
                    name: type:
                    let
                      path = dir + "/${name}";
                    in
                    if type == "directory" then
                      # `test-assets` hosts this library's OWN templ-check fixtures
                      # (modules/../test-module.nix walks them via a mock self);
                      # the missing-generated fixture deliberately lacks a
                      # sibling, which must not fail the host repo's own check.
                      (if name == ".git" || name == "test-assets" then [ ] else walkTempl path)
                    else if lib.hasSuffix ".templ" name then
                      [
                        {
                          templ = path;
                          # Path arithmetic ONLY: `dir + "/${...}"` keeps the value
                          # a Nix PATH. Coercing the path to a string first
                          # (`removeSuffix path + "_templ.go"`) builds a
                          # context-carrying STRING, and `builtins.pathExists` on
                          # that realises the context — fatal under
                          # `nix flake check --no-build` on current Nix.
                          generated = dir + "/${lib.removeSuffix ".templ" name}_templ.go";
                        }
                      ]
                    else
                      [ ]
                  ) (builtins.readDir dir)
                );
              templFiles = walkTempl self.outPath;
              missing = builtins.filter (f: !builtins.pathExists f.generated) templFiles;
            in
            lib.optionalAttrs (cfg.templGenerationPolicy == "committed" && missing != [ ]) {
              templ-committed = builtins.throw ''
                go-standard: ${toString (builtins.length missing)} .templ file(s) without a committed *_templ.go sibling:
                ${lib.concatStringsSep "\n" (map (f: "  ${toString f.templ}") missing)}

                Nix builds vendor the source without running `templ generate` —
                the build fails with `undefined: someFragment`. Run `templ generate`
                and commit the generated *_templ.go files:
                  git add -- '*_templ.go'

                If this repo regenerates *_templ.go at build time (gitignored,
                templ generate in preBuild), set
                go-standard.templGenerationPolicy = "preBuild" instead.
              '';
            }
          )
          // lib.optionalAttrs containerEnabled {
            container-structure = containerStructureCheck;
          }
          // (
            if !cfg.enableTemplFreshnessCheck then
              { }
            else if cfg.templGenerationPolicy != "committed" then
              builtins.throw ''
                go-standard: enableTemplFreshnessCheck requires templGenerationPolicy = "committed".
                preBuild repos gitignore *_templ.go — there are no committed files to diff.
              ''
            else
              {
                # Regenerate-and-diff gate: templ-committed proves a *_templ.go
                # sibling EXISTS; this proves its CONTENT matches what
                # templBin (the templCliPackage override, or nixpkgs' templ)
                # produces today. Runs on the FULL source
                # copy (templ resolves types across sibling .go files), not a
                # filtered one. On drift, prints the unified diff and fails —
                # the fix ritual is exactly `templ generate` + commit.
                templ-freshness =
                  pkgs.runCommand "${cfg.pname}-templ-freshness"
                    {
                      nativeBuildInputs = [
                        templBin
                        pkgs.findutils
                        pkgs.diffutils
                      ];
                    }
                    ''
                      export HOME=$TMPDIR
                      cp -r ${cfg.src} src
                      chmod -R u+w src
                      cd src

                      # Snapshot the committed generated files so the diff is
                      # committed-vs-regenerated, not regenerated-vs-regenerated.
                      mkdir -p $TMPDIR/committed
                      find . -name '*_templ.go' -type f | while IFS= read -r f; do
                        mkdir -p "$TMPDIR/committed/$(dirname "$f")"
                        cp "$f" "$TMPDIR/committed/$f"
                      done

                      templ generate

                      : > $TMPDIR/stale.list
                      find . -name '*_templ.go' -type f | while IFS= read -r f; do
                        if ! cmp -s "$f" "$TMPDIR/committed/$f"; then
                          echo "$f" >> $TMPDIR/stale.list
                        fi
                      done

                      if [ -s $TMPDIR/stale.list ]; then
                        echo "go-standard templ-freshness: committed *_templ.go differs from templ generate output — regenerate and commit:" >&2
                        while IFS= read -r f; do
                          echo "  $f" >&2
                          diff -u "$TMPDIR/committed/$f" "$f" >&2 || true
                        done < $TMPDIR/stale.list
                        exit 1
                      fi

                      echo "templ-freshness: committed *_templ.go files match templ generate output"
                      touch $out
                    '';
              }
          );

        treefmt = {
          # Anchor discovery at go.mod in Go repos; pure-Nix consumers
          # (self-hosting library) fall back to the flake — treefmt only
          # needs a root-anchoring file.
          projectRootFile = if goModExists then "go.mod" else "flake.nix";
          programs = {
            # mkDefault: a consumer's own treefmt block (e.g. a pinned
            # templ CLI overriding the stock one) merges without conflicts.
            gofumpt.enable = lib.mkDefault cfg.enableGofumpt;
            goimports.enable = lib.mkDefault cfg.enableGoimports;
            nixfmt.enable = lib.mkDefault cfg.enableNixfmt;
            templ.enable = lib.mkDefault cfg.enableTempl;
            templ.package = lib.mkDefault templBin;
            shfmt.enable = lib.mkDefault cfg.enableShfmt;
            # Pin the pre-2026-11-18 treefmt-nix shfmt canon: upstream rev
            # 0ba5d672 flipped defaults from 2-space indent + simplify to
            # tabs + no simplify, which would re-indent every consumer's
            # scripts on a relock. Explicit settings make formatting
            # lock-independent; consumers can still override.
            shfmt.indent_size = lib.mkDefault 2;
            shfmt.simplify = lib.mkDefault true;
          };
        };
      };

    flake.overlays.default = lib.mkIf cfg.enableOverlay (
      final: _prev:
      (lib.optionalAttrs cfg.enableDefaultPackage {
        ${cfg.pname} = self.packages.${final.stdenv.system}.default;
      })
      // (builtins.mapAttrs (name: _pkg: self.packages.${final.stdenv.system}.${name}) cfg.packages)
    );
  };
}
