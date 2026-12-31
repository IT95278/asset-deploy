#!/bin/bash

set -euo pipefail

echo -e "\033[36mIP Collector - One-Click Runner\033[0m"

# Standardized 2026-09-14 (audit DP-01/DP-03/DP-06/W2-03/W2-05/W2-09):
#   - SHA256 verification REQUIRED before execution (fail-closed; escape hatch:
#     ASSET_DEPLOY_ALLOW_UNVERIFIED=1 warns loudly and skips verification, or pin
#     ASSET_DEPLOY_SHA256, or publish "<binary>.sha256" next to the binary).
#   - Binary cached in ~/.cache/asset-collector; outputs land there (visible), no /tmp litter.
#   - Exit code propagated via exec. Minimum-size gate on downloads (W2-09).
#   - SMART data / serial numbers need root, so the runner asks for it by default (sudo)
#     and elevates ONLY the already-verified binary.  A refused or unavailable sudo falls
#     back to a rootless run.  ASSET_DEPLOY_ELEVATE=0 turns the request off.
#   - Platform/ABI selection (before any download/hash verification):
#     FreeBSD (`uname -s` == FreeBSD) uses the FreeBSD ELF from bin/freebsd and
#     never enters the Linux branch.  On Linux the machine architecture is
#     checked first: armv7l/armv8l/armv6l uses the ARMv7 hard-float (armhf)
#     executable from bin/linux-armv7 (glibc 2.17 baseline); aarch64/arm64 uses
#     the ARM64 executable from bin/linux-arm64 (glibc 2.17 baseline);
#     x86_64/amd64 probes glibc and uses the modern asset-collector when
#     glibc >= 2.38, otherwise (older glibc such as CentOS 7 / 2.17, musl,
#     undetectable libc) falls back to asset-collector-legacy (glibc 2.17
#     baseline, static libstdc++/libgcc); any other Linux architecture exits
#     with a clear error.
#     ASSET_DEPLOY_LINUX_VARIANT=modern|legacy overrides the x86_64 probe only.

# NOTE: keep the URL list identical to run_asset_collector.bat / run_asset_collector.ps1.

if [ -n "${ASSET_DEPLOY_RELEASE_URL:-}" ]; then
    BASE_URLS=("${ASSET_DEPLOY_RELEASE_URL}")
    FREEBSD_BASE_URLS=("${ASSET_DEPLOY_RELEASE_URL}")
    ARMV7_BASE_URLS=("${ASSET_DEPLOY_RELEASE_URL}")
    ARM64_BASE_URLS=("${ASSET_DEPLOY_RELEASE_URL}")
