#!/usr/bin/env bash
# tests/check-bitwarden-routes.sh — workbench-security
# Plain bash, numbered OK:/FAIL: checks, matching this repo's existing
# tests/check-*.sh convention (no framework). Covers installed-bitwarden and
# install-bitwarden's routing (workbench-core D148): an existing install is
# updated the way it was installed, a fresh Linux install prefers Flathub
# when flatpak and a flathub remote exist, and a Flathub install gets the
# polkit policy that biometric unlock needs.
#
# Each case builds a fake host in a temp directory: a PATH holding only
# stub CLIs (flatpak, snap, dpkg-query, rpm, pacman, brew, yay, pkaction,
# selinuxenabled, restorecon, an `elev` that stands in for sudo) plus
# symlinks to the few real utilities the code needs. A tool's absence is
# real (`command -v` fails), whatever this machine has installed. State
# files say what is "installed". Every call is appended to one log; nothing
# is installed and no network is used.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
INSTALLERS="${REPO_ROOT}/shell/installers.sh"

FAILED=0
check_no=0
ok()   { check_no=$((check_no + 1)); echo "OK:   [$check_no] $*"; }
fail() { check_no=$((check_no + 1)); echo "FAIL: [$check_no] $*"; FAILED=$((FAILED + 1)); }

WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT
STUBS="${WORK}/stubs"       # the fake tools
CORE="${WORK}/core"         # symlinks to the real utilities the code needs
STATE="${WORK}/state"       # one empty file per "installed" fact
CALLS="${WORK}/calls"       # every stub call and log line, in order
OUT="${WORK}/out"           # stdout+stderr of the function under test
POLKIT_DIR="${WORK}/polkit-actions"

# Real utilities installers.sh calls through PATH in the code under test.
for util in env bash mktemp rm cat cp mkdir chmod grep sed head tr cmp dirname; do
    real="$(command -v "${util}")" || { echo "SKIP: ${util} not found"; exit 0; }
    mkdir -p "${CORE}"
    ln -sf "${real}" "${CORE}/${util}"
done

# _world <absent-tool>...
# Resets the fake host: no state, every stub present except those named,
# polkit already knowing the action (cases about the policy remove that).
_world() {
    local tool
    rm -rf "${STUBS}" "${STATE}" "${POLKIT_DIR}" "${HOME}"
    mkdir -p "${STUBS}" "${STATE}" "${POLKIT_DIR}" "${HOME}"
    : > "${CALLS}"
    : > "${OUT}"
    touch "${STATE}/polkit-known"

    # flatpak: `info`, `remote-list` and `install` answer from state files;
    # `update` and `remote-add` succeed (and are logged like every call).
    cat > "${STUBS}/flatpak" <<'STUB'
#!/usr/bin/env bash
echo "flatpak $*" >> "${CALLS}"
scope=""
for arg in "$@"; do
    case "${arg}" in --user) scope=user ;; --system) scope=system ;; esac
done
case "$1" in
    info)        [[ -e "${STATE}/flatpak-${scope}" ]] ;;
    remote-list) [[ -e "${STATE}/flathub-${scope}" ]] && echo "flathub" || true ;;
    install)     [[ -e "${STATE}/flathub-${scope}" ]] ;;
    *)           exit 0 ;;
esac
STUB
    cat > "${STUBS}/snap" <<'STUB'
#!/usr/bin/env bash
echo "snap $*" >> "${CALLS}"
[[ -e "${STATE}/snap" ]]
STUB
    cat > "${STUBS}/dpkg-query" <<'STUB'
#!/usr/bin/env bash
echo "dpkg-query $*" >> "${CALLS}"
[[ -e "${STATE}/deb" ]] && echo "install ok installed"
STUB
    cat > "${STUBS}/rpm" <<'STUB'
#!/usr/bin/env bash
echo "rpm $*" >> "${CALLS}"
[[ -e "${STATE}/rpm" ]]
STUB
    cat > "${STUBS}/pacman" <<'STUB'
