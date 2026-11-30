#!/usr/bin/env bash
set -u

XBPS_REPO="${1:-}"
VOID_PACKAGES_DIR="${VOID_PACKAGES_DIR:-void-packages}"
ARCH="${ARCH:-x86_64}"
FORCE_REBUILD="${FORCE_REBUILD:-0}"
REPO="${REPO:-}"
REPO_EXPECTED="${REPO_EXPECTED:-0}"

STATE_DIR="${XBPS_STATE_DIR:-${RUNNER_TEMP:-/tmp}/xbps-state}"
mkdir -p "$STATE_DIR" 2>/dev/null || :
if [ ! -w "$STATE_DIR" ] || [ ! -x "$STATE_DIR" ]; then
    echo "error: state directory ${STATE_DIR} is not writable by $(id -un)" >&2
    echo "hint: the 'Prepare state directory' workflow step must create it first with chmod 0777 (no sticky bit)" >&2
    exit 1
fi

# The eligible package set is not hardcoded and is not discovered by
# scanning srcpkgs/ (that would mix native void-packages packages into
# the delta): it comes exclusively from the catalog of templates ingested
# from browsers-templates, recorded by populate-srcpkgs.sh.
ACTIVE_PKGS="${STATE_DIR}/active-pkgs.txt"
if [ ! -r "$ACTIVE_PKGS" ]; then
    echo "error: ${ACTIVE_PKGS} is missing or unreadable" >&2
    echo "hint: run populate-srcpkgs.sh first; it records the ingested package catalog there" >&2
    exit 1
fi

# The delta is computed strictly from pkg-ver_rev against the published
# release. No template hashes or any other state are read from or written
# to the state directory: every run reconciles from scratch.
is_suspended() {
    grep -qx "$1" "${STATE_DIR}/suspended-pkgs.txt" 2>/dev/null && return 0
    for _env_pkg in ${SUSPENDED_PKGS:-}; do
        [ "$_env_pkg" = "$1" ] && return 0
    done
    return 1
}

NEW_PKGS="$STATE_DIR/new_pkgs"
OLD_PKGS="$STATE_DIR/old_pkgs"
TO_BUILD="$STATE_DIR/pkgs-to-build.txt"
CHANGED="$STATE_DIR/changed_names"

: > "$NEW_PKGS"
: > "$OLD_PKGS"
: > "$TO_BUILD"

echo "New pkgs:"
while read -r pkg; do
    if [ -z "$pkg" ]; then
        continue
    fi
    if is_suspended "$pkg"; then
        echo "::warning::${pkg} is suspended by the pipeline, skipping" >&2
        continue
    fi
    tpl="${VOID_PACKAGES_DIR}/srcpkgs/${pkg}/template"
    if [ ! -f "$tpl" ]; then
        echo "warning: missing template for ${pkg}" >&2
        continue
    fi
    archs=$(grep -E '^(only_for_)?archs=' "$tpl" | head -n1 | sed -E "s/^(only_for_)?archs=['\"]?([^'\"]*)['\"]?.*/\2/")
    if [ -n "$archs" ]; then
        case " $archs " in
            *" $ARCH "*) ;;
            *) echo "skipping ${pkg}: only ${archs} (current arch: ${ARCH})" >&2
               continue ;;
        esac
    fi
    ver=$(grep -m1 '^version=' "$tpl" | cut -d= -f2)
    rev=$(grep -m1 '^revision=' "$tpl" | cut -d= -f2)
    rev="${rev:-1}"
    echo "${pkg}-${ver}_${rev}" | tee -a "$NEW_PKGS"
done < "$ACTIVE_PKGS"
sort -o "$NEW_PKGS" "$NEW_PKGS"

if [ "$FORCE_REBUILD" = "1" ]; then
    echo "Force rebuild enabled: ignoring everything already published (${ARCH})"
elif [ "$REPO_EXPECTED" != "1" ]; then
    echo "release latest does not exist yet: starting from an empty published set (${ARCH})"
else
    echo "Old pkgs (${ARCH}) (from the release API):"
    if ! asset_names=$(gh api "repos/${REPO}/releases/tags/latest" --jq '.assets[].name' 2>"$STATE_DIR/gh-api.err"); then
        echo "error: the release latest exists but the asset query failed (REPO_EXPECTED=1)" >&2
        echo "hint: refusing to silently rebuild everything; check the API error below, GITHUB_TOKEN and REPO" >&2
        cat "$STATE_DIR/gh-api.err" >&2
        exit 1
    fi
    printf '%s\n' "$asset_names" | grep -E "\.${ARCH}\.xbps$" | sed -E "s/\.${ARCH}\.xbps$//" | sort > "$OLD_PKGS"
    if [ ! -s "$OLD_PKGS" ]; then
        echo "warning: no ${ARCH} packages published yet, rebuilding everything for ${ARCH}" >&2
    fi
fi

if [ "$FORCE_REBUILD" = "1" ] || [ ! -s "$OLD_PKGS" ]; then
    sed 's/-[^-]*$//' "$NEW_PKGS" | sort -u > "$CHANGED"
else
    comm -13 "$OLD_PKGS" "$NEW_PKGS" | sed 's/-[^-]*$//' | sort -u > "$CHANGED"
fi

echo "Changed packages:"
if [ -s "$CHANGED" ]; then
    sort -u "$CHANGED" > "$TO_BUILD"
    sed 's/^/  /' "$TO_BUILD" >&2
else
    echo "  (none)"
fi

echo "Summary (${ARCH}): $(wc -l < "$TO_BUILD") package(s) to build"
exit 0
