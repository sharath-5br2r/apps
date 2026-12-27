# Configuration Guide

This builder compiles patched Android apps (APKs) and Magisk / KernelSU modules using declarative TOML configuration files.

Adding an app is as simple as defining a table with a download URL:

```toml
[YouTube]
apkmirror-dlurl = "https://www.apkmirror.com/apk/google-inc/youtube"
```

> [!WARNING]
> **Single Quotes in Patch Names:** If a patch name contains a single quote, escape it by doubling the quote inside the string (e.g. `'Hide ''Get Music Premium'''`).

---

## Table of Contents

1. [Configuration Architecture](#configuration-architecture)
2. [Complete Reference Example](#complete-reference-example)
3. [Naming, Branding & Filename Resolution](#naming-branding--filename-resolution)
4. [Host Specification & Custom Instances](#host-specification--custom-instances)
5. [Patch Engines & CLI Modes](#patch-engines--cli-modes)
6. [Patch Bundles & Selection](#patch-bundles--selection)
7. [Version Resolution & Architectures](#version-resolution--architectures)
8. [Download Sources (`dlurl`)](#download-sources-dlurl)
9. [Magisk / KernelSU Modules](#magisk--kernelsu-modules)
10. [Local Execution (`build.sh`)](docs/local-build.md)
11. [CI Workflow & Automation](#ci-workflow--automation)
12. [Website Catalog & Metrics Synchronization](#website-catalog--metrics-synchronization)

---

## Configuration Architecture

Configurations are organized in `configs/patches/*.toml` (e.g. `morphe.toml`, `anddea.toml`, `piko.toml`).

- **Single-File Co-existence:** All variants and builds for a patch source or patch identity can reside in one `.toml` file.
- **File-Level Defaults:** Any key defined before the first `[...]` table header acts as a default for all apps in that file. Apps automatically inherit these values unless explicitly overridden.
- **Dynamic Pool Routing:**
  - **Stable Only (Default):** Apps with `patches-version = "stable"` (or omitting `patches-version` in standard `*.toml` files) are compiled into the **stable** build pool.
  - **Beta Only:** Apps with `patches-version = "beta"` (or inside `*.beta.toml` / `*.dev.toml` files) are routed exclusively to the **beta** pool.
  - **Both Pools:** Setting `patches-version = "both"` (or `"all"`) compiles the app into **both** stable and beta pools.
- **Pinned Versions:** An explicit version tag (e.g. `v1.41.0`) routes to stable, unless the tag contains pre-release tokens (`beta`, `dev`, `alpha`, `rc`, `pre`) or the file default is beta.
- **Disabling an App:** Set `enabled = false` to disable an app across all build pools.

### `patches-version` Values

In a single configuration file, `patches-version` selects which patch channel
is downloaded:

- `stable`: download stable patches only.
- `beta`: download beta/pre-release patches only.
- `both`: download both stable and beta patches.
- An explicit release tag or version downloads that pinned patch release.

In CI, `stable` and `beta` produce their corresponding channel configuration,
while `both` is included in stable, beta, and combined build configuration
generation.

The setting can be written globally or inline for one app:

```toml
compression-level = 9                # module zip compression level
remove-rv-integrations-checks = true # remove checks from the revanced integrations
dpi = "320dpi nodpi"            # apkmirror 'Screen DPI' values to accept; 'auto' also takes whatever else the release has. default: "nodpi anydpi auto"

patches-source = "revanced/revanced-patches" # where to fetch patches bundle from. default: "MorpheApp/morphe-patches"
patches-source-host = "github"               # source host for patches: "github", "gitlab", "codeberg" or a Forgejo http(s) URL. default: "github"
cli-source = "ReVanced/revanced-cli"             # where to fetch cli from. default: "MorpheApp/morphe-desktop"
cli-source-host = "github"                       # source host for cli: "github", "gitlab", "codeberg" or a Forgejo http(s) URL. default: "github"
# options like cli-source can also set per app
brand = "Morphe"                     # patch brand/engine identity (e.g. "ReVanced Advanced", "Piko", "Morphe", "Android TV"). default: patches-source owner.

author = "nullcpy"                   # module author name. default: "nullcpy"
author-page = "github.com/nullcpy/rvb" # module author page/link printed during installation. default: "github.com/nullcpy/rvb"

patches-version = "stable"  # 'stable', 'beta', 'both', or a version number. default: "stable"
cli-version = "stable"      # 'stable', 'beta', or a version number. default: "stable"
# 'stable' and 'beta' are the only channel keywords; a keyword resolves against
# state/patch_sources.json (see Pool Routing below). 'both' is routing, not a channel.

> [!TIP]
> **File-Level Defaults in Modular Configs:**  
> Keys defined at the top of the file before the first `[...]` section (such as `patches-source`, `cli-source`, `patches-version`, `brand`, `variant`, `arch`, and `build-mode`) act as file-level defaults for all apps in that file. Apps automatically inherit them unless overridden.

[Some-App]
app-name = "SomeApp"     # clean display name (e.g. "YouTube", "Instagram"). Default is table name.
brand = "Piko"           # per-app patch brand override (e.g. "Piko", "Adobo", "ReVanced Advanced").
variant = "Nord"         # optional feature/visual variant (e.g. "Nord", "Mocha", "MaterialYou").
sub-variant = "clone"    # optional packaging/install variant (e.g. "clone", "alt").
pkg-name = "com.some.app" # stock package name (used by APKMirror/Uptodown scrapers and version checking).
patched-pkg-name = "com.some.app.clone" # optional override for the resulting installed package name (e.g. for clone patches). If omitted, the builder auto-detects the actual package ID from the compiled APK manifest via aapt2.
patch-folder = "someapp" # explicit patch folder name override. forces the CI to strictly match patches inside this exact folder name, bypassing fallback heuristics (useful for resolving collisions like youtube vs youtube-music). Supports multiple folders space-separated (e.g. "ad backup geo"), or a wildcard "*" to force mapping every single patch folder in the repo.
enabled = true       # whether to build the app. default: true
build-mode = "both"  # 'both', 'apk' or 'module'. default: apk
arch = "arm64-v8a armeabi-v7a x86_64" # 'auto', 'all', 'arm64-v8a', 'armeabi-v7a', 'x86_64', or 'x86' (space-separated allowed). default: "arm64-v8a armeabi-v7a x86_64"
# A requested arch is a hard requirement: a build is produced only when a download
# actually carries that ABI (or is universal / has no native code at all). A wrong
# single ABI is rejected and the next source tried; if none supplies the arch, that
# channel is simply not built - never shipped under another arch's name. So an
# arm64-only app publishes only its arm64 artifact and no arm-v7a file, and the
# reverse. Universal bundles serve both channels from one fetch.

# 'auto' picks the version the most patches advertise (the tested compatibility guarantee)
# 'new' picks the highest version the patches advertise, ignoring how many patches support it
# - use it when one bundle contains a legacy build and a newer build of the same app.
# 'exp' gets the latest experimental version from patches.json. falls back to 'latest' if none found.
# 'latest' gets the latest stable without checking patches support. 'beta' gets the latest beta/alpha
# whitespace seperated list of patches to exclude. default: ""
version = "auto"     # 'auto', 'new', 'exp', 'latest', 'beta' or a version number (e.g. '17.40.41'). default: auto
# target Android versionCode. 'auto' automatically resolves the supported versionCode from patch metadata (e.g. Morphe Desktop).
# can also be set to an explicit versionCode (e.g. '473623755') or mapped per-architecture ('arm64-v8a: 473623755 | arm-v7a: 473623748').
# used by APKMirror and the cache repo to pick the exact build variant, and enforced on
# every download from any source: the APK's own versionCode is read back and a mismatch -
# or a file it cannot read a code from - rejects it and falls through to the next source.
# Also part of the stock-APK cache key (<pkg>-<version>-<code>-<arch>), so two builds that
# share a version string but differ by code never collide. Apps whose patches declare no
# versionCode get no code in the name and no such check. default: "" (or auto when resolved)
version-code = "auto"

# optional args to be passed to cli. can be used to set patch options
# multiline strings in the config is supported
patcher-args = """\
  -OdarkThemeBackgroundColor=#FF0F0F0F \
  -Oanother-option=value \
  """

> [!WARNING]
> **`patcher-args` is passed through verbatim, and morphe infers each `-O` value's type from its shape.**
> The builder runs the whole patch command through a single shell-eval pass, so the first layer of
> quotes you write is consumed there and never reaches the CLI. Morphe then types a `-O` value by how
> it looks - `1` -> Integer, `1L` -> Long, `1.0`/`1f` -> Float, `true` -> Boolean, `[a,b]` -> List,
> anything else stays a String. When the patch declared that option as a `stringOption`, handing it a
> bare number logs `Type java.lang.String was expected but received java.lang.Integer` and
> **silently keeps the patch's default** - the build still succeeds, just with the wrong value.
>
> To send a numeric-looking String, the quote characters have to survive to morphe, so escape one
> extra layer in the TOML; the CLI then sees `"1"` and takes the String branch:
>
> ```toml
> patcher-args = "-e 'Configurable native backup interval' -Ohours=\\\"1\\\""
> ```
>
> This is unlike `included-patches`/`excluded-patches`, whose patch names the builder re-quotes itself
> (`join_args`): quotes there are only delimiters and never need escaping.

excluded-patches = """\
  'Some Patch' \
  'Some Other Patch' \
  """                                                      # whitespace seperated list of patches to exclude. When mixing multiple `patches-source` bundles, you can use `|` to separate the patches for each bundle. To skip a bundle, leave the side empty (e.g. `" | 'Patch for second bundle'"`).

included-patches = "'Some Patch'"                          # whitespace seperated list of non-default patches to include. default: "". When mixing multiple `patches-source` bundles, you can use `|` to separate the patches for each bundle. To skip a bundle, leave the side empty (e.g. `" | 'Patch for second bundle'"`). These names decide more than the `-e` list: the versions the build will accept, and the versionCode it pins per arch, are read from **these** patches (`list-patches`) rather than the CLI's default-enabled set (`list-versions`), so an app whose patches ship `Enabled: false` only builds when they are named here.
include-stock = "merged"                                   # 'merged', 'split' or 'disable'. default: merged
exclusive-patches = false                                  # exclude all patches by default. Accepts `true`, `false`, or a string of patch sources (e.g. `"'jkennethcarino/adobo'"`). When a specific patch source is provided, only that bundle becomes exclusive, while others retain their default patches. default: false
inclusive-patches = false                                  # the mirror of `exclusive-patches`: `true` applies **every** patch the CLI lists for this app, so you curate downwards with `excluded-patches` instead of writing out dozens of `included-patches` names. Boolean only (no patch-source list), cannot be combined with `exclusive-patches`, and needs a tool that can list patches (Morphe/ReVanced - not Xposed modules or Instafel). "Every" is the package-filtered listing the builder already reads (`list-patches -f <pkg> -x`), so patches declaring no package are not included. Names are expanded at build time from the live listing: a patch the author adds later is picked up automatically, and since Morphe aborts when a patch fails, that automatic pickup can break a build with no change on your side. default: false

apkmirror-dlurl = "https://www.apkmirror.com/apk/inc/app"
uptodown-dlurl = "https://spotify.en.uptodown.com/android"
apkpure-dlurl = "https://apkpure.com/some-app/com.some.app"
apkcombo-dlurl = "https://apkcombo.com/some-app/com.some.app"
# github release url or repo url (e.g. 'https://github.com/developer/app', '.../releases/latest', or '.../releases/tag/v1.0').
github-dlurl = "https://github.com/developer/app"
# regex used to filter releases when querying a repo url without a fixed tag (e.g. multi-channel repos).
# if omitted, the script automatically checks if table, brand, or variant targets a channel (beta, nightly, alpha, canary) or filters for stable releases.
github-release-regex = "^Beta"
# regex used to pick the exact apk file from the github release assets. supports {version} and {arch} string interpolation.
# you can define a generic regex, or map architectures to specific regexes using 'arch: regex | arch2: regex2'.
github-regex = "arm64-v8a: 'MyApp-arm64-v{version}\\.apk' | arm-v7a: 'MyApp-arm-v{version}\\.apk'"
# F-Droid source. Two URL shapes are accepted, and in both cases the versions come from
# what the repo publishes - never from guessing at a filename:
#   package page   https://f-droid.org/en/packages/<pkg>/  - the site's own JSON endpoint
#                  (<origin>/api/v1/packages/<pkg>) is asked for the releases, and the
#                  file name is built from F-Droid's grammar, <pkg>_<versionCode>.apk.
#                  The repo index is not fetched here: it is 15.8 MB compressed.
#   repo root      https://apt.izzysoft.de/fdroid/repo     - any third-party repo, read
#                  through its index-v1.jar (falling back to index.jar). This form names
#                  no app, so `pkg-name` is required with it. It also yields each file's
#                  exact published name and the ABIs it carries, so a repo whose author
#                  named a file oddly is still fetched correctly, and a release that does
#                  not mention the requested arch is skipped before any transfer.
# One APK per version code: F-Droid ships a universal file and declares its ABIs, so no
# variant picker applies, and `version-code` selects a specific build outright. Only the
# ~12 most recent releases are listed by a repo's page/API - an older pinned version has
# to come from `cache_repo`, `archive` or a repo index.
fdroid-dlurl = "https://f-droid.org/en/packages/org.fdroid.fdroid/"
# direct download url. Nothing is read out of the URL itself: the link is fetched and
# the package name, version, versionCode and ABI coverage are taken from the file it
# serves. So a nameless endpoint that always points at the vendor's current build works
# as well as a link ending in a versioned filename, and the filename is never trusted.
# Keep `pkg-name` set: with it, an artifact for any other package is rejected and the
# source is skipped; without it the downloaded file's own package is what gets patched.
# When the served version is not one the patch set supports, the direct source is
# dropped and the version-selecting sources below are asked for the resolved version.
direct-dlurl = "https://website/com.google.android.youtube-20.40.45-all.apk"

module-prop-name = "some-app-module"                       # module prop name. default: "<app>-<author>"
# write an `updateJson=` line into the built Magisk/KernelSU module's module.prop, so a
# manager polls this repo's update branch for a newer build of that module instead of
# the user re-downloading it by hand. The path is the module id without its author and
# channel suffixes, under the pool folder it was built from: `stable/<id>.json` or
# `beta/<id>.json`. That string is a wire format - installed modules on the wild already
# carry it, so changing the layout orphans them.
# FILE-LEVEL ONLY (an app block cannot change it), and forced off for local builds,
# where there is no published update branch to point at. default: true in CI, false locally
enable-module-update = true
dpi = "360-480dpi"                                         # apkmirror variant filter: rows whose `Screen DPI` column is listed here are preferred, 'auto' accepts whatever else the release has. Among the rows that pass arch/versionCode/dpi, the lowest `Minimum Version` wins so the build installs on the oldest device, then the widest architecture coverage. default: nodpi anydpi auto
# Ordered download-format chain, space-delimited, from: apk apkm xapk apks.
# A PREFIX of each source's variant order, never a filter: the named shape is fetched
# first when a predicate-matching variant of it exists, and when it does not the source
# still serves whatever else it has - nothing here hard-fails a store, and arch,
# version and versionCode remain the hard gates they always were. Case is normalized;
# a repeated token is dropped with a warning; an unknown token fails the compile.
# What each source can honour:
#   apkmirror  its rows only distinguish split bundles (.apkm/.xapk) from single-file
#              APKs, so the chain collapses to that choice (badge-first stays the
#              default when the key is unset).
#   apkpure    picks /b/APK/ vs /b/XAPK/ among the arch-matching links; with the key
#              unset the kind stays inherited from the page's featured link as before.
#   apkcombo   reorders the version-page probes (apk / xapk / apks).
#   archive    reorders the filename extension scan; the legacy `apk.apkm`-style
#              composite names always stay in the tail.
#   uptodown   chooses between the arch-labelled and the universal variant row by their
#              xapk flag; the store's own file kind still decides the saved extension.
#   fdroid, github, direct, cache_repo  ignored with a warning: one artifact per
#              release, there is no variant to prefer.
# Unset (the default, per app and file-level) keeps every source's own built-in order.
# Universal-over-per-ABI coverage is NOT this key's axis: it is a download-quota policy
# and stays as documented at each source above.
# Setting it does not rebuild anything: a cached stock APK skips the fetch it steers, so
# the preference simply applies on the next build that happens for a real reason.
preferred-format = "apk apkm"
```

## Which Config Edits Cost a Rebuild

An app is rebuilt when something that changes **what an artifact is built from, or
whether it is built at all** moved since its last successful build — or when its patch
source publishes a release, or its own version moves on a store. What each app was
last built from is recorded per app in `state/built_shape.json` (why:
[docs/decisions/0014](docs/decisions/0014-config-changes-that-earn-a-rebuild.md)).

- **Editing these rebuilds the app:** `patches-source`, `patches-source-host`,
  `patches-version`, `cli-source`, `cli-source-host`, `cli-version`,
  `brand`, `variant`, `sub-variant`, `app-name`, `pkg-name`, `patched-pkg-name`,
  `included-patches`, `excluded-patches`, `exclusive-patches`, `inclusive-patches`,
  `patcher-args`, `arch`, `build-mode`, `version`, `version-code`, `dpi`,
  `include-stock`, `compression-level`, `remove-rv-integrations-checks`,
  `github-release-regex`, `github-regex`, `module-prop-name`, `enable-module-update`.
- **Editing these does not:** any `*-dlurl` — they choose *where* the same artifact is
  fetched from, and if a store ever serves different bytes the build's own content
  fingerprint says so on the next real build; `preferred-format` — it steers a fetch the
  cache check usually skips entirely, so setting it wakes no app: it takes effect on the
  next build that happens for a real reason; `patch-folder` — the CI uses it to
  attribute patch-bundle folders to an app and the engine never reads it, so a rebuild
  over it reproduces identical bytes and the duplicate-build hash withholds them; the
  corrected attribution lands with the source's next release, when the bundle is hashed
  again; `enabled` — turning an app off retires
  its queued retry, turning it back on rebuilds nothing unless a field above also
  moved; `author` and `author-page` — read from a file's top-level defaults only, never
  from an app block.
- **`build-mode` and `arch` count only when they widen.** Asking for fewer artifacts
  than the last build produced queues nothing: no rebuild can un-publish what is
  already on the release.

A key that no code reads is rejected when the configs are compiled, with the closest
recognised names suggested — so `folder-name`, which this file never documented and
which silently did nothing for as long as it sat in a live config, now fails the run
instead of being ignored by it.

A rebuild caused by your edit is announced with the field that moved
(`build-mode: apk → both`), so a config change is never followed by silence.

### Naming & Catalog Hierarchy

The declarative keys define both the asset filename and how the app appears in release notes and the website catalog:
- **`app-name`**: Sets the human-readable display name (e.g. `YouTube`, `Instagram`, `Prime Video`).
- **`brand`**: Declares the canonical patch brand or creator identity (e.g. `ReVanced Advanced`, `Piko`, `Adobo`, `Paresh`, `Android TV`, `Morphe`).
- **`variant`**: (Optional) Declares visual or feature variations (e.g. `Nord`, `Mocha`, `MaterialYou`).
- **`sub-variant`**: (Optional) Declares packaging or installation variations (e.g. `clone`, `alt`).
- **`pkg-name`**: Sets the upstream stock application package name (e.g. `com.amazon.amazonvideo.livingroom`), used by scrapers (APKMirror, Uptodown) and patch bytecode checkers.
- **`patched-pkg-name`**: (Optional) Declares the resulting installed package name when changed by a clone patch (e.g. `com.amazon.amazonvideo.livingroom.clone`). Used by the website catalog and Obtainium for installation tracking. If omitted on cloned apps, the build engine automatically extracts the real package ID from the built APK's manifest using `aapt2`.

#### Direct Slug Resolution

The build engine (`utils.sh`) automatically derives filename slugs directly from your declarative configuration using clean kebab-casing:
- `brand = "ReVanced Advanced"` ➔ `revanced-advanced` (or `brand = "Anddea"` ➔ `anddea`)
- `brand = "Android TV"` ➔ `android-tv`
- `brand = "Piko"` ➔ `piko`
- `brand = "Morphe"` ➔ `morphe`
- `app-name = "YouTube Music"` ➔ `youtube-music`

Every configuration is self-contained in its TOML file with zero external lookup files.

**Output Filename Structure:**
```
${app_slug}-${brand_slug}${variant:+-$variant}${sub_variant:+-$sub_variant}-v${version}-${arch}.apk
```

Examples:
- `app-name = "YouTube"`, `brand = "ReVanced Advanced"`, `variant = "Nord"` ➔ `youtube-revanced-advanced-nord-v20.51.39-arm64-v8a.apk`
- `app-name = "YouTube Music"`, `brand = "Anddea"` ➔ `youtube-music-anddea-v8.11.51-arm64-v8a.apk`
- `app-name = "Instagram"`, `brand = "Piko"`, `sub-variant = "clone"` ➔ `instagram-piko-clone-v439.0.0.37.89-arm64-v8a.apk`
- `app-name = "Prime Video"`, `brand = "Android TV"`, `sub-variant = "clone"` ➔ `prime-video-android-tv-clone-v3.0.354-arm-v7a.apk`
- `app-name = "TikTok"`, `brand = "Morphe"`, `sub-variant = "alt"` ➔ `tiktok-morphe-alt-v37.5.4-arm64-v8a.apk`
- `app-name = "Disney+"`, `brand = "Android TV"`, `sub-variant = "clone"` ➔ `disney-android-tv-clone-v3.0.354-arm-v7a.apk`

## Multiple Patch Sources

You can pass multiple patch bundles to the CLI by specifying `patches-source` as a quoted list (same format as `excluded-patches`).
When using multiple sources, the CLI merges the patch bundles. However, please see the **Current Limitations** below regarding `included-patches` and `excluded-patches`.

```toml
# single-line format
patches-source = "'MorpheApp/morphe-patches' 'other/patches'"

# multiline format
patches-source = """\
  'MorpheApp/morphe-patches' \
  'other/patches' \
  """

# If all sources are on the same host, a single string applies to all:
patches-source-host = "github"

# If sources span different hosts, provide one value per source in order:
patches-source-host = "'github' 'gitlab'"        # any of github | gitlab | codeberg

# Same rule applies to patches-version:
patches-version = "stable"                        # applies to all sources
patches-version = "'stable' 'v1.2.3'"             # per-source versions
```

> [!NOTE]
> **Codeberg sources** (`"codeberg"`) are read through Forgejo's GitHub-compatible API:
> stable vs beta is the same `prerelease` flag GitHub uses, drafts are ignored, and the
> listing is requested with `limit=50` because that API silently ignores `per_page`. The
> bundle is downloaded from the release asset's `browser_download_url`, whatever the file
> is called (`app-release.apk` is common for Xposed modules), and the changelog link is
> built as `https://codeberg.org/<owner>/<repo>/releases/tag/<tag>`.
>
> **Other Forgejo instances** are opt-in: put the instance URL itself in the host
> field, e.g. `patches-source-host = "https://git.reseam.app"`. It uses the same
> Gitea API and channel rules as Codeberg, with the URL as the web root; a
> `FORGEJO_TOKEN` secret raises its API rate limit. Named forges are unchanged.
> Note that a Forgejo release may carry no assets (Reseam's do not — its files
> live on the GitHub mirror), in which case the build fails loudly rather than
> falling back to another forge.

---

## Complete Reference Example

Below is a complete TOML example showing available keys and default values:

```toml
# ==============================================================================
# FILE-LEVEL DEFAULTS (Inherited by all app tables in this file)
# ==============================================================================
patches-source = "MorpheApp/morphe-patches"  # Patch repository (default: "MorpheApp/morphe-patches")
patches-source-host = "github"               # Host: "github", "gitlab", "forgejo", "gitea", "codeberg", or "host_url|host_type"
patches-version = "both"                     # "stable", "beta", "both", or explicit tag (e.g. "v1.10.0")

cli-source = "MorpheApp/morphe-desktop"      # CLI engine repository (default: "MorpheApp/morphe-desktop")
cli-source-host = "github"                   # Host for CLI (default: "github")
cli-version = "stable"                       # "stable", "beta", or explicit version
cli-type = "morphe"                          # "morphe", "revanced", "npatch", "lspatch", "instafel", "apksigner", or "none"
engine-brand = "Morphe"                      # Optional metadata override; defaults from cli-type.

patch-brand = "Morphe"                       # Patch source identity (e.g. "Morphe", "ReVanced Advanced", "Piko")
variant = ""                                 # Optional feature/theme variant (e.g. "Nord", "Mocha", "MaterialYou")
sub-variant = ""                             # Optional packaging variant (e.g. "clone", "alt")

arch = "all arm64-v8a x86_64 armeabi-v7a x86"    # space-separated architecture targets; default is this full list
dpi = "nodpi anydpi auto"                    # Preferred screen DPI order for APKMirror
build-mode = "apk"                           # "apk", "module", or "both"
include-stock = "merged"                     # "merged", "split", or "disable"

author = "sharath-5br2r"                     # Module maintainer name
author-page = "github.com/sharath-5br2r-apps/revanced-morphe-xposed-builder" # Author link printed in module
compression-level = 9                        # Magisk module ZIP compression level (0-9)
enable-module-update = true                  # Generate update JSON files and commit to update branch
remove-rv-integrations-checks = false        # Strip integration checks from ReVanced integrations

# ==============================================================================
# APP DEFINITION
# ==============================================================================
[YouTube]
enabled = true                               # Set to false to disable building this app
app-name = "YouTube"                         # Human-readable display name (defaults to table name)
cli-type = "morphe"                          # Per-app patcher type override
engine-brand = "Morphe"                      # Optional per-app engine-brand override
patch-brand = "Morphe"                       # Per-app patch source identity
variant = "Nord"                             # Feature/theme variant override
sub-variant = "clone"                        # Packaging variant override (e.g. "clone")
pkg-name = "com.google.android.youtube"      # Upstream stock package ID
patched-pkg-name = "app.rvx.android.youtube" # Resulting package ID override (auto-detected via aapt2 if omitted)
patch-folder = "youtube"                     # Explicit patch folder in patch bundle (skips heuristics; supports "*" wildcard)

# --- Versioning ---
version = "auto"                             # "auto" (highest supported by patches), "exp", "latest", "beta", or "20.40.45"
version-code = "auto"                        # "auto", numeric string, or per-arch: "arm64-v8a: 473623755 | armeabi-v7a: 473623748"
skip-version-code-check = false               # Skip versionCode selection and validation when stores use variant-specific codes
version-filter = ""                          # Regex filter for APK versions on APKMirror
skip-patch-app-check = false                  # Skip app/package compatibility checking

# --- Patch Control ---
exclusive-patches = false                    # exclude all patches by default. Accepts `true`, `false`, or a string of patch sources (e.g. `"'jkennethcarino/adobo'"`). When a specific patch source is provided, only that bundle becomes exclusive, while others retain their default patches. default: false
inclusive-patches = false                    # the mirror of `exclusive-patches`: `true` applies **every** patch the CLI lists for this app, so you curate downwards with `excluded-patches` instead of writing out dozens of `included-patches` names. Boolean only (no patch-source list), cannot be combined with `exclusive-patches`, and needs a tool that can list patches (Morphe/ReVanced - not Xposed modules or Instafel). "Every" is the package-filtered listing the builder already reads (`list-patches -f <pkg> -x`), so patches declaring no package are not included. Names are expanded at build time from the live listing: a patch the author adds later is picked up automatically, and since Morphe aborts when a patch fails, that automatic pickup can break a build with no change on your side. default: false
included-patches = "'Some Patch'"            # whitespace seperated list of non-default patches to include. default: "". When mixing multiple `patches-source` bundles, you can use `|` to separate the patches for each bundle. To skip a bundle, leave the side empty (e.g. `" | 'Patch for second bundle'"`).
include-stock = "merged"                     # 'merged', 'split' or 'disable'. default: merged
excluded-patches = """\
  'Hide Shorts' \
  'Custom Branding' \
"""                                          # whitespace seperated list of patches to exclude. When mixing multiple `patches-source` bundles, you can use `|` to separate the patches for each bundle. To skip a bundle, leave the side empty (e.g. `" | 'Patch for second bundle'"`).

patcher-args = """\
  -OdarkThemeBackgroundColor=#FF0F0F0F \
  -OanotherOption=true \
"""                                          # Additional arguments passed to the CLI

# --- Patch Source & CLI Release Filtering ---
patches-source-filter = ""                   # Regex to filter patch asset download URL
patches-tag-filter = ""                      # Regex to filter patch release tags
patches-release-name-filter = ""             # Regex to filter patch release titles
cli-source-filter = ""                       # Regex to filter CLI asset download URL
cli-tag-filter = ""                          # Regex to filter CLI release tags
cli-release-name-filter = ""                 # Regex to filter CLI release titles

# --- Upstream APK Source (Choose one) ---
apkmirror-dlurl = "https://www.apkmirror.com/apk/google-inc/youtube"
# uptodown-dlurl = "https://youtube.en.uptodown.com/android"
# apkpure-dlurl = "https://apkpure.com/youtube/com.google.android.youtube"
# apkcombo-dlurl = "https://apkcombo.com/youtube/com.google.android.youtube"
# archive-dlurl = "https://archive.org/download/..."
# github-dlurl = "https://github.com/owner/repo"
# gitlab-dlurl = "https://gitlab.com/owner/repo"
# forgejo-dlurl = "https://codeberg.org/owner/repo"
# direct-dlurl = "https://example.com/app-v1.0.apk"
# local-dlurl = "/path/to/stock.apk"
# cache_repo-dlurl = "https://github.com/org/repo/releases/tag/..."

# --- Extended Source & Download Controls ---
check-sig = false                            # Verify downloaded APK signature
prefer-dl-mode = "auto"                      # "apk", "bundle", or "auto"
custom-microg-patches = ""                   # Custom microg patch list
github-release-name-regex = "^Release v"     # Optional release-name filter
github-release-regex = ""                    # Optional release-tag filter
github-dlurl-regex = ""                      # Optional release download URL filter
github-asset-regex = ""                      # Asset regex for GitHub, GitLab, Forgejo, and Gitea; supports {version} and {arch} (alias: github-regex)
gitlab-release-name-regex = ""               # Optional GitLab release-name filter
gitlab-release-regex = ""                    # Optional GitLab release-tag filter
gitlab-dlurl-regex = ""                      # Optional GitLab release download URL filter
gitlab-dlurl-exclude-filter = ""             # Optional regex to exclude matching GitLab download URLs
forgejo-release-name-regex = ""              # Optional Forgejo release-name filter
forgejo-release-regex = ""                   # Optional Forgejo release-tag filter
forgejo-dlurl-regex = ""                     # Optional Forgejo release download URL filter
forgejo-dlurl-exclude-filter = ""            # Optional regex to exclude matching Forgejo download URLs
apkmirror-release-filter = ""                 # Optional APKMirror release title filter
apkmirror-example-url = ""                    # Example release URL for APKMirror URL synthesis

# --- Module Settings ---
module-prop-name = "youtube-morphe"          # Magisk module identifier (default: "<app>-<author>")
```

---

## Naming, Branding & Filename Resolution

The builder enforces declarative naming conventions across artifact files, release notes, and the website catalog:

| Key | Description | Example |
|---|---|---|
| `app-name` | Human-readable app name | `"YouTube"`, `"Instagram"`, `"Prime Video"` |
| `cli-type` | Low-level patcher type override | `"morphe"`, `"npatch"`, `"lspatch"`, `"apksigner"` |
| `engine-brand` | Optional metadata/branding override; inferred from `cli-type` when omitted | `"Morphe"`, `"NPatch"`, `"LSPatch"` |
| `patch-brand` | Canonical patch identity when using alternative engines | `"ReVanced"`, `"Piko"` |
| `variant` | Visual or feature distinction | `"Nord"`, `"Mocha"`, `"MaterialYou"` |
| `sub-variant` | Packaging / installation variation | `"clone"`, `"alt"` |
| `pkg-name` | Stock upstream package name | `"com.google.android.youtube"` |
| `patched-pkg-name` | Installed package name if changed by clone patches | `"app.rvx.android.youtube"` |

### Output Filename Convention

The engine automatically constructs clean kebab-cased filenames:

```
${app_slug}-${engine_brand_slug}-${patch_brand_slug}${variant:+-$variant}${sub_variant:+-$sub_variant}-v${version}-${arch}.apk
```

**Examples:**
- `app-name = "YouTube"`, `cli-type = "revanced"`, `engine-brand = "ReVanced"`, `patch-brand = "Advanced"`, `variant = "Nord"`
  ➔ `youtube-revanced-advanced-nord-v20.51.39-arm64-v8a.apk`
- `app-name = "Instagram"`, `cli-type = "morphe"`, `engine-brand = "Morphe"`, `patch-brand = "Piko"`, `sub-variant = "clone"`
  ➔ `instagram-morphe-piko-clone-v439.0.0.37.89-arm64-v8a.apk`
- `app-name = "TikTok"`, `cli-type = "morphe"`, `patch-brand = "Piko"`, `sub-variant = "alt"`
  ➔ `tiktok-morphe-piko-alt-v37.5.4-arm64-v8a.apk`

---

## Host Specification & Custom Instances

Both `patches-source-host` and `cli-source-host` support public forges as well as self-hosted git instances.

### Supported Syntaxes

1. **Standard Named Host:**
   ```toml
   patches-source-host = "github"   # https://github.com (default)
   patches-source-host = "gitlab"   # https://gitlab.com
   patches-source-host = "forgejo"  # (Requires custom domain or codeberg)
   patches-source-host = "codeberg" # https://codeberg.org
   patches-source-host = "none"     # Passthrough / local
   ```

2. **Custom Instance Syntax (`host_url|host_type`):**
   ```toml
   # Custom self-hosted Forgejo/Gitea instance
   patches-source-host = "https://git.example.com|forgejo"

   # Custom self-hosted GitLab instance
   patches-source-host = "https://gitlab.internal.company.com|gitlab"
   ```

3. **Direct Domain (Defaults to Forgejo):**
   ```toml
   patches-source-host = "codeberg.org"
   ```

---

## Patch Engines & CLI Modes

The builder supports multiple patch engines and CLI wrappers:

### 1. Morphe Desktop (Default)
```toml
cli-source = "MorpheApp/morphe-desktop"
cli-version = "stable"
```
Supports both `.mpp` patch bundles and classic `.jar` / `.rvp` formats with automated dependency resolution.

### 2. ReVanced CLI
```toml
cli-source = "ReVanced/revanced-cli"
cli-version = "stable"
patches-source = "ReVanced/revanced-patches"
```
Uses ReVanced CLI v4 / v5 argument structures, automatically handling `--patches`, `-b`, and custom aapt2 binaries on Android/Termux.

### 3. Xposed Modules (NPatch / LSPatch)
Inject Xposed modules directly into stock APKs without ReVanced patches:
```toml
[Discord]
cli-source = "JingMatrix/LSPatch"                         # or "7723mod/NPatch"
cli-version = "stable"
patches-source = "revenge-mod/revenge-xposed"           # the Xposed module is the "patches bundle"
patches-version = "stable"
version = "auto"
github-dlurl = "https://github.com/discord/releases/..."
patcher-args = "-l 2"
```

### Signing is handled for you, so never write it here

These tools sign their own output, so the engine passes your release identity to
them itself: `-k <store> <password> <alias> <password>`, where the store is the BKS
one for NPatch and the PKCS12 one for LSPatch (each can only read its own format).
Do **not** put `-k`, a keystore path or any password into `patcher-args`: the
configs are published to the public `data` branch, and the signing password would go
with them. If a build ever reports it cannot find a keystore, that is a CI secret or
a local environment configuration problem, not a config one
(see [docs/contributing.md](docs/contributing.md)).

### `-l` means different things in the two tools

`patcher-args` is passed through verbatim, and the signature-bypass scale is not
shared between them, so a level copied from one tool's docs is a different setting
in the other:

| Tool | Levels | Default | Notes |
|---|---|---|---|
| NPatch | `0` None, `1` Basic, `2` High, `3` Extreme, `4` Seccomp | `1` | `3` and `4` need manager mode and are rejected in embedded (`-m`) mode |
| LSPatch | `0` disable, `1` pm, `2` pm+openat, `3` +raw-syscall hooks | `0` | `3` patches native code, so an app that verifies its own code may notice it |

Omit `-l` to take the tool's own default. The same applies to `--injectdex`: it
puts the loader into the app's own dex list so that *isolated* sub-processes get
hooked, and it is an opt-in for modules that need those processes, not a fix for an
app that crashes on launch.

### 4. Instafel Patcher (Instagram Alpha)

You can natively build Instagram Alpha using the Instafel Patcher engine (`instafel/p-rel`) and Patcher Core (`instafel/pc-rel`).
```toml
[instagram-instafel]
cli-source = "instafel/p-rel"
patches-source = "instafel/pc-rel"
included-patches = "'unlock_developer_options' 'remove_ads' 'instafel'"
```

## Reseam CLI

`cli-source = "Reseam/reseam"` selects the Reseam patcher. It is a native binary
(not a JAR), and `patches-source = "Reseam/patches"` supplies signed `.reseam`
bundles. Use the GitHub mirror for both sources; the Forgejo releases carry no
downloadable assets.

```toml
[YouTube-reseam]
cli-source = "Reseam/reseam"
cli-version = "stable"
patches-source = "Reseam/patches"
patches-version = "stable"
version = "auto"
arch = "both"
apkmirror-dlurl = "https://www.apkmirror.com/apk/google-inc/youtube/"
```

The bundle signer key is read from the bundle's own signed metadata; do **not**
put a `--trust` key or a password into `patcher-args`. Existing patch-selection
keys keep their meaning: `included-patches`/`exclusive-patches` become
`--enable`, `excluded-patches` becomes `--disable`, and `patcher-args` is passed
verbatim (so Reseam flags such as `--option` and `--ignore-versions` can be set
there). `version = "exp"` is rejected: Reseam has no per-version experimental
channel. Reseam bundles declare version names but no ABI-tagged version codes,
so `version-code = auto` resolves empty — set a code explicitly if a download
source needs one.

Reseam can also take a vendor `.apkm`/`.xapk`/`.apks` stock directly: the
tool-neutral `RVB_BUNDLE_PASSTHROUGH` switch (on by default) keeps the bundle
whole instead of apkeditor-merging it at download time; there is no separate
Reseam switch. Reseam then selects the requested ABI itself, and the engine
folds the resulting `.apks` back into the single APK the release and catalogue
expect. Set `RVB_BUNDLE_PASSTHROUGH=false` to return to merged-APK input for
every tool.

## Morphe Bundle Passthrough

### 6. Passthrough Mode
Copies the downloaded stock APK directly without modification:
```toml
[Pure-Stock]
cli-source = "none"
patches-source-host = "none"
apkmirror-dlurl = "https://www.apkmirror.com/apk/..."
```

---

- **Scope**: automatic — no per-app config. Applies per build when the download
  is a bundle; plain `.apk` stocks and all other patcher tools (revanced family,
  Xposed, instafel) are untouched.
- **Cache**: a bundle is stored under the ABIs it actually carries, read off its
  contents: `${pkg}-${version}-${versionCode}-all.xapk` when it holds every arm ABI or
  none, and `${pkg}-${version}-${versionCode}-arm64-v8a.xapk` when it holds only that
  one (`.apkm`/`.apks` likewise). "None" is only concluded after `base.apk` has been
  read too: some apps (Microsoft Office among them) keep their native libraries there
  instead of shipping a `config.<abi>` split, and an arm64-only bundle cached as `-all`
  is one every architecture would then adopt. A universal bundle is shared: for `arch = all`/`auto`
  it goes to morphe whole, and for `arm64-v8a`/`arm-v7a`/`x86`/`x86_64` the engine
  strips only the *other ABIs'* `config.*` members (a `zip -d`, no merge, no re-sign)
  and passes the trimmed bundle, so switching an app from `all` to `both`/`arm64-v8a`
  reuses the cached bundle rather than re-downloading.
  That sharing rested on a premise that is not always true: APKPure and APKCombo publish
  *per-arch* bundles (atvTools 1.3.2 arm64 = base + `config.arm64_v8a` +
  `config.xxxhdpi`, nothing else). Stored as `-all`, such a bundle was adopted by the
  `arm-v7a` build, which trimmed away the only ABI split it had and then failed in the
  patcher for want of `lib/armeabi-v7a`. Keys now come from the artifact, so a build can
  only find a bundle that is able to serve it.
- **Module stock**: `include-stock = merged` merges from the cached bundle on
  demand (throwaway, never cached); `split` reads the bundle directly; `disable`
  needs nothing. All three work with passthrough active.
- **Cache repo (`nullcpy/apks`)**: the bundle is uploaded as-is (it is the file
  the build used); the downloader side already accepts bundle extensions.
- **Kill switch**: set the repo variable `RVB_BUNDLE_PASSTHROUGH=false`
  (Settings → Secrets and variables → Actions → Variables) to revert to the old
  merge-at-download behavior without a code change. Existing merged-`.apk`
  cache entries keep working for any non-morphe tool.

### Multi-Bundle Merging
Pass multiple patch bundles by supplying a quoted, space-separated list:

```toml
patches-source = "'MorpheApp/morphe-patches' 'other/patches'"
patches-source-host = "'github' 'gitlab'"
patches-version = "'latest' 'v1.2.3'"
```

You do **not** need separate files for stable and beta:
- **Single-File Co-existence**: All variants and builds for a brand or patch source can reside in the same `.toml` file.
- **Top-Level Inheritance**: Keys defined at the top of the file before the first `[...]` header (such as `patches-source`, `brand`, `variant`, and `patches-version`) act as file-level defaults. Apps automatically inherit them, keeping app blocks concise and DRY.
- **Default CLI Engine**: `cli-source` defaults to `"MorpheApp/morphe-desktop"` globally and can be completely omitted unless using alternative tools like `7723mod/NPatch`, `instafel/p-rel` or `Reseam/reseam`.
- **Dynamic Pool Routing**:
  - **Stable Only (Default)**: If neither the file-level header nor the app specifies `patches-version`, the app is automatically compiled into the **stable** build pool only.
  - **Both Pools**: Setting `patches-version = "both"` (at the top of the file or in an app block) compiles the app into **both** stable and beta pools.
  - **Beta Only**: Setting `patches-version = "beta"` routes the app exclusively to the beta (pre-release) build pool.
  - **File-Level Defaults**: Setting `patches-version = "both"` (or `"beta"`) at the top applies that channel to all apps in the file unless individually overridden.
  - **Filename Inference**: A filename with `.beta.toml` automatically defaults all apps in that file to beta. Renaming to `*.toml` defaults to stable unless `patches-version = "both"` is set. (A legacy `.dev.toml` spelling is no longer recognized — a source named like `devanced.toml` would otherwise be mistaken for one.)
  - **Concrete Version Pins**: A version number instead of a channel (e.g. `patches-version = "v4.8.3"`) pins that exact release — one app when written in an app block, every app in the file when written at the top level. The generated pool config carries it verbatim and nothing rewrites it.
  - **Channel Resolution**: `"stable"` and `"beta"` are the only channel keywords, and they stay as keywords in the generated config; the build resolves each source's keyword against `state/patch_sources.json`, the watcher's record of that source's current release per channel. One source of truth instead of a stamped copy that can go stale, and a build run is consistent with the state it was generated from because `configs/` and `state/` come from the same `data` commit. A source with no release recorded on that channel falls back to listing the releases live. Any other word is treated as a release tag, so a mistyped channel fails on the release lookup rather than building the wrong thing.
  - **Blocked Sources**: when the forge answers `404` (deleted or renamed), `451` (legal takedown) or `403` (private or access refused), the watcher marks that source `blocked` and freezes its last known tags. A build then **skips every app using it** - keyword or pinned version alike - instead of querying the releases endpoint, because neither a retry nor a live listing can recover a repository that is gone. The app is logged as "Could not get prebuilts" and the run moves on; it comes back on its own once the source is reachable again.
  - **Disabling an App**: Set `enabled = false` to disable an app across all pools.

```toml
# Exclude Patch A in bundle 1, and Patch B in bundle 2:
excluded-patches = "'Patch A' | 'Patch B'"

# Skip bundle 1, include Patch X in bundle 2:
included-patches = "'' | 'Patch X'"
```
> [!NOTE]
> If no `|` delimiter is present, the patch list applies globally to all loaded bundles.

### Exclusive Patches Mode
- `exclusive-patches = true`: Excludes all patches by default; only `included-patches` will be applied.
- `exclusive-patches = "'jkennethcarino/adobo'"`: Makes only the specified bundle exclusive while retaining defaults for other bundles.

### Inclusive Patches Mode
- `inclusive-patches = true`: The mirror of `exclusive-patches`: `true` applies **every** patch the CLI lists for this app, so you curate downwards with `excluded-patches` instead of writing out dozens of `included-patches` names. Boolean only (no patch-source list), cannot be combined with `exclusive-patches`, and needs a tool that can list patches (Morphe/ReVanced - not Xposed modules or Instafel). "Every" is the package-filtered listing the builder already reads (`list-patches -f <pkg> -x`), so patches declaring no package are not included. Names are expanded at build time from the live listing: a patch the author adds later is picked up automatically, and since Morphe aborts when a patch fails, that automatic pickup can break a build with no change on your side. default: false

### Explicit Patch Folder (`patch-folder`)
Bypasses heuristic matching for repos containing patches for multiple applications:
```toml
patch-folder = "youtube"          # Strictly match patches inside the "youtube" folder
patch-folder = "ad backup geo"    # Match multiple folders
patch-folder = "*"                # Wildcard: maps every patch folder in the bundle
```

---

## Version Resolution & Architectures

### Target Versions (`version`)
- `"auto"`: Resolves the latest version supported by all selected patches (recommended).
- `"exp"`: Resolves the latest experimental version from patch metadata; falls back to `"latest"`.
- `"latest"`: Resolves the newest stable upstream version without checking patch compatibility.
- `"beta"`: Resolves the newest beta or alpha release.
- `"19.43.41"`: Pins to an exact application version.

### Target Version Code (`version-code`)
- `"auto"`: Auto-resolves the supported versionCode from patch metadata (e.g. Morphe Desktop).
- `"473623755"`: Explicit versionCode for APKMirror variant matching.
- Architecture-specific mapping:
  ```toml
  version-code = "arm64-v8a: 473623755 | armeabi-v7a: 473623748"
  ```

### Architecture (`arch`)
- `"both"`: Builds both `arm64-v8a` and `armeabi-v7a` (default).
- `"auto"`: Detects available architectures from upstream downloads.
- `"all"`: Universal architecture.
- Explicit: `"arm64-v8a"`, `"armeabi-v7a"`, `"x86_64"`, `"x86"`, or space-separated list (e.g. `"arm64-v8a x86_64"`).

---

## Download Sources (`dlurl`)

Every app must specify exactly one download source:

### 1. APKMirror (`apkmirror-dlurl`)
```toml
apkmirror-dlurl = "https://www.apkmirror.com/apk/google-inc/youtube"
apkmirror-example-url = "https://www.apkmirror.com/apk/google-inc/youtube/youtube-20-40-45-release/"
apkmirror-release-filter = "release" # Regex to filter release titles
version-filter = "^20\\."            # Regex to filter version numbers
prefer-dl-mode = "apk"               # "apk" or "bundle"
dpi = "320dpi nodpi auto"            # Screen DPI selection order
```

### 2. Uptodown (`uptodown-dlurl`)
```toml
uptodown-dlurl = "https://spotify.en.uptodown.com/android"
```

### 3. APKPure (`apkpure-dlurl`)
```toml
apkpure-dlurl = "https://apkpure.com/spotify-music-and-podcasts/com.spotify.music"
```

### 4. APKCombo (`apkcombo-dlurl`)
```toml
apkcombo-dlurl = "https://apkcombo.com/spotify/com.spotify.music"
```

### 5. GitHub Releases (`github-dlurl`)
```toml
github-dlurl = "https://github.com/owner/repo"
# Filter release tag or name:
github-release-regex = "^v[0-9]"
github-release-name-regex = "Stable"
# Match APK asset by architecture:
github-asset-regex = "arm64-v8a: 'MyApp-v{version}-arm64\\.apk' | armeabi-v7a: 'MyApp-v{version}-arm\\.apk'"
```

### 6. GitLab Releases (`gitlab-dlurl`)
```toml
gitlab-dlurl = "https://gitlab.com/owner/repo"
gitlab-release-regex = "^v[0-9]"
gitlab-regex = "MyApp-v{version}\\.apk"
```

### 7. Forgejo / Gitea / Codeberg (`forgejo-dlurl`)
```toml
forgejo-dlurl = "https://codeberg.org/owner/repo"
forgejo-release-regex = "^v[0-9]"
forgejo-regex = "MyApp-v{version}\\.apk"
```

### 8. Direct Download (`direct-dlurl`)
```toml
direct-dlurl = "https://example.com/downloads/com.example.app-1.0.0-all.apk"
```

### 9. Cache Repository (`cache_repo-dlurl`)
Fetches cached stock APKs from your dedicated assets repository (`$APKS_REPO`):
```toml
cache_repo-dlurl = "https://github.com/my-org/apks-cache/releases/tag/com.google.android.youtube"
```

### 10. Local File (`local-dlurl`)
Path to a local `.apk`, `.apks`, or `.xapk` file on disk:
```toml
local-dlurl = "/path/to/stock/com.google.android.youtube-20.40.45.apk"
```

### Extended Filtering & Source Verification

- **Signature Verification (`check-sig`):** Set `check-sig = true` to verify downloaded APK signature.
- **Preferred Mode (`prefer-dl-mode`):** `"apk"`, `"bundle"`, or `"auto"`.
- **Custom MicroG Patches (`custom-microg-patches`):** Supply custom microg patch list or `"'None'"` to bypass.
- **Patch/CLI Release Filters:**
  - `patches-source-filter` / `cli-source-filter`: Regex to filter asset download URLs.
  - `patches-tag-filter` / `cli-tag-filter`: Regex to filter release tags.
  - `patches-release-name-filter` / `cli-release-name-filter`: Regex to filter release titles.
- **GitLab & Forgejo Exclusion:**
  - `gitlab-dlurl-exclude-filter` / `forgejo-dlurl-exclude-filter`: Regex pattern to exclude unwanted release download URLs.

---

## Magisk / KernelSU Modules

The builder can package apps into Magisk / KernelSU root modules:

```toml
build-mode = "both"         # "apk", "module", or "both" (default: "apk")
include-stock = "merged"    # "merged" (includes stock APK inside module), "split", or "disable"
module-prop-name = "my-mod" # Custom module ID (default: "<app>-<author>")
compression-level = 9       # ZIP compression level (0-9)
enable-module-update = true # Generate -update.json and commit to update branch
```

---

## Local Execution (`build.sh`)

Detailed instructions for running builds locally on Linux or Android (Termux), including syntax, options, filters, environment variables, and pre-fetching versions, have been moved to [**`docs/local-build.md`**](docs/local-build.md).

### CI Variables and Secrets

The following values are consumed by `.github/scripts/*` and
`.github/workflows/*`. Configure ordinary values as GitHub **Variables** and
credentials or private material as GitHub **Secrets**. Secrets must never be
committed to TOML, JSON, workflow files, or build logs.

| Name | Type | Used by | Purpose / default |
|---|---|---|---|
| `APKS_REPO` | Variable | `build.yml` | Repository used for APK cache uploads. |
| `APKS_REPO_URL` | Variable | `build.yml`, download helpers | Cache repository URL; falls back to `APKS_REPO`. |
| `RVB_MORPHE_PASSTHROUGH` | Variable | `build.yml`, `utils.sh` | Enables Morphe bundle passthrough; defaults to `true`. |
| `UPLOAD_CONCURRENCY` | Variable | `build.yml` | Upload worker count; defaults to `4`. |
| `KEYSTORE_ALIAS` | Variable | `ci.yml`, `build.yml` | Signing key alias; defaults to `jhc`. |
| `RELEASE_NOTES_WEBSITE_LINK` | Variable | `build.yml` | Website link included in release notes. |
| `BATCH_CONFIG_PARTS` | Variable | `ci_generate_configs.sh` | Number of batch config fragments; defaults to `16`. |
| `FORCE_BATCH_CONFIGS` | Variable | `ci_generate_configs.sh` | Forces batch config generation. |
| `DISABLE_CONFIG_UPDATE` | Variable | `ci_generate_configs.sh` | Disables generated config updates. |
| `SKIP_VERSION_CHECK` | Variable | `ci_generate_configs.sh` | Skips app/patch version checks. |
| `CI_FETCH_ALLOWED_APPS` | Variable | `ci_fetch_app_versions.sh` | Limits version fetching to selected app names. |
| `CONFIG_FILES` / `CONFIG_DIR` | Variable | `ci_fetch_app_versions.sh` | Overrides the config file list or root config directory. |
| `NO_SLEEP` / `CI_FETCH_NO_SLEEP` | Variable | `ci_fetch_app_versions.sh` | Disables request throttling during local/CI fetching. |
| `CFB_URL` | Variable | `cf_get.py`, download helpers | Cloudflare Bypasser endpoint. |
| `TRAWL_URL` | Variable | `cf_get.py`, download helpers | Trawl endpoint. |
| `KEYSTORE_BASE64` | Secret | `ci.yml`, `build.yml` | Base64-encoded signing keystore. |
| `KEYSTORE_FILE` | Secret | `build.yml` | Keystore file content/path supplied by CI. |
| `KEYSTORE_PASSWORD` | Secret | `ci.yml`, `build.yml` | Keystore password. |
| `KEYSTORE_KEY_PASSWORD` | Secret | `ci.yml`, `build.yml` | Private-key password; falls back to `KEYSTORE_PASSWORD`. |
| `APKS_REPO_TOKEN` | Secret | `build.yml` | Token for cache repository releases/uploads. |
| `PERSONAL_ACCESS_TOKEN` | Secret | build and release workflows | GitHub API/release token fallback. |
| `GH_TOKEN` / `GITHUB_TOKEN` | Secret / GitHub-provided | GitHub CLI/API actions | GitHub API authentication; `GITHUB_TOKEN` is provided by Actions. |

`GITHUB_OUTPUT`, `GITHUB_REPOSITORY`, `GITHUB_SERVER_URL`, `GITHUB_ACTIONS`,
and `RUNNER_*` values are GitHub-provided runtime variables. They do not need
to be configured manually. The scripts also use local output paths such as
`FETCHED_APP_VERSIONS_FILE`, `APP_VERSIONS_FILE`, and `GITHUB_OUTPUT` when
running outside Actions.

---

## CI Workflow & Automation

### App Version Fetching

`.github/scripts/ci_fetch_app_versions.sh` reads enabled apps from
`configs/patches/*.toml`, queries their configured download sources, applies
the source and asset regex filters, and updates the tracked app-version data.
It supports GitHub, GitLab, Forgejo/Gitea, APKMirror, Uptodown, APKPure, and
APKCombo sources, while preserving unchanged versions when only selected apps
are requested.

GitHub Actions automates compilation, testing, and distribution:

1. **Config Compilation:** `.github/scripts/compile_patch_configs.py` parses `configs/patches/*.toml` and generates the stable, beta, and both configuration sets.
2. **Patch Change Inspection (`ci_check_app_patches.py`):**
   - Automatically detects new releases across GitHub, GitLab, and Forgejo/Gitea.
   - Computes granular checksums of patch bytecode per application.
   - Queues only the apps impacted by patch updates, preventing unnecessary rebuilds.
3. **App Version Tracking (`configs/app_versions.json`):**
   - Continuously scrapes APKMirror, Uptodown, and GitHub for new stock APK releases.
   - When a new version is detected, queues the app for build.
   - Adding `"_check_only_listed": true` limits checking to existing entries.

---

## Website Catalog & Metrics Synchronization

The builder maintains the web catalog published to GitHub Pages directly from the `gh-pages` branch:

- **Branch-Hosted Website & Manifests:** Release manifests are committed directly to `gh-pages:manifests/<tag>.json` and cumulative archive manifests to `gh-pages:manifests/archive/{stable,beta}.json`.
- **In-Repo Catalog Rebuilds:** External webhook dispatches and external website repositories have been eliminated. `.github/workflows/rebuild-catalog.yml` runs directly against the local tree on `gh-pages` and updates `data.json` and `data.json.gz`.
- **APKs Cache Repository (`$APKS_REPO`):** Dedicated assets repository configured via `APKS_REPO` using `APKS_REPO_TOKEN` (falling back to `PERSONAL_ACCESS_TOKEN`, then `GH_TOKEN` / `GITHUB_TOKEN`).
