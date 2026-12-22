# Wine OpenGL Core Context Compat Fix

A Homebrew tap providing a patched Wine Stable cask for Intel macOS. It lets Windows OpenGL applications create an OpenGL 3.3 core-profile context when they request one without `WGL_CONTEXT_FORWARD_COMPATIBLE_BIT_ARB`.

## The problem

macOS only exposes OpenGL 3.2+ contexts as forward-compatible core profiles. Wine's macOS `winemac.drv` driver enforces that rule and rejects `wglCreateContextAttribsARB` calls that ask for a core profile without the forward-compatible flag.

Some Windows OpenGL applications — including several demoscene intros — request a 3.3 core context that way. Under stock Wine on macOS, context creation fails and the application exits immediately.

## The fix

The cask's `postflight_steps` patch one byte in Wine's macOS driver, `winemac.so`:

- File offset: `0x31b6b`
- Change: `0x74` (`je`) → `0xeb` (`jmp`)
- Target build: Wine Stable `11.0_1` (`wine-stable-11.0_1-macos-x64`), SHA-256 `7687c4095ea6dba1761052ac19d46db3409a36f2bc827b79c6e32bf779df59f4`

The original file is backed up as `winemac.so.orig` and the patched dylib is re-signed ad-hoc. If the `winemac.so` hash or patch signature doesn't match, installation fails instead of modifying an unknown build.

The postflight also removes the `com.apple.quarantine` attribute from the unsigned Wine app so it launches without hanging on Gatekeeper.

## Requirements

- Intel (`x86_64`) Mac. This tap targets the `macos-x64` Wine build and is not intended for Apple Silicon.
- Homebrew
- Homebrew 7 or later, which requires explicitly trusting non-official taps.

Tested on macOS 26.7.3 (Tahoe) with an AMD Radeon Pro 5700 XT. The 64-bit demos tested launched and rendered fullscreen; packed 32-bit demos still fail under Wine for unrelated reasons.

## Installation

```bash
brew tap asbjornu/wine-opengl-core-context-compat-fix
brew trust --tap asbjornu/wine-opengl-core-context-compat-fix
brew install --cask asbjornu/wine-opengl-core-context-compat-fix/wine-opengl-core-context-compat-fix
```

Or with `brew bundle`:

```ruby
tap "asbjornu/wine-opengl-core-context-compat-fix"
cask "wine-opengl-core-context-compat-fix"
```

This cask conflicts with the upstream `wine-stable`, `wine@devel`, and `wine@staging` casks. Its binaries are installed as the usual `wine`, `winecfg`, etc., so existing commands continue to work:

```bash
wine --version
wine /path/to/app.exe
```

## Uninstall

```bash
brew uninstall --cask wine-opengl-core-context-compat-fix
```

`~/.wine` is preserved unless you explicitly run `brew uninstall --cask --zap wine-opengl-core-context-compat-fix`.

## Important notes

- **Version-specific patch:** The cask pins Wine `11.0_1`. When upstream Wine updates, the patch offset and hash must be re-verified and this cask updated. The hash guard intentionally refuses unknown `winemac.so` builds.
- **What is distributed:** This tap only contains Homebrew cask metadata and the patch steps. The Wine archive is downloaded directly from the upstream [Gcenx/macOS_Wine_builds](https://github.com/Gcenx/macOS_Wine_builds) release.
- **Not affiliated with upstream:** This is an unofficial compatibility patch, not part of WineHQ or Gcenx's Wine builds. Credit for Wine and the macOS Wine builds belongs to their respective authors.
- **Maintenance:** The cask is based on [`Gcenx/homebrew-wine`](https://github.com/Gcenx/homebrew-wine). The included GitHub Actions workflows run Homebrew tap syntax/audit checks and watch for upstream version bumps.

## Automated updates

- **Wine cask:** `.github/workflows/autobump.yml` runs `brew bump --no-fork --open-pr --bump-synced --tap="$TAP_NAME"` every 6 hours, and can also be triggered manually with `workflow_dispatch`. It uses the cask's `livecheck` block to detect new [Gcenx/macOS_Wine_builds](https://github.com/Gcenx/macOS_Wine_builds) releases and opens a pull request updating `version` and `sha256`.
- **GitHub Actions:** `.github/dependabot.yml` checks the workflow actions weekly and opens grouped pull requests.
- **Local update:** after a pull request is merged, run `brew update` to refresh the tap checkout, then `brew upgrade --cask wine-opengl-core-context-compat-fix` to install the updated cask.

Renovate and Dependabot do not natively support Homebrew cask `version`/`sha256` updates (Renovate's `homebrew` manager only covers Formula files), so Homebrew's built-in `brew bump` workflow is the appropriate mechanism for this repository.

### Patch guard when Wine updates

The autobump pull request updates the cask's `version` and `sha256` automatically, but the `winemac.so` patch itself is version-specific. If a new Wine build changes the driver's hash or patch offset, the macOS CI install/postflight will fail intentionally. Update `EXPECTED_SHA` (the SHA-256 of the unpatched `winemac.so.orig`) and, if necessary, the patch offset/signature bytes in `Casks/wine-opengl-core-context-compat-fix.rb` before merging. Do not auto-merge new Wine bumps without verifying the patch.
