#!/bin/sh

set -eu

MODE="${1:-fetch}"
if [ "$MODE" != "check" ] && [ "$MODE" != "fetch" ]; then
    echo "usage: $0 check|fetch" >&2
    exit 2
fi

ARCH="${ARCH:-x86_64}"
REPO="${REPO:?REPO env is required}"
LIBREWOLF_MIRROR="${LIBREWOLF_MIRROR:-0}"
UPSTREAM="index-0/librewolf-void"
STATE_DIR="${XBPS_STATE_DIR:-${RUNNER_TEMP:-/tmp}/xbps-state}"
PKG="librewolf"

mkdir -p "$STATE_DIR" 2>/dev/null || :

is_suspended() {
    grep -qx "$PKG" "${STATE_DIR}/suspended-pkgs.txt" 2>/dev/null && return 0
    for _env_pkg in ${SUSPENDED_PKGS:-}; do
        [ "$_env_pkg" = "$PKG" ] && return 0
    done
    return 1
}

suspended=0
if is_suspended; then
    suspended=1
fi
if [ "$suspended" = "1" ] || [ "$LIBREWOLF_MIRROR" != "1" ]; then
    echo "librewolf mirroring is not active (LIBREWOLF_MIRROR=${LIBREWOLF_MIRROR}, suspended=${suspended})"
    if [ "$MODE" = "check" ]; then
        exit 1
    fi
    exit 0
fi

# glibc asset of this architecture only: the literal ".${ARCH}.xbps" suffix
# cannot match the musl variants (x86_64-musl / aarch64-musl).
asset_list=$(gh api "repos/${UPSTREAM}/releases/latest" --jq '.assets[] | "\(.name) \(.digest // "")"' 2>/dev/null) || {
    echo "::warning::unable to query the ${UPSTREAM} release from the GitHub API" >&2
    exit 1
}
asset_line=$(printf '%s\n' "$asset_list" | grep -E "^[^ ]+\.${ARCH}\.xbps( |$)" || true)
asset_count=$(printf '%s\n' "$asset_list" | grep -cE "^[^ ]+\.${ARCH}\.xbps( |$)" || true)

published_asset=$(gh release view latest --repo "${REPO}" --json assets --jq '.assets[].name' 2>/dev/null \
    | grep -E "^${PKG}-[0-9].*\.${ARCH}\.xbps$" | head -n1 || true)
published_ver=""
if [ -n "$published_asset" ]; then
    published_ver=$(printf '%s\n' "$published_asset" | sed -E "s/^${PKG}-//; s/\.${ARCH}\.xbps$//")
fi

is_newer() {
    if [ -z "$2" ]; then
        return 0
    fi
    if [ "$1" = "$2" ]; then
        return 1
    fi
    [ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | tail -n1)" = "$1" ]
}

if [ "$MODE" = "check" ]; then
    if [ "$asset_count" -ne 1 ]; then
        echo "no (or ambiguous) glibc ${ARCH} asset upstream, nothing to mirror"
        exit 1
    fi
    upstream_asset=$(printf '%s\n' "$asset_line" | awk '{ print $1 }')
    upstream_ver=$(printf '%s\n' "$upstream_asset" | sed -E "s/^${PKG}-//; s/\.${ARCH}\.xbps$//")
    if is_newer "$upstream_ver" "$published_ver"; then
        echo "upstream librewolf ${upstream_ver} is newer than published ${published_ver:-none}: mirror pending"
        exit 0
    fi
    echo "upstream librewolf ${upstream_ver} is already published (${published_ver})"
    exit 1
fi

rm -f "${STATE_DIR}/librewolf-new.txt" "${STATE_DIR}/librewolf-row.txt"

fail() {
    echo "::warning::librewolf mirror failed: ${1}" >&2
    echo "${PKG} ${published_ver:--} FAIL" > "${STATE_DIR}/librewolf-row.txt"
    rm -f "${STATE_DIR}/librewolf-new.txt"
    exit 0
}

if [ "$asset_count" -eq 0 ]; then
    fail "no glibc ${ARCH} asset published upstream"
fi
if [ "$asset_count" -gt 1 ]; then
    fail "ambiguous upstream assets for ${ARCH}: $(printf '%s\n' "$asset_line" | awk '{ print $1 }' | tr '\n' ' ')"
fi

asset=$(printf '%s\n' "$asset_line" | awk '{ print $1 }')
digest=$(printf '%s\n' "$asset_line" | awk '{ print $2 }')
upstream_ver=$(printf '%s\n' "$asset" | sed -E "s/^${PKG}-//; s/\.${ARCH}\.xbps$//")

if ! is_newer "$upstream_ver" "$published_ver"; then
    echo "upstream librewolf ${upstream_ver} is not newer than published ${published_ver:-none}, keeping the published asset"
    exit 0
fi

tmp=$(mktemp -d "${STATE_DIR}/librewolf-XXXXXX")
trap 'rm -rf "$tmp"' EXIT
if ! gh release download --repo "${UPSTREAM}" --pattern "$asset" --dir "$tmp" --clobber; then
    fail "download of ${asset} failed"
fi
if [ ! -f "${tmp}/${asset}" ]; then
    fail "downloaded file ${asset} not found in the scratch directory"
fi

if [ -z "$digest" ]; then
    fail "upstream did not publish a sha256 digest for ${asset}"
fi
actual=$(sha256sum "${tmp}/${asset}" | awk '{ print $1 }')
expected=${digest#sha256:}
if [ "$actual" != "$expected" ]; then
    fail "sha256 mismatch for ${asset}: expected ${expected}, got ${actual}"
fi
echo "==> sha256 verified for ${asset}"

if gh attestation verify "${tmp}/${asset}" -R "${UPSTREAM}" >/dev/null 2>&1; then
    echo "==> gh attestation verified for ${asset}"
else
    echo "::warning::gh attestation verify is unavailable or failed for ${asset}, continuing on the sha256 digest match alone" >&2
fi

mkdir -p ~/packages
rm -f ~/packages/"${PKG}"-[0-9]*."${ARCH}".xbps ~/packages/"${PKG}"-[0-9]*."${ARCH}".xbps.sig2
cp "${tmp}/${asset}" ~/packages/
printf '%s\n' "$asset" > "${STATE_DIR}/librewolf-new.txt"
echo "${PKG} ${upstream_ver} OK" > "${STATE_DIR}/librewolf-row.txt"
echo "==> librewolf ${upstream_ver} mirrored for ${ARCH} (replaces ${published_ver:-nothing})"