#!/usr/bin/env bash
echo "pacman $*" >> "${CALLS}"
case "$2" in
    bitwarden-bin) [[ -e "${STATE}/aur" ]] ;;
    bitwarden)     [[ -e "${STATE}/pacman" ]] ;;
    *)             exit 1 ;;
esac
STUB
    cat > "${STUBS}/brew" <<'STUB'
#!/usr/bin/env bash
echo "brew $*" >> "${CALLS}"
case "$1" in
    list) [[ -e "${STATE}/cask" ]] ;;
    *)    exit 0 ;;
esac
STUB
    cat > "${STUBS}/pkaction" <<'STUB'
#!/usr/bin/env bash
echo "pkaction $*" >> "${CALLS}"
[[ -e "${STATE}/polkit-known" ]]
STUB
    cat > "${STUBS}/selinuxenabled" <<'STUB'
#!/usr/bin/env bash
[[ -e "${STATE}/selinux" ]]
STUB
    # elev stands in for sudo: logs the call, and performs `install` as a
    # plain copy so the policy file's content can be checked.
    cat > "${STUBS}/elev" <<'STUB'
#!/usr/bin/env bash
echo "elev $*" >> "${CALLS}"
if [[ "$1" == "install" ]]; then
    cp "${@: -2:1}" "${@: -1}"