else
    useCdn="${ASSET_DEPLOY_USE_CDN:-1}"
    useCdn="$(echo "$useCdn" | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')"
    if [ "$useCdn" = "0" ] || [ "$useCdn" = "false" ] || [ "$useCdn" = "no" ]; then
        BASE_URLS=("https://gh-proxy.org/https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/linux" "https://cdn.gh-proxy.org/https://github.com/IT95278/asset-deploy/raw/main/bin/linux" "https://hk.gh-proxy.org/https://github.com/IT95278/asset-deploy/raw/main/bin/linux" "https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/linux" "https://cdn.jsdelivr.net/gh/IT95278/asset-deploy@main/bin/linux" "https://ghproxy.com/https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/linux")
        FREEBSD_BASE_URLS=("https://gh-proxy.org/https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/freebsd" "https://cdn.gh-proxy.org/https://github.com/IT95278/asset-deploy/raw/main/bin/freebsd" "https://hk.gh-proxy.org/https://github.com/IT95278/asset-deploy/raw/main/bin/freebsd" "https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/freebsd" "https://cdn.jsdelivr.net/gh/IT95278/asset-deploy@main/bin/freebsd" "https://ghproxy.com/https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/freebsd")
        ARMV7_BASE_URLS=("https://gh-proxy.org/https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/linux-armv7" "https://cdn.gh-proxy.org/https://github.com/IT95278/asset-deploy/raw/main/bin/linux-armv7" "https://hk.gh-proxy.org/https://github.com/IT95278/asset-deploy/raw/main/bin/linux-armv7" "https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/linux-armv7" "https://cdn.jsdelivr.net/gh/IT95278/asset-deploy@main/bin/linux-armv7" "https://ghproxy.com/https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/linux-armv7")
        ARM64_BASE_URLS=("https://gh-proxy.org/https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/linux-arm64" "https://cdn.gh-proxy.org/https://github.com/IT95278/asset-deploy/raw/main/bin/linux-arm64" "https://hk.gh-proxy.org/https://github.com/IT95278/asset-deploy/raw/main/bin/linux-arm64" "https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/linux-arm64" "https://cdn.jsdelivr.net/gh/IT95278/asset-deploy@main/bin/linux-arm64" "https://ghproxy.com/https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/linux-arm64")
    else
        BASE_URLS=("https://gh-proxy.org/https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/linux" "https://cdn.gh-proxy.org/https://github.com/IT95278/asset-deploy/raw/main/bin/linux" "https://hk.gh-proxy.org/https://github.com/IT95278/asset-deploy/raw/main/bin/linux" "https://cdn.jsdelivr.net/gh/IT95278/asset-deploy@main/bin/linux" "https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/linux" "https://ghproxy.com/https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/linux")
        FREEBSD_BASE_URLS=("https://gh-proxy.org/https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/freebsd" "https://cdn.gh-proxy.org/https://github.com/IT95278/asset-deploy/raw/main/bin/freebsd" "https://hk.gh-proxy.org/https://github.com/IT95278/asset-deploy/raw/main/bin/freebsd" "https://cdn.jsdelivr.net/gh/IT95278/asset-deploy@main/bin/freebsd" "https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/freebsd" "https://ghproxy.com/https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/freebsd")
        ARMV7_BASE_URLS=("https://gh-proxy.org/https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/linux-armv7" "https://cdn.gh-proxy.org/https://github.com/IT95278/asset-deploy/raw/main/bin/linux-armv7" "https://hk.gh-proxy.org/https://github.com/IT95278/asset-deploy/raw/main/bin/linux-armv7" "https://cdn.jsdelivr.net/gh/IT95278/asset-deploy@main/bin/linux-armv7" "https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/linux-armv7" "https://ghproxy.com/https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/linux-armv7")
        ARM64_BASE_URLS=("https://gh-proxy.org/https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/linux-arm64" "https://cdn.gh-proxy.org/https://github.com/IT95278/asset-deploy/raw/main/bin/linux-arm64" "https://hk.gh-proxy.org/https://github.com/IT95278/asset-deploy/raw/main/bin/linux-arm64" "https://cdn.jsdelivr.net/gh/IT95278/asset-deploy@main/bin/linux-arm64" "https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/linux-arm64" "https://ghproxy.com/https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/linux-arm64")
    fi
fi


# ---- Platform/ABI selection (before any download/verify) ----
UNAME_S="$(uname -s 2>/dev/null || echo unknown)"

if [ "$UNAME_S" = "FreeBSD" ]; then
    # FreeBSD ELF is a different ABI from Linux: never run glibc detection or
    # fall back to a Linux executable here.
    BASE_URLS=("${FREEBSD_BASE_URLS[@]}")
    SELECTED_VARIANT="freebsd"
    BINARY_NAME="asset-collector"
    CACHE_NAME="asset-collector"
    echo "Detected FreeBSD → using asset-collector (freebsd)"
