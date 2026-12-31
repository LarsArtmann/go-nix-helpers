# TODO List

> Short-term, actionable, bounded work for go-nix-helpers. For long-term vision,
> see `ROADMAP.md`; for shipped changes, see `CHANGELOG.md`.
> Last docs-health harvest: 2026-11-19 corpus completion (annotate 358→0, pin removed;
> 41 DONE rows purged into CHANGELOG; planning corpus resolved + archived).

## Status legend

| Status      | Meaning                                                 |
| ----------- | ------------------------------------------------------- |
| TODO        | Not started. Needs doing.                               |
| IN_PROGRESS | Actively being worked on.                               |
| BLOCKED     | Cannot proceed, external dependency or decision needed. |

## High impact

| # | Task | Status | Effort | Evidence |
| - | ---- | ------ | ------ | -------- |

## Medium impact

| # | Task                                                                                                                                                                                                                                                                                                                                                                                                                             | Status | Effort | Evidence                                                                                                                    |
| - | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------ | ------ | --------------------------------------------------------------------------------------------------------------------------- |
| 1 | `docsAnnotations` gate 2 is red on two archived reports: `docs/status/archived/2026-08-10_09-23_empirical-l10-and-publicdeps-fix.md` (the table at line 257: 15 of 26 rows struck) and `docs/status/archived/2026-09-24_18-13_smart-defaults-proposal-session-status.md` (the tables at lines 99, 114 and 125): give every CLEAN row of a struck table its verdict. Red since before 2026-12-31 (CI at `6358a44` already failed) | TODO   | S      | `nix build -L .#checks.x86_64-linux.docsAnnotations` ends with `FAIL (gate 2): row uniformity`; its log lists the offenders |

## Cross-repo (fix lands outside this repo)

| # | Task | Status | Effort | Evidence |
| - | ---- | ------ | ------ | -------- |

## Investigations (small, bounded)

| # | Task | Status | Effort | Evidence |
| - | ---- | ------ | ------ | -------- |

## Tooling upstream (2026-11-17 plan)

| # | Task | Status | Effort | Evidence |
| - | ---- | ------ | ------ | -------- |

## Container foundation (2026-11-17 harvest)

> From `docs/status/2026-11-17_15-00_oci-container-foundation.md` (§f backlog, §g questions). The `container` option (nix2container) is built, tested (218 moduleTest assertions, containerSmoke against the real backend), and green at HEAD — everything below ships AFTER the pending push approval (§g.1).

| #   | Task                                                                        | Status  | Effort | Evidence                                                                                                                                |
| --- | --------------------------------------------------------------------------- | ------- | ------ | --------------------------------------------------------------------------------------------------------------------------------------- |
| T51 | Code-Quality-Agent + artmann-technologies-website: adopt-or-manual decision | BLOCKED | 15min  | report f/23–24; owner decision; artmann-technologies-website is Forgejo-remote → registry default does NOT apply (2026-11-17 carve-out) |

## Round-7 backlog (2026-11-18 harvest — docs/status/2026-11-18_23-05_*)

