# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/),
and this project adheres to [Semantic Versioning](https://semver.org/).

This project's first tagged release is **0.1.0** (2026-11-18); everything
below through that section shipped before or with it.

## [Unreleased]

### Added

- `checks.completionGuard` (2026-12-31): runs `modules/completions.sh` the
  way `postInstall` sources it, against a fake binary, through seven legs
  (good flag-style and subcommand-style sets installed unchanged; one script
  for every shell refused; a script its shell rejects refused; a failing, an
  empty and an all-empty answer skipped). Three planted mutants are red.

### Changed

- `enableCompletions` fails closed (2026-12-31). `modules/completions.sh`,
  sourced by the package's `postInstall`, writes each shell's script to a
  file, parses it with the shell that loads it (`bash -n`, `zsh -f -n`,
  `fish --no-config -n`; `zsh` and `fish` join `nativeBuildInputs`) and fails
  the build when the binary answers two shells with the same text or when a
  shell rejects its script. A shell the binary fails on or answers with
  nothing is skipped with a warning instead of installing an empty file. The
  moduleTest assertion count is 243 (was 237).

- 2026-11-19 docs corpus completion: the docs-gates annotate gate drained
  358→0 (ratchet pin `.docs-gates.json` deleted — fleet default 0 is now the
  enforced state), ~800 inline verdicts applied across the archived status
  corpus, the planning corpus (5 MDs, ~640 rows) fully resolved and moved to
  `docs/planning/archived/` with resolution banners on both HTML snapshots,
  TODO_LIST purged of 41 DONE rows into this section, and the full battery
  green (freshness, audit-all, annotate, routing, cadence). Archive manifest:
  `docs/status/2026-11-19_01-58_docs-corpus-completion.md`.
- TODO_LIST purge (2026-11-19): T4 Migrate Tier B consumers to go-standard (KeyCountdown, StopTube, branching-flow, bank-sync, overview, BuildFlow) — G2 unblocks all — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T5 Migrate Tier C consumers off deprecated `mkGoFlake` (Standup-Killer, crush-daily) — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T64 Self-host: import `flakeModules.go-standard` in this repo's own flake.nix (dogfood gap — the dead `systems` option and missing `passthru.go` survived because the flake hand-rolls its outputs) — DONE (pre-2026-11-18)
- TODO_LIST purge (2026-11-19): T33 Wire `go-standard.systems` mapping verification into `test-module.nix` (the composite mapping is verified by CI + the 2026-09-25 consumer probe, but not by a module test) — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T34 Sweep consumers: GOEXPERIMENT boilerplate → `goExperiment` option; cobra repos → `completionStyle = "subcommand"` (7/10 Tier A repeat it; sbts's extraBuildAttrs GOEXPERIMENT included — its modBuildPhase override is already gone) — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T60 Re-run the consumer fleet audit with the auto-default + container option as checklist items (last full audit: 2026-08-11; also covers manual-GOPRIVATE cleanup) — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T65 Polish batch P21–P26 from the 2026-09-25 CI-green plan: vendored-from revision marker in `check-rows.py`, docs-gates extension to `docs/planning`+`docs/reviews`, nix-health dirty-tree warning + dashboard canary line, E2 derivation-level red proof + pandoc strikethrough check, devShell `go` passthru parity, moduleTest assertion-count emission, goModFloorMessage malformed-input tests, `workflow_dispatch` flake-check target, old-nixpkgs pin refresh policy — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T61 (repo: SKILLS) nix-private-go-repos skill: monorepo + private deps interaction guidance (per-package `extraBuildAttrs` × `deps`) — DONE
- TODO_LIST purge (2026-11-19): T62 (repo: SKILLS) shellcheck as a pre-commit check for shell scripts in skills (`list-private-deps.sh` class) — DONE
- TODO_LIST purge (2026-11-19): T63 (repo: crush-config) export the generalized lessons to `references/lessons.md`: toString-bools, tryEval messages, `or` precedence, piped-exit-codes — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T66 Inspect `origin/systemnix-vn-version-fix` (contents, creator; delete if dead) — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T67 Decompose CI run 44059828196 (2026-11-17 09:54, ALL jobs failed — infra vs real) — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T69 View the 3 unopened 2026-0* snapshots (review HTML, feedback, postmortem) + trash the `result` symlink — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T70 Concurrent-actor detector: pre-final check that no file outside the session's edit set changed (mtime scan) — the 2026-11-17 formatter incident bit twice — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T71 Heading-mode canon: teach annotate.go a `### 1.` heading-item mode (or codify "headings stay bare" in the docs-health skill) so 08-12-shape files need no silent judgment call — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T68 Upstream the ROUTED-arrow row classification to the docs-gates repo, then re-vendor `check-rows.py` cleanly — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T35 docs/flake-patterns.md: container pattern + anti-patterns (Dockerfile, dockerTools for shipping) — DONE
- TODO_LIST purge (2026-11-19): T36 docs/architecture.d2 + svg: add container.nix component — DONE
- TODO_LIST purge (2026-11-19): T37 docs/consumer-audit-checklist.md: add container section — DONE
- TODO_LIST purge (2026-11-19): T38 scripts/dashboard.sh: container column across fleet — DONE
- TODO_LIST purge (2026-11-19): T39 Structure check: richer mismatch diff (jq-driven localization instead of dumping both configs) — DONE
- TODO_LIST purge (2026-11-19): T40 Test custom `created` round-trip (RFC3339Nano edge) — DONE
- TODO_LIST purge (2026-11-19): T41 Multi-arch manifest app: merge per-system images into one tag (skopeo copy --all) — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T42 `container.fromImage` (distroless base) via n2c fromImage/pullImageFromManifest — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T43 `container.initializeNixDatabase` passthrough (CI images) — DONE
- TODO_LIST purge (2026-11-19): T44 Tag strategy knob docs: content-hash vs `self.rev`-derived default — DONE
- TODO_LIST purge (2026-11-19): T45 README section on registry auth (docker login / skopeo) for image-push — DONE
- TODO_LIST purge (2026-11-19): T46 GHCR push workflow template (consumer CI) using the image-push app; include a Forgejo-remote doc example in the migration guide — DONE
- TODO_LIST purge (2026-11-19): T47 PapDashboard pilot: merge `oci-go-standard-pilot` branch + relock go-nix-helpers (branch verified via path override 2026-11-17) — DONE 2026-11-17
- TODO_LIST purge (2026-11-19): T48 KeyHolderAI migration to `container` option — DONE 2026-11-17
- TODO_LIST purge (2026-11-19): T49 standard-bug-tracking-schema migration to `container` option — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T50 bank-sync: adopt go-standard (deps audit; mkPreparedSource already hand-wired) — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T52 Fleet sweep: delete every remaining hand-rolled dockerTools block — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T53 nix-private-go-repos skill: note that image push works with private deps (deps live in layers) — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T54 Local aarch64-linux containerSmoke build (emulation) before CI sees it — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T55 Review GH Actions runtime delta from containerSmoke (Go build per OS) — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T56 CI + local parity: assert `nix flake check --all-systems --no-build` and wrap `shellcheck scripts/*.sh` into one ci-parity script/check (catches darwin eval gaps + the two CI-only gates locally) — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T57 Post-push consumer audit: `nix flake update` sweeps (nix2container lands transitively in locks) — DONE 2026-11-18
- TODO_LIST purge (2026-11-19): T58 Document the nix2container lock pin (rev `42d1df94`, 2026-10-30) in a doc note — DONE
- TODO_LIST purge (2026-11-19): T59 Document the Nix 2.34 tryEval message-free assert helper pattern (never assert on thrown message text) — DONE
- TODO_LIST purge (2026-11-19): Cut first tagged release (v0.1.0) — DONE

### Removed

- `mkGoFlake.nix`, the `lib.mkGoFlake` export, and the deprecated
  `go-flake-parts` template — the v0.1.0 removal contract. Last live
  consumer (ucr-archive) migrated to `flakeModules.go-standard` pinned at
  the tag; flake-check structural output no longer asserts `lib.mkGoFlake`
  (moduleTest 237 checks).

### Fixed

- `enableCompletions` installed whatever the binary printed (found 2026-12-31).
  The three scripts were each piped through `|| true` into
  `installShellCompletion`, so a binary that answered every shell with its
  bash script installed that script as its zsh and fish completion:
  projects-management-automation, whose hand-written `completion` command
  read only a `--shell` flag once the 2026-11-18 T34 sweep switched it to
  `completionStyle = "subcommand"`, and fish printed `Unexpected ')' found,
  expecting '}'` at every start for six weeks. The installer now parses each
  script with its own shell and fails the build (see Changed).
- moduleTest compared `CGO_ENABLED` with the string `"0"`; nixpkgs'
  `buildGoModule` coerces the env value to an int (`lib.toInt`), so that
  assertion was red at HEAD and stopped the run before every assertion after
  it. Read with `toString` now (2026-12-31).
- `moduleTestTemplFreshness` was red since Dependabot's 2026-12-27 bump: the
  committed fixture `test-assets/mock-templ-committed/web/home_templ.go`
  carried templ v0.3.1020's header while the gate regenerates with
  `pkgs.templ` (v0.3.1118). Regenerated with that generator and committed
  (2026-12-31); the gate's own ritual, no change to the gate.

## [0.1.0] - 2026-11-18

First tagged release. Consumed as a Nix flake (git ref or tag), not a Go
module — pin with `url = "git+ssh://git@github.com/LarsArtmann/go-nix-helpers?ref=v0.1.0"`
or `github:LarsArtmann/go-nix-helpers/v0.1.0`.

### Added

- `go-standard.enableUpdateVendorHashApp` (bool, default true) — emits
  `apps.update-vendor-hash`: one command for the vendorHash dance (build,
  parse `got:`, substitute into flake.nix, re-verify). Substitution targets
  the OLD hash value, so sibling FOD lines are never corrupted; only for
  flat `vendorHash` + a Go module. Promotes bank-sync's private pattern.
- `go-standard.templCliPackage` (nullOr package) — ONE templ CLI pin
  consumed by the package build, devShells, AND treefmt (`templ.package`),
  replacing per-consumer `pkgs.templ` overrides at three call sites. When
  null, `pkgs.templ` is used as before.
- `go-standard.container.fromImage` (nullOr path) + `container.fromImageEnv`
  (bool) — layered images over a base (e.g. a distroless base with extra
  data), passed through to nix2container `buildImage`; only the base
  config.Env carries over (n2c limitation at the pinned rev 42d1df94).
- **shfmt canon pin** — the module now sets `shfmt.indent_size = 2` and
  `shfmt.simplify = true` explicitly. treefmt-nix 0ba5d672 (2026-11-18)
  flipped its own defaults to tab indent + no simplify; without the pin, a
  plain `nix flake update` would have re-indented every consumer's shell
  scripts fleet-wide. Formatting is now lock-independent (moduleTest
  asserts both settings).

- **OCI container image support** — `go-standard.container` (17-key submodule:
  enable, packageName, registry, imageName, tag, entrypoint, cmd, user,
  exposedPorts, volumes, env, labels, extraPackages, pathsToLink, maxLayers,
  created, nix2container): one config block ships a true-OCI nix2container
  image with no Dockerfile and no docker daemon. Emits (Linux-only)
  `packages.<package>-image`, daemon-less `apps.<package>-image-load` /
  `-image-push` (skopeo `nix:` transport), and `checks.container-structure`
  (jq gate over image.json: non-root user, entrypoint, labels, arch, layers,
  config equality). Superb defaults: non-root `65532:65532`, cacert +
  `SSL_CERT_FILE`, auto `org.opencontainers.image.*` labels,
  `/bin/<mainProgram>` entrypoint, volumes pre-created with the right
  ownership, content-hash tag + zero-epoch `created` (byte-reproducible),
  `maxLayers = 20`. nix2container is bundled by the composite module —
  consumers stay at 3 inputs. The registry defaults to
  `ghcr.io/larsartmann` (owner-confirmed 2026-11-17); Forgejo-remote projects
  override `container.registry` or use a registry-less `imageName` (the git
  remote is invisible to Nix eval, so the choice is explicit). Backed by
  `container.nix` (mkImageConfig, envList, mkVolumeDirs, mkContainerImage,
  mkContainerStructureCheck), 43 container assertions in moduleTest, and
  `checks.containerSmoke` which exercises the REAL nix2container Go binary
  end-to-end. Piloted on PapDashboard (branch `oci-go-standard-pilot`,
  verified via `--override-input`).
- `go-standard.container.extraPackages` accepts a `pkgs: list` function in
  addition to a static package list (mirrors `extraBuildAttrs`) — the
  flake-parts top level has no `pkgs` in scope, so `[ pkgs.busybox ]`
  could never eval there.

### Fixed

- `mkPreparedSource`: dep copies are sanitized after `chmod -R u+w` — stray
  `result` / `result-*` symlinks (nix build links inside a dependency
  checkout) are deleted from `_local_deps/` before the tree is imported.
  Left in place they poison the prepared source with store paths and can
  break the sandboxed build (2026-10-05 incident class). Regression-tested
  in `test.nix` (mockDep plants dangling `result`/`result-2` links).
- **Empty-bin guard** — when `subPackages` matches a non-main package,
  `go install` silently installs nothing; the build now fails up front
  with a fix recipe instead of tripping cryptically later.
- **Scrubbed `apps.<name>` descriptions** — `mkApp` previously interpolated
  a raw `meta.description` into an app; multi-line or store-path-bearing
  descriptions produced broken/garbage app metadata (the bank-sync crash
  class). Descriptions are now newline-flattened, store-path-free, and
  truncated at 100 chars, falling back to `"nix run .#<name>"`.

- Red master CI (every push since ≥2026-10-30): chronic shellcheck SC2016 in
  `nix-lint.sh`, a darwin-leg-only `vendorHashes` test hardcoding
  `x86_64-linux` (configs now keyed off `pkgs.stdenv.hostPlatform.system`),
  and shfmt tab-drift on five scripts (swept in twice by the auto-commit
  daemon while a concurrent session re-indented them; treefmt format is the
  canon and is restored each time). A stray 1.9MB `mock-go-project` build
  artifact the daemon committed into `test-assets/` was evicted and
  gitignored.
- `container.entrypoint` / `container.packageName` documentation drift — man
  page, option description, and README now all document the
  `meta.mainProgram`-aware default (`[ "/bin/<mainProgram>" ]`) instead of
  three different stories.

- `mkPreparedSource`: a `publicDeps` entry with the BASE path now also
  excludes NESTED sub-modules (`base/command/v4`, `base/htmx`) from
  private-dep validation, not just the exact path and `/vN` variants.
  Monorepo members inherit the base repo's visibility, so a new public
  sub-module entering indirect requires no longer re-trips "private
  modules without local replace" (the go-cqrs-lite trap). The match
  stays slash-anchored (`base-other` never matches). Tradeoff: a
  genuinely private sub-module under a listed base is also excluded —
  mixed-visibility monorepos must keep such members covered by an
  explicit replace.

### Added

- `go-standard.vendorHashes` (attrsOf str, default `{}`): per-system vendor
  hash overrides. An entry for the system being built wins over
  `vendorHash`; other systems keep the fallback. For FODs that hash
  differently per platform (typically `proxyVendor` builds whose proxy
  layout embeds platform-specific module sets — the gogenfilter darwin
  case). The `vendor-hash` check and the placeholder warning follow the
  effective per-system hash.
- `go-standard.enableTemplFreshnessCheck` (default `false`): generates
  `checks.templ-freshness`, a regenerate-and-diff gate that copies the full
  source, runs `templ generate` with the nixpkgs-pinned templ, and fails
  with a unified diff when any committed `*_templ.go` no longer matches the
  generator output. Complements `templ-committed` (existence) with content
  freshness: a `.templ` edit or templ bump whose regeneration was never
  committed now fails `nix flake check`. Requires
  `templGenerationPolicy = "committed"`; enabling under `preBuild` throws
  at eval. Fleet remediation C9 (14 templ repos queued to adopt).
- `go-standard.extraBuildAttrs` (top level and per `packages.<name>` entry)
  now accepts a function `pkgs: attrs` in addition to a static attrset,
  evaluated with the perSystem `pkgs` at render time. Unblocks consumers
  that need perSystem-built derivations in their build (nsfw-classifier's
  onnxruntime-go `buildInputs` + wrapper class — previously impossible
  with the static `types.attrs`). Discovered migrating nsfw (fleet
  remediation; the blocker was documented as an upstream API gap).
- `go-standard.templGenerationPolicy` (`"committed"` default, or
  `"preBuild"`): repos that regenerate `*_templ.go` at build time
  (gitignored generated files, `templ generate` in preBuild — the Zlota44
  pattern) were unmigratable — the eval-time templ-committed check threw
  on every missing sibling with advice that is wrong for them. The
  `"preBuild"` policy skips the check; the throw message now points at
  the escape hatch. Discovered migrating Zlota44 (fleet remediation U6).
- `go-standard.devShellHook` (default `""`): shell script run when
  entering the generated devShells (default and ci) — completes the
  devShellExtraPackages/shellExtraEnv trio for consumers that need an
  entry-time environment probe (e.g. nsfw-classifier's dead
  /mnt/buildcache cache redirect) without redefining the whole shell.
- `apps.default`/`test`/`lint`/`fmt` are now `lib.mkDefault`: a
  consumer's own richer app under the same name (e.g. a test app that
  runs `templ generate` first or covers a second Go module) wins
  naturally instead of colliding with the module's definition.
- `lib.mkSecretTokens prefix: entries` (telephony `fsSecrets`
  extraction): derives a `@PREFIX_ID@` placeholder-token table from
  `{ file, target }` entries for systemd LoadCredential splicing;
  derived-token collisions throw. Unit-tested (derivation, hyphens,
  case-collision throw).
- `lib.evalLockGuards` + `go-standard.enableLockGuards` (default false,
  nix-email `allEvalGuards` extraction): eval-time flake.lock guards —
  registry-tarball trap on the nixpkgs original, optional fleet-pin
  rev equality, `follows`-shape checks. Guards fire on every
  outputs-forcing command; forced through generated packages.
  Unit-tested with injected drift (all three regressions throw).
- `go-standard.enableVendorHashCheck` (default `true`): new
  `checks.vendor-hash` derivation whose string context forces the
  goModules fixed-output derivation to realize, so a vendorHash that
  drifted from go.mod/go.sum fails `nix flake check` with a plain hash
  mismatch BEFORE any Go code compiles. Auto-disabled when
  `vendorHash` is null (committed vendor/ — no FOD to realize). Every
  consumer inherits the gate for free; pattern proven in the fleet
  remediation (branching-flow) and dry-run-verified in Phase V.

### Fixed

- `go-standard.systems` was documented but never wired — flake-parts' own
  default system list silently won, so consumers with `x86_64-darwin`
  inherited a system nixpkgs 26.11 dropped (surfacing as "incompatible
  system" warnings on every `nix flake check`). The composite module now
  maps `go-standard.systems` onto flake-parts' `systems`; verified with a
  consumer probe (outputs generated exactly for the configured set). This
  repo's own flake also drops `x86_64-darwin` from its system list.
- `cgoEnabled = false` was a silent no-op: the option used Nix's `toString`
  on booleans, and `toString false` is `""` — which Go treats as unset,
  leaving cgo enabled. CGO_ENABLED now uses Go's canonical `0`/`1` values.
- Tier A fleet build-verification completed 10/10 (go-localsync,
  project-meta, oxlint-auto-configure, project-dependency-graph,
  golangci-lint-auto-configure, go-humanize-linter, standard-bug-tracking-schema
  this pass; erraudit, PMA, go-auto-upgrade earlier): all eval+build green
  with vendorHash intact under the goPkgAttr auto-default. The sbts build
  additionally shed its hand-rolled modBuildPhase (templ generate + tidy +
  vendor), gained publicDeps entries for go-etag's sub-modules, and bumped
  go-nix-helpers to a437284 — its go.mod floor (1.27.1) had outgrown the
  previously locked rev's go_1_26 resolution.
- Completions `postInstall` comment hardcoded `--completion` regardless of
  `completionStyle` (misleading in build logs and tripping style tests);
  now interpolates the configured completion word.
- 8 moduleTest assertions shipped never-green while the build host was down
  (written against imagined behavior): wrong warning-text expectations,
  assertions on `env` after `mkDerivation` consumes it, and message-content
  checks via `toString` of tryEval-captured errors — which is always `""`
  on Nix 2.34. Rewritten against real observables (flattened derivation
  attrs, the pure floor-message builder, throw-site source text). Suites
  now honestly green: moduleTest 139 assertions, pureFunctions 61 checks.
- Module-generated apps (`go-standard` and `mkGoFlake`: `default`, `test`,
  `lint`, `fmt`, `extraPackages` apps) carried no `meta.description`, so
  every consumer repo got an
  `app 'apps.<system>.<name>' lacks attribute 'meta.description'` warning
  per app per system on `nix flake check`. All generated apps now carry
  descriptions (derived from the app name and command for shell apps,
  pname-based for `default`); verified on a consumer probe: 12 warnings →
  0 with `--override-input` against the local checkout.

### Added

- `passthru.go` on module packages — the resolved Go toolchain is exposed
  explicitly (`nix eval .#default.go.version`) instead of relying on the
  implicit derivation attr; consumer passthru keys are preserved.
- Old-nixpkgs CI matrix job (`old-nixpkgs-module-test`) — builds moduleTest
  against a pinned 2026-06 nixpkgs (go_1_26 era, no go_1_27), proving the
  goPkgAttr auto-default degrades gracefully and the floor check throws
  for stale pins below the consumer's go.mod floor. Verified locally on
  both pins before wiring.
- `checks.docsAnnotations` — docs-health annotate discipline enforced by
  `nix flake check`: gate 1 requires every archived status report to carry
  at least one strikethrough resolution; gate 2 (vendored `check-rows.py`
  with upstream attribution) fails on tables mixing struck and unstruck
  rows. Guard-the-guard verified red on planted defects; two informational
  sections carry explicit "intentionally bare" exemption notes.
- Stale `goPkgAttr` pin warning — pinning a real but non-newest go_1_XX
  branch traces an informational warning naming the newest branch. Decision
  logic lives in `pure-functions.staleGoAttrName` (6 property tests).
- `lib.newestGoAttr` — newest go_1_XX branch of this flake's nixpkgs pin;
  `dashboard.sh` derives GO_LATEST from it (last manual-bump site removed).
- `scripts/nix-health.sh` — pre-flight canary for local verification
  batches: binfmt-mount presence vs nix.conf references, daemon reachability
  and age, auto-GC threshold exposure, store headroom. Born from the
  2026-09-25 host incident where a daemon restart silently broke every
  local build for hours.
- Eval-time go.mod floor check — the module reads the consumer's root go.mod
  and throws when its `go` directive exceeds the resolved toolchain
  (GOTOOLCHAIN=local makes that a guaranteed build failure). The message
  (pure, test-assertable `goModFloorMessage`) names both versions and three
  fixes (goPkgAttr pin, goTarball pair, nixpkgs update). Comparison is
  numeric per component with longer-list-wins prefix semantics, matching Go
  ("1.27" < "1.27.1"); version suffixes from custom overrides
  ("1.26.4-custom") are tolerated.
- `goExperiment` (nullOr str), `cgoEnabled` (nullOr bool), and
  `completionStyle` (enum flag/subcommand) options. `goExperiment`/`cgoEnabled`
  set GOEXPERIMENT/CGO_ENABLED in both the package build env and devShells
  (null = unset; consumer `extraBuildAttrs.env` keys are preserved,
  `shellExtraEnv` still wins in shells). `completionStyle` switches
  enableCompletions between urfave/cli `--completion <shell>` (default) and
  cobra `completion <shell>`. Module options now 44; covered by defaults +
  propagation tests (build env, devShell, postInstall invocation).
- `checks.templFixtureGuard` — fails `nix flake check` when generated
  `*_templ.go` files become tracked under `test-assets/mock-templ-missing-generated/`
  (the auto-commit daemon re-added them once and turned `moduleTest` red; the
  guard turns that failure mode into a named, actionable error). Verified red
  with a staged fixture file and green after removal.
- `pure-functions.goBaseFrom` — single declaration site for toolchain
  resolution (`goPkgAttr` pin, auto newest branch, `pkgs.go` fallback, go.dev
  tarball with version-suffixed patch swap, `goPkgOverride` hook); replaces
  the split-brain blocks in `modules/go-standard.nix` and `mkGoFlake.nix`
  (mkGoFlake gains the tarball patch swap it was missing). 9 property tests
  with stub `pkgs` attrsets; pureFunctions now 50 checks.
- `requireDeps` module coverage — default `{}`, forwarding into
  mkPreparedSource postPatch, and a sibling-module dedup case in `test.nix`
  Test 5 (plain `codec` injected exactly once despite `codec/v2` already in
  go.mod). moduleTest now 123 assertions.
- `goPkgAttr` auto-default fleet verification — 3 real consumers (erraudit,
  projects-management-automation, go-auto-upgrade) eval- AND build-verified
  against master; vendorHash intact everywhere. 14 repos' redundant
  `goPkgAttr = "go_1_27"` pins removed after proving no consumer nixpkgs
  carries a newer `go_1_XX` branch (resolution is toolchain-neutral).
- `goTarballVersion` / `goTarballHash` options — build the Go toolchain from
  the go.dev source tarball (`go<version>.src.tar.gz`) when the consumer's
  go.mod floor is newer than the newest nixpkgs `go_1_XX` branch and
  `GOTOOLCHAIN=local` forbids toolchain downloads (`58f7257`). Version-suffixed
  patches are swapped correctly when the tarball version outruns nixpkgs' Go
  (`19fc8e5`).
- Integration Test 8 (in-tree, tab-indented `replace` stripping) and Test 9
  (pseudo-version normalization) in `test.nix` — 9 scenarios total.
- `.github/dependabot.yml` — weekly `gomod` updates for the three `test-assets`
  mock projects plus `github-actions` updates.
- `checks.templ-committed` (eval-time) — throws at `nix flake check` when any
  `.templ` file in the flake source lacks its `*_templ.go` sibling. Nix builds
  vendor the source without running `templ generate`, so an untracked
  generated file breaks the build with `undefined: someFragment`. The flake
  source contains only tracked files, so the walk sees exactly the committed
  set. Zero cost for repos without `.templ` files. Covered by 3 module tests.
- `requireDeps` option (default: `{}`) — passes manually injected require
  lines to mkPreparedSource. Needed when sub-modules have explicit version
  requirements not present in go.mod (e.g. PMA's project-discovery-sdk
  sub-modules). Unblocks projects-management-automation migration.
- Migration guide: common migration patterns section — GOEXPERIMENT recipe,
  proxyVendor warning, cobra completions workaround, requireDeps for
  sub-module pins, custom apps with mkForce, dual treefmt setup.
- All 10 Tier A consumer repos migrated to go-standard: go-localsync,
  erraudit, project-meta, oxlint-auto-configure, project-dependency-graph,
  golangci-lint-auto-configure, go-humanize-linter,
  projects-management-automation, standard-bug-tracking-schema,
  go-auto-upgrade. Average flake.nix reduction: 45%. All eval-verified.
- 4 module adopters cleaned (removed dead `systems`/`treefmt-nix` inputs):
  lean-business-plan, storbi, template-arch-lint, terraform-diagrams-aggregator.
- `enableTestCheck` option (default: false) — generates `checks.test`, a
  hermetic derivation that forces `go test` regardless of `enableCheck`.
  Use when skipping tests during normal builds but running them in CI.
- **G2: per-package `extraBuildAttrs`** in the monorepo `packages` submodule.
  Each entry can now carry its own `extraBuildAttrs` for per-binary
  customization (ldflags, build inputs, phases). Same concatenation semantics
  as the top-level `extraBuildAttrs`. Unblocks StopTube, browser-history,
  BuildFlow, go-structure-linter migration.
- `templateEval` check — evaluates the go-standard template's `outputs`
  function with mock inputs to catch unbound-variable bugs (the class of bug
  fixed in `26b7620` that went undetected since `9471741`).
- `docs/consumer-audit-checklist.md` — systematic criteria for auditing
  downstream consumers: module adoption, input minimalism, private deps wiring,
  redundant override detection, verification commands, and a quick triage
  script for fast first-pass assessment.
- `docs/status/2026-08-10_11-02_consumer-fleet-audit.md` — full audit of all
  34 consumer repos: migration tiers, systemic findings, module gaps, and
  per-repo recommendations.
- `goPkgOverride` option — function applied to the Go package from
  `goPkgAttr`, enabling custom toolchains (e.g. newer patch version than
  nixpkgs ships) without changing the attribute name.
- `lintAsCheck` option (default: false) — also exposes golangci-lint as a
  `checks.lint` derivation (hermetic, for `nix flake check`-driven CI), in
  addition to the `apps.lint` app.
- `LICENSE` file (MIT) with copyright Lars Artmann.
- GitHub Actions CI workflow (`.github/workflows/ci.yml`) with format check,
  integration tests, and module tests.
- `.github/ISSUE_TEMPLATE/bug_report.md` and `feature_request.md`.
- `.github/PULL_REQUEST_TEMPLATE.md` with testing and docs checklist.
- `.github/CODEOWNERS`.
- `CONTRIBUTING.md` with development setup, testing, code style, and PR guide.
- `docs/migration-guide.md` covering mkGoFlake, go-flake-parts, and manual
  mkPreparedSource migration to go-standard.
- `docs/architecture.d2` and `docs/architecture.svg` — visual overview of the
  module flow from consumer inputs to flake outputs.
- README FAQ / Troubleshooting section covering SSH errors, vendorHash
  mismatches, GOPRIVATE issues, and validation errors.
- README architecture diagram section with inlined SVG.
- README monorepo usage example.
- `enableCheck` option to control `doCheck` in `buildGoModule` (default: true).
- `enableOverlay` option to toggle `flake.overlays.default` generation
  (default: true).
- `buildFlags` option for passing build tags to `go build` (default: []).
- `version` option to override git-derived version (default: self.rev or "dev").
- `enableGolangciLint` toggle to conditionally include golangci-lint in
  devShells and the lint app (default: true).
- `enableGofumpt` and `enableGoimports` toggles in treefmt programs
  (default: true for both).
- `enableCompletions` option to install shell completions for the default
  binary (default: false). Requires cobra/urfave/cli — emits a clear warning
  if the binary does not support `--completion`. The completion check uses
  `timeout 10` to prevent hanging binaries from blocking the build.
- `privateGlobPattern` option to `go-standard` — makes the GOPRIVATE glob
  pattern configurable for non-LarsArtmann consumers (default: LarsArtmann
  globs). Backward compatible.
- `publicDeps` parameter to `mkPreparedSource` — list of module paths to
  exclude from private validation, solving the false-positive where public
  LarsArtmann repos are served by `proxy.golang.org` but match the private
  dep pattern. Forwarded through `go-standard` and `mkGoFlake.nix`.
  NOTE: `publicDeps` only affects validation, NOT GOPRIVATE.
- `publicDepsTest` in `test.nix` — integration test verifying that a public
  repo listed in `publicDeps` is not flagged as missing by validation.
- Monorepo support via `packages` option — generates separate `buildGoModule`
  per entry with shared source/vendor hash, separate apps and overlay entries.
- `fmt` app (`nix run .#fmt`) as a treefmt wrapper convenience.
- `systems` option to the go-standard module — no longer hardcoded; defaults
  to the standard 4-system list but can be overridden per consumer.
- `test-module.nix` — module-level test suite with 74 assertions covering
  option existence, types, defaults, perSystem outputs, overlay conditional
  generation, monorepo packages/apps, toggle defaults, version override,
  `publicDeps` exclusion, `privateDepPattern` default, `privateGlobPattern`
  default + custom value, nativeBuildInputs concatenation proof, and
  `extraMeta` propagation.
  Wired as `checks.moduleTest` and `checks.moduleTestNoOverlay`.
- Man pages: `docs/man/go-standard.5` and `docs/man/mkPreparedSource.5`
  documenting all options and parameters. Wired into `devShells.default` via
  a `manPages` derivation that installs `.5` files to `share/man/man5/`.
- Dynamic CI badge in README (replaces static shields.io badge).
- MIT license badge in README.
- `FEATURES.md`, `TODO_LIST.md`, `ROADMAP.md`, and `CHANGELOG.md` to document
  feature inventory, actionable work, long-term direction, and release history.
- `mkPreparedSource.nix` — shared helper that copies flake-input Go deps into
  `_local_deps/` and injects `replace` directives for Nix sandbox builds
  (`775a540`).
- Recursive sub-module auto-discovery; scans dep sources at any depth and skips
  `example`/`examples`/`testdata`/`vendor`/`.git`/`node_modules` directories
  (`befd406`, `7fdb95c`).
- Build-time validation that every private `require` in `go.mod` has a matching
  `replace` directive, producing a clear error instead of the cryptic SSH proxy
  failure (`befd406`).
- `/v2+` major-version suffix handling in `mkPreparedSource` so repos like
  `go-filewatcher/v2` unpack to `_local_deps/go-filewatcher` rather than
  `_local_deps/v2` (`532752a`).
- `/vN` suffix handling in `subModules` replace directives: the version suffix
  is stripped from the local directory path while kept in the module path
  (`7b69382`).
- Generic stale local-replace stripping covering absolute (`/...`), relative
  (`./...`), and sibling (`../...`) paths (`7fdb95c`).
- `go-standard.nix` flake-parts module for one-line adoption via
  `imports = [ inputs.go-nix-helpers.flakeModules.go-standard ]`
  (`3c9426a`, `121eb91`).
- Composite `flakeModules.go-standard` that bundles `treefmt-nix` internally,
  reducing required consumer inputs from five to three
  (`927c924`, `9471741`).
- Self-hosting `flake.nix` with `nix flake check`, `nix fmt`, devShell, lint
  dashboard apps, and `flake.lib.mkPreparedSource` export (`3c22ce4`).
- Integration test suite in `test.nix` covering auto-discovery, explicit-only
  sub-modules, validation of missing deps, publicDeps exclusion, requireDeps
  dedup, and multi-deps monorepo simulation (6 scenarios) (`befd406`, `a31fec9`).
- `scripts/dashboard.sh` for flake-status overview across projects
  (`bc2dfb1`).
- `scripts/nix-lint.sh` for linting `flake.nix` files (`dbb76a0`).
- `scripts/generate-flake.sh` for bootstrapping new Go projects from the
  template (`670b5b6`).
- `templates/go-standard/flake.nix` minimal 3-input template and
  `templates/go-flake-parts/flake.nix` full manual template (`9ebf00d`).
- `docs/flake-patterns.md` and `docs/flake-standard.md` pattern references
  (`dbb76a0`, `d740b3b`).
- `docs/ci-workflow.yml` drop-in GitHub Actions workflow for consumers
  (`dbb76a0`).
- `GOTOOLCHAIN = "local"` set by default in all devShells to prevent Go from
  downloading newer toolchains. Override via `shellExtraEnv.GOTOOLCHAIN`.
- `enableShfmt` option to `go-standard` — enables shell script formatting via
  shfmt in treefmt programs (default: false). Enabled by default in this
  repo's own treefmt config.
- `vendorHash` placeholder detection in `go-standard` — emits a
  `builtins.trace` warning at evaluation time when `vendorHash` matches the
  `sha256-AAA...` placeholder pattern, prompting the consumer to set the
  real hash after the first build.
- `pure-functions.nix` — extracted `stripVersionSuffix` and `repoName` from
  `mkPreparedSource.nix` into a standalone, testable module. Wired as
  `checks.pureFunctions` with 22 assertions covering idempotence,
  no-`/vN`-in-output, determinism, no-slash, and edge cases (`v1`, `v100`,
  empty string, single segment, non-version `v`-prefixes).
- `checks.structural` — derivation verifying that `flakeModules.go-standard`,
  `lib.mkPreparedSource`, and `lib.mkGoFlake` all exist in flake outputs.
- `--dry-run` flag to `generate-flake.sh` — previews file creation without
  writing to disk.
- `--verbose` flag to `generate-flake.sh` — lists all created files after
  generation.
- `--list-templates` flag to `generate-flake.sh` — prints available
  templates and exits.
- Behavioral tests for `buildFlags`, `ldflags` (with version injection),
  custom `ldflags`, and `proxyVendor` propagation in `test-module.nix` —
  proves consumer config reaches the derivation, not just eval.
- Behavioral test for GOPRIVATE injection into devShell — 4 assertions:
  GOPRIVATE present when `deps` set, uses default `privateGlobPattern`,
  uses custom pattern, NOT set when `deps` empty.
- Negative test for `enableCompletions` warning — verifies the "does not
  support the --completion subcommand" message is present in `postInstall`.
- treefmt config inspection test — verifies enabled programs produce
  correct treefmt configuration (3 programs with defaults, 0 when disabled).
- Integration Test 7: `publicDeps` with `/v2` versioned module path in
  `test.nix`.
- FAQ entry in README: "How do I use deps with non-LarsArtmann repos?"
  with code example for overriding `privateDepPattern` and
  `privateGlobPattern`.
- `AGENTS.md` with enduring project context for AI sessions (`3c22ce4`).


- `modules/go-standard.nix`: New `enableNixfmt` option — controls whether
  nixfmt is included in treefmt programs (default: true). Was previously
  hardcoded.
- `modules/go-standard.nix`: `apps.fmt` is now conditional — only generated
  when at least one formatter is enabled (`enableGofumpt`, `enableGoimports`,
  `enableNixfmt`, or `enableTempl`).
- `modules/go-standard.nix`: `enableCompletions` now checks whether the binary
  supports `--completion` before installing, emitting a clear stderr warning
  with remediation options instead of silently doing nothing. The check uses
  `timeout 10` to prevent hanging binaries.
- `modules/go-standard.nix`: `publicDeps` option description now explicitly
  states it only affects validation, not GOPRIVATE.
- `modules/go-standard.nix`: `extraBuildAttrs` option description now
  documents which attributes concatenate vs override.
- `modules/go-standard.nix`: `autoGoPrivateEnv` now uses `cfg.privateGlobPattern`
  instead of a hardcoded glob string.
- `modules/go-standard.nix`: `userExtraBuildAttrs.nativeBuildInputs` is now
  concatenated to the module's list (templ, installShellFiles) rather than
  overriding it.
- `mkPreparedSource.nix`: `requireDeps` entries are now deduped against
  existing `require` lines in go.mod to avoid duplicate entries.
- `mkPreparedSource.nix`: Simplified requireDeps dedup escaping — uses a temp
  file instead of shell variable string manipulation.
- `mkGoFlake.nix`: Deprecation warning now states removal target (v1.0.0).
- `.github/workflows/ci.yml`: Fixed format check to use `--ci` flag (treefmt
  2.x) instead of unsupported `--check`.
- `.github/workflows/ci.yml`: Added macOS runner to check matrix.
- `.github/workflows/ci.yml`: Added smoke-test job for `generate-flake.sh`.
- `.github/workflows/ci.yml`: Added `flake.lock` freshness check job.
- `scripts/generate-flake.sh`: Added `--go-mod` flag (creates go.mod + main.go
  skeleton) and `--private-deps` support for go-standard template. Fixed
  placeholder mismatch bug (`YOUR-PROJECT-NAME` was never replaced).
- `modules/go-standard.nix`: Refactored package building into reusable
  `mkGoPackage` function to support monorepo (multiple packages per repo).
- `modules/go-standard.nix`: `config.systems` now uses `cfg.systems` instead
  of hardcoded `lib.mkDefault defaultSystems`.
- `modules/go-standard.nix`: `version` derivation now uses `cfg.version`
  instead of hardcoded `self.rev or self.dirtyRev or "dev"`.
- `modules/go-standard.nix`: Wired `enableCompletions` `postInstall` properly
  into `mkGoPackage` using per-package name (was dead code).
- `modules/go-standard.nix`: Fixed monorepo overlay to map each package to its
  own derivation instead of the default.
- `modules/go-standard.nix`: `userExtraBuildAttrs` now strips both `preBuild`
  and `postInstall` to avoid double-application when merging consumer overrides.
- `mkPreparedSource.nix`: Validation error message improved — now says
  "modules without local replace" (not "private modules") and offers three
  resolution paths (add as dep, set `validatePrivateDeps = false`, or add
  to `publicDeps`).
- `mkGoFlake.nix`: Now forwards `validatePrivateDeps`, `privateDepPattern`,
  and `publicDeps` to `mkPreparedSource` (previously these escape hatches
  were unreachable through `mkGoFlake`).
- `flake.nix`: `lib.mkGoFlake` export now wraps with `builtins.trace`
  deprecation warning.
- `scripts/generate-flake.sh`: Fully rewritten with `--dir`, `--template`,
  `--no-push` (default), proper `--help`, configurable `PROJECTS_DIR`,
  and support for both `go-standard` and `go-flake-parts` templates.
- `scripts/generate-flake.sh`: Fixed `--templ` flag for go-standard template
  (was a no-op; now uncomments the `enableTempl` line).
- README: Options table expanded with `privateGlobPattern`, `publicDeps`,
  `privateDepPattern` and `extraBuildAttrs` merge rules documentation.
- README: Templates section marks go-flake-parts as deprecated.
- README rewritten as a product-style quickstart with badges, copy-paste
  `flake.nix`, feature tables, and before/after comparison (`0ef8c34`).
- `go-standard` forwarding into `mkPreparedSource` changed from
  `src = cfg.src;` to `inherit (cfg) src;` for internal consistency
  (`00ea4e9`).
- `modules/go-standard.nix`: `extraBuildAttrs` concatenation extended to
  `buildInputs`, `checkInputs`, and `configureFlags` (in addition to the
  existing `nativeBuildInputs`, `preBuild`, `postInstall`). Consumer values
  are now appended rather than overriding.
- `modules/go-standard.nix`: Module test suite deepened from 92 to 99
  assertions — added disabled-state tests for enableTempl=false (alone),
  enableGopls=false, enableGovulncheck=false, and monorepo version
  propagation.
- `mkPreparedSource.nix`: Added `trap 'rm -f go.mod.requires.tmp' EXIT`
  around the temp file lifecycle in `postPatch` for cleanup safety.
- `mkPreparedSource.nix`: `stripVersionSuffix` and `repoName` extracted to
  `pure-functions.nix` and imported, making them independently testable.
- `.github/workflows/ci.yml`: Extended integration-tests job to a matrix
  of `[ubuntu-latest, macos-latest]` with dynamic system detection via
  `nix eval --raw --impure --expr 'builtins.currentSystem'`.
- `.github/workflows/ci.yml`: Added smoke-test steps for `--go-mod`,
  `--private-deps`, and combined `--go-mod --private-deps --templ` variants.
- `docs/architecture.d2` / `.svg`: Updated to show `privateGlobPattern`,
  `enableNixfmt`, `enableShfmt` options (was showing "+20 more").
- `scripts/dashboard.sh`, `scripts/generate-flake.sh`, `scripts/nix-lint.sh`:
  Reformatted with shfmt for consistent style. Fixed unused `CYAN` variable
  in `dashboard.sh`.
- `go-standard` hardcodes the default systems list so consumers do not need a
  `systems` input (`9471741`).
- `docs/migration-guide.md`: Added `enableShfmt`, `enableTempl`, `enableGopls`,
  `enableGovulncheck` to the parameter mapping table. Updated `extraBuildAttrs`
  note to document the 6-attr concatenation semantics.
- `docs/flake-patterns.md`: Added `extraBuildAttrs Merge Rules` section
  documenting all 6 concatenated attributes (nativeBuildInputs, buildInputs,
  checkInputs, configureFlags, preBuild, postInstall) with correct/wrong examples.
- `docs/architecture.d2` / `.svg`: Added `pure-functions.nix` node showing
  `stripVersionSuffix` and `repoName` functions and their import relationship
  to `mkPreparedSource`.
- Pareto plan: Updated P9 from ◑ (partially done) to ✅ (shipped) — CI
  smoke-test coverage for `--dry-run` and `--verbose` flags closes the gap.

### Changed

- `goPkgAttr` default changed from `"go_1_26"` to `null` (both in the
  go-standard module and deprecated `mkGoFlake`). null auto-selects the
  newest packaged `go_1_XX` branch from the consumer's nixpkgs (numeric
  compare via new `pure-functions.nix` `newestGoAttrName`; falls back to
  `pkgs.go` when no branch attr exists). A hardcoded branch default lagged
  every Go release and silently broke builds for repos whose go.mod floor
  moved past it (buildGoModule pins `GOTOOLCHAIN=local`, so the sandbox
  cannot auto-download a toolchain). Consumers that pinned `goPkgAttr`
  explicitly are unaffected; unpinned consumers may see the build toolchain
  jump a branch on the next nixpkgs update (verify `vendorHash` still
  matches — `buildflow -s nix-hash-fix --fix` if not).
- Default `systems` is now the `nix-systems/default` set minus `x86_64-darwin`
  (nixpkgs 26.11 dropped x86_64-darwin, so evaluating that system fails
  outright). `defaultText` and the module description now state this.
- `templates/go-standard/flake.nix`: Added monorepo, `goPkgOverride`, and
  `lintAsCheck` examples (in addition to the existing private deps example).
- `templates/go-standard/flake.nix`: Fixed output-fn destructuring bug —
  `inputs@{ self, ... }` referenced unbound `flake-parts`; now destructures
  `flake-parts` explicitly. Generated projects previously failed to evaluate
  (`undefined variable 'flake-parts'`).
- `docs/man/go-standard.5`: Documented `goPkgOverride`, `lintAsCheck`, and
  `checks.lint` output.
- `docs/consumer-audit-checklist.md`: Fixed triage script POSIX-grep portability
  bug (`\s` → `[[:space:]]`) and the fragile two-pass awk flake-false detection
  (now a single awk pass with an explicit WARN marker), tested against
  go-nix-helpers' own flake.nix.
- `docs/migration-guide.md`, `AGENTS.md`: Cross-linked the consumer audit
  checklist for post-migration verification.
- `templates/go-standard/flake.nix`: Added private deps example (flake input
  with `flake = false` + `deps` attrset), `publicDeps` example, and fixed
  misleading `shellExtraEnv.GOPRIVATE` comment (GOPRIVATE is auto-injected
  when `deps` is set; replaced with a `GOTOOLCHAIN` example instead).
- `mkPreparedSource.nix`: `publicDeps` now uses versioned-path-aware matching.
  Listing `github.com/foo/bar` in `publicDeps` also excludes
  `github.com/foo/bar/v2`, `/v3`, etc. from validation. Previously required
  exact-match including the `/vN` suffix.
- `.github/workflows/ci.yml`: Added comments documenting why `--all-systems`
  is not used (Linux cannot evaluate darwin; matrix approach is the workaround)
  and what is needed to enable the private-deps test job.
- `docs/man/mkPreparedSource.5`: Added missing `excludeSubModuleDirs` parameter
  entry — all mkPreparedSource parameters are now documented.
- `TODO_LIST.md`: L10 updated from "theoretical skip" to "empirically rejected"
  after prototyping the extraction (all tests pass, but result adds 11 env vars,
  8 eval calls, and splits logic across 2 files).
- README: Updated `publicDeps` description to reflect versioned-path-aware
  matching (was documented as exact-match only).

### Deprecated

- `mkGoFlake.nix` now emits `builtins.trace` warning directing to migration
  guide. Will be removed in a future release.
- `templates/go-flake-parts/` marked deprecated with banner in README.md
  and deprecation comment in flake.nix header.

### Fixed

- Documentation drift sweep (docs-health audit 2026-09-24): option count
  39 → 41 (`goTarballVersion`/`goTarballHash` were never counted), integration
  scenarios 7 → 9 (Tests 8 and 9 undocumented), `nix flake check` command list
  now includes `templateEval`, man page gained the missing
  `goTarballVersion`/`goTarballHash` entries (with the SRI-hash recipe),
  README's "Go 1.26" / `goPkg = pkgs.go_1_26` examples updated to the auto
  default, FEATURES.md assertion counts 99/22 → 121/41.
- `templ-committed` check no longer realizes string context — `builtins.pathExists`
  on a path coerced to a context-carrying string was fatal under
  `nix flake check --no-build` for ANY consumer with `.templ` files. The walk
  now uses pure path arithmetic (`dir + "/${base}_templ.go"`).
- Module tests use committed static fixture dirs (`test-assets/mock-project`,
  `mock-templ-committed`, `mock-templ-missing-generated`) instead of raw
  derivations as `self.outPath` — fixes the
  `path 'mock-dep.drv' is not valid` eval breakage that made `--no-build`
  checks red.
- `extraBuildAttrs.preBuild`/`postInstall` snippets are newline-joined
  (`joinSnippet`) — a top-level snippet not ending in `\n` no longer merges
  with the per-package snippet's first line into one broken command (monorepo
  `packages.*` path).