else
    # ---- Linux: architecture dispatch before the glibc probe ----
    UNAME_M="$(uname -m 2>/dev/null || echo unknown)"
    ARCH_MODE="x86"
    if [ "$UNAME_S" = "Linux" ]; then
        case "$UNAME_M" in
            armv7l|armv8l|armv6l)
                ARCH_MODE="armv7"
                ;;
            aarch64|arm64)
                ARCH_MODE="arm64"
                ;;
            x86_64|amd64)
                ARCH_MODE="x86"
                ;;
            *)
                echo "ERROR: unsupported Linux architecture: ${UNAME_M:-unknown}" >&2
                echo "  This package ships executables for x86_64 (asset-collector modern/legacy)," >&2
                echo "  ARMv7 hard-float (armv7l/armv8l/armv6l -> bin/linux-armv7/asset-collector) and" >&2
                echo "  ARM64 (aarch64/arm64 -> bin/linux-arm64/asset-collector) only." >&2
                echo "  Other architectures are not supported by run_asset_collector.sh." >&2
                exit 2
                ;;
        esac
    fi

    if [ "$ARCH_MODE" = "armv7" ]; then
        # ARMv7 hard-float (e.g. QNAP TS-X31XU): one armhf executable with the
        # glibc 2.17 baseline; no glibc version probing is needed.
        BASE_URLS=("${ARMV7_BASE_URLS[@]}")
        SELECTED_VARIANT="armv7"
        BINARY_NAME="asset-collector"
        CACHE_NAME="asset-collector-armv7"
        echo "Detected Linux/$UNAME_M → using asset-collector (armv7 hard-float)"
        VARIANT_OVERRIDE="$(echo "${ASSET_DEPLOY_LINUX_VARIANT:-}" | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]')"
        if [ -n "$VARIANT_OVERRIDE" ] && [ "$VARIANT_OVERRIDE" != "auto" ]; then
            echo "Note: ASSET_DEPLOY_LINUX_VARIANT='$VARIANT_OVERRIDE' is ignored on ARMv7 (only one armhf build)."
        fi
    elif [ "$ARCH_MODE" = "arm64" ]; then
        # ARM64 / aarch64 (ARMv8): one arm64 executable with the glibc 2.17 baseline.
        BASE_URLS=("${ARM64_BASE_URLS[@]}")
        SELECTED_VARIANT="arm64"
        BINARY_NAME="asset-collector"
        CACHE_NAME="asset-collector-arm64"
        echo "Detected Linux/$UNAME_M → using asset-collector (arm64 / aarch64)"
        VARIANT_OVERRIDE="$(echo "${ASSET_DEPLOY_LINUX_VARIANT:-}" | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]')"
        if [ -n "$VARIANT_OVERRIDE" ] && [ "$VARIANT_OVERRIDE" != "auto" ]; then
            echo "Note: ASSET_DEPLOY_LINUX_VARIANT='$VARIANT_OVERRIDE' is ignored on ARM64 (only one arm64 build)."
        fi
    else
    # ---- Select the Linux binary for this host's libc (before any download/verify) ----
    # Modern builds are linked against glibc 2.38 (GCC 14 / Ubuntu 24.04 baseline); the
    # legacy build keeps a glibc 2.17 symbol baseline with static libstdc++/libgcc so it
    # also runs on CentOS 7 and other older distributions.  Keep this threshold in sync
    # with the published modern asset-collector (objdump -T max GLIBC_*).
    MODERN_MIN_GLIBC_MAJOR=2
    MODERN_MIN_GLIBC_MINOR=38

    LIBC_KIND="unknown"
    GLIBC_VERSION=""
    if command -v getconf >/dev/null 2>&1; then
        libc_line="$(getconf GNU_LIBC_VERSION 2>/dev/null || true)"
        case "$libc_line" in
            glibc\ *)
                GLIBC_VERSION="$(echo "$libc_line" | awk '{print $2}' | grep -E '^[0-9]+\.[0-9]+' || true)"
                [ -n "$GLIBC_VERSION" ] && LIBC_KIND="glibc"
                ;;
        esac
    fi
    if [ "$LIBC_KIND" != "glibc" ] && command -v ldd >/dev/null 2>&1; then
        # BusyBox images may have ldd without --version, or ldd may fail; never abort.
        ldd_line="$(ldd --version 2>&1 | head -n1 || true)"
        case "$ldd_line" in
            *musl*)
                LIBC_KIND="musl"
                ;;
            *GLIBC*|*glibc*|*"GNU C Library"*|*"GNU libc"*)
                GLIBC_VERSION="$(echo "$ldd_line" | grep -Eo '[0-9]+\.[0-9]+' | head -n1 || true)"
                [ -n "$GLIBC_VERSION" ] && LIBC_KIND="glibc"
                ;;
        esac
    fi

    glibc_meets_modern() {
        local ver="$1" major minor
        major="${ver%%.*}"
        minor="${ver#*.}"
        minor="${minor%%.*}"
        [ "$major" -gt "$MODERN_MIN_GLIBC_MAJOR" ] 2>/dev/null && return 0
        [ "$major" -eq "$MODERN_MIN_GLIBC_MAJOR" ] 2>/dev/null || return 1
        [ "$minor" -ge "$MODERN_MIN_GLIBC_MINOR" ] 2>/dev/null
    }

    VARIANT_OVERRIDE="$(echo "${ASSET_DEPLOY_LINUX_VARIANT:-}" | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]')"
    SELECTED_VARIANT=""
    if [ "$VARIANT_OVERRIDE" = "modern" ] || [ "$VARIANT_OVERRIDE" = "legacy" ]; then
        SELECTED_VARIANT="$VARIANT_OVERRIDE"
        echo "Linux variant: $SELECTED_VARIANT (ASSET_DEPLOY_LINUX_VARIANT override)"
    elif [ -n "$VARIANT_OVERRIDE" ] && [ "$VARIANT_OVERRIDE" != "auto" ]; then
        echo "Warning: ignoring ASSET_DEPLOY_LINUX_VARIANT='$VARIANT_OVERRIDE' (expected modern|legacy); auto-detecting."
    fi
    if [ -z "$SELECTED_VARIANT" ]; then
        if [ "$LIBC_KIND" = "glibc" ] && [ -n "$GLIBC_VERSION" ]; then
            if glibc_meets_modern "$GLIBC_VERSION"; then
                SELECTED_VARIANT="modern"
            else
                SELECTED_VARIANT="legacy"
            fi
            echo "Detected glibc $GLIBC_VERSION → using $([ "$SELECTED_VARIANT" = "modern" ] && echo asset-collector || echo asset-collector-legacy)"
        elif [ "$LIBC_KIND" = "musl" ]; then
            echo "Detected musl libc (not glibc); this package ships glibc executables only."
            echo "Falling back to the glibc 2.17 legacy build; if it cannot start on musl, install a glibc-based runner."
            SELECTED_VARIANT="legacy"
        else
            echo "Could not detect a glibc version (getconf/ldd unavailable or unrecognized);"
            echo "falling back to the glibc 2.17 legacy build."
            SELECTED_VARIANT="legacy"
        fi
    fi
    if [ "$SELECTED_VARIANT" = "modern" ]; then
        BINARY_NAME="asset-collector"
    else
        BINARY_NAME="asset-collector-legacy"
    fi
    CACHE_NAME="$BINARY_NAME"
    fi