fi
exit 0
STUB
    for tool in yay restorecon; do
        # shellcheck disable=SC2016 # ${CALLS} expands in the stub, not here
        printf '#!/usr/bin/env bash\necho "%s $*" >> "${CALLS}"\nexit 0\n' "${tool}" > "${STUBS}/${tool}"
    done
    chmod +x "${STUBS}"/*
    for tool in "$@"; do
        rm -f "${STUBS}/${tool}"
    done
    export STATE CALLS
}

# ── Source the code under test with stand-ins for core's helpers ─────────────

export HOME="${WORK}/home"
# shellcheck disable=SC2329  # called by the sourced installers.sh
log_info()  { echo "INFO: $*" >> "${CALLS}"; }
# shellcheck disable=SC2329
log_warn()  { echo "WARN: $*" >> "${CALLS}"; }
# shellcheck disable=SC2329
log_error() { echo "ERROR: $*" >> "${CALLS}"; }
# shellcheck disable=SC2329
sudo-test() {
    echo "sudo-test" >> "${CALLS}"
    [[ ! -e "${STATE}/no-sudo" ]]
}
# shellcheck disable=SC2329
get-elevation-command() { echo "elev"; }
# shellcheck disable=SC1090
source "${INSTALLERS}"
# shellcheck disable=SC2329  # replaces the sourced one: no network
_bitwarden_desktop_fetch_verified() {
    echo "fetch_verified $1 $2" >> "${CALLS}"
    : > "$2"
}
_BITWARDEN_POLKIT_DIR="${POLKIT_DIR}"

export WORKBENCH_OS=Linux WORKBENCH_DISTRO=fedora WORKBENCH_ARCH=x86_64

# _run <setup-snippet> <function> — runs <function> in a subshell whose PATH
# is only the stubs and the few real utilities, after evaluating
# <setup-snippet>; output goes to ${OUT}; sets rc. The test's own code keeps
# the real PATH.
_run() {
    ( PATH="${STUBS}:${CORE}"; hash -r; eval "$1"; shift; "$@" ) > "${OUT}" 2>&1
    rc=$?
}

# _calls_have <regex> / _calls_lack <regex> — match a whole log line.
_calls_have() { grep -qE "^($1)\$" "${CALLS}"; }
_calls_lack() { ! grep -qE "^($1)\$" "${CALLS}"; }
_dump() { tr '\n' ';' < "${CALLS}"; }

FP="com.bitwarden.desktop"

# ── 1. Flatpak, user scope, on a dnf host ────────────────────────────────────

_world
touch "${STATE}/flatpak-user" "${STATE}/flathub-user"
_run 'PACKAGE_MANAGER=dnf' installed-bitwarden
if [[ ${rc} -eq 0 ]]; then
    ok "installed-bitwarden sees a user-scope Flatpak"
else
    fail "installed-bitwarden missed a user-scope Flatpak: rc=${rc}"
fi
: > "${CALLS}"
_run 'PACKAGE_MANAGER=dnf' install-bitwarden
if [[ ${rc} -eq 0 ]] \
    && _calls_have "flatpak update -y --user ${FP}" \
    && _calls_lack 'fetch_verified.*' \
    && _calls_lack 'flatpak install.*' \
    && _calls_lack 'elev.*'; then
    ok "user Flatpak on dnf: flatpak update --user; no rpm fetched, no flatpak install, no elevation"
else
    fail "user Flatpak on dnf: rc=${rc}, calls: $(_dump)"
fi

# ── 2. Flatpak, system scope ─────────────────────────────────────────────────

_world
touch "${STATE}/flatpak-system" "${STATE}/flathub-system"
_run 'PACKAGE_MANAGER=dnf' install-bitwarden
if [[ ${rc} -eq 0 ]] && _calls_have "flatpak update -y --system ${FP}" && _calls_lack 'flatpak install.*'; then
    ok "system Flatpak: flatpak update --system"
else
    fail "system Flatpak: rc=${rc}, calls: $(_dump)"
fi

# ── 3. Fresh install, flathub only in the system scope, on apt ───────────────

_world
touch "${STATE}/flathub-system"
_run 'PACKAGE_MANAGER=apt' install-bitwarden
if [[ ${rc} -eq 0 ]] \
    && _calls_have "flatpak install -y --user flathub ${FP}" \
    && _calls_have "flatpak install -y --system flathub ${FP}" \
    && _calls_lack 'fetch_verified.*' \
    && _calls_lack 'flatpak remote-add.*'; then
    ok "fresh install, flathub in --system only (apt): the --user try fails, --system installs; no .deb, no remote-add"
else
    fail "fresh install, system-only flathub: rc=${rc}, calls: $(_dump)"
fi
# --user is tried first.
user_line="$(grep -n "flatpak install -y --user" "${CALLS}" | head -n 1 | cut -d: -f1)"
system_line="$(grep -n "flatpak install -y --system" "${CALLS}" | head -n 1 | cut -d: -f1)"
if [[ -n "${user_line}" && -n "${system_line}" && "${user_line}" -lt "${system_line}" ]]; then
    ok "the user scope is tried before the system scope"
else
    fail "scope order: user at ${user_line:-none}, system at ${system_line:-none}"
fi

# ── 4. .deb installed, Flathub available: update the .deb ────────────────────

_world
touch "${STATE}/deb" "${STATE}/flathub-user"
_run 'PACKAGE_MANAGER=apt' install-bitwarden
if [[ ${rc} -eq 0 ]] \
    && _calls_have 'fetch_verified amd64\\.deb\$ .*/bitwarden\.deb' \
    && _calls_have 'elev dpkg -i .*/bitwarden\.deb' \
    && _calls_lack 'flatpak install.*'; then
    ok ".deb installed with Flathub available: the .deb is updated, no Flatpak is installed beside it"
else
    fail ".deb installed: rc=${rc}, calls: $(_dump)"
fi

# ── 5. Both .deb and Flatpak installed ───────────────────────────────────────

_world
touch "${STATE}/deb" "${STATE}/flatpak-user" "${STATE}/flathub-user"
_run 'PACKAGE_MANAGER=apt' install-bitwarden
warns="$(grep -c '^WARN: Bitwarden is installed 2 ways (flatpak-user deb)' "${CALLS}")"
if [[ ${rc} -eq 0 && "${warns}" == "1" ]] \
    && _calls_have 'elev dpkg -i .*/bitwarden\.deb' \
    && _calls_have "flatpak update -y --user ${FP}"; then
    ok "installed two ways: one warning naming both, and both are updated"
