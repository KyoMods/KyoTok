<p align="center">
  <img src="docs/kyotok-icon.png" width="112" height="112" alt="KyoTok app icon">
</p>

<h1 align="center">KyoTok</h1>

<p align="center">
  iOS tweak for <strong>TikTok 48.3.0</strong> (<code>com.zhiliaoapp.musically</code>) designed for jailed/sideloaded injection — no CydiaSubstrate or libhooker required.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Version-v1-E85A82?style=flat-square" alt="KyoTok v1">
  <img src="https://img.shields.io/badge/iOS-16.0%2B-007AFF?style=flat-square" alt="iOS 16.0 or later">
  <img src="https://img.shields.io/badge/Arch-arm64-111319?style=flat-square" alt="arm64">
  <img src="https://img.shields.io/badge/Theos-Logos%20%28internal%29-369FEA?style=flat-square" alt="Theos / Logos internal">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-AGPLv3-blue?style=flat-square" alt="License: AGPLv3"></a>
</p>

Packages TikTok with `KyoTok.dylib` injected, sets the app display name to **KyoTok**, sets the Bundle ID to `app.kyotok.ios` (`app.kyotok.ios.<extension>` for bundled extensions, keeping `com.zhiliaoapp.musically` at runtime via `KyoTokBundleIdentity.x`), makes **Classic** the default primary icon, and keeps the stock TikTok icon selectable as an alternate icon.

---

## Features

Accessible from both the passthrough floating toggle button and the injected **KyoTok** entry inside TikTok Settings (with up to 4 pinned quick settings on the home screen).

### Feed & Reposts
- **Feed filters & clean mode:** hide ads and splash promos, skip live streams, toggle a clean distraction-free overlay, and require confirmation before liking or following.
- **Exact formatting:** full unrounded counters (`12 483` instead of `12.5K`) and exact date/time labels.
- **Repost controls:** Liquid Glass repost bubble (`lg_reposts`), repost note text, long-press like to repost, repost likes, reposting your own videos, comment reposts, filtering non-following reposts, and hiding DM repost tags.

### Downloads, Player & Camera
- **Downloads & text:** watermark-free video/photo downloads, bypass download restrictions, and long-press copy for descriptions and comments.
- **Playback:** auto-scroll after video end, remembered playback speed (`0.5×`–`3.0×`), background audio, and fill-screen scaling.
- **Performance & camera:** 60 FPS camera pipeline hooks, anti-HDR toggle, 120 Hz ProMotion interface support, and fast mode.

### Privacy & Region
- **Ghost privacy:** disable read receipts and hide typing indicators in DMs.
- **Chat UX:** per-message timestamps, unstack shared video cards in DMs (`disable_dm_video_stack`), and mark-all-read helper.
- **Links & region:** open external links in Safari and choose among 13 region/carrier override presets (including system default).

### Appearance, Liquid Glass & Pixel Pet
- **Native Liquid Glass dock:** floating tab bar capsule on iOS 26+ with customizable style (`Clear` / `Tinted`), theme (`Auto` / `Dark` / `Light`), tint color & alpha, corner radius, shadow, selection pill, auto-fit, and a live interactive preview. Mutually exclusive full-bar matte blur option.
- **Avatar shapes & styling:** 7 custom avatar shapes (`Circle`, `Squircle`, `Rounded`, `Hexagon`, `Diamond`, `Heart`, `Wavy`) with adaptive story rings, rounded profile covers, 6 accent color presets, OLED dim, and quiet StoreKit rating prompts.
- **Pixel-art companion:** procedural nearest-neighbor pixel pet (`Cat`, `Fox`, `Penguin`, `Shiba`, `Boykisser`) with drag-and-drop safe-area persistence, `CADisplayLink` gravity/throw/bounce physics, feed/like/follow reactions, and an interactive snow banner.
- **Experimental Liquid Glass Suite:** opt-in master toggle (`lg_tiktok_master`) plus individual toggles for the full-width side drawer (`lg_side_drawer`), comments, TUX sheets/menus/popovers, share sheet, chat chrome/input bar, profile header, feed top bar, search bar, inbox chrome, TikTok settings pages, and feed right-rail glass icon silhouettes with optical refraction and shared tint.

---

## App Icons

9 vector KyoTok icons (`assets/icons/*.svg`) rendered as opaque RGB PNGs (`60x60@2x`, `60x60@3x`, `76x76@2x~ipad`). **Classic** is bundled as the default primary icon (`CFBundlePrimaryIcon`), and the original TikTok icon is preserved as `KyoTokIcon_TikTok` in `CFBundleAlternateIcons` (10 options total in the 5×2 **Appearance → App Icon** picker).