fi
BASE_DIR="${HOME}/.cache/asset-collector"
BINARY_PATH="$BASE_DIR/$CACHE_NAME"

mkdir -p "$BASE_DIR"

# ---- Determine expected SHA256 (fail-closed; audit W2-03: the escape hatch
# warns loudly and proceeds without verification instead of refusing) ----
EXPECTED_SHA=""
EXPECTED_SRC=""
if [ -n "${ASSET_DEPLOY_SHA256:-}" ]; then
    EXPECTED_SHA="$(echo "$ASSET_DEPLOY_SHA256" | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]')"
    EXPECTED_SRC="ASSET_DEPLOY_SHA256"
elif [ "${ASSET_DEPLOY_ALLOW_UNVERIFIED:-0}" != "1" ]; then
    for base in ${BASE_URLS[@]+"${BASE_URLS[@]}"}; do
        if [ -n "$EXPECTED_SHA" ]; then break; fi
        echo "  - Trying hash: $base/$BINARY_NAME.sha256"
        hash_text="$(curl -fsSL --connect-timeout 8 "$base/$BINARY_NAME.sha256" 2>/dev/null || true)"
        candidate="$(echo "$hash_text" | head -n1 | awk '{print tolower($1)}')"
        # audit W2-08: accept only a full 64-hex-char digest
        if echo "$candidate" | grep -Eq '^[0-9a-f]{64}$'; then
            EXPECTED_SHA="$candidate"
        fi
    done
    if [ -z "$EXPECTED_SHA" ]; then
        echo
        echo "SECURITY REFUSAL: no SHA256 available for $BINARY_NAME."
        echo "  - publish $BINARY_NAME.sha256 (sha256sum format) next to the binary, or"
        echo "  - set ASSET_DEPLOY_SHA256=<hash>, or"
        echo "  - set ASSET_DEPLOY_ALLOW_UNVERIFIED=1 to accept an unverified binary explicitly."
        # Probe only on the failure path: "no hash" must not hide a wrong URL, or a
        # repository that has no content on this branch yet (HTTP 404).
        for base in ${BASE_URLS[@]+"${BASE_URLS[@]}"}; do
            # The fallback is an assignment, not part of the substitution: curl already
            # prints 000 on a failed transfer, and appending another would yield "000000".
            code="$(curl -sSL --connect-timeout 8 -o /dev/null -w '%{http_code}' \
                "$base/$BINARY_NAME.sha256" 2>/dev/null)" || code="000"
            [ -n "$code" ] || code="000"
            if [ "$code" = "404" ]; then
                echo "  - $base/$BINARY_NAME.sha256 -> HTTP 404: path/branch wrong, or the mirror has no content on this branch yet"
            else
                echo "  - $base/$BINARY_NAME.sha256 -> HTTP $code"
            fi
        done
        exit 2
    fi
    EXPECTED_SRC="published .sha256"