else
    fail "installed two ways: rc=${rc}, warnings=${warns}, calls: $(_dump)"
fi

# ── 6. Nothing installed, WORKBENCH_BITWARDEN_SOURCE=native ──────────────────

_world
touch "${STATE}/flathub-user"
_run 'PACKAGE_MANAGER=dnf; WORKBENCH_BITWARDEN_SOURCE=native' install-bitwarden
if [[ ${rc} -eq 0 ]] \
    && _calls_have 'fetch_verified x86_64\\.rpm\$ .*/bitwarden\.rpm' \
    && _calls_have 'elev dnf install -y .*/bitwarden\.rpm' \
    && _calls_lack 'flatpak (install|update).*'; then
    ok "WORKBENCH_BITWARDEN_SOURCE=native on dnf with Flathub available: the .rpm path, no flatpak install"
else
    fail "native source: rc=${rc}, calls: $(_dump)"
fi

# ── 7. SOURCE=flatpak without flatpak ────────────────────────────────────────

_world flatpak
_run 'PACKAGE_MANAGER=dnf; WORKBENCH_BITWARDEN_SOURCE=flatpak' install-bitwarden
if [[ ${rc} -eq 1 ]] && grep -q '^ERROR: .*wb tools install flatpak' "${CALLS}"; then
    ok "WORKBENCH_BITWARDEN_SOURCE=flatpak with no flatpak: fails, naming 'wb tools install flatpak'"
else
    fail "source=flatpak, no flatpak: rc=${rc}, calls: $(_dump)"
fi
# Same when flatpak is there but has no flathub remote.
_world
_run 'PACKAGE_MANAGER=dnf; WORKBENCH_BITWARDEN_SOURCE=flatpak' install-bitwarden
if [[ ${rc} -eq 1 ]] && grep -q '^ERROR: .*wb tools install flatpak' "${CALLS}" && _calls_lack 'flatpak install.*'; then
    ok "WORKBENCH_BITWARDEN_SOURCE=flatpak with no flathub remote: fails without installing"
else
    fail "source=flatpak, no remote: rc=${rc}, calls: $(_dump)"
fi

# ── 8. An unknown SOURCE ─────────────────────────────────────────────────────

_world
_run 'PACKAGE_MANAGER=dnf; WORKBENCH_BITWARDEN_SOURCE=snap' install-bitwarden
if [[ ${rc} -eq 1 ]] && grep -q '^ERROR: WORKBENCH_BITWARDEN_SOURCE must be auto, flatpak or native (got .snap.)' "${CALLS}"; then
    ok "WORKBENCH_BITWARDEN_SOURCE=snap: fails and lists the valid values"
else
    fail "source=snap: rc=${rc}, calls: $(_dump)"
fi

# ── 9. Nothing installed, no flatpak, unknown package manager ────────────────

_world flatpak
_run 'PACKAGE_MANAGER=xbps' install-bitwarden
if [[ ${rc} -eq 1 ]] && _calls_lack 'flatpak.*' && grep -q '^ERROR: No Bitwarden release package for xbps' "${CALLS}"; then
    ok "no flatpak and an unknown package manager: fails, adds no remote"
else
    fail "unknown package manager: rc=${rc}, calls: $(_dump)"
fi
# With flatpak but no flathub, a fresh install never adds the remote either.
_world
_run 'PACKAGE_MANAGER=xbps' install-bitwarden
if [[ ${rc} -eq 1 ]] && _calls_lack 'flatpak remote-add.*' && _calls_lack 'flatpak install.*'; then
    ok "flatpak without a flathub remote: no remote-add, no install; falls through to the package route and fails"
else
    fail "flatpak, no flathub: rc=${rc}, calls: $(_dump)"
fi

# ── Polkit policy ────────────────────────────────────────────────────────────