| #   | Task                                                                                                                                                                                                                                 | Status  | Effort | Evidence                                                                                  |
| --- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------- | ------ | ----------------------------------------------------------------------------------------- |
| T72 | GitHub billing fix → rerun the 13 never-started CI workflows (billing signature: failed jobs with EMPTY steps arrays)                                                                                                                | BLOCKED | 15min  | Owner-side: Settings → Billing; round-7 report §c.1 — every pushed commit is local-green  |
| T73 | gogenfilter: website CI — A11y path fixed (51cf3ea) but the job now fails at astro check vs TypeScript 7 (toolchain debt; pin TS 6 or adopt @astrojs/ts-content-mapper)                                                              | TODO    | 1h     | CI run 44404521308 log: "astro check does not currently support TypeScript 7.0"           |
| T74 | Recorded convergence sweep: 1a553ce7-cluster (34 top-level + long-tail repos) → go-nix-helpers v0.1.0 tag pin (ADR-0003 canon row)                                                                                                   | TODO    | 3h     | docs/adr/0003 canon-advance table (fleet repo); drift gate marks staleness                |
| T75 | templ-components v1.27.0 convergence sweep (~20 repos; regenerate *_templ.go with templ >= 0.3.1100 in-change or pin via templCliPackage)                                                                                            | TODO    | 4h     | ADR-0003 templ-components canon row; bank-sync + crush-daily proven green at 97c49407     |
| T76 | bank-sync: adopt the module update-vendor-hash app; retire or document the private --fod map                                                                                                                                         | TODO    | 30min  | module enableUpdateVendorHashApp shipped v0.1.0+ (round-7 report §a)                      |
| T77 | (repo: overview) corpus workstream: file-size 27 oversize files, docs-gates red corpus, art-dupl 97                                                                                                                                  | ROUTED  | L      | overview's owning session; round-6 report §a (own debt, not migration damage)             |
| T78 | (repo: branching-flow) art-dupl 59 detect-only dedup pass                                                                                                                                                                            | TODO    | M      | round-6 report §f.17                                                                      |
| T79 | (repo: docs-gates) surface check-rows.py provenance drift automatically (compare headers on flake check)                                                                                                                             | TODO    | M      | round-7 report §b; upstream repo work                                                     |
| T80 | (repo: project-meta / monitor365) billing canary: alert when GitHub Actions jobs report the payments-failed annotation                                                                                                               | TODO    | M      | round-7 report §e.1 (single point of failure for fleet verification)                      |
| T81 | mkIf-undefined-check lint rule candidate (statix/nix-checker class) — the attrset-omission idiom vs the flake-parts mkIf trap                                                                                                        | TODO    | M      | bit crm + file-and-image-renamer + mr-sync (round-7 report §e.3); idiom now in 3 repos    |
| T82 | (repo: index) templCliPackage adoption (overlay pin → module option) when its owning session touches it                                                                                                                              | TODO    | S      | round-7 report §a (f.37 survey verdict)                                                   |
| T83 | (repo: wise-go) dprint-format check fails in CI: remote plugin wasm fetch is unstable in the sandbox (exit 20; same drv pre-dates round 7). Recipe: local plugin paths via `nix build .#dprint-plugins` / BUILDFLOW_DPRINT_PLUGINS   | TODO    | M      | CI runs 44403646095 + post-pin-fix run; BuildFlow preflight dprint-remote-plugins warning |
| T84 | (repo: samber-linter) restructure TestExitCodeContract: run the binary via exec with absolute paths (no t.Chdir) so subtests can take t.Parallel — ends the paralleltest/golines/nolintlint tug-of-war (lint red after 4 iterations) | TODO    | S      | CI runs 44403444230..2f189df; round-7 comprehensive report §d.3/§b                        |
| T88 | (repo: crush-config) Daemon push gating: run treefmt + shellcheck over the tree before the auto-git daemon commits/pushes (host-level; the 2026-11-17 script tab-drift recurred twice via daemon-swept scripts)                      | TODO    | 1h     | source: docs/status/2026-11-18_06-46 item 30 (pairs with e.2)                             |
| T89 | (repo: PapDashboard) End-to-end host run of the OCI image: image-load + compose up + health probe (T47 closed at build + structure-check level; host mutation deferred)                                                              | TODO    | 1h     | source: docs/planning/2026-11-17_21-17 fine row 12                                        |
| T85 | (repo: docs-gates) append-verdict repair mode: `repair` skips already-struck lines today, so the pre-canon struck-without-verdict class needed a custom applier (2026-11-19 waves G/F2) — upstream an append mode                    | TODO    | 2h     | source: 2026-11-19 corpus drain (annotate 358→0)                                          |
| T86 | (repo: docs-gates) rows-gate fixes: separator normalizer (`                                                                                                                                                                          | --      | `→`    | ---                                                                                       |
| T87 | (repo: SKILLS) docs-health skill: codify spec-files-not-chat — subagent verdict specs arrive as TSV files, never chat reports (3 transcription mis-maps this session-class, all caught by the validator)                             | TODO    | 30min  | source: 2026-11-19 corpus drain subagent protocol                                         |
| T90 | Verify the wave-G verdict line-number citations (02-51 refs like test-module.nix:367-371 were grep-verified for existence, not per-line)                                                                                             | TODO    | 30min  | source: docs/status/2026-11-19_13-28_* §f.19                                              |

## Decided against / rejected

| Task                                              | Reason                                                                                                                                                                                               |
| ------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Extract `postPatch` to a separate `.sh` (old L10) | Empirically rejected 2026-08-10: prototype passed all tests but needs 11 env vars, 8 `eval` calls, splits logic across 2 files — a Verschlimmbesserung. Inline `postPatch` is the idiomatic pattern. |

## Blocked

| Task                                                                                             | Status  | Impact | Effort | Evidence                                                                                                                                                                                                                      |
| ------------------------------------------------------------------------------------------------ | ------- | ------ | ------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Register `maintainers.larsartmann` in nixpkgs                                                    | BLOCKED | Low    | 30min  | Requires external PR to nixpkgs repo                                                                                                                                                                                          |
| Real private-repo integration test in CI                                                         | BLOCKED | High   | 2h     | CI job scaffolded (`if: false`); needs SSH key secret (`DEPLOY_SSH_KEY`)                                                                                                                                                      |
| Fix empty commit message in `df9a5ff`                                                            | BLOCKED | Low    | 15min  | Requires interactive rebase + force-push; user approval needed                                                                                                                                                                |
| Decide the Won't-implement policy (age threshold / cap / owner sign-off for "dormant — dropped") | BLOCKED | Low    | 15min  | Owner decision — ~120 unilateral verdicts were stamped during the 2026-09-24 annotation pass                                                                                                                                  |
| T15: `templ generate` in `modBuildPhase` when `enableTempl`                                      | BLOCKED | Low    | 30min  | Owner decision pending (2026-09-25 §g.3: propose won't-implement — consumers commit `*_templ.go`; build-time generation is dead weight + templ-version reproducibility risk; C8/T34b removes the motivating override instead) |