fi

actual_sha_of() {
    # sha256sum is missing on busybox-based images (audit W2-22); fall back to openssl.
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    elif command -v openssl >/dev/null 2>&1; then
        openssl dgst -sha256 -r "$1" | awk '{print $1}'
    else
        echo ""
    fi
}

# ---- Download only when the cached binary does not match the expected hash ----
need_download=1
if [ -f "$BINARY_PATH" ] && [ -n "$EXPECTED_SHA" ]; then
    actual_sha="$(actual_sha_of "$BINARY_PATH")"
    if [ "$actual_sha" = "$EXPECTED_SHA" ]; then
        echo "Cached binary matches expected SHA256; skipping download."
        need_download=0
    else
        # The published digest is the version oracle: a different local hash means the
        # cached copy is not the published build (older, or built with other flags), so
        # this is an update rather than a repair.
        echo "Cached binary differs from the published build; re-downloading."
        echo "  local : ${actual_sha:0:16}..."
        echo "  remote: ${EXPECTED_SHA:0:16}...  ($EXPECTED_SRC)"
    fi
fi

if [ "$need_download" -eq 1 ]; then
    echo "Downloading $BINARY_NAME..."
    ok=0
    for base in ${BASE_URLS[@]+"${BASE_URLS[@]}"}; do
        echo "  - Trying: $base/$BINARY_NAME"
        for i in 1 2 3; do
            # -# shows a progress bar for large downloads so users can see activity.
            # speed-time/speed-limit help fail fast on very slow/stalled links.
            if curl -fL -# \
                --connect-timeout 8 \
                --retry 2 \
                --retry-delay 1 \
                --speed-time 20 \
                --speed-limit 10240 \
                -o "$BINARY_PATH" \
                "$base/$BINARY_NAME"; then
                # Audit W2-09: some transports (notably file:// with a missing
                # source) exit 0 with an empty file — gate on a minimum size.
                size="$(wc -c < "$BINARY_PATH" 2>/dev/null || echo 0)"
                if [ "${size:-0}" -ge 1000000 ]; then
                    ok=1
                    echo "    Downloaded: ${size} bytes"
                    break
                fi
                echo "    Downloaded only ${size:-0} bytes; treating as failure"
                rm -f "$BINARY_PATH"
            fi
            echo "    Download attempt $i/3 failed"
            sleep 1
        done
        if [ "$ok" -eq 1 ]; then
            break
        fi
    done
    if [ "$ok" -ne 1 ]; then
        echo -e "\033[31mDownload failed after 3 attempts\033[0m"
        exit 1
    fi

    # ---- Verify BEFORE executing (audit DP-01; skipped only by ALLOW_UNVERIFIED) ----
    if [ -n "$EXPECTED_SHA" ]; then
        actual_sha="$(actual_sha_of "$BINARY_PATH")"
        if [ "$actual_sha" != "$EXPECTED_SHA" ]; then
            echo -e "\033[31mSHA256 MISMATCH (source: $EXPECTED_SRC)\033[0m"
            echo "  expected: $EXPECTED_SHA"
            echo "  actual:   $actual_sha"
            rm -f "$BINARY_PATH"
            exit 2
        fi
        echo -e "\033[32mSHA256 verified ($EXPECTED_SRC).\033[0m"
    fi