POLICY="${POLKIT_DIR}/com.bitwarden.Bitwarden.policy"
# The file as bitwarden/clients embeds it, written out here independently of
# the heredoc under test.
EXPECTED="${WORK}/expected.policy"
cat > "${EXPECTED}" <<'POLICY'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE policyconfig PUBLIC
 "-//freedesktop//DTD PolicyKit Policy Configuration 1.0//EN"
 "http://www.freedesktop.org/standards/PolicyKit/1.0/policyconfig.dtd">

<policyconfig>
    <action id="com.bitwarden.Bitwarden.unlock">
      <description>Unlock Bitwarden</description>
      <message>Authenticate to unlock Bitwarden</message>
      <defaults>
        <allow_any>no</allow_any>
        <allow_inactive>no</allow_inactive>
        <allow_active>auth_self</allow_active>
      </defaults>
    </action>
</policyconfig>
POLICY

# 10. polkit already lists the action: nothing is installed.
_world
touch "${STATE}/flatpak-user" "${STATE}/flathub-user"
_run ':' _bitwarden_flatpak_polkit
if [[ ${rc} -eq 0 ]] && _calls_lack 'elev.*' && _calls_lack 'sudo-test' && [[ ! -e "${POLICY}" ]]; then
    ok "polkit already has the action: no policy installed, no elevation asked for"
else
    fail "polkit known: rc=${rc}, calls: $(_dump)"
fi

# 11. The action is missing and there is no file: installed as root.
_world
rm -f "${STATE}/polkit-known"
_run ':' _bitwarden_flatpak_polkit
if [[ ${rc} -eq 0 ]] \
    && _calls_have "elev install -m 0644 -o root -g root /[^ ]+ ${POLICY}"; then
    ok "action missing: the policy is installed with 'install -m 0644 -o root -g root' as the elevated user"
else
    fail "policy install call: rc=${rc}, calls: $(_dump)"
fi
if [[ -e "${POLICY}" ]] && cmp -s "${POLICY}" "${EXPECTED}"; then
    ok "the installed policy matches the expected content byte for byte"
else
    fail "the installed policy differs from the expected content"
fi
# Every route into the polkit step shows the in-app steps.
if grep -q "Unlock with system authentication" "${OUT}"; then
    ok "the in-app steps for biometric unlock are printed"
else
    fail "no next-steps text: $(tr '\n' ';' < "${OUT}")"
fi

# An existing file that polkit doesn't list is never replaced.
_world
rm -f "${STATE}/polkit-known"
echo "someone else's policy" > "${POLICY}"
_run ':' _bitwarden_flatpak_polkit
if [[ ${rc} -eq 0 ]] && _calls_lack 'elev.*' && grep -q "someone else's policy" "${POLICY}" && grep -q '^WARN: .*Leaving the file alone' "${CALLS}"; then
    ok "an existing policy file that polkit doesn't list is left alone, with a warning"
else
    fail "existing policy file: rc=${rc}, calls: $(_dump)"
fi

# Without pkaction, an existing file counts as installed.
_world pkaction
echo "policy" > "${POLICY}"
_run ':' _bitwarden_flatpak_polkit
if [[ ${rc} -eq 0 ]] && _calls_lack 'elev.*' && grep -q '^INFO: .* is already there' "${CALLS}"; then
    ok "without pkaction, an existing policy file counts as installed"
else
    fail "no pkaction, file present: rc=${rc}, calls: $(_dump)"
fi

# No polkit actions directory: skipped with a warning.
_world
rm -f "${STATE}/polkit-known"
rm -rf "${POLKIT_DIR}"
_run ':' _bitwarden_flatpak_polkit
if [[ ${rc} -eq 0 ]] && _calls_lack 'elev.*' && grep -q '^WARN: Bitwarden biometric unlock needs polkit' "${CALLS}"; then
    ok "no polkit actions directory: warns and skips"
else
    fail "no polkit directory: rc=${rc}, calls: $(_dump)"
