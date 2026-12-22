# 3. Rebasing From Scratch and Unified Fork Architecture

- **Date:** 2026-12-22
- **Status:** Accepted

## Context

`legacy_3rd_iteration` diverged substantially from upstream `nullcpy/rvb` (`main`), accumulating overlapping changes across `scripts/utils.sh`, `scripts/build.sh`, `.github/scripts/`, `.github/workflows/`, and documentation. Carrying those diffs forward as ad-hoc patches made upstream syncs brittle and hid regressions (such as `patchers.sh` losing `none`/`apksigner` classifications, `dl_github()` ignoring `github-dlurl-regex`, and `cf_get.py` false-positiving on APKMirror's background script).

At the same time, the downstream fork intentionally changed how several core subsystems work:

- **Website & manifests** live on the `gh-pages` branch instead of a separate `WEBSITE_REPO` / `website` branch.
- **Notifications** use GitHub Discussions only (`build_notify_gh.sh`, `ci_notify_gh.sh`); Telegram and Discord notification scripts/workflows are removed.
- **Workflows** use a unified `ci.yml` with `build.yml` strictly as a callable workflow (`manual-ci.yml` folded in).
- **Keystore handling** accepts a single keystore (either BKS or PKCS12) via generic `KEYSTORE*` variables (with `RVB_KEYSTORE*` aliases), auto-converting BKS ↔ PKCS12 as needed and using PKCS12 for signing everywhere except NPatch (which requires BKS + BouncyCastle) and Reseam (which requires an ECDSA P-256 store).
- **Download sources** include `local`, `gitlab`, `forgejo` (with `codeberg`, `gitea`, `giteam`, and custom `http(s)://` URLs as aliases), and `fdroid`, with `TOKENS` JSON API-key lookup for GitLab and Forgejo.
- **Locking** uses `.github/scripts/universal_lock.py` instead of raw `flock` where Python is available, with proper descriptor cleanup and bounded waits.
- **Architectures** use space-separated values (`arm64-v8a armeabi-v7a ...`), standardizing on `armeabi-v7a` (`arm-v7a` kept as an input alias only) and retaining `x86`/`x86_64` in universal (`all`) `--striplibs`.

## Decision

Rebase/re-integrate cleanly onto upstream `main` rather than maintaining `legacy_3rd_iteration` as a long-lived divergent branch:

1. Preserve upstream `main`'s core engine improvements (Reseam CLI, `_rekey_to_bytes()`, integer-packed APKMirror ranking, `RVB_BUNDLE_PASSTHROUGH`, `RVB_MORPHE_STRIPLIBS`, and the `.github/traces/` harness).
2. Re-apply only the intentional fork capabilities cleanly on top, removing obsolete scripts (`build_report_failures.sh`, `install_keystore.sh`, `notify_discord.sh`, and Telegram notification scripts/workflows).
3. Keep per-engine and source-level offline regression tests under `.github/traces/` (`test_added_sources.sh`, `test_engine_keystore_and_arch.sh`, `test_engine_lspatch.sh`, `test_engine_npatch.sh`, `test_engine_none.sh`, `test_engine_apksigner.sh`) to catch drift on future upstream merges.

## Consequences

- **Positive:** Cleaner history, smaller diff against upstream `nullcpy/rvb`, fewer silent regressions, and a single source of truth for docs, workflows, and notifications.
- **Trade-off:** Any external automation that previously expected `WEBSITE_REPO`, Telegram/Discord secrets, or `manual-ci.yml` must migrate to `gh-pages`, GitHub Discussions (`GH_BUILDLOG_CATEGORY`), and unified `ci.yml`.