fi

echo "Adding execute permission..."
chmod +x "$BINARY_PATH"

echo "Working directory: $BASE_DIR"

# bash < 4.4 with `set -u` errors on "${RUN_ARGS[@]}" when an array is empty.
# Initialize conditionally and only ever expand arrays with the safe
# ${arr[@]+"${arr[@]}"} form (also handles the optional upload-block append).
RUN_ARGS=()
if [ "$#" -gt 0 ]; then
    RUN_ARGS=("$@")
fi


# ---- Main-report pickup: a HWiNFO XML exported into the launch directory rides along ----
# The collector searches its OUTPUT directory by default (= BASE_DIR below), not the
# folder the operator launched from, where a hand-exported report actually lies.
# This block only counts candidates; the collector still decides which one matches
# this machine (name must contain the computer name, newest wins).
LAUNCH_DIR="$PWD"
if [ "$LAUNCH_DIR" != "$BASE_DIR" ]; then
    # `set -o pipefail` + `set -e`: an unreadable launch dir must not abort the
    # runner; keep the previous count semantics (0 when find cannot read it).
    attach_found=$({ find "$LAUNCH_DIR" -maxdepth 1 -type f -iname '*.xml' ! -iname '*-ip.xml' 2>/dev/null || true; } | wc -l | tr -d '[:space:]')
    attach_found=${attach_found:-0}
    if [ "$attach_found" -gt 0 ]; then
        RUN_ARGS=(${RUN_ARGS[@]+"${RUN_ARGS[@]}"} --attach-dir "$LAUNCH_DIR")
        echo "Found $attach_found HWiNFO report file(s) in $LAUNCH_DIR; the one matching this machine will be uploaded with the scan."
    fi
fi

echo -e "\033[32mStarting IP Collector...\033[0m"
cd "$BASE_DIR"

# ---- Elevation: SMART data / serial numbers need root (see README) ----
# Only the already-verified binary is elevated; this script stays user-level, so the
# download + verify step above never holds the privilege.  ASSET_DEPLOY_ELEVATE=0 opts
# out; a refused or unavailable sudo falls back to an un-elevated run.
ELEVATE="$(echo "${ASSET_DEPLOY_ELEVATE:-1}" | tr '[:upper:]' '[:lower:]')"
if [ "$ELEVATE" != "0" ] && [ "$ELEVATE" != "false" ] && [ "$ELEVATE" != "no" ] && [ "$(id -u)" -ne 0 ]; then
    if command -v sudo >/dev/null 2>&1; then
        echo "Requesting root for SMART/serial collection (sudo)..."
        # stdin may be the script itself ("curl | bash"), so let sudo read the password
        # from the terminal.  -E keeps HOME, so the cache dir stays the invoking user's.
        # ${RUN_ARGS[@]+...} keeps "set -u" happy when the array is empty
        # (ASSET_DEPLOY_UPLOAD=0 and no arguments); bare "${RUN_ARGS[@]}" would trip it.
        if sudo -n true 2>/dev/null; then
            exec sudo -E "./$CACHE_NAME" ${RUN_ARGS[@]+"${RUN_ARGS[@]}"}
        elif [ -r /dev/tty ]; then
            exec sudo -E "./$CACHE_NAME" ${RUN_ARGS[@]+"${RUN_ARGS[@]}"} </dev/tty
        fi
        echo "sudo needs a password but no terminal is available; continuing without root."
    else
        echo "sudo not found; continuing without root."
    fi
    echo "SMART/serial fields will be empty.  Set ASSET_DEPLOY_ELEVATE=0 to silence this."
fi

exec "./$CACHE_NAME" ${RUN_ARGS[@]+"${RUN_ARGS[@]}"}