- Pseudo-version sed patterns unified to regex-equivalent `v0[.]0[.]0-` with
  comments — the double-quoted-Nix-string copy had its backslashes dropped at
  parse time, turning escaped dots into wildcards.
- Removed committed `test-result` symlink from git tracking and added it to
  `.gitignore`.
- `repoName` extraction for versioned deps to avoid `_local_deps/v2` collisions
  (`532752a`).
- `subModuleReplace` local directory path for versioned sub-modules such as
  `codec/v2` (`7b69382`).
- `discoverSubModules` recursion and directory exclusion list (`7fdb95c`).
- `stripLocalReplacesScript` missing `../` sibling-directory replaces
  (`7fdb95c`).
- `maintainers.larsartmann` handle in the `go-flake-parts` template, which is
  not registered in nixpkgs and caused evaluation failures (`a31fec9`).
- `nix-lint.sh` `grep -c` counting bug that could emit `0\n0` (`a31fec9`).
- `test.nix` `verify` derivation incorrectly depending on the deliberately
  failing `validationTest` derivation (`a31fec9`).
- Hardcoded `/home/lars/projects` path in `dashboard.sh`; now configurable via
  `PROJECTS_DIR` (`a31fec9`).
- `GOPRIVATE` auto-injection, `validatePrivateDeps`, and `proxyVendor` wiring
  in `go-standard` (`4c9b53c`).
- `docs/man/go-standard.5`: Added missing `postPatchExtra` option entry —
  all 35 module options now documented (was absent since the unified
  pipeline work).
- `docs/man/go-standard.5`: Fixed `extraBuildAttrs` description — stated only
  3 attrs concatenate (`nativeBuildInputs`, `preBuild`, `postInstall`) when all
  6 do since P1 shipped (`buildInputs`, `checkInputs`, `configureFlags` also
  concatenate).

### Removed

- Auto-generated `require` lines for sub-modules, which caused inconsistent
  vendoring errors; replaced by optional `requireDeps` (`89f5236`).