| | | |
| :---: | :---: | :---: |
| <img src="docs/icons/Classic.png" width="72" height="72" alt="Classic"><br>**Classic** *(default)* | <img src="docs/icons/OLED.png" width="72" height="72" alt="OLED"><br>**OLED** | <img src="docs/icons/Frost.png" width="72" height="72" alt="Frost"><br>**Frost** |
| <img src="docs/icons/Spring.png" width="72" height="72" alt="Spring"><br>**Spring** | <img src="docs/icons/Summer.png" width="72" height="72" alt="Summer"><br>**Summer** | <img src="docs/icons/Autumn.png" width="72" height="72" alt="Autumn"><br>**Autumn** |
| <img src="docs/icons/Sunset.png" width="72" height="72" alt="Sunset"><br>**Sunset** | <img src="docs/icons/Halloween.png" width="72" height="72" alt="Halloween"><br>**Halloween** | <img src="docs/icons/Christmas.png" width="72" height="72" alt="Christmas"><br>**Christmas** |

---

## Project Structure

```text
KyoTok/
├── assets/icons/                 # 9 source vector KyoTok icons (.svg)
├── docs/                         # Rounded README hero icon and 3×3 gallery previews
├── scripts/
│   ├── setup-theos.sh            # Clones Theos and checks SDK / cross-toolchain layout
│   ├── build-theos.sh            # Builds arm64 build/theos/KyoTok.dylib
│   └── package-ipa.sh            # Renders icons, patches Info.plist, injects LC_LOAD_DYLIB
├── src/
│   ├── Tweak.x                   # %ctor entry point, overlay install, Settings row proxy
│   ├── Core/                     # KyoTokSettings (all toggles, presets, avatar path builder)
│   ├── Pet/                      # Procedural pixel-art sprites, AI, drag & gravity physics
│   ├── UI/                       # Overlay panel, glass components, pickers, snow banner, preview
│   ├── LiquidSuite/              # 36 Logos modules (surface helpers, rail glass, banner, drawer)
│   └── Hooks/                    # 15 Logos modules (feed, tab bar, player, camera, visual, social, system)
└── Makefile
```

---

## Building

### Requirements
- Linux with [Theos](https://theos.dev), an `arm64` iPhoneOS cross-toolchain (`clang`, `ld`, `ldid`, `otool`, `lipo`), and `iPhoneOS16.5.sdk` (defaults to `.theos/` in the project root; override with `THEOS`).
- `python3` with `Pillow`, `rsvg-convert` (librsvg), `unzip`, and `zip` (optional; falls back to Python `zipfile`).
- A decrypted `TikTok_48.3.0.ipa` (`48.2.0` is also accepted by the packager).

### Build the dylib

```bash
./scripts/build-theos.sh
```

Output: `build/theos/KyoTok.dylib`

### Package an unsigned IPA

```bash
./scripts/package-ipa.sh
# or specify a custom input IPA:
SOURCE_IPA="/path/to/TikTok_48.3.0.ipa" ./scripts/package-ipa.sh
```

Output: `build/theos/KyoTok-48.3.0-inject-only-unsigned.ipa`

`scripts/package-ipa.sh` performs these steps and checks:
1. Rebuilds `KyoTok.dylib` and strips existing signatures (`ldid -r`).
2. Ensures `MinimumOSVersion` is at least `16.0`, sets `CFBundleDisplayName` and `CFBundleName` to `KyoTok`, sets `CFBundleIdentifier` to `app.kyotok.ios` (override with `BUNDLE_ID`), and rewrites all `PlugIns/*.appex` bundle ID prefixes from `com.zhiliaoapp.musically.` to `app.kyotok.ios.`.
3. Rasterizes `assets/icons/*.svg` into opaque RGB PNGs, configures `KyoTokIcon_Classic` as `CFBundlePrimaryIcon` (omitting `CFBundleIconName` so iOS loads the PNGs directly), and decodes Apple `CgBI` stock TikTok PNGs into `KyoTokIcon_TikTok` in `CFBundleAlternateIcons`.
4. Injects `LC_LOAD_DYLIB` for `@executable_path/Frameworks/KyoTok.dylib` into `Payload/TikTok.app/TikTok`.
5. Verifies archive integrity (`unzip -tq`), symlink absence, icon presence, rewritten main/extension bundle IDs, install name (`otool -D`), and system-only dependencies (`otool -L`).

### Script check & device smoke test

```bash
bash -n scripts/build-theos.sh scripts/package-ipa.sh
idevicesyslog -m 'KyoTok loaded'
```

Sign the unsigned IPA with your own certificate and provisioning profile (e.g. `zsign`, SideStore, AltStore, or Sideloadly) before installing. Keep IPAs, binaries, toolchains, certificates, provisioning profiles, and passwords out of version control.

---

## License

KyoTok is licensed under the **GNU Affero General Public License v3.0 (AGPL-3.0)** — see [LICENSE](LICENSE) for details.
