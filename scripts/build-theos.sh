#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
if [[ -z "${THEOS:-}" ]]; then
    for candidate in "$root/.theos" "$root/../.theos" /opt/theos; do
        if [[ -f "$candidate/makefiles/common.mk" ]]; then
            THEOS="$candidate"
            break
        fi
    done
fi

if [[ -z "${THEOS:-}" || ! -f "$THEOS/makefiles/common.mk" ]]; then
    echo 'Set THEOS to an existing Theos installation with an iPhoneOS SDK and Swift toolchain.' >&2
    exit 2
fi
THEOS=$(cd -- "$THEOS" && pwd -P)
export THEOS

# Optional standalone Linux cross-toolchain. Leave system Swift and existing
# Theos tools unchanged. An explicit environment setting retains precedence.
cross="$THEOS/toolchain/kyo-swift58"
if [[ $(uname -s) == Linux && -x "$cross/linux/iphone/bin/swiftc" ]]; then
    export SDKBINPATH="${SDKBINPATH:-$cross/linux/iphone/bin}"
    export SWIFTBINPATH="${SWIFTBINPATH:-$cross/linux/iphone/bin}"
    export PATH="$cross/linux/host/bin:$PATH"
    if [[ -d "$cross/compat" ]]; then
        export LD_LIBRARY_PATH="$cross/compat${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    fi
fi

cd -- "$root"
make --no-print-directory DEBUG=0 kyotok-library "$@"
artifact="$root/build/theos/KyoTok.dylib"

# Do not report a host ELF or a non-dylib output as the library.
description=$(LC_ALL=C file -b "$artifact")
if [[ "$description" != *Mach-O* || "$description" != *arm64* || "$description" != *"dynamically linked shared library"* ]]; then
    printf 'Unexpected binary format: %s\n' "$description" >&2
    exit 1
fi
printf '%s\n%s\n' "$artifact" "$description"
