#!/usr/bin/env bash
# tests/check-bw-unlock.sh — workbench-security
# bw-unlock / bw-lock (shell/security.sh) against a stub `bw` whose status and
# results are set by each case, and the unlock offer disk-encryption makes.
# Plain bash, numbered OK:/FAIL: checks, no framework.
#
# SC2016: case bodies are single-quoted on purpose; the shell under test
# expands them. SC2015: '[[ cond ]] && ok || fail' is the assertion idiom.
# shellcheck disable=SC2016,SC2015
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

FAILED=0
check_no=0
ok()   { check_no=$((check_no + 1)); echo "OK:   [$check_no] $*"; }
fail() { check_no=$((check_no + 1)); echo "FAIL: [$check_no] $*"; FAILED=$((FAILED + 1)); }

WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT
export CALLS="${WORK}/calls"
BIN="${WORK}/bin"
mkdir -p "${BIN}" "${WORK}/home"
for tool in env sed cat tr dirname; do
    ln -sf "$(command -v "${tool}")" "${BIN}/${tool}"
done

cat > "${BIN}/bw" <<'FAKE'
#!/bin/sh
echo "$*" >> "${CALLS}"
case "$1" in
    status) printf '{"serverUrl":null,"userEmail":"you@example.com","status":"%s"}' "${BW_FAKE_STATE}" ;;
    login|unlock)
        [ -n "${BW_FAKE_FAIL:-}" ] && exit 1
        printf '%s' "${BW_FAKE_KEY-new-session-key}" ;;
    sync) [ -z "${BW_FAKE_SYNC_FAIL:-}" ] ;;
esac
FAKE
chmod +x "${BIN}/bw"

PRELUDE='
log_info()  { echo "[INFO] $*"; }
log_warn()  { echo "[WARN] $*"; }
log_error() { echo "[ERROR] $*"; }
_wb_declare_availability() { :; }
workbench_alias_define() { :; }
_wb_have_tty() { [ -z "${NO_TTY:-}" ]; }
'

SHELLS="bash"
command -v zsh >/dev/null 2>&1 && SHELLS="bash zsh" || echo "SKIP: zsh not installed"

# run <shell> <script> [<VAR=value>...] — sources shell/security.sh, then runs
# <script>. Sets OUT (stdout and stderr) and CALLED (the bw commands run).
run() {
    local shell="$1" script="$2"
    shift 2
    : > "${CALLS}"
    OUT="$(env -i HOME="${WORK}/home" PATH="${BIN}" CALLS="${CALLS}" WORKBENCH_OS=Linux "$@" \
        "$(command -v "${shell}")" -f -c "${PRELUDE}
source '${REPO_ROOT}/shell/security.sh'
${script}" 2>&1)"
    CALLED="$(cat "${CALLS}")"
}
called() { grep -qxF -- "$1" <<< "${CALLED}"; }
AFTER='echo "rc=$? session=${BW_SESSION:-unset}"'

