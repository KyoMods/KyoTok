#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
theos_dir="${THEOS:-$root/.theos}"
theos_repo="https://github.com/theos/theos.git"

if [[ -f "$theos_dir/makefiles/common.mk" ]]; then
    printf 'Theos already present at %s\n' "$theos_dir"
else
    printf 'Cloning Theos into %s...\n' "$theos_dir"
    git clone --depth 1 --recursive --shallow-submodules "$theos_repo" "$theos_dir"
fi

mkdir -p "$theos_dir/sdks" "$theos_dir/toolchain"

printf '\nSetup check:\n'
if [[ -d "$theos_dir/sdks/iPhoneOS16.5.sdk" ]]; then
    printf '  [ok] SDK found: %s\n' "$theos_dir/sdks/iPhoneOS16.5.sdk"
else
    printf '  [missing] Place iPhoneOS16.5.sdk in %s\n' "$theos_dir/sdks/iPhoneOS16.5.sdk"
fi

if [[ $(uname -s) == Linux ]]; then
    if [[ -x "$theos_dir/toolchain/kyo-swift58/linux/iphone/bin/swiftc" ]]; then
        printf '  [ok] Linux cross-toolchain found: %s\n' "$theos_dir/toolchain/kyo-swift58"
    else
        printf '  [missing] Install Linux iOS cross-toolchain into %s/toolchain/ (build-theos.sh auto-detects kyo-swift58)\n' "$theos_dir"
    fi
fi

if [[ -f "$root/TikTok_48.2.0.ipa" ]]; then
    printf '  [ok] Source IPA found: %s\n' "$root/TikTok_48.2.0.ipa"
else
    printf '  [missing] Place decrypted TikTok_48.2.0.ipa in %s\n' "$root/TikTok_48.2.0.ipa"
fi

printf '\nNext steps:\n'
printf '  ./scripts/build-theos.sh\n'
printf '  ./scripts/package-ipa.sh\n'