fi

# 12. No administrator rights: a warning, rc 0, and the install still counts.
_world
rm -f "${STATE}/polkit-known"
touch "${STATE}/flathub-user" "${STATE}/no-sudo"
_run 'PACKAGE_MANAGER=dnf' install-bitwarden
if [[ ${rc} -eq 0 ]] \
    && _calls_have "flatpak install -y --user flathub ${FP}" \
    && _calls_lack 'elev.*' \
    && grep -q '^WARN: Bitwarden biometric unlock needs a polkit policy installed as root' "${CALLS}" \
    && [[ ! -e "${POLICY}" ]]; then
    ok "no administrator rights: the Flatpak is installed, biometric unlock is skipped with a warning, rc 0"
else
    fail "polkit without sudo: rc=${rc}, calls: $(_dump)"
fi

# 13. SELinux: restorecon only when SELinux is enabled.
_world
rm -f "${STATE}/polkit-known"
touch "${STATE}/selinux"
_run ':' _bitwarden_flatpak_polkit
if [[ ${rc} -eq 0 ]] && _calls_have "elev restorecon ${POLICY}"; then
    ok "SELinux enabled: restorecon runs on the policy file"
else
    fail "selinux on: rc=${rc}, calls: $(_dump)"
fi
_world
rm -f "${STATE}/polkit-known"
_run ':' _bitwarden_flatpak_polkit
if [[ ${rc} -eq 0 ]] && _calls_lack '.*restorecon.*'; then
    ok "SELinux off: restorecon is not called"
else
    fail "selinux off: rc=${rc}, calls: $(_dump)"
fi

# The polkit step also runs after a Flatpak update.
_world
rm -f "${STATE}/polkit-known"
touch "${STATE}/flatpak-user" "${STATE}/flathub-user"
_run 'PACKAGE_MANAGER=dnf' install-bitwarden
if [[ ${rc} -eq 0 ]] && [[ -e "${POLICY}" ]]; then
    ok "a Flatpak update installs the polkit policy too"
else
    fail "polkit after update: rc=${rc}, calls: $(_dump)"
fi

# ── 14. Routes that belong to another updater ────────────────────────────────

_world
touch "${STATE}/snap"
_run 'PACKAGE_MANAGER=dnf' install-bitwarden
if [[ ${rc} -eq 0 ]] && _calls_lack 'sudo-test' && _calls_lack 'elev.*' && _calls_lack 'fetch_verified.*' \
    && grep -q '^INFO: Bitwarden is installed as a snap' "${CALLS}"; then
    ok "snap install: reported, updated by snapd, no sudo, nothing fetched"
else
    fail "snap route: rc=${rc}, calls: $(_dump)"
fi

_world
touch "${STATE}/pacman"
_run 'PACKAGE_MANAGER=pacman' install-bitwarden
if [[ ${rc} -eq 0 ]] && _calls_lack 'yay.*' && _calls_lack 'fetch_verified.*' \
    && grep -q '^INFO: Bitwarden comes from Arch' "${CALLS}"; then
    ok "Arch's own bitwarden package: left to pacman -Syu"
else
    fail "pacman route: rc=${rc}, calls: $(_dump)"
fi

# bitwarden-bin is the AUR route only, though it provides `bitwarden`.
_world
touch "${STATE}/aur" "${STATE}/pacman"
_run ':' _bitwarden_routes
routes="$(tr '\n' ' ' < "${OUT}")"
if [[ "${routes}" == "aur " ]]; then
    ok "bitwarden-bin is reported as the aur route only, not also as pacman"
else
    fail "aur+pacman routes: '${routes}'"
fi
_run 'PACKAGE_MANAGER=pacman' install-bitwarden
if [[ ${rc} -eq 0 ]] && _calls_lack 'yay.*' && grep -q 'AUR installs are off' "${CALLS}"; then
    ok "AUR install without WORKBENCH_ALLOW_AUR: says how to update it, runs nothing"