for sh in ${SHELLS}; do
    run "${sh}" "bw-unlock; ${AFTER}" BW_FAKE_STATE=locked
    { [[ "${OUT}" == *"rc=0 session=new-session-key"* ]] && called "unlock --raw" && called "sync"; } \
        && ok "${sh}: locked: unlock, export BW_SESSION, sync" || fail "${sh}: locked: ${OUT} / ${CALLED}"

    run "${sh}" "bw-unlock >/dev/null; env | sed -n 's/^BW_SESSION=/exported=/p'" BW_FAKE_STATE=locked
    [[ "${OUT}" == "exported=new-session-key" ]] && ok "${sh}: BW_SESSION is exported" \
        || fail "${sh}: export: ${OUT}"

    run "${sh}" "bw-unlock; ${AFTER}" BW_FAKE_STATE=unauthenticated
    { [[ "${OUT}" == *"session=new-session-key"* ]] && called "login --raw" && ! called "unlock --raw"; } \
        && ok "${sh}: unauthenticated: login" || fail "${sh}: unauthenticated: ${OUT} / ${CALLED}"

    run "${sh}" "bw-unlock; ${AFTER}" BW_FAKE_STATE=unlocked BW_SESSION=old
    { [[ "${OUT}" == *"rc=0 session=old"* ]] && ! called "unlock --raw" && ! called "sync"; } \
        && ok "${sh}: unlocked: nothing to do" || fail "${sh}: unlocked: ${OUT} / ${CALLED}"

    for state in locked unauthenticated; do
        run "${sh}" "bw-unlock; ${AFTER}" BW_FAKE_STATE="${state}" BW_FAKE_FAIL=1 BW_SESSION=stale
        [[ "${OUT}" == *"rc=1 session=stale"* ]] && ok "${sh}: ${state}: a failure leaves BW_SESSION as it was" \
            || fail "${sh}: ${state} failure: ${OUT}"
    done

    run "${sh}" "bw-unlock; ${AFTER}" BW_FAKE_STATE=locked BW_FAKE_KEY=
    { [[ "${OUT}" == *"rc=1 session=unset"* ]] && ! called "sync"; } \
        && ok "${sh}: an empty session key is a failure" || fail "${sh}: empty key: ${OUT}"

    run "${sh}" "bw-unlock --no-sync; ${AFTER}" BW_FAKE_STATE=locked
    { [[ "${OUT}" == *"rc=0"* ]] && ! called "sync"; } && ok "${sh}: --no-sync skips bw sync" \
        || fail "${sh}: --no-sync: ${CALLED}"

    run "${sh}" "bw-unlock; ${AFTER}" BW_FAKE_STATE=locked BW_FAKE_SYNC_FAIL=1
    [[ "${OUT}" == *"rc=0 session=new-session-key"* && "${OUT}" == *"'bw sync' failed"* ]] \
        && ok "${sh}: a failed sync warns but stays unlocked" || fail "${sh}: sync fail: ${OUT}"

    run "${sh}" "bw-unlock; ${AFTER}" BW_FAKE_STATE=locked NO_TTY=1
    { [[ "${OUT}" == *"rc=1 session=unset"* && "${OUT}" == *"needs a terminal"* ]] && [[ -z "${CALLED}" ]]; } \
        && ok "${sh}: no terminal: an error, and bw isn't run" || fail "${sh}: no tty: ${OUT} / ${CALLED}"

    run "${sh}" "PATH=/nonexistent; bw-unlock; ${AFTER}"
    [[ "${OUT}" == *"rc=1"* && "${OUT}" == *"wb tools install bw-cli"* ]] \
        && ok "${sh}: no bw: names the install command" || fail "${sh}: no bw: ${OUT}"

    run "${sh}" "bw-lock; ${AFTER}" BW_SESSION=old
    { [[ "${OUT}" == *"rc=0 session=unset"* ]] && called "lock"; } \
        && ok "${sh}: bw-lock locks and unsets BW_SESSION" || fail "${sh}: bw-lock: ${OUT} / ${CALLED}"

    # disk-encryption's offer before saving a recovery key.
    OFFER="source '${REPO_ROOT}/shell/disk-encryption.sh' >/dev/null 2>&1
_read_prompt() { eval \"\$2=\${ANSWER:-}\"; }
_str_lower() { printf '%s' \"\$1\" | tr '[:upper:]' '[:lower:]'; }
_tpm_bw_offer_unlock"
    run "${sh}" "bw-unlock() { echo CALLED-unlock; }
${OFFER}"
    [[ "${OUT}" == *"CALLED-unlock"* ]] && ok "${sh}: recovery key: Enter unlocks through bw-unlock" \
        || fail "${sh}: offer: ${OUT}"
    run "${sh}" "bw-unlock() { echo CALLED-unlock; }
${OFFER}" ANSWER=n
    [[ "${OUT}" != *"CALLED-unlock"* ]] && ok "${sh}: recovery key: n declines" || fail "${sh}: declined: ${OUT}"
    run "${sh}" "bw-unlock() { echo CALLED-unlock; }
${OFFER}" NO_TTY=1
    [[ "${OUT}" != *"CALLED-unlock"* && "${OUT}" == *"run: bw-unlock"* ]] \
        && ok "${sh}: recovery key: no terminal names the command instead" || fail "${sh}: no tty offer: ${OUT}"
done

echo
echo "==============================="
echo "Total OK/FAIL checks: ${check_no}, failed: ${FAILED}"
echo "==============================="
[[ "${FAILED}" -eq 0 ]]
