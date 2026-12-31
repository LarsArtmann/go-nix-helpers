# test-module.nix — Tests for the go-standard flake-parts module
#
# Verifies that:
# - All options exist with correct types and defaults
# - Config.systems uses cfg.systems
# - perSystem generates expected outputs (packages, apps, devShells, checks, treefmt)
# - Overlay is conditionally generated
#
# Wired into flake.nix checks.
{
  pkgs,
  lib,
  inputs,
}:
let
  # Minimal mock source: a Go project with just go.mod and main.go
  mockSrc = pkgs.runCommandLocal "mock-go-src" { } ''
    mkdir -p $out
    cat > $out/go.mod <<'EOF'
    module github.com/larsartmann/mock-go-project
    go 1.26
    EOF
    cat > $out/main.go <<'EOF'
    package main
    func main() {}
    EOF
  '';

  # `self.outPath` must be a REAL path (not a derivation): go-standard's
  # templ-committed check does `builtins.readDir self.outPath` at eval time,
  # and readDir on a derivation realises its context — which fails under
  # `nix flake check --no-build` (and on newer nixpkgs/flake-parts even in
  # plain eval). mockSrc stays a derivation for deps-shaped option tests;
  # the outPath slot gets this committed static directory instead.
  mockSelf = {
    outPath = ./test-assets/mock-project;
  };

  # The module imports mkPreparedSource from inputs.go-nix-helpers; in the
  # self-hosting test that is THIS repo's source root.
  gnhInputs = inputs // {
    go-nix-helpers.outPath = ./.;
  };

  # Minimal flake-parts infrastructure stubs for module evaluation.
  flakePartsStub = {
    options = {
      systems = lib.mkOption {
        type = lib.types.anything;
        default = [ ];
      };
      perSystem = lib.mkOption {
        type = lib.types.anything;
        default = { };
      };
      flake = lib.mkOption {
        type = lib.types.attrs;
        default = { };
      };
    };
  };

  # PerSystem stub options (packages, apps, devShells, checks, treefmt)
  perSystemStubOptions = {
    options = {
      packages = lib.mkOption {
        type = lib.types.attrs;
        default = { };
      };
      apps = lib.mkOption {
        # Faithful to flake-parts: apps is attrsOf submodule there, so
        # per-key definitions (apps.test etc.) route through the module
        # system and lib.mkDefault priorities apply. A plain types.attrs
        # shallow-merges and silently ignores priorities.
        type = lib.types.attrsOf (lib.types.submodule { freeformType = lib.types.attrs; });
        default = { };
      };
      devShells = lib.mkOption {
        type = lib.types.attrs;
        default = { };
      };
      checks = lib.mkOption {
        type = lib.types.attrs;
        default = { };
      };
      treefmt = {
        projectRootFile = lib.mkOption {
          type = lib.types.str;
          default = "flake.nix";
        };
        programs = lib.mkOption {
          type = lib.types.attrsOf (lib.types.attrsOf lib.types.anything);
          default = { };
        };
        build = {
          wrapper = lib.mkOption {
            type = lib.types.package;
            default = pkgs.hello;
          };
          check = lib.mkOption {
            type = lib.types.anything;
            default = _: pkgs.emptyDirectory;
          };
        };
      };
    };
  };

  # Evaluate the go-standard module to extract options and the perSystem function
  moduleEval = lib.evalModules {
    modules = [
      flakePartsStub
      ./modules/go-standard.nix
      {
        go-standard = {
          pname = "test-project";
          vendorHash = null;
          description = "Test project";
        };
      }
    ];
    specialArgs = {
      inputs = gnhInputs;
      self = mockSelf;
    };
  };

  cfg = moduleEval.config.go-standard;

  # The perSystem function from go-standard, evaluated as a proper module
  perSystemFn = moduleEval.config.perSystem;

  perSystemEval = lib.evalModules {
    modules = [
      perSystemStubOptions
      (if builtins.isFunction perSystemFn then perSystemFn else _: perSystemFn)
    ];
    specialArgs = {
      inherit pkgs lib;
      config = perSystemEval.config or { };
    };
  };

  psCfg = perSystemEval.config;

  # Check helper: assert a condition and return a message
  assertCheck =
    name: condition: expected:
    if condition then
      "echo 'PASS: ${name}'"
    else
      "echo 'FAIL: ${name} — expected ${expected}' && exit 1";

  # All option checks
  optionChecks = [
    (assertCheck "pname option exists" (cfg ? pname) "pname attr")
    (assertCheck "vendorHash option exists" (cfg ? vendorHash) "vendorHash attr")
    (assertCheck "vendorHash default is null" (cfg.vendorHash == null) "null")
    (assertCheck "src option exists" (cfg ? src) "src attr")
    (assertCheck "description option exists" (cfg ? description) "description attr")
    (assertCheck "subPackages default is [] (auto-discovery)" (cfg.subPackages == [ ]) "[]")
    (assertCheck "goPkgAttr default is null (auto)" (cfg.goPkgAttr == null) "null")
    (assertCheck "goPkgOverride default is identity" (
      (cfg.goPkgOverride pkgs.go_1_26) == pkgs.go_1_26
    ) "identity function")
    (assertCheck "lintAsCheck default is false" (cfg.lintAsCheck == false) "false")
    (assertCheck "enableTestCheck default is false" (cfg.enableTestCheck == false) "false")
    (assertCheck "enableTempl default is false" (cfg.enableTempl == false) "false")
    (assertCheck "templGenerationPolicy default is \"committed\"" (
      cfg.templGenerationPolicy == "committed"
    ) "committed")
    (assertCheck "enableTemplFreshnessCheck default is false" (
      cfg.enableTemplFreshnessCheck == false
    ) "false")
    (assertCheck "devShellHook default is empty string" (cfg.devShellHook == "") "\"\"")
    (assertCheck "enableGovulncheck default is true" (cfg.enableGovulncheck == true) "true")
    (assertCheck "enableGopls default is true" (cfg.enableGopls == true) "true")
    (assertCheck "deps default is empty" (cfg.deps == { }) "{}")
    (assertCheck "requireDeps default is empty" (cfg.requireDeps == { }) "{}")
    (assertCheck "goExperiment default is null" (cfg.goExperiment == null) "null")
    (assertCheck "cgoEnabled default is null" (cfg.cgoEnabled == null) "null")
    (assertCheck "completionStyle default is flag" (cfg.completionStyle == "flag") "flag")
    (assertCheck "enableCheck default is true" (cfg.enableCheck == true) "true")
    (assertCheck "enableOverlay default is true" (cfg.enableOverlay == true) "true")
    (assertCheck "buildFlags default is empty" (cfg.buildFlags == [ ]) "[]")
    (assertCheck "version default is dev" (cfg.version == "dev") "dev")
    (assertCheck "enableGolangciLint default is true" (cfg.enableGolangciLint == true) "true")
    (assertCheck "enableGofumpt default is true" (cfg.enableGofumpt == true) "true")
    (assertCheck "enableGoimports default is true" (cfg.enableGoimports == true) "true")
    (assertCheck "enableCompletions default is false" (cfg.enableCompletions == false) "false")
    (assertCheck "packages default is empty" (cfg.packages == { }) "{}")
    (assertCheck "autoGoPrivate default is true" (cfg.autoGoPrivate == true) "true")
    (assertCheck "privateGlobPattern default is LarsArtmann glob" (
      cfg.privateGlobPattern == "github.com/larsartmann/*,github.com/LarsArtmann/*"
    ) "LarsArtmann glob")
    (assertCheck "validatePrivateDeps default is true" (cfg.validatePrivateDeps == true) "true")
    (assertCheck "privateDepPattern default is LarsArtmann regex" (
      cfg.privateDepPattern == "github\\.com/[Ll]ars[Aa]rtmann/"
    ) "LarsArtmann regex")
    (assertCheck "publicDeps default is empty" (cfg.publicDeps == [ ]) "[]")
    (assertCheck "proxyVendor default is true" (cfg.proxyVendor == true) "true")
    (assertCheck "systems default is 3-element list (x86_64-darwin dropped)" (
      builtins.length cfg.systems == 3
    ) "3 systems")
    (assertCheck "systems includes x86_64-linux" (builtins.elem "x86_64-linux" cfg.systems)
      "x86_64-linux in list"
    )
    (assertCheck "systems includes aarch64-darwin" (builtins.elem "aarch64-darwin" cfg.systems)
      "aarch64-darwin in list"
    )
    (assertCheck "systems excludes dropped x86_64-darwin" (
      !builtins.elem "x86_64-darwin" cfg.systems
    ) "no x86_64-darwin")
    # T33: the option does not just EXIST — it maps onto flake-parts'
    # systems knob (the output gate). Default and override both verified.
    (assertCheck "systems maps onto flake-parts config.systems (default)" (
      moduleEval.config.systems == cfg.systems
    ) "config.systems = go-standard.systems")
    (assertCheck "systems override propagates to flake-parts config.systems" (
      let
        overrideEval = lib.evalModules {
          modules = [
            flakePartsStub
            ./modules/go-standard.nix
            {
              go-standard = {
                pname = "test-project";
                vendorHash = null;
                systems = [
                  "x86_64-linux"
                  "aarch64-linux"
                ];
              };
            }
          ];
          specialArgs = {
            inputs = gnhInputs;
            self = mockSelf;
          };
        };
      in
      overrideEval.config.systems == [
        "x86_64-linux"
        "aarch64-linux"
      ]
    ) "override wins")
    (assertCheck "ldflags default is null" (cfg.ldflags == null) "null")
    (assertCheck "extraMeta default is empty" (cfg.extraMeta == { }) "{}")
    (assertCheck "extraBuildAttrs default is empty" (cfg.extraBuildAttrs == { }) "{}")
    (assertCheck "shellExtraEnv default is empty" (cfg.shellExtraEnv == { }) "{}")
    (assertCheck "enableNixfmt default is true" (cfg.enableNixfmt == true) "true")
    (assertCheck "enableShfmt default is false" (cfg.enableShfmt == false) "false")
    (assertCheck "devShellExtraPackages default returns empty list" (
      builtins.length (cfg.devShellExtraPackages pkgs) == 0
    ) "empty list when called")
    # --- Container (OCI image) option defaults --------------------------------
    (assertCheck "container.enable default is false" (cfg.container.enable == false) "false")
    (assertCheck "container.user default is distroless nonroot" (
      cfg.container.user == "65532:65532"
    ) "65532:65532")
    (assertCheck "container.registry default is LarsArtmann GHCR" (
      cfg.container.registry == "ghcr.io/larsartmann"
    ) "ghcr.io/larsartmann")
    (assertCheck "container.maxLayers default is 20" (cfg.container.maxLayers == 20) "20")
    (assertCheck "container.packageName default is null" (cfg.container.packageName == null) "null")
    (assertCheck "container.entrypoint default is null" (cfg.container.entrypoint == null) "null")
    (assertCheck "container.imageName default is null" (cfg.container.imageName == null) "null")
    (assertCheck "container.tag default is null (content hash)" (cfg.container.tag == null) "null")
    (assertCheck "container.created default is the zero epoch" (
      cfg.container.created == "0001-01-01T00:00:00Z"
    ) "0001-01-01T00:00:00Z")
    (assertCheck "container.nix2container default is empty" (cfg.container.nix2container == { }) "{}")
  ];

  perSystemChecks = [
    (assertCheck "packages.default exists" (psCfg.packages ? default) "packages.default")
    (assertCheck "packages.test-project exists" (psCfg.packages ? test-project) "packages.test-project")
    (assertCheck "apps.default exists" (psCfg.apps ? default) "apps.default")
    (assertCheck "apps.test exists" (psCfg.apps ? test) "apps.test")
    (assertCheck "apps.lint exists" (psCfg.apps ? lint) "apps.lint")
    (assertCheck "apps.fmt exists" (psCfg.apps ? fmt) "apps.fmt")
    (assertCheck "devShells.default exists" (psCfg.devShells ? default) "devShells.default")
    (assertCheck "devShells.ci exists" (psCfg.devShells ? ci) "devShells.ci")
    (assertCheck "devShells.default exposes passthru.go (toolchain parity with packages)" (
      psCfg.devShells.default.passthru.go or null == psCfg.packages.default.passthru.go or "missing"
    ) "same resolved goPkg")
    (assertCheck "devShells.ci exposes passthru.go" (
      psCfg.devShells.ci.passthru.go or null == psCfg.packages.default.passthru.go or "missing"
    ) "same resolved goPkg")
    (assertCheck "checks.format exists" (psCfg.checks ? format) "checks.format")
    (assertCheck "checks.build exists" (psCfg.checks ? build) "checks.build")
    (assertCheck "treefmt.programs.gofumpt.enabled" (
      psCfg.treefmt.programs.gofumpt.enable or false == true
    ) "gofumpt.enable = true")
    (assertCheck "treefmt.programs.goimports.enabled" (
      psCfg.treefmt.programs.goimports.enable or false == true
    ) "goimports.enable = true")
    (assertCheck "treefmt.programs.nixfmt.enabled" (
      psCfg.treefmt.programs.nixfmt.enable or false == true
    ) "nixfmt.enable = true")
  ];

  overlayCheck =
    let
      rawOverlay = moduleEval.config.flake.overlays.default or null;
      # lib.mkIf wraps the value in { _type = "if"; condition = true; content = fn; }
      overlay =
        if rawOverlay ? _type && rawOverlay._type == "if" then
          (if rawOverlay.condition then rawOverlay.content else null)
        else
          rawOverlay;
      isOverlay = overlay != null && builtins.isFunction overlay;
    in
    assertCheck "flake.overlays.default exists" isOverlay "function";

  # Helper: evaluate perSystem output with a custom go-standard config.
  mkPerSystemConfig =
    extraConfig:
    let
      modEval = lib.evalModules {
        modules = [
          flakePartsStub
          ./modules/go-standard.nix
          {
            go-standard = {
              pname = "test-project";
              vendorHash = null;
            }
            // extraConfig;
          }
        ];
        specialArgs = {
          inputs = gnhInputs;
          self = mockSelf;
        };
      };
      perSysEval = lib.evalModules {
        modules = [
          perSystemStubOptions
          (
            let
              fn = modEval.config.perSystem;
            in
            if builtins.isFunction fn then fn else _: fn
          )
        ];
        specialArgs = {
          inherit pkgs lib;
          config = perSysEval.config or { };
        };
      };
    in
    perSysEval.config;

  # --- Monorepo tests ------------------------------------------------------
  monorepoCfg = mkPerSystemConfig {
    packages.worker.subPackages = [ "cmd/worker" ];
    packages.worker.description = "Worker binary";
  };

  # --- Per-package extraBuildAttrs (G2) test --------------------------------
  perPackageExtraCfg = mkPerSystemConfig {
    packages.worker.subPackages = [ "cmd/worker" ];
    packages.worker.extraBuildAttrs.passthru.g2test = "per-pkg-override-works";
  };

  # --- Per-package + top-level extraBuildAttrs merge (G2 concat test) -------
  perPackageMergeCfg = mkPerSystemConfig {
    extraBuildAttrs.nativeBuildInputs = [ pkgs.git ];
    packages.worker.subPackages = [ "cmd/worker" ];
    packages.worker.extraBuildAttrs.nativeBuildInputs = [ pkgs.makeWrapper ];
  };

  # --- Function-of-pkgs extraBuildAttrs tests --------------------------------
  # extraBuildAttrs may be `pkgs: attrs` (top level AND per package) so
  # consumers can carry perSystem-built derivations a static attrset
  # cannot express (the nsfw onnxruntime-go buildInputs class).
  fnExtraCfg = mkPerSystemConfig {
    extraBuildAttrs = _pkgs': { passthru.fntest = "fn-form-works"; };
  };

  fnExtraPkgCfg = mkPerSystemConfig {
    extraBuildAttrs = _pkgs': { passthru.toplevel = "fn-top"; };
    packages.worker.subPackages = [ "cmd/worker" ];
    packages.worker.extraBuildAttrs = _pkgs': { passthru.perpkg = "fn-per-pkg"; };
  };

  fnBuildInputsCfg = mkPerSystemConfig {
    extraBuildAttrs = pkgs': { buildInputs = [ pkgs'.zlib ]; };
  };

  # --- No-lint tests -------------------------------------------------------
  noLintCfg = mkPerSystemConfig { enableGolangciLint = false; };

  # --- Formatter toggle tests ----------------------------------------------
  noFmtCfg = mkPerSystemConfig {
    enableGofumpt = false;
    enableGoimports = false;
  };

  # --- Version override test -----------------------------------------------
  versionCfg = mkPerSystemConfig { version = "1.0.0-test"; };

  # --- Completions test ----------------------------------------------------
  completionsCfg = mkPerSystemConfig { enableCompletions = true; };

  # --- buildFlags test -----------------------------------------------------
  buildFlagsCfg = mkPerSystemConfig {
    buildFlags = [
      "-tags"
      "integration"
    ];
  };

  # --- publicDeps test ------------------------------------------------------
  publicDepsCfg = mkPerSystemConfig {
    publicDeps = [
      "github.com/larsartmann/go-atomic-write"
      "github.com/larsartmann/go-ndjson"
    ];
  };

  # --- privateGlobPattern custom value test ---------------------------------
  customGlobCfg = mkPerSystemConfig {
    privateGlobPattern = "github.com/myorg/*,github.com/MyOrg/*";
  };

  # --- Container (OCI image) tests -------------------------------------------
  # Stub backend: captures every buildImage argument as eval-visible
  # passthru attrs — no derivation output is ever read, so assertions stay
  # IFD-free (passthru attrs are plain Nix values riding the derivation).
  n2cStub = {
    buildImage =
      args:
      pkgs.runCommand "stub-n2c-image" {
        passthru = {
          imageArgs = args;
          copyToDockerDaemon = pkgs.hello;
          copyToRegistry = pkgs.hello;
        };
      } "touch $out";
  };
  containerBackendStub = {
    ${pkgs.stdenv.hostPlatform.system}.nix2container = n2cStub;
  };

  containerCfg = mkPerSystemConfig {
    container = {
      enable = true;
      nix2container = containerBackendStub;
    };
  };

  containerOverrideCfg = mkPerSystemConfig {
    container = {
      enable = true;
      nix2container = containerBackendStub;
      registry = "registry.example.com/team";
      tag = "v1.2.3";
      entrypoint = [
        "/custom-entry"
        "arg"
      ];
      cmd = [ "serve" ];
      user = "1000:1000";
      exposedPorts = [ "9090/tcp" ];
      volumes = [ "/data" ];
      env = {
        SSL_CERT_FILE = "/custom/ca.crt";
        APP_MODE = "prod";
      };
      labels = {
        "org.opencontainers.image.title" = "custom-title";
        "com.example.extra" = "yes";
      };
      extraPackages = [ pkgs.hello ];
      maxLayers = 5;
    };
  };

  containerMonorepoCfg = mkPerSystemConfig {
    packages.worker.subPackages = [ "cmd/worker" ];
    packages.worker.description = "Worker binary";
    container = {
      enable = true;
      nix2container = containerBackendStub;
      packageName = "worker";
    };
  };

  # Invalid packageName must throw when the image is forced (asserted via
  # tryEval success=false in additionalChecks).
  containerBadPkgCfg = mkPerSystemConfig {
    container = {
      enable = true;
      nix2container = containerBackendStub;
      packageName = "nope";
    };
  };

  # Enabled without a backend must throw with wiring instructions.
  containerNoBackendCfg = mkPerSystemConfig { container.enable = true; };

  # meta.mainProgram overrides the entrypoint binary name (e.g. cmd/server
  # builds bin/server while the package is named after the repo).
  containerMainProgramCfg = mkPerSystemConfig {
    extraMeta.mainProgram = "server";
    container = {
      enable = true;
      nix2container = containerBackendStub;
    };
  };

  # extraPackages dual form: the function `pkgs: list` must normalize to a
  # package list at render time (top-level configs have no pkgs in scope —
  # the function form is how they carry nixpkgs packages into the image).
  containerFnExtraPkgsCfg = mkPerSystemConfig {
    container = {
      enable = true;
      nix2container = containerBackendStub;
      extraPackages = ps: [ ps.hello ];
    };
  };

  # Custom `created` must survive the option → buildImage round-trip verbatim,
  # including RFC3339 fractional seconds (RFC3339Nano): n2c relays the string
  # into image.json's `created` — any re-formatting here (e.g. truncating the
  # fraction or re-rendering through a time library) would break reproducible
  # diffs against the recorded image config.
  containerCreatedCfg = mkPerSystemConfig {
    container = {
      enable = true;
      nix2container = containerBackendStub;
      created = "2026-11-17T21:17:05.123456789Z";
    };
  };

  # initializeNixDatabase (CI-runner images) must reach buildImage verbatim.
  containerNixDbCfg = mkPerSystemConfig {
    container = {
      enable = true;
      nix2container = containerBackendStub;
      initializeNixDatabase = true;
    };
  };

  # fromImage (base image layering) must reach buildImage verbatim, with
  # fromImageEnv riding along; unset stays null/false.
  containerFromImageCfg = mkPerSystemConfig {
    container = {
      enable = true;
      nix2container = containerBackendStub;
      fromImage = mockSrc;
      fromImageEnv = true;
    };
  };

  # --- GOPRIVATE behavioral test: deps triggers GOPRIVATE injection --------
  # When deps is non-empty, GOPRIVATE should be injected into the devShell.
  # We use a mock dep path — the devShell doesn't trigger mkPreparedSource
  # (lazy evaluation), so no real dep source is needed.
  goprivateCfg = mkPerSystemConfig {
    deps = {
      "github.com/larsartmann/mock-dep" = mockSrc;
    };
  };

  # --- requireDeps forwarding test -------------------------------------------
  # With deps + requireDeps set, the injected require lines must reach the
  # prepared source's postPatch (the module forwards the option verbatim).
  requireDepsCfg = mkPerSystemConfig {
    deps = {
      "github.com/larsartmann/mock-dep" = mockSrc;
    };
    requireDeps = {
      "github.com/larsartmann/mock-require-dep" = "v0.0.0";
    };
  };

  # --- goExperiment / cgoEnabled propagation test ---------------------------
  goEnvCfg = mkPerSystemConfig {
    goExperiment = "jsonv2";
    cgoEnabled = false;
  };

  # --- completionStyle test (cobra-style subcommand) -------------------------
  cobraCompletionsCfg = mkPerSystemConfig {
    enableCompletions = true;
    completionStyle = "subcommand";
  };

  # --- GOPRIVATE with custom privateGlobPattern + deps --------------------
  goprivateCustomGlobCfg = mkPerSystemConfig {
    deps = {
      "github.com/larsartmann/mock-dep" = mockSrc;
    };
    privateGlobPattern = "github.com/myorg/*,github.com/MyOrg/*";
  };

  # --- enableNixfmt toggle test ---------------------------------------------
  noNixfmtCfg = mkPerSystemConfig { enableNixfmt = false; };

  # --- enableShfmt toggle test ----------------------------------------------
  shfmtCfg = mkPerSystemConfig { enableShfmt = true; };

  # --- enableTempl=false alone (other formatters still on) -------------------
  noTemplCfg = mkPerSystemConfig { enableTempl = false; };

  # --- enableGopls=false -----------------------------------------------------
  noGoplsCfg = mkPerSystemConfig { enableGopls = false; };

  # --- enableGovulncheck=false -----------------------------------------------
  noVulncheckCfg = mkPerSystemConfig { enableGovulncheck = false; };

  # --- Monorepo + version propagation ----------------------------------------
  monorepoVersionCfg = mkPerSystemConfig {
    version = "2.0.0-mono";
    packages.worker.subPackages = [ "cmd/worker" ];
    packages.worker.description = "Worker";
  };

  # --- All formatters disabled (apps.fmt should disappear) ------------------
  noAllFmtCfg = mkPerSystemConfig {
    enableGofumpt = false;
    enableGoimports = false;
    enableNixfmt = false;
    enableTempl = false;
  };

  # --- enableTempl test -----------------------------------------------------
  templCfg = mkPerSystemConfig { enableTempl = true; };

  # templCliPackage must flow to EVERY templ consumer: the package build,
  # devShells, and treefmt's templ program — one pin, no drift between
  # generate/format/shell CLI versions.
  templCliCfg = mkPerSystemConfig {
    enableTempl = true;
    templCliPackage = pkgs.hello;
  };

  # Function form (pkgs: package) — the RECOMMENDED shape: flake-level
  # options have no pkgs in scope, and the function keeps the pin
  # per-system correct. Must resolve to the same three wirings.
  templCliFnCfg = mkPerSystemConfig {
    enableTempl = true;
    templCliPackage = ps: ps.hello;
  };

  # --- update-vendor-hash app configs ----------------------------------------
  vendorHashAppCfg = mkPerSystemConfig {
    vendorHash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
  };
  vendorHashAppOffCfg = mkPerSystemConfig {
    vendorHash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
    enableUpdateVendorHashApp = false;
  };

  # --- goPkgAttr explicit pin test -------------------------------------------
  goPkgAttrCfg = mkPerSystemConfig { goPkgAttr = "go_1_26"; };

  # --- goPkgOverride test ---------------------------------------------------
  goPkgOverrideCfg = mkPerSystemConfig {
    goPkgOverride =
      pkg:
      pkg.overrideAttrs (_: {
        version = "1.26.4-custom";
        # Silence nixpkgs' overridden-version warning — the version change
        # IS the point of this test.
        __intentionallyOverridingVersion = true;
      });
  };

  # Newest go_1_XX branch in the real nixpkgs used by these tests — the
  # expected resolution of the default (null) goPkgAttr.
  pure = import ./pure-functions.nix { inherit lib; };
  expectedAutoGoAttr = pure.newestGoAttrName (builtins.attrNames pkgs);
  # Second-newest branch (null when nixpkgs carries a single branch) — the
  # stale-pin test needs a REAL older attr to pin.
  olderGoAttr = pure.newestGoAttrName (
    builtins.filter (n: builtins.match "go_1_[0-9]+" n != null && n != expectedAutoGoAttr) (
      builtins.attrNames pkgs
    )
  );
  # mockSelf's go.mod floor (see the fixture); when the second-newest
  # branch falls below it (older nixpkgs: newest go_1_26, second go_1_25),
  # the stale-pin config must THROW via the floor check — correct
  # behavior, not a warning-path regression.
  mockFloor = "1.26";
  olderMeetsFloor = olderGoAttr == null || lib.versionAtLeast pkgs.${olderGoAttr}.version mockFloor;

  # --- lintAsCheck test ------------------------------------------------------
  lintAsCheckCfg = mkPerSystemConfig { lintAsCheck = true; };

  # --- enableTestCheck test --------------------------------------------------
  enableTestCheckCfg = mkPerSystemConfig { enableTestCheck = true; };

  # --- enableDefaultPackage / enableDevShells (library-mode) tests ------------
  # Library workspace shape: no main package, hand-tuned shells.
  libraryModeCfg = mkPerSystemConfig {
    enableDefaultPackage = false;
    enableDevShells = false;
  };

  # --- enableVendorHashCheck tests -------------------------------------------
  vendorHashCfg = mkPerSystemConfig {
    vendorHash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
  };
  vendorHashOffCfg = mkPerSystemConfig {
    vendorHash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
    enableVendorHashCheck = false;
  };

  # --- vendorHashes per-system override tests ---------------------------------
  # Rendered under the eval system's pkgs (runner-dependent: x86_64-linux
  # locally and on the CI ubuntu leg, aarch64-darwin on the CI macos leg):
  # an entry for the CURRENT system wins over vendorHash; entries for OTHER
  # systems leave the fallback (and the vendor-hash check emission)
  # untouched. Never hardcode a system string here — the darwin CI leg
  # inverts the meaning and the suite goes red (it did, for weeks).
  hostSystem = pkgs.stdenv.hostPlatform.system;
  otherSystem = if hostSystem == "x86_64-linux" then "aarch64-darwin" else "x86_64-linux";
  vendorHashesCurrentCfg = mkPerSystemConfig {
    vendorHash = "sha256-FALLBACKHASHAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
    vendorHashes.${hostSystem} = "sha256-CURRENTHASHAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
  };
  vendorHashesOtherCfg = mkPerSystemConfig {
    vendorHash = "sha256-FALLBACKHASHAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
    vendorHashes.${otherSystem} = "sha256-OTHERHASHAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
  };
  vendorHashesOnlyCurrentCfg = mkPerSystemConfig {
    vendorHashes.${hostSystem} = "sha256-CURRENTHASHAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
  };
  vendorHashesOnlyOtherCfg = mkPerSystemConfig {
    vendorHashes.${otherSystem} = "sha256-OTHERHASHAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
  };

  # --- templ-committed check tests -------------------------------------------
  # Exercised through static fixture dirs (see templSelf below).
  mkTemplChecks =
    withTempl: withGenerated: policy:
    let
      # Static fixture dirs (NOT derivations): the templ-committed check does
      # `builtins.readDir self.outPath` at eval time, and readDir on a
      # derivation realises its context, which fails under --no-build. The
      # missing-generated fixture deliberately lives under test-assets/, which
      # go-standard walkTempl excludes so the host repo check stays green.
      templSelf = {
        outPath =
          if !withTempl then
            ./test-assets/mock-project
          else if withGenerated then
            ./test-assets/mock-templ-committed
          else
            ./test-assets/mock-templ-missing-generated;
      };
      modEval = lib.evalModules {
        modules = [
          flakePartsStub
          ./modules/go-standard.nix
          {
            go-standard = {
              pname = "test-project";
              vendorHash = null;
              templGenerationPolicy = policy;
            };
          }
        ];
        specialArgs = {
          inputs = gnhInputs;
          self = templSelf;
        };
      };
      perSysEval = lib.evalModules {
        modules = [
          perSystemStubOptions
          (
            let
              fn = modEval.config.perSystem;
            in
            if builtins.isFunction fn then fn else _: fn
          )
        ];
        specialArgs = {
          inherit pkgs lib;
          config = perSysEval.config or { };
        };
      };
    in
    perSysEval.config.checks;

  # --- templ-freshness check tests -------------------------------------------
  # Like mkTemplChecks but for the opt-in regenerate-and-diff gate: the
  # fixture is selected directly (fresh vs stale) and extra go-standard
  # config is merged in, so the preBuild-policy throw path is also testable.
  mkFreshnessChecks =
    fixture: extraCfg:
    let
      fixtureSelf = {
        outPath = fixture;
      };
      modEval = lib.evalModules {
        modules = [
          flakePartsStub
          ./modules/go-standard.nix
          {
            go-standard = {
              pname = "test-project";
              vendorHash = null;
            }
            // extraCfg;
          }
        ];
        specialArgs = {
          inputs = gnhInputs;
          self = fixtureSelf;
        };
      };
      perSysEval = lib.evalModules {
        modules = [
          perSystemStubOptions
          (
            let
              fn = modEval.config.perSystem;
            in
            if builtins.isFunction fn then fn else _: fn
          )
        ];
        specialArgs = {
          inherit pkgs lib;
          config = perSysEval.config or { };
        };
      };
    in
    perSysEval.config.checks;

  # Fresh fixture: committed *_templ.go matches templ generate byte-for-byte
  # (locked templ 0.3.1020) — this derivation BUILDS green as a flake check
  # (moduleTestTemplFreshness below), proving the gate's happy path runs
  # templ hermetically in the sandbox.
  freshnessFreshCfg = mkFreshnessChecks ./test-assets/mock-templ-committed {
    enableTemplFreshnessCheck = true;
  };

  # Stale fixture: home_templ.go carries a marker line templ never emits.
  # The check must EVALUATE fine (stale is a BUILD-time failure by design —
  # the diff needs templ execution, impossible at eval time) and its script
  # must carry the stale-detection mechanics.
  freshnessStaleCfg = mkFreshnessChecks ./test-assets/mock-templ-stale {
    enableTemplFreshnessCheck = true;
  };

  # templCliPackage pin must reach the freshness oracle (2026-11-19: the
  # check hardcoded pkgs.templ, so a pinned CLI never changed the oracle
  # and repos with go.mod ahead of nixpkgs' templ saw phantom drift).
  freshnessPinnedCfg = mkFreshnessChecks ./test-assets/mock-templ-committed {
    enableTemplFreshnessCheck = true;
    templCliPackage = pkgs: pkgs.hello;
  };

  # preBuild policy + freshness enabled: must THROW at eval (nothing
  # committed to diff).
  freshnessPreBuildEval = builtins.tryEval (
    mkFreshnessChecks ./test-assets/mock-templ-committed {
      enableTemplFreshnessCheck = true;
      templGenerationPolicy = "preBuild";
    }
  );

  # --- devShellHook behavioral test ------------------------------------------
  shellHookCfg = mkPerSystemConfig { devShellHook = "echo shell-hook-ran"; };

  # --- apps override test (consumer defs win over mkDefault module apps) ----
  appsOverrideEval = lib.evalModules {
    modules = [
      perSystemStubOptions
      (
        let
          fn = moduleEval.config.perSystem;
        in
        if builtins.isFunction fn then fn else _: fn
      )
      {
        apps.test = {
          type = "app";
          program = "/consumer/override";
        };
      }
    ];
    specialArgs = {
      inherit pkgs lib;
      config = appsOverrideEval.config or { };
    };
  };

  # --- mkPreparedSource rejects glob metachars in excludeSubModuleDirs -----
  # Entries are spliced into a shell case PATTERN; a metachar would silently
  # change matching. Eval-time throw with a named contract beats a broken
  # discovery sweep at build time.
  mkPreparedSourceLib = import ./mkPreparedSource.nix {
    inherit pkgs lib;
    goPkg = pkgs.go;
  };
  badExcludeEval =
    builtins.tryEval
      (mkPreparedSourceLib {
        name = "bad-exclude";
        version = "test";
        src = mockSrc;
        deps = { };
        excludeSubModuleDirs = [ "test*dir" ];
      }).outPath;

  # --- go.mod floor check test ----------------------------------------------
  # mockSelf's go.mod declares `go 1.26`; a toolchain overridden BELOW that
  # floor must throw at eval with an actionable message (GOTOOLCHAIN=local
  # would fail every build otherwise).
  lowFloorToolchainCfg = mkPerSystemConfig {
    goPkgOverride =
      pkg:
      pkg.overrideAttrs (_: {
        version = "1.24.9";
        # Silence nixpkgs' overridden-version warning — the version change
        # IS the point of this test.
        __intentionallyOverridingVersion = true;
      });
  };
  lowFloorEval = builtins.tryEval lowFloorToolchainCfg.packages.default.drvPath;

  # --- stale goPkgAttr pin test -----------------------------------------------
  # Pinning a real-but-older branch emits the stale-pin warning on stderr;
  # evaluation itself must still succeed (the decision logic is asserted in
  # test-pure-functions.nix; here we prove the warning path cannot break eval).
  stalePinCfg = mkPerSystemConfig { goPkgAttr = olderGoAttr; };
  stalePinEval = builtins.tryEval stalePinCfg.packages.default.drvPath;

  # --- nativeBuildInputs merge test (user inputs appended, not overridden) ---
  nativeBuildInputsMergeCfg = mkPerSystemConfig {
    enableTempl = true;
    extraBuildAttrs.nativeBuildInputs = [ pkgs.git ];
  };

  # --- buildInputs merge test (concatenation, not override) ---
  buildInputsMergeCfg = mkPerSystemConfig {
    extraBuildAttrs.buildInputs = [ pkgs.sqlite ];
  };

  # --- checkInputs merge test (concatenation, not override) ---
  checkInputsMergeCfg = mkPerSystemConfig {
    extraBuildAttrs.checkInputs = [ pkgs.sqlite ];
  };

  # --- configureFlags merge test (concatenation, not override) ---
  configureFlagsMergeCfg = mkPerSystemConfig {
    extraBuildAttrs.configureFlags = [ "--with-feature" ];
  };

  # --- vendorHash placeholder test (M3) — evaluates with placeholder hash ---
  vendorHashPlaceholderCfg = mkPerSystemConfig {
    vendorHash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
  };

  # --- Custom ldflags test --------------------------------------------------
  customLdflagsCfg = mkPerSystemConfig {
    ldflags = [ "-X main.version=custom" ];
  };

  # --- Extra meta propagation test ------------------------------------------
  extraMetaCfg = mkPerSystemConfig {
    extraMeta = {
      homepage = "https://example.com";
    };
  };

  # --- Custom shellExtraEnv test --------------------------------------------
  customEnvCfg = mkPerSystemConfig {
    shellExtraEnv = {
      CUSTOM_ENV = "test-value";
    };
  };

  # --- Systems override test (module-level) ---------------------------------
  systemsOverrideCheck =
    let
      sysEval = lib.evalModules {
        modules = [
          flakePartsStub
          ./modules/go-standard.nix
          {
            go-standard = {
              pname = "test-project";
              vendorHash = null;
              systems = [ "x86_64-linux" ];
            };
          }
        ];
        specialArgs = {
          inputs = gnhInputs;
          self = mockSelf;
        };
      };
    in
    assertCheck "systems override propagates to config.systems" (
      sysEval.config.systems == [ "x86_64-linux" ]
    ) "systems = [x86_64-linux]"
    + "\n"
    +
      assertCheck "module config block maps cfg.systems (source guard)"
        (lib.hasInfix "inherit (cfg) systems;" (builtins.readFile ./modules/go-standard.nix))
        "mapping present"
    + "\n"
    + assertCheck "composite does not duplicate the systems mapping (source guard)" (
      !lib.hasInfix "config.systems = config.go-standard.systems;" (builtins.readFile ./flake.nix)
    ) "no duplicate mapping";

  # --- Monorepo overlay test (verifies D1 fix) -----------------------------
  monorepoOverlayCheck =
    let
      mockSelfMono = {
        outPath = ./test-assets/mock-project;
        packages.x86_64-linux = {
          default = "mock-default-derivation";
          test-project = "mock-default-derivation";
          worker = "mock-worker-derivation";
        };
      };
      modEval = lib.evalModules {
        modules = [
          flakePartsStub
          ./modules/go-standard.nix
          {
            go-standard = {
              pname = "test-project";
              vendorHash = null;
              packages.worker.subPackages = [ "cmd/worker" ];
              packages.worker.description = "Worker binary";
            };
          }
        ];
        specialArgs = {
          inputs = gnhInputs;
          self = mockSelfMono;
        };
      };
      rawOverlay = modEval.config.flake.overlays.default or null;
      overlay =
        if rawOverlay ? _type && rawOverlay._type == "if" then
          (if rawOverlay.condition then rawOverlay.content else null)
        else
          rawOverlay;
      overlayResult =
        if overlay != null && builtins.isFunction overlay then
          overlay { stdenv.system = "x86_64-linux"; } { }
        else
          null;
      workerMapsCorrectly =
        overlayResult != null && overlayResult ? worker && overlayResult.worker == "mock-worker-derivation";
    in
    assertCheck "monorepo overlay maps worker to its own derivation" workerMapsCorrectly
      "overlayResult.worker = mock-worker-derivation";

  additionalChecks = [
    (assertCheck "monorepo: packages.worker exists" (monorepoCfg.packages ? worker) "packages.worker")
    (assertCheck "monorepo: apps.worker exists" (monorepoCfg.apps ? worker) "apps.worker")
    (assertCheck "enableGolangciLint=false removes lint app" (!(noLintCfg.apps ? lint)) "no apps.lint")
    (assertCheck "enableGofumpt=false disables gofumpt" (
      noFmtCfg.treefmt.programs.gofumpt.enable or true == false
    ) "gofumpt.enable = false")
    (assertCheck "enableGoimports=false disables goimports" (
      noFmtCfg.treefmt.programs.goimports.enable or true == false
    ) "goimports.enable = false")
    (assertCheck "version override propagates to package name" (
      versionCfg.packages.default ? name && lib.hasInfix "1.0.0-test" versionCfg.packages.default.name
    ) "version in package name")
    (assertCheck "enableCompletions=true evaluates successfully" (
      completionsCfg.packages ? default
    ) "packages.default with completions")
    # --- M8: enableCompletions warning text in postInstall ----------------
    # The warning message must be present in the derivation's postInstall
    # script so it fires at build time when the binary lacks --completion.
    (assertCheck "enableCompletions: warning text present in postInstall" (
      let
        pkg = completionsCfg.packages.default;
        postInstall = pkg.postInstall or pkg.drvAttrs.postInstall or "";
      in
      lib.hasInfix "does not support flag-style completions." postInstall
    ) "warning text in postInstall")
    (assertCheck "enableCompletions: installShellFiles in nativeBuildInputs" (
      let
        pkg = completionsCfg.packages.default;
        inputs = pkg.nativeBuildInputs or pkg.drvAttrs.nativeBuildInputs or [ ];
        hasInstallShellFiles = builtins.any (
          x:
          x.pname or x.name or "" == "install-shell-files"
          || lib.hasInfix "install-shell-files" (x.name or "")
          || lib.hasInfix "installShellFiles" (x.name or "")
        ) inputs;
      in
      hasInstallShellFiles
    ) "installShellFiles in nativeBuildInputs")
    # --- Completion guard: scripts are generated, parsed and checked ----------
    # modules/completions.sh does the work (its behaviour is proven by the
    # completionGuard check); postInstall must hand it the binary, the
    # completion word and the command name, and the shells that parse the
    # scripts must be on the builder's PATH.
    (assertCheck "enableCompletions: postInstall sources completions.sh" (
      let
        pkg = completionsCfg.packages.default;
        postInstall = pkg.postInstall or pkg.drvAttrs.postInstall or "";
      in
      lib.hasInfix "source " postInstall && lib.hasInfix "completions.sh" postInstall
    ) "source of modules/completions.sh in postInstall")
    (assertCheck "enableCompletions: installer gets binary, word and name" (
      let
        pkg = completionsCfg.packages.default;
        postInstall = pkg.postInstall or pkg.drvAttrs.postInstall or "";
      in
      lib.hasInfix "go_standard_install_completions \"$out/bin/test-project\" \"--completion\" \"test-project\"" postInstall
    ) "installer call in postInstall")
    (assertCheck "subcommand completionStyle hands its word to the installer" (
      let
        pkg = cobraCompletionsCfg.packages.default;
        postInstall = pkg.postInstall or pkg.drvAttrs.postInstall or "";
      in
      lib.hasInfix "go_standard_install_completions \"$out/bin/test-project\" \"completion\" \"test-project\"" postInstall
    ) "completion word in the installer call")
    (assertCheck "enableCompletions: zsh and fish parse on the builder PATH" (
      let
        pkg = completionsCfg.packages.default;
        names = map (x: x.pname or x.name or "") (
          pkg.nativeBuildInputs or pkg.drvAttrs.nativeBuildInputs or [ ]
        );
      in
      builtins.elem "zsh" names && builtins.elem "fish" names
    ) "zsh and fish in nativeBuildInputs")
    (assertCheck "enableCompletions=false carries no completion code" (
      let
        pkg = psCfg.packages.default;
        postInstall = pkg.postInstall or pkg.drvAttrs.postInstall or "";
        names = map (x: x.pname or x.name or "") (
          pkg.nativeBuildInputs or pkg.drvAttrs.nativeBuildInputs or [ ]
        );
      in
      !lib.hasInfix "go_standard_install_completions" postInstall
      && !(builtins.elem "zsh" names)
      && !(builtins.elem "fish" names)
    ) "no installer and no shells without enableCompletions")
    (assertCheck "buildFlags accepts custom flags" (
      buildFlagsCfg.packages ? default
    ) "packages.default with custom buildFlags")
    # --- Behavioral: buildFlags reaches derivation (M7) -------------------
    (assertCheck "buildFlags reaches derivation" (
      let
        pkg = buildFlagsCfg.packages.default;
        flags = pkg.buildFlags or pkg.drvAttrs.buildFlags or [ ];
      in
      flags == [
        "-tags"
        "integration"
      ]
    ) "[-tags integration] in .buildFlags")
    # --- Behavioral: ldflags reaches derivation with version (M7) ---------
    (assertCheck "ldflags reaches derivation with version injection" (
      let
        pkg = versionCfg.packages.default;
        flags = pkg.ldflags or pkg.drvAttrs.ldflags or [ ];
        hasVersionFlag = builtins.any (f: lib.hasInfix "-X main.version=" f) flags;
      in
      hasVersionFlag
    ) "-X main.version= in .ldflags")
    # --- Behavioral: custom ldflags reach derivation (M7) -----------------
    (assertCheck "custom ldflags reach derivation" (
      let
        pkg = customLdflagsCfg.packages.default;
        flags = pkg.ldflags or pkg.drvAttrs.ldflags or [ ];
      in
      builtins.elem "-X main.version=custom" flags
    ) "-X main.version=custom in .ldflags")
    # --- Behavioral: proxyVendor reaches derivation (M7) ------------------
    (assertCheck "proxyVendor=true reaches derivation" (
      let
        pkg = psCfg.packages.default;
        pv = pkg.proxyVendor or pkg.drvAttrs.proxyVendor or null;
      in
      pv == true
    ) "proxyVendor = true in derivation")
    (assertCheck "publicDeps accepts list of module paths" (
      publicDepsCfg.packages ? default
    ) "packages.default with publicDeps")
    (assertCheck "privateGlobPattern accepts custom value" (
      customGlobCfg.packages ? default
    ) "packages.default with custom privateGlobPattern")
    # --- Behavioral: nativeBuildInputs concatenation (D5) ------------------
    # Verify that BOTH module inputs (templ) AND user inputs (git) appear
    # in the final derivation's nativeBuildInputs, proving concatenation
    # rather than silent override.
    (assertCheck "nativeBuildInputs merge: templ present in derivation" (
      let
        pkg = nativeBuildInputsMergeCfg.packages.default;
        inputs = pkg.nativeBuildInputs or pkg.drvAttrs.nativeBuildInputs or [ ];
        hasTempl = builtins.any (
          x: x.pname or x.name or "" == "templ" || lib.hasInfix "templ" (x.name or "")
        ) inputs;
      in
      hasTempl
    ) "templ in nativeBuildInputs")
    (assertCheck "nativeBuildInputs merge: git present in derivation" (
      let
        pkg = nativeBuildInputsMergeCfg.packages.default;
        inputs = pkg.nativeBuildInputs or pkg.drvAttrs.nativeBuildInputs or [ ];
        hasGit = builtins.any (
          x: x.pname or x.name or "" == "git" || lib.hasInfix "git" (x.name or "")
        ) inputs;
      in
      hasGit
    ) "git in nativeBuildInputs")
    # --- Behavioral: buildInputs concatenation (H3) -----------------------
    # Verify user buildInputs appear in the final derivation, proving
    # concatenation works (not silent override via //).
    (assertCheck "buildInputs merge: sqlite present in derivation" (
      let
        pkg = buildInputsMergeCfg.packages.default;
        inputs = pkg.buildInputs or pkg.drvAttrs.buildInputs or [ ];
        hasSqlite = builtins.any (
          x: x.pname or x.name or "" == "sqlite" || lib.hasInfix "sqlite" (x.name or "")
        ) inputs;
      in
      hasSqlite
    ) "sqlite in buildInputs")
    # --- Behavioral: checkInputs concatenation (H3) -----------------------
    # checkInputs are processed by mkDerivation internally (added to
    # nativeBuildInputs during check phase), so we verify at eval level.
    # The extraction code path is identical to buildInputs/configureFlags,
    # which ARE tested behaviorally above.
    (assertCheck "checkInputs merge: evaluates with user inputs" (
      checkInputsMergeCfg.packages ? default
    ) "packages.default with merged checkInputs")
    # --- Behavioral: configureFlags concatenation (H3) --------------------
    (assertCheck "configureFlags merge: flag present in derivation" (
      let
        pkg = configureFlagsMergeCfg.packages.default;
        flags = pkg.configureFlags or pkg.drvAttrs.configureFlags or [ ];
      in
      builtins.elem "--with-feature" flags
    ) "--with-feature in configureFlags")
    # --- vendorHash placeholder evaluates with warning (M3) ----------------
    (assertCheck "vendorHash placeholder evaluates successfully" (
      vendorHashPlaceholderCfg.packages ? default
    ) "packages.default with placeholder vendorHash")
    # --- Behavioral: meta propagation (H2) ---------------------------------
    (assertCheck "meta.description matches config" (
      psCfg.packages.default ? meta && psCfg.packages.default.meta.description == "Test project"
    ) "description='Test project' in meta")
    (assertCheck "meta.mainProgram matches pname" (
      psCfg.packages.default ? meta && psCfg.packages.default.meta.mainProgram == "test-project"
    ) "mainProgram='test-project'")
    (assertCheck "meta.license is MIT" (
      psCfg.packages.default ? meta && psCfg.packages.default.meta.license.spdxId or "" == "MIT"
    ) "MIT license")
    (assertCheck "meta.maintainers includes LarsArtmann" (
      let
        maintainers = psCfg.packages.default.meta.maintainers or [ ];
        hasLars = builtins.any (m: m.github or "" == "LarsArtmann") maintainers;
      in
      hasLars
    ) "LarsArtmann in maintainers")
    (assertCheck "extraMeta propagates to package meta" (
      extraMetaCfg.packages.default ? meta && extraMetaCfg.packages.default.meta ? homepage
    ) "homepage in meta from extraMeta")
    (assertCheck "monorepo: worker has correct description in meta" (
      monorepoCfg.packages.worker ? meta
      && monorepoCfg.packages.worker.meta.description == "Worker binary"
    ) "worker description='Worker binary'")
    # --- Toggle and conditional tests (L1) ---------------------------------
    (assertCheck "enableNixfmt=false disables nixfmt" (
      noNixfmtCfg.treefmt.programs.nixfmt.enable or true == false
    ) "nixfmt.enable = false")
    (assertCheck "enableShfmt=true enables shfmt in treefmt" (
      shfmtCfg.treefmt.programs.shfmt.enable or false == true
    ) "shfmt.enable = true")
    # shfmt canon pin: treefmt-nix 0ba5d672 (2026-11-18) flipped upstream
    # defaults to tabs + no simplify; the module must keep 2-space indent
    # + simplify so consumer formatting never depends on the lock pin.
    (assertCheck "enableShfmt=true pins 2-space indent" (
      shfmtCfg.treefmt.programs.shfmt.indent_size or null == 2
    ) "shfmt.indent_size = 2")
    (assertCheck "enableShfmt=true pins simplify" (
      shfmtCfg.treefmt.programs.shfmt.simplify or false == true
    ) "shfmt.simplify = true")
    # --- M10: Treefmt config inspection (all defaults) --------------------
    (assertCheck "treefmt.programs has 3 default programs" (
      let
        allPrograms = builtins.attrValues psCfg.treefmt.programs;
        enabledPrograms = lib.filter (cfg: cfg.enable or false == true) allPrograms;
      in
      builtins.length enabledPrograms == 3
    ) "3 enabled programs (gofumpt, goimports, nixfmt)")
    # --- M10: Treefmt config inspection (all disabled) --------------------
    (assertCheck "treefmt: no programs when all disabled" (
      let
        allPrograms = builtins.attrValues noAllFmtCfg.treefmt.programs;
        enabledPrograms = lib.filter (cfg: cfg.enable or false == true) allPrograms;
      in
      builtins.length enabledPrograms == 0
    ) "0 enabled programs")
    (assertCheck "apps.fmt removed when all formatters disabled" (
      !(noAllFmtCfg.apps ? fmt)
    ) "no apps.fmt when no formatters")
    (assertCheck "enableTempl=true enables templ in treefmt" (
      templCfg.treefmt.programs.templ.enable or false == true
    ) "templ.enable = true")
    (assertCheck "templCliPackage overrides treefmt templ program" (
      templCliCfg.treefmt.programs.templ.package or null == pkgs.hello
      && templCfg.treefmt.programs.templ.package or null == pkgs.templ
    ) "hello when set, nixpkgs templ default")
    (assertCheck "templCliPackage lands in the default devShell" (builtins.elem pkgs.hello (
      templCliCfg.devShells.default.nativeBuildInputs or templCliCfg.devShells.default.buildInputs or [ ]
    )) "pinned CLI on PATH")
    (assertCheck "templCliPackage reaches the package build"
      (builtins.elem pkgs.hello templCliCfg.packages.test-project.nativeBuildInputs)
      "pinned CLI generates in-build"
    )
    (assertCheck "templCliPackage function form overrides treefmt templ program" (
      templCliFnCfg.treefmt.programs.templ.package or null == pkgs.hello
    ) "pkgs-function pin resolved for treefmt")
    (assertCheck "templCliPackage function form reaches devShell and build" (
      builtins.elem pkgs.hello (
        templCliFnCfg.devShells.default.nativeBuildInputs or templCliFnCfg.devShells.default.buildInputs
          or [ ]
      )
      && builtins.elem pkgs.hello templCliFnCfg.packages.test-project.nativeBuildInputs
    ) "pkgs-function pin resolved everywhere")
    # --- update-vendor-hash app (flat vendorHash present) ---------------------
    (assertCheck "apps.update-vendor-hash emitted when flat vendorHash set" (
      vendorHashAppCfg.apps ? update-vendor-hash
    ) "app present")
    (assertCheck "apps.update-vendor-hash description names the dance" (
      builtins.isString (vendorHashAppCfg.apps.update-vendor-hash.meta.description or "")
      &&
        builtins.match ".*vendorHash dance.*" vendorHashAppCfg.apps.update-vendor-hash.meta.description
        != null
    ) "description mentions vendorHash dance")
    (assertCheck "apps.update-vendor-hash absent when vendorHash is null" (
      !(psCfg.apps ? update-vendor-hash)
    ) "no app for null vendorHash")
    (assertCheck "enableUpdateVendorHashApp=false removes the app" (
      !(vendorHashAppOffCfg.apps ? update-vendor-hash)
    ) "option off removes app")
    (assertCheck "apps.test description is the mkApp preview (scrubbed, prefixed)" (
      builtins.match "nix run .#[a-z-]+: go test -race.*" (psCfg.apps.test.meta.description or "MISSING")
      != null
    ) "preview format")
    (assertCheck "app descriptions carry no store paths (scrub contract)" (
      !lib.hasInfix "/nix/store/" (
        psCfg.apps.test.meta.description or psCfg.apps.lint.meta.description or ""
      )
    ) "no store path in descriptions")
    # --- enableTempl=false alone (other formatters still on) -----------------
    (assertCheck "enableTempl=false disables templ in treefmt" (
      noTemplCfg.treefmt.programs.templ.enable or true == false
    ) "templ.enable = false")
    (assertCheck "enableTempl=false keeps gofumpt enabled" (
      noTemplCfg.treefmt.programs.gofumpt.enable or false == true
    ) "gofumpt.enable = true")
    (assertCheck "enableTempl=false keeps apps.fmt (other formatters on)" (
      noTemplCfg.apps ? fmt
    ) "apps.fmt exists")
    # --- enableGopls=false evaluates successfully ---------------------------
    (assertCheck "enableGopls=false evaluates without error" (
      noGoplsCfg.devShells ? default
    ) "devShell evaluates")
    # --- enableGovulncheck=false evaluates successfully ----------------------
    (assertCheck "enableGovulncheck=false evaluates without error" (
      noVulncheckCfg.devShells ? default
    ) "devShell evaluates")
    # --- Monorepo + version propagation --------------------------------------
    (assertCheck "monorepo: version propagates to default package" (
      monorepoVersionCfg.packages.default ? name
      && lib.hasInfix "2.0.0-mono" monorepoVersionCfg.packages.default.name
    ) "version 2.0.0-mono in default package name")
    (assertCheck "monorepo: version propagates to worker package" (
      monorepoVersionCfg.packages.worker ? name
      && lib.hasInfix "2.0.0-mono" monorepoVersionCfg.packages.worker.name
    ) "version 2.0.0-mono in worker package name")
    (assertCheck "nativeBuildInputs merge: package evaluates with user inputs" (
      nativeBuildInputsMergeCfg.packages ? default
    ) "packages.default with merged nativeBuildInputs")
    (assertCheck "custom ldflags evaluate successfully" (
      customLdflagsCfg.packages ? default
    ) "packages.default with custom ldflags")
    (assertCheck "shellExtraEnv evaluates with custom vars" (
      customEnvCfg.devShells ? default
    ) "devShell with custom env")
    # --- Behavioral: GOPRIVATE injection into devShell (H2) ----------------
    # With deps set, GOPRIVATE should be injected with the default glob.
    (assertCheck "GOPRIVATE injected into devShell when deps set" (
      goprivateCfg.devShells.default ? GOPRIVATE
    ) "GOPRIVATE in devShell")
    (assertCheck "GOPRIVATE uses default privateGlobPattern" (
      goprivateCfg.devShells.default.GOPRIVATE or ""
      == "github.com/larsartmann/*,github.com/LarsArtmann/*"
    ) "default glob in GOPRIVATE")
    (assertCheck "GOPRIVATE uses custom privateGlobPattern" (
      goprivateCustomGlobCfg.devShells.default.GOPRIVATE or "" == "github.com/myorg/*,github.com/MyOrg/*"
    ) "custom glob in GOPRIVATE")
    # Without deps, GOPRIVATE should NOT be set
    (assertCheck "GOPRIVATE not set when deps empty" (
      !(psCfg.devShells.default ? GOPRIVATE)
    ) "no GOPRIVATE without deps")
    # --- Behavioral: requireDeps entries reach mkPreparedSource postPatch ---
    (assertCheck "requireDeps entries reach mkPreparedSource postPatch"
      (lib.hasInfix "github.com/larsartmann/mock-require-dep" requireDepsCfg.packages.default.src.postPatch)
      "require line in postPatch"
    )
    # --- Behavioral: goExperiment/cgoEnabled reach build env + devShell ---
    # mkDerivation consumes the `env` attrset but flattens its entries onto
    # the derivation as attrs, so .GOEXPERIMENT is the honest observable.
    (assertCheck "goExperiment reaches package build env" (
      (goEnvCfg.packages.default.GOEXPERIMENT or null) == "jsonv2"
    ) "GOEXPERIMENT=jsonv2 in derivation env")
    (assertCheck "cgoEnabled=false reaches package build env" (
      # nixpkgs' buildGoModule coerces the env value to an int (lib.toInt).
      toString (goEnvCfg.packages.default.CGO_ENABLED or null) == "0"
    ) "CGO_ENABLED=0 in derivation env")
    (assertCheck "goExperiment reaches devShell" (
      (goEnvCfg.devShells.default.GOEXPERIMENT or null) == "jsonv2"
    ) "GOEXPERIMENT in devShell")
    (assertCheck "cgoEnabled reaches devShell" (
      (goEnvCfg.devShells.default.CGO_ENABLED or null) == "0"
    ) "CGO_ENABLED in devShell")
    (assertCheck "go env vars absent when options are null" (
      !(psCfg.devShells.default ? GOEXPERIMENT) && !(psCfg.devShells.default ? CGO_ENABLED)
    ) "no env vars by default")
    # --- Behavioral: completionStyle switches the invocation ---
    (assertCheck "default completionStyle uses --completion flag"
      (lib.hasInfix "--completion bash" completionsCfg.packages.default.postInstall)
      "--completion in postInstall"
    )
    (assertCheck "subcommand completionStyle uses cobra-style command" (
      lib.hasInfix "completion bash" cobraCompletionsCfg.packages.default.postInstall
      && !(lib.hasInfix "--completion" cobraCompletionsCfg.packages.default.postInstall)
    ) "completion subcommand in postInstall")
    # --- Behavioral: goPkgAttr null auto-resolves to the newest branch ---
    (assertCheck "goPkgAttr null resolves to newest go_1_XX branch" (
      expectedAutoGoAttr != null && psCfg.packages.default.go == pkgs.${expectedAutoGoAttr}
    ) "packages.default.go == pkgs.${expectedAutoGoAttr}")
    # --- Behavioral: explicit goPkgAttr pin wins over auto ---
    (assertCheck "explicit goPkgAttr pins the toolchain" (
      goPkgAttrCfg.packages.default.go == pkgs.go_1_26
    ) "packages.default.go == pkgs.go_1_26")
    # --- Behavioral: goPkgOverride applies to the package Go version ---
    (assertCheck "goPkgOverride applies to packages.default" (
      let
        # goDrv is the actual derivation; compare version attr if available
        goDrv = goPkgOverrideCfg.packages.default.go or null;
        hasCustomVersion =
          goDrv != null
          && ((goDrv.version or "") == "1.26.4-custom" || lib.hasInfix "1.26.4-custom" (goDrv.name or ""));
      in
      hasCustomVersion
    ) "go version 1.26.4-custom in derivation")
    (assertCheck "goPkgOverride applies to devShell" (
      let
        shell = goPkgOverrideCfg.devShells.default;
        inputs = shell.nativeBuildInputs or shell.buildInputs or [ ];
        hasCustomGo = builtins.any (x: lib.hasInfix "1.26.4-custom" (x.name or "")) inputs;
      in
      hasCustomGo
    ) "custom go in devShell nativeBuildInputs")
    # --- Behavioral: lintAsCheck exposes checks.lint ---------------------
    (assertCheck "lintAsCheck=false has no checks.lint" (
      !(psCfg.checks ? lint)
    ) "no checks.lint by default")
    (assertCheck "lintAsCheck=true exposes checks.lint" (
      lintAsCheckCfg.checks ? lint
    ) "checks.lint exists")
    (assertCheck "lintAsCheck=true keeps apps.lint" (
      lintAsCheckCfg.apps ? lint
    ) "apps.lint still exists")
    (assertCheck "lintAsCheck gated on enableGolangciLint" (
      !(
        (mkPerSystemConfig {
          lintAsCheck = true;
          enableGolangciLint = false;
        }).checks
          ? lint
      )
    ) "no checks.lint when enableGolangciLint=false")
    # --- Behavioral: library mode (enableDefaultPackage / enableDevShells) ---
    (assertCheck "enableDefaultPackage=false removes packages.default" (
      !(libraryModeCfg.packages ? default)
    ) "no packages.default in library mode")
    (assertCheck "enableDefaultPackage=false removes packages.<pname>" (
      !(libraryModeCfg.packages ? test-project)
    ) "no packages.test-project in library mode")
    (assertCheck "enableDefaultPackage=false removes apps.default" (
      !(libraryModeCfg.apps ? default)
    ) "no apps.default in library mode")
    (assertCheck "enableDefaultPackage=false removes checks.build" (
      !(libraryModeCfg.checks ? build)
    ) "no checks.build in library mode")
    (assertCheck "enableDefaultPackage=false keeps checks.format (guard anchor)" (
      libraryModeCfg.checks ? format
    ) "checks.format survives library mode")
    (assertCheck "enableDefaultPackage=false keeps apps.test" (
      libraryModeCfg.apps ? test
    ) "apps.test survives library mode")
    (assertCheck "enableDevShells=false removes devShells.default" (
      !(libraryModeCfg.devShells ? default)
    ) "no devShells.default in library mode")
    (assertCheck "enableDevShells=false removes devShells.ci" (
      !(libraryModeCfg.devShells ? ci)
    ) "no devShells.ci in library mode")
    (assertCheck "lintAsCheck+enableDefaultPackage=false has no checks.lint" (
      !(
        (mkPerSystemConfig {
          lintAsCheck = true;
          enableDefaultPackage = false;
        }).checks
          ? lint
      )
    ) "no checks.lint when the package it rides is disabled")
    # --- templ-committed eval check -----------------------------------------
    (assertCheck "no .templ files: no templ-committed check emitted" (
      !(psCfg.checks ? templ-committed)
    ) "no checks.templ-committed")
    (assertCheck "committed .templ + _templ.go: no templ-committed check emitted" (
      !((mkTemplChecks true true "committed") ? templ-committed)
    ) "no checks.templ-committed")
    (assertCheck ".templ without _templ.go: templ-committed throws at eval" (
      let
        result = builtins.tryEval (mkTemplChecks true false "committed").templ-committed;
      in
      !result.success
    ) "eval throw")
    (assertCheck "templ-committed throw message names the committed-generated contract" (
      let
        result = builtins.tryEval (mkTemplChecks true false "committed").templ-committed;
      in
      # Nix 2.34: tryEval cannot recover thrown messages (toString of a
      # captured error is ""), so assert the static contract sentence at
      # the throw's source.
      !result.success
      && lib.hasInfix "without a committed *_templ.go sibling" (
        builtins.readFile ./modules/go-standard.nix
      )
    ) "throw message content")
    (assertCheck "templGenerationPolicy=preBuild: no templ-committed check emitted" (
      !((mkTemplChecks true false "preBuild") ? templ-committed)
    ) "no checks.templ-committed under preBuild")
    (assertCheck "templ-committed throw message points at preBuild policy escape hatch"
      (lib.hasInfix "templGenerationPolicy = \"preBuild\"" (builtins.readFile ./modules/go-standard.nix))
      "policy hint in throw source"
    )
    # --- templ-freshness check ------------------------------------------------
    (assertCheck "enableTemplFreshnessCheck=false: no checks.templ-freshness" (
      !(psCfg.checks ? templ-freshness)
    ) "no checks.templ-freshness by default")
    (assertCheck "enableTemplFreshnessCheck=true + committed: checks.templ-freshness exists" (
      freshnessFreshCfg ? templ-freshness
    ) "checks.templ-freshness exists")
    (assertCheck "stale fixture: check evaluates (stale is a build-time failure)" (
      freshnessStaleCfg ? templ-freshness
    ) "checks.templ-freshness evaluates on stale input")
    (assertCheck "stale fixture: script carries the stale-detection mechanics" (lib.hasInfix
      "differs from templ generate output"
      (freshnessStaleCfg.templ-freshness.buildCommand or "")
    ) "stale echo + diff in buildCommand")
    (assertCheck "templCliPackage pins the freshness oracle" (
      freshnessPinnedCfg.templ-freshness.outPath != freshnessFreshCfg.templ-freshness.outPath
    ) "pinned CLI changes the check derivation")
    (assertCheck "enableTemplFreshnessCheck + preBuild policy throws at eval" (
      !freshnessPreBuildEval.success
    ) "eval throw")
    (assertCheck "preBuild throw message names the policy requirement" (
      !freshnessPreBuildEval.success
      && lib.hasInfix "requires templGenerationPolicy = \"committed\"" (
        builtins.readFile ./modules/go-standard.nix
      )
    ) "throw message content")
    (assertCheck "excludeSubModuleDirs rejects glob metacharacters at eval" (
      !badExcludeEval.success
      && lib.hasInfix "literal directory names" (builtins.readFile ./mkPreparedSource.nix)
    ) "eval throw naming the contract")
    # --- Behavioral: eval-time go.mod floor check ---
    (assertCheck "go.mod floor above toolchain throws at eval" (!lowFloorEval.success) "eval throw")
    (assertCheck "floor-check message names the requirement and both versions" (
      # The thrown message itself is unrecoverable via tryEval (Nix 2.34);
      # assert against the pure message builder the throw delegates to.
      let
        msg = pure.goModFloorMessage {
          floorStr = "1.26";
          toolchainVersion = "1.24.9";
          goPkgAttr = null;
        };
      in
      !lowFloorEval.success
      && lib.hasInfix "requires go 1.26" msg
      && lib.hasInfix "toolchain is 1.24.9" msg
    ) "message content")
    # --- Behavioral: stale goPkgAttr pin warning ---
    (assertCheck "stale pin: eval survives warning above floor; floor-check throws below it" (
      if olderMeetsFloor then stalePinEval.success else !stalePinEval.success
    ) "outcome matches floor interaction")
    # --- G2: per-package extraBuildAttrs ----------------------------------
    (assertCheck "packages.<name>.extraBuildAttrs option default is {}" (
      let
        testEval = lib.evalModules {
          modules = [
            flakePartsStub
            ./modules/go-standard.nix
            {
              go-standard = {
                pname = "test";
                vendorHash = null;
                packages.foo.subPackages = [ "." ];
              };
            }
          ];
          specialArgs = {
            inputs = gnhInputs;
            self = mockSelf;
          };
        };
      in
      testEval.config.go-standard.packages.foo.extraBuildAttrs or "MISSING" == { }
    ) "empty default")
    (assertCheck "G2: per-package extraBuildAttrs evaluates without error" (
      perPackageExtraCfg.packages ? worker
    ) "worker package exists")
    (assertCheck "G2: per-package override key flows through" (
      perPackageExtraCfg.packages.worker.passthru.g2test or "MISSING" == "per-pkg-override-works"
    ) "passthru value visible in worker package")
    (assertCheck "G2: per-package + top-level concat evaluates" (
      perPackageMergeCfg.packages ? worker
    ) "worker package with merged attrs exists")
    # --- Behavioral: function-of-pkgs extraBuildAttrs -------------------------
    (assertCheck "extraBuildAttrs fn form: default package evaluates" (
      fnExtraCfg.packages ? default
    ) "packages.default with fn extraBuildAttrs")
    (assertCheck "extraBuildAttrs fn form: attrs applied" (
      fnExtraCfg.packages.default.passthru.fntest or "MISSING" == "fn-form-works"
    ) "passthru value from fn form visible")
    (assertCheck
      "extraBuildAttrs fn form: per-package fn applies (overrides top-level fn for non-concat keys)"
      (
        fnExtraPkgCfg.packages ? worker
        && fnExtraPkgCfg.packages.worker.passthru.perpkg or "MISSING" == "fn-per-pkg"
      )
      "per-pkg fn form value visible in worker passthru"
    )
    (assertCheck "extraBuildAttrs fn form: pkgs derivations land in buildInputs" (
      let
        pkg = fnBuildInputsCfg.packages.default;
        buildInputs = pkg.buildInputs or pkg.drvAttrs.buildInputs or [ ];
        hasZlib = builtins.any (x: x.pname or x.name or "" == "zlib") buildInputs;
      in
      hasZlib
    ) "zlib from fn-form buildInputs")
    # --- Behavioral: enableTestCheck exposes checks.test ----------------------
    (assertCheck "enableTestCheck=false has no checks.test" (
      !(psCfg.checks ? test)
    ) "no checks.test by default")
    (assertCheck "enableTestCheck=true exposes checks.test" (
      enableTestCheckCfg.checks ? test
    ) "checks.test exists")
    # --- Behavioral: enableVendorHashCheck exposes checks.vendor-hash ----------
    (assertCheck "enableVendorHashCheck default is true" (cfg.enableVendorHashCheck == true) "true")
    (assertCheck "vendorHash=null has no checks.vendor-hash" (
      !(psCfg.checks ? vendor-hash)
    ) "no vendor-hash with committed vendor")
    (assertCheck "vendorHash set exposes checks.vendor-hash" (
      vendorHashCfg.checks ? vendor-hash
    ) "checks.vendor-hash exists")
    (assertCheck "enableVendorHashCheck=false disables the check" (
      !(vendorHashOffCfg.checks ? vendor-hash)
    ) "no vendor-hash when disabled")
    # --- Behavioral: vendorHashes per-system resolution ------------------------
    (assertCheck "vendorHashes entry for the current system wins" (
      vendorHashesCurrentCfg.packages.default.vendorHash
      == "sha256-CURRENTHASHAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
    ) "per-system hash used")
    (assertCheck "vendorHashes entries for other systems leave vendorHash" (
      vendorHashesOtherCfg.packages.default.vendorHash
      == "sha256-FALLBACKHASHAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
    ) "fallback hash used")
    (assertCheck "vendorHash=current-only (vendorHash null) exposes checks.vendor-hash" (
      vendorHashesOnlyCurrentCfg.checks ? vendor-hash
    ) "checks.vendor-hash exists")
    (assertCheck "vendorHashes only for other systems emits no checks.vendor-hash" (
      !(vendorHashesOnlyOtherCfg.checks ? vendor-hash)
    ) "no vendor-hash when effective hash is null")
    # --- Behavioral: devShellHook reaches both generated shells ---------------
    (assertCheck "devShellHook reaches devShells.default" (lib.hasInfix "shell-hook-ran" (
      shellHookCfg.devShells.default.shellHook or ""
    )) "hook text in default shell")
    (assertCheck "devShellHook reaches devShells.ci" (lib.hasInfix "shell-hook-ran" (
      shellHookCfg.devShells.ci.shellHook or ""
    )) "hook text in ci shell")
    (assertCheck "shellHook stays empty when devShellHook is unset" (
      (psCfg.devShells.default.shellHook or "") == ""
    ) "empty by default (mkShell always emits the attr)")
    # --- Behavioral: consumer apps override module defaults -------------------
    (assertCheck "consumer apps.test overrides the module mkDefault app" (
      (appsOverrideEval.config.apps.test.program or "MISSING") == "/consumer/override"
    ) "consumer program wins")
  ]
  ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
    # --- Behavioral: container (OCI image, nix2container) ----------------------
    # Linux-only outputs: on darwin pkgs the image never materializes, so
    # the whole enabled-path block is gated (the option-default asserts in
    # optionChecks above are pure config and stay universal).
    (assertCheck "container disabled emits no image package" (
      !(psCfg.packages ? test-project-image)
    ) "no test-project-image")
    (assertCheck "container disabled emits no image apps" (
      !(psCfg.apps ? test-project-image-load) && !(psCfg.apps ? test-project-image-push)
    ) "no image-load/push apps")
    (assertCheck "container disabled emits no structure check" (
      !(psCfg.checks ? container-structure)
    ) "no container-structure")
    (assertCheck "container enable emits packages.test-project-image" (
      containerCfg.packages ? test-project-image
    ) "test-project-image exists")
    (assertCheck "container default image name is registry/pname" (
      containerCfg.packages.test-project-image.imageArgs.name == "ghcr.io/larsartmann/test-project"
    ) "ghcr.io/larsartmann/test-project")
    (assertCheck "container default tag is null (content-hash)" (
      containerCfg.packages.test-project-image.imageArgs.tag == null
    ) "null")
    (assertCheck "container default entrypoint is /bin/pname" (
      containerCfg.packages.test-project-image.imageArgs.config.Entrypoint == [ "/bin/test-project" ]
    ) "[ /bin/test-project ]")
    (assertCheck "container entrypoint follows meta.mainProgram" (
      containerMainProgramCfg.packages.test-project-image.imageArgs.config.Entrypoint == [ "/bin/server" ]
    ) "[ /bin/server ]")
    (assertCheck "container extraPackages function form carries nixpkgs packages" (
      let
        roots = containerFnExtraPkgsCfg.packages.test-project-image.imageArgs.copyToRoot;
        imageRoot = builtins.head roots;
      in
      builtins.length roots == 1 && builtins.any (p: p.pname or null == "hello") imageRoot.paths
    ) "hello inside the image-root buildEnv")
    (assertCheck "container default user is distroless nonroot" (
      containerCfg.packages.test-project-image.imageArgs.config.User == "65532:65532"
    ) "65532:65532")
    (assertCheck "container default env carries SSL_CERT_FILE only" (
      containerCfg.packages.test-project-image.imageArgs.config.Env
      == [ "SSL_CERT_FILE=/etc/ssl/certs/ca-bundle.crt" ]
    ) "single sorted SSL_CERT_FILE entry")
    (assertCheck "container auto labels include title/version/source" (
      let
        labels = containerCfg.packages.test-project-image.imageArgs.config.Labels;
      in
      labels ? "org.opencontainers.image.title"
      && labels ? "org.opencontainers.image.version"
      && labels ? "org.opencontainers.image.source"
    ) "auto OCI labels present")
    (assertCheck "container default maxLayers is 20" (
      containerCfg.packages.test-project-image.imageArgs.maxLayers == 20
    ) "20")
    (assertCheck "container created defaults to the zero epoch" (
      containerCfg.packages.test-project-image.imageArgs.created == "0001-01-01T00:00:00Z"
    ) "0001-01-01T00:00:00Z")
    (assertCheck "container custom created round-trips verbatim (RFC3339Nano)" (
      containerCreatedCfg.packages.test-project-image.imageArgs.created
      == "2026-11-17T21:17:05.123456789Z"
    ) "fractional seconds preserved")
    (assertCheck "container initializeNixDatabase passthrough reaches buildImage" (
      containerNixDbCfg.packages.test-project-image.imageArgs.initializeNixDatabase == true
      && containerCfg.packages.test-project-image.imageArgs.initializeNixDatabase or false == false
    ) "true when set, false default")
    (assertCheck "container fromImage/fromImageEnv passthrough reaches buildImage" (
      containerFromImageCfg.packages.test-project-image.imageArgs.fromImage == mockSrc
      && containerFromImageCfg.packages.test-project-image.imageArgs.fromImageEnv == true
      && containerCfg.packages.test-project-image.imageArgs.fromImage or "unset" == null
      && containerCfg.packages.test-project-image.imageArgs.fromImageEnv or true == false
    ) "set when configured, null/false defaults")
    (assertCheck "container copyToRoot is non-empty" (
      builtins.length containerCfg.packages.test-project-image.imageArgs.copyToRoot > 0
    ) "at least the image root env")
    (assertCheck "container emits image-load app" (
      containerCfg.apps ? test-project-image-load
    ) "app exists")
    (assertCheck "container emits image-push app" (
      containerCfg.apps ? test-project-image-push
    ) "app exists")
    (assertCheck "container emits checks.container-structure derivation" (
      containerCfg.checks.container-structure ? outPath
    ) "derivation")
    (assertCheck "container meta carries the current platform" (
      containerCfg.packages.test-project-image.imageArgs.meta.platforms
      == [ pkgs.stdenv.hostPlatform.system ]
    ) "current system")
    (assertCheck "container registry override builds custom name" (
      containerOverrideCfg.packages.test-project-image.imageArgs.name
      == "registry.example.com/team/test-project"
    ) "registry.example.com/team/test-project")
    (assertCheck "container tag override wins" (
      containerOverrideCfg.packages.test-project-image.imageArgs.tag == "v1.2.3"
    ) "v1.2.3")
    (assertCheck "container entrypoint override wins" (
      containerOverrideCfg.packages.test-project-image.imageArgs.config.Entrypoint == [
        "/custom-entry"
        "arg"
      ]
    ) "custom entrypoint")
    (assertCheck "container cmd override reaches config" (
      containerOverrideCfg.packages.test-project-image.imageArgs.config.Cmd == [ "serve" ]
    ) "[ serve ]")
    (assertCheck "container user override reaches config" (
      containerOverrideCfg.packages.test-project-image.imageArgs.config.User == "1000:1000"
    ) "1000:1000")
    (assertCheck "container exposedPorts override reaches config" (
      builtins.attrNames containerOverrideCfg.packages.test-project-image.imageArgs.config.ExposedPorts
      == [ "9090/tcp" ]
    ) "[ 9090/tcp ]")
    (assertCheck "container env override wins over default and stays sorted" (
      containerOverrideCfg.packages.test-project-image.imageArgs.config.Env == [
        "APP_MODE=prod"
        "SSL_CERT_FILE=/custom/ca.crt"
      ]
    ) "APP_MODE then SSL_CERT_FILE")
    (assertCheck "container label override wins, extras ride along" (
      containerOverrideCfg.packages.test-project-image.imageArgs.config.Labels."org.opencontainers.image.title"
      == "custom-title"
      &&
        containerOverrideCfg.packages.test-project-image.imageArgs.config.Labels."com.example.extra"
        == "yes"
    ) "custom-title + com.example.extra")
    (assertCheck "container maxLayers override wins" (
      containerOverrideCfg.packages.test-project-image.imageArgs.maxLayers == 5
    ) "5")
    (assertCheck "container volumes provision dirs and ownership perms" (
      let
        args = containerOverrideCfg.packages.test-project-image.imageArgs;
        perm = builtins.head args.perms;
      in
      builtins.length args.perms == 1
      && perm.uid == 1000
      && perm.gid == 1000
      && perm.regex == "/data.*"
      && builtins.length args.copyToRoot == 2
    ) "one perms entry uid 1000, two copyToRoot roots")
    (assertCheck "container packageName selects the monorepo package" (
      containerMonorepoCfg.packages ? worker-image
      && containerMonorepoCfg.packages.worker-image.imageArgs.name == "ghcr.io/larsartmann/worker"
      && containerMonorepoCfg.packages.worker-image.imageArgs.config.Entrypoint == [ "/bin/worker" ]
    ) "worker image named and entrypoint /bin/worker")
    (assertCheck "container monorepo label description comes from the package" (
      containerMonorepoCfg.packages.worker-image.imageArgs.config.Labels."org.opencontainers.image.description"
      == "Worker binary"
    ) "Worker binary")
    (assertCheck "container invalid packageName throws at eval" (
      !(builtins.tryEval containerBadPkgCfg.packages.nope-image).success
    ) "eval error")
    (assertCheck "container enabled without backend throws at eval" (
      !(builtins.tryEval containerNoBackendCfg.packages.test-project-image).success
    ) "eval error")
  ]
  ++ [
    systemsOverrideCheck
    monorepoOverlayCheck
  ];

  allChecks = optionChecks ++ perSystemChecks ++ [ overlayCheck ] ++ additionalChecks;
