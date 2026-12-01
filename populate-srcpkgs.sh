#!/bin/sh

set -eu

VOID_PACKAGES_DIR="${VOID_PACKAGES_DIR:-void-packages}"

STATE_DIR="${XBPS_STATE_DIR:-${RUNNER_TEMP:-/tmp}/xbps-state}"
mkdir -p "$STATE_DIR" 2>/dev/null || :
if [ ! -w "$STATE_DIR" ] || [ ! -x "$STATE_DIR" ]; then
    echo "error: scratch directory ${STATE_DIR} is not writable by $(id -un)" >&2
    echo "hint: the 'Prepare state directory' workflow step must create it first with chmod 0777 (no sticky bit)" >&2
    exit 1
fi

echo "==> browsers-templates (default branch)"
rm -rf ./browsers-templates
git clone --quiet --depth=1 https://codefloe.com/Ruintar/browsers-templates ./browsers-templates

# Single source of suspension: browsers-templates/suspended-packages.txt,
# merged with the SUSPENDED_PKGS variable (comments and surrounding
# whitespace stripped). The merged list is written to the state directory
# so the later workflow steps use exactly the same set.
{
    if [ -f "browsers-templates/suspended-packages.txt" ]; then
        sed -e 's/[[:space:]]*#.*$//' "browsers-templates/suspended-packages.txt" \
            | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' \
            | grep -v '^$' || true
    fi
    for _env_pkg in ${SUSPENDED_PKGS:-}; do
        printf '%s\n' "$_env_pkg"
    done
} | sort -u > "${STATE_DIR}/suspended-pkgs.txt"

is_suspended() {
    grep -qx "$1" "${STATE_DIR}/suspended-pkgs.txt" 2>/dev/null
}

if [ -s "${STATE_DIR}/suspended-pkgs.txt" ]; then
    echo "==> suspended packages:"
    sed 's/^/  /' "${STATE_DIR}/suspended-pkgs.txt"
else
    echo "==> no suspended packages configured"
fi

# browsers-templates is the single source of package templates. Every final
# directory that ships a template file is ingested, in both layouts defined
# by TEMPLATE-CONTRACT.md: a mono package (browsers-templates/srcpkgs/<pkg>/)
# or a multi-repo subtemplate (browsers-templates/srcpkgs/<group>/<pkg>/,
# e.g. thorium/<channel> or firedragon/<variant>). The catalog of ingested
# packages is recorded in the state directory so the next steps never mix
# native void-packages packages into the pipeline.
ingest_template() {
    _src_dir="$1"
    _pkg="$2"
    template_count=$((template_count + 1))
    if is_suspended "$_pkg"; then
        echo "==> ${_pkg}: suspended, blocking the pull"
        rm -rf "${VOID_PACKAGES_DIR}/srcpkgs/${_pkg}"
        return 0
    fi
    echo "==> ${_pkg} (from browsers-templates)"
    rm -rf "${VOID_PACKAGES_DIR}/srcpkgs/${_pkg}"
    mkdir -p "${VOID_PACKAGES_DIR}/srcpkgs/${_pkg}"
    cp -r "${_src_dir}." "${VOID_PACKAGES_DIR}/srcpkgs/${_pkg}/"
    printf '%s\n' "$_pkg" >> "${STATE_DIR}/active-pkgs.txt"
}

: > "${STATE_DIR}/active-pkgs.txt"
template_count=0
for d in browsers-templates/srcpkgs/*/; do
    if [ -f "${d}template" ]; then
        ingest_template "$d" "$(basename "$d")"
        continue
    fi
    _group_pulled=0
    for sub in "${d}"*/; do
        [ -f "${sub}template" ] || continue
        ingest_template "$sub" "$(basename "$sub")"
        _group_pulled=1
    done
    if [ "$_group_pulled" -eq 0 ]; then
        echo "warning: $(basename "$d") has no template and no subdirectory with a template, skipping" >&2
    fi
done

if [ "$template_count" -eq 0 ]; then
    echo "error: no package templates found under browsers-templates/srcpkgs/" >&2
    exit 1
fi
sort -u -o "${STATE_DIR}/active-pkgs.txt" "${STATE_DIR}/active-pkgs.txt"
chmod 0644 "${STATE_DIR}/active-pkgs.txt"
active_count=$(wc -l < "${STATE_DIR}/active-pkgs.txt")
echo "==> ${template_count} template(s) found, ${active_count} active package(s)"

# Suspension is enforced unconditionally: nothing suspended may survive
# in srcpkgs, no matter where it came from.
while read -r spkg; do
    if [ -z "$spkg" ]; then
        continue
    fi
    if [ -e "${VOID_PACKAGES_DIR}/srcpkgs/${spkg}" ]; then
        echo "error: suspended package ${spkg} is present in ${VOID_PACKAGES_DIR}/srcpkgs/" >&2
        exit 1
    fi
done < "${STATE_DIR}/suspended-pkgs.txt"
echo "==> suspension check ok"
