#!/usr/bin/env bash
# tests/check-brew-hint.sh — workbench-security
# Plain bash, numbered OK:/FAIL: checks, no framework. When Homebrew is
# missing on macOS, the install stops and says how to get it: `wb tools
# install brew` on a host that has that tool (workbench-distro, workbench-core
# D134), a link to Homebrew everywhere else. Every macOS stop site is run for
# real, with a PATH that holds no brew.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

FAILED=0
check_no=0
ok()   { check_no=$((check_no + 1)); echo "OK:   [$check_no] $*"; }
fail() { check_no=$((check_no + 1)); echo "FAIL: [$check_no] $*"; FAILED=$((FAILED + 1)); }

LOG="$(mktemp)"
NO_BREW_PATH="$(mktemp -d)"
FAKE="$(mktemp -d)"
trap 'rm -f "${LOG}" "${LOG}.calls"; rm -rf "${NO_BREW_PATH}" "${FAKE}"' EXIT
# shellcheck disable=SC2329  # stubs are called by the sourced file
log_error() { printf '%s\n' "$*" >> "${LOG}"; }
# shellcheck disable=SC2329
log_info()  { :; }
# shellcheck disable=SC2329
log_warn()  { :; }
# shellcheck disable=SC2329
get-elevation-command() { echo ""; }

# shellcheck disable=SC1091
source "${REPO_ROOT}/shell/installers.sh"
WORKBENCH_OS="Mac"

# A PATH with no brew in it, whatever the machine running this has. curl is
# there only because install-cosign checks for it before it reaches brew.
for tool in cat grep curl; do
    src="$(command -v "${tool}")" && ln -s "${src}" "${NO_BREW_PATH}/${tool}"
done
# A brew that only records what it was asked to do.
printf '#!/bin/sh\necho "brew $*" >> "%s.calls"\n' "${LOG}" > "${FAKE}/brew"
chmod +x "${FAKE}/brew"

# Every macOS stop site: function||text its message must also carry (if any).
SITES="install-cosign||
_trivy-install-mac||
install-bw-cli||for Bitwarden CLI
_1password-install-mac||
_op-install-mac||
install-sonar-scanner||"

# run_site <function>: run it with no brew on PATH; sets rc.
run_site() {
    : > "${LOG}"
    ( PATH="${NO_BREW_PATH}"; "$1" >/dev/null 2>&1 ); rc=$?
}

# check_sites <description> <must contain> <must not contain>
check_sites() {
    local desc="$1" want="$2" unwanted="$3" fn extra
    while IFS='|' read -r fn _ extra; do
        [[ -n "${fn}" ]] || continue
        run_site "${fn}"
        if [[ "${rc}" -eq 0 ]] || ! grep -q "brew is required on macOS" "${LOG}" \
           || ! grep -qF -- "${want}" "${LOG}" \
           || { [[ -n "${unwanted}" ]] && grep -qF -- "${unwanted}" "${LOG}"; } \
           || { [[ -n "${extra}" ]] && ! grep -qF -- "${extra}" "${LOG}"; }; then
            fail "${fn}: ${desc}: rc=${rc}, message: $(cat "${LOG}")"
        else
            ok "${fn}: ${desc}"
        fi
    done <<EOS
${SITES}
EOS
}

# 1. wb tools knows `brew` (workbench-distro is installed): name the command.
# shellcheck disable=SC2329
workbench_tools_lookup() { [[ "$1" == "brew" ]] && echo "distro|/x|install-brew"; }
check_sites "no brew, wb tools has it: stops and names 'wb tools install brew'" \
    "wb tools install brew" "https://brew.sh"

# 2. wb tools has no `brew`: link Homebrew instead, and don't name the command.
# shellcheck disable=SC2329
workbench_tools_lookup() { return 1; }
check_sites "no brew, wb tools lacks it: stops and links https://brew.sh" \
    "https://brew.sh" "wb tools install brew"

# 3. Sourced outside `wb tools`, where the lookup doesn't exist: same fallback.
unset -f workbench_tools_lookup
check_sites "no workbench_tools_lookup at all: stops and links https://brew.sh" \
    "https://brew.sh" "wb tools install brew"

# 4. With brew present, nothing is said and the install goes ahead.
for fn in install-cosign _trivy-install-mac install-bw-cli _1password-install-mac _op-install-mac install-sonar-scanner; do
    : > "${LOG}"; rm -f "${LOG}.calls"
    ( PATH="${FAKE}:${NO_BREW_PATH}"; "${fn}" >/dev/null 2>&1 ); rc=$?
    if [[ "${rc}" -eq 0 && ! -s "${LOG}" ]] && grep -q "^brew " "${LOG}.calls" 2>/dev/null; then
        ok "${fn}: brew present: no stop message, brew is used"
    else
        fail "${fn}: brew present: rc=${rc}, message: $(cat "${LOG}")"
    fi
done

# 5. The helper's optional argument: only the Bitwarden site passes one, so
# the plain shape is checked above and the "for <what>" shape here directly.
: > "${LOG}"
_security_brew_missing "Bitwarden CLI"
if grep -q "^brew is required on macOS for Bitwarden CLI\. " "${LOG}"; then
    ok "_security_brew_missing 'Bitwarden CLI': message reads 'for Bitwarden CLI'"
else
    fail "_security_brew_missing with an argument: $(cat "${LOG}")"
fi
: > "${LOG}"
_security_brew_missing
if grep -q "^brew is required on macOS\. " "${LOG}" && ! grep -q " for " "${LOG}"; then
    ok "_security_brew_missing with no argument: plain message"
else
    fail "_security_brew_missing with no argument: $(cat "${LOG}")"
fi

echo
if [[ "${FAILED}" -eq 0 ]]; then
    echo "All ${check_no} checks passed."
    exit 0
fi
echo "${FAILED} of ${check_no} checks failed."
exit 1