else
    fail "aur route without opt-in: rc=${rc}, calls: $(_dump)"
fi
_world
touch "${STATE}/aur"
_run 'PACKAGE_MANAGER=pacman; WORKBENCH_ALLOW_AUR=true' install-bitwarden
if [[ ${rc} -eq 0 ]] && _calls_have 'yay -S --noconfirm bitwarden-bin'; then
    ok "AUR install with WORKBENCH_ALLOW_AUR=true: updated with yay"
else
    fail "aur route with opt-in: rc=${rc}, calls: $(_dump)"
fi

# The workbench AppImage is updated in place.
_world
mkdir -p "${HOME}/Applications"
: > "${HOME}/Applications/Bitwarden.AppImage"
chmod +x "${HOME}/Applications/Bitwarden.AppImage"
_run 'PACKAGE_MANAGER=pacman' install-bitwarden
if [[ ${rc} -eq 0 ]] && _calls_have "fetch_verified x86_64\\\\.AppImage\\\$ ${HOME}/Applications/Bitwarden\\.AppImage" \
    && _calls_lack 'flatpak (install|update).*'; then
    ok "the workbench AppImage is updated in place"
else
    fail "appimage route: rc=${rc}, calls: $(_dump)"
fi

# ── 15. macOS ────────────────────────────────────────────────────────────────

_world dpkg-query rpm pacman snap flatpak
touch "${STATE}/cask"
_run 'WORKBENCH_OS=Mac; PACKAGE_MANAGER=brew' install-bitwarden
if [[ ${rc} -eq 0 ]] && _calls_have 'brew upgrade --cask bitwarden' && _calls_lack 'brew install.*'; then
    ok "macOS with the cask installed: brew upgrade --cask bitwarden"
else
    fail "macOS cask: rc=${rc}, calls: $(_dump)"
fi
_world dpkg-query rpm pacman snap flatpak
_run 'WORKBENCH_OS=Mac; PACKAGE_MANAGER=brew' install-bitwarden
if [[ ${rc} -eq 0 ]] && _calls_have 'brew install --cask bitwarden' && _calls_lack 'brew upgrade.*'; then
    ok "macOS with nothing installed: brew install --cask bitwarden"
else
    fail "macOS fresh: rc=${rc}, calls: $(_dump)"
fi
# A Bitwarden.app that Homebrew doesn't manage is left alone.
_world dpkg-query rpm pacman snap flatpak
mkdir -p "${HOME}/Applications/Bitwarden.app"
_run 'WORKBENCH_OS=Mac; PACKAGE_MANAGER=brew' install-bitwarden
if [[ ${rc} -eq 0 ]] && _calls_lack 'brew (install|upgrade).*' && grep -q '^INFO: Bitwarden.app isn.t managed by Homebrew' "${CALLS}"; then
    ok "macOS: a Bitwarden.app Homebrew doesn't manage is left to its own updater"
else
    fail "macOS app route: rc=${rc}, calls: $(_dump)"
fi

# ── 16. installed-bitwarden with nothing installed ───────────────────────────

_world
_run 'PACKAGE_MANAGER=dnf' installed-bitwarden
if [[ ${rc} -eq 1 ]]; then
    ok "installed-bitwarden with nothing installed: exits 1 (never 2 or more)"
else
    fail "installed-bitwarden with nothing installed: rc=${rc}"
fi
_world flatpak snap dpkg-query rpm pacman
_run 'PACKAGE_MANAGER=dnf' installed-bitwarden
if [[ ${rc} -eq 1 ]]; then
    ok "installed-bitwarden on a host with none of the probed tools: exits 1"
else
    fail "installed-bitwarden with no tools: rc=${rc}"
fi

echo
if [[ ${FAILED} -eq 0 ]]; then
    echo "All ${check_no} checks passed."
    exit 0
fi
echo "${FAILED} of ${check_no} checks FAILED."
exit 1