in
{
  # Run all checks in a single derivation
  moduleTest = pkgs.runCommand "test-module-go-standard" { } ''
    ${builtins.concatStringsSep "\n" allChecks}

    echo ""
    echo "==========================================="
    echo "MODULE TESTS PASSED (${toString (builtins.length allChecks)} checks)"
    echo "==========================================="

    mkdir $out
    echo "all module tests passed" > $out/result.txt
    # Programmatic drift detection: consumers can diff this count between
    # go-nix-helpers revisions (e.g. "moduleTest assertions dropped from N").
    printf '%s' "${toString (builtins.length allChecks)}" > $out/assertion-count
  '';

  # Build-behavioral templ-freshness test: the FRESH fixture's check must
  # build green — proving templ generate runs hermetically in the sandbox
  # and the committed fixture is byte-fresh against the locked templ
  # (0.3.1020). The stale fixture's build-time failure path cannot be a
  # check (nix checks cannot expect failure); its eval-level and script
  # mechanics are asserted in moduleTest above and were verified by hand
  # once against the stale fixture.
  moduleTestTemplFreshness = freshnessFreshCfg.templ-freshness;

  # Behavioural completion-guard check: modules/completions.sh is sourced into
  # a builder the way postInstall sources it, with `installShellCompletion`
  # recorded instead of run, and asked to install from a fake binary that
  # answers `WORD SHELL` from files on disk. The failing legs are the two
  # defects the guard exists for: one script for every shell
  # (projects-management-automation, 2026-11-18 to 2026-12-31: fish printed a
  # syntax error at every start) and a script its own shell rejects.
  completionGuard =
    let
      # Answers `WORD SHELL` from files on disk and records every call.
      completionFake = pkgs.writeShellScript "fake-completion" ''
        echo "$1 $2" >> "$COMPLETION_DIR/calls"
        cat "$COMPLETION_DIR/$2"
      '';
    in
    pkgs.runCommand "test-module-completion-guard"
      {
        nativeBuildInputs = [
          pkgs.zsh
          pkgs.fish
          pkgs.diffutils
        ];
      }
      ''
        set -u
        installShellCompletion() { printf '%s\n' "$@" >> "$COMPLETION_DIR/installed"; }
        source ${./modules/completions.sh}

        FAKE="${completionFake}"
        export COMPLETION_DIR

        # leg NAME WORD EXPECTED_RC: the installer on the files of this directory.
        leg() {
          rc=0
          go_standard_install_completions "$FAKE" "$2" fake-name > "$COMPLETION_DIR/out" 2> "$COMPLETION_DIR/err" || rc=$?
          if [ "$rc" != "$3" ]; then
            echo "FAIL: $1 — expected rc $3, got $rc" >&2
            cat "$COMPLETION_DIR/err" >&2
            exit 1
          fi
          echo "PASS: $1 (rc $rc)"
        }
        # want NAME FILE TEXT / lack NAME FILE TEXT: FILE of this directory.
        want() {
          if ! grep -qF -- "$3" "$COMPLETION_DIR/$2"; then
            echo "FAIL: $1 — $2 lacks: $3" >&2
            exit 1
          fi
          echo "PASS: $1"
        }
        lack() {
          if grep -qF -- "$3" "$COMPLETION_DIR/$2" 2>/dev/null; then
            echo "FAIL: $1 — $2 names: $3" >&2
            exit 1
          fi
          echo "PASS: $1"
        }

        BASH_SCRIPT='_fake() { COMPREPLY=(one two); }; complete -F _fake fake-name'
        ZSH_SCRIPT='#compdef fake-name
        _fake() { _arguments "1:word:(one two)" }'
        FISH_SCRIPT='complete -c fake-name -a one two'

        # 1. flag style: three distinct scripts, each installed under its shell
        COMPLETION_DIR=$(mktemp -d)
        printf '%s\n' "$BASH_SCRIPT" > "$COMPLETION_DIR/bash"
        printf '%s\n' "$ZSH_SCRIPT" > "$COMPLETION_DIR/zsh"
        printf '%s\n' "$FISH_SCRIPT" > "$COMPLETION_DIR/fish"
        leg "flag style installs a good set" --completion 0
        want "flag style" calls "--completion bash"
        want "flag style" calls "--completion zsh"
        want "flag style" calls "--completion fish"
        # Each recorded line is one argument of installShellCompletion.
        want "flag style" installed "--cmd"
        want "flag style" installed "fake-name"
        want "flag style" installed "--bash"
        want "flag style" installed "--zsh"
        want "flag style" installed "--fish"
        bash_file=$(sed -n '/^--bash$/{n;p}' "$COMPLETION_DIR/installed")
        zsh_file=$(sed -n '/^--zsh$/{n;p}' "$COMPLETION_DIR/installed")
        fish_file=$(sed -n '/^--fish$/{n;p}' "$COMPLETION_DIR/installed")
        if cmp -s "$bash_file" "$COMPLETION_DIR/bash" && cmp -s "$zsh_file" "$COMPLETION_DIR/zsh" && cmp -s "$fish_file" "$COMPLETION_DIR/fish"; then
          echo "PASS: flag style installs the scripts unchanged"
        else
          echo "FAIL: an installed script differs from the one the binary wrote" >&2
          exit 1
        fi

        # 2. subcommand style: the word is passed as its own argument
        COMPLETION_DIR=$(mktemp -d)
        printf '%s\n' "$BASH_SCRIPT" > "$COMPLETION_DIR/bash"
        printf '%s\n' "$ZSH_SCRIPT" > "$COMPLETION_DIR/zsh"
        printf '%s\n' "$FISH_SCRIPT" > "$COMPLETION_DIR/fish"
        leg "subcommand style installs a good set" completion 0
        want "subcommand style" calls "completion fish"
        lack "subcommand style" calls "--completion"

        # 3. one script for every shell: the build fails, nothing is installed
        COMPLETION_DIR=$(mktemp -d)
        printf '%s\n' "$BASH_SCRIPT" > "$COMPLETION_DIR/bash"
        printf '%s\n' "$BASH_SCRIPT" > "$COMPLETION_DIR/zsh"
        printf '%s\n' "$BASH_SCRIPT" > "$COMPLETION_DIR/fish"
        leg "one script for every shell fails the build" --completion 1
        want "identical scripts" err "with the same text, so"
        want "identical scripts" err "ignores the shell name"
        lack "identical scripts" installed "--cmd"

        # 4. a script its own shell rejects: the build fails, nothing is installed
        #    (a bash case statement that is no copy of the bash script)
        COMPLETION_DIR=$(mktemp -d)
        printf '%s\n' "$BASH_SCRIPT" > "$COMPLETION_DIR/bash"
        printf '%s\n' "$ZSH_SCRIPT" > "$COMPLETION_DIR/zsh"
        printf 'case "$x" in\n    git)\n        echo one ;;\nesac\n' > "$COMPLETION_DIR/fish"
        leg "a script its shell rejects fails the build" --completion 1
        want "rejected script" err "wrote a script fish rejects:"
        want "rejected script" err "Fix the binary's fish completion"
        lack "rejected script" installed "--cmd"

        # 5. a shell the binary fails on is skipped with a warning
        COMPLETION_DIR=$(mktemp -d)
        printf '%s\n' "$BASH_SCRIPT" > "$COMPLETION_DIR/bash"
        printf '%s\n' "$FISH_SCRIPT" > "$COMPLETION_DIR/fish"
        leg "a shell the binary fails on is skipped" --completion 0
        lack "binary failure" installed "--zsh"
        want "binary failure" installed "--bash"
        want "binary failure" installed "--fish"
        want "binary failure" err "no zsh completion is installed"

        # 6. a shell the binary answers with nothing is skipped
        COMPLETION_DIR=$(mktemp -d)
        printf '%s\n' "$BASH_SCRIPT" > "$COMPLETION_DIR/bash"
        printf '%s\n' "$ZSH_SCRIPT" > "$COMPLETION_DIR/zsh"
        : > "$COMPLETION_DIR/fish"
        leg "a shell answered with nothing is skipped" --completion 0
        lack "empty answer" installed "--fish"
        want "empty answer" err "printed nothing"

        # 7. nothing for any shell installs nothing
        COMPLETION_DIR=$(mktemp -d)
        : > "$COMPLETION_DIR/bash"
        : > "$COMPLETION_DIR/zsh"
        : > "$COMPLETION_DIR/fish"
        leg "nothing for any shell installs nothing" --completion 0
        lack "nothing at all" installed "--cmd"
        want "nothing at all" err "no script for any shell"

        echo ""
        echo "==========================================="
        echo "COMPLETION GUARD PASSED"
        echo "==========================================="

        mkdir $out
      '';

  # Test enableOverlay=false removes overlay
  moduleTestNoOverlay =
    let
      eval = lib.evalModules {
        modules = [
          flakePartsStub
          ./modules/go-standard.nix
          {
            go-standard = {
              pname = "test-project";
              vendorHash = null;
              enableOverlay = false;
            };
          }
        ];
        specialArgs = {
          inputs = gnhInputs;
          self = mockSelf;
        };
      };
      rawOverlay = eval.config.flake.overlays.default or null;
      # When enableOverlay=false, mkIf wraps with condition=false
      # The overlay attr still exists but condition is false
      hasOverlay =
        if rawOverlay ? _type && rawOverlay._type == "if" then rawOverlay.condition else rawOverlay != null;
    in
    pkgs.runCommand "test-module-no-overlay" { } ''
      ${
        if !hasOverlay then
          "echo 'PASS: overlay not generated when enableOverlay=false'"
        else
          "echo 'FAIL: overlay still generated when enableOverlay=false' && exit 1"
      }

      echo "PASS: enableOverlay=false test passed"
      mkdir $out
    '';
}
