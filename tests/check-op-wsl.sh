#!/usr/bin/env bash
# tests/check-op-wsl.sh — workbench-security
# On WSL, `op` in a workbench shell is the Windows op.exe (shell/wsl.sh, with
# the finder in shell/op-wsl.sh). Run against a stub op.exe that records its
# arguments and environment, a stub wslpath and a fake C: drive, in bash and,
# when installed, zsh. Also install-op-cli / installed-op-cli on WSL.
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

# The physical path: on macOS mktemp answers under /var, a link to /private/var,
# and a new shell's $PWD is the latter.
WORK="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "${WORK}"' EXIT
export CDRIVE="${WORK}/c"
export RECORD="${WORK}/record"
BIN="${WORK}/bin"          # tools every case has
WINBIN="${WORK}/winbin"    # op.exe on PATH
LINUXBIN="${WORK}/linuxbin" # a Linux op
HOMEDIR="${WORK}/home"
mkdir -p "${BIN}" "${WINBIN}" "${LINUXBIN}" "${HOMEDIR}" "${CDRIVE}/Users/alex/AppData/Local/Microsoft/WinGet/Links"

# Only the host tools the code needs, so no real op, op.exe or cmd.exe leaks in.
for tool in env sed tr cat grep rm mktemp tee printf dirname; do
    path="$(command -v "${tool}")"
    [[ "${path}" == /* ]] && ln -sf "${path}" "${BIN}/${tool}"
done

cat > "${BIN}/wslpath" <<'FAKE'
#!/bin/sh
# -u 'C:\' -> the fake drive; -w <path> -> W:\ form of it. Like the real one,
# -w fails for a file that doesn't exist.
case "$1" in
    -u) printf '%s/\n' "${CDRIVE}" ;;
    -w) [ -e "$2" ] || exit 1
        printf 'W:%s\n' "$(printf '%s' "$2" | tr '/' '\\')" ;;
esac
FAKE
cat > "${BIN}/cmd.exe" <<'FAKE'
#!/bin/sh
echo "cmd.exe" >> "${RECORD}.cmd"
printf 'alex\r\n'
FAKE
cat > "${WINBIN}/op.exe" <<'FAKE'
#!/bin/sh
{
    echo "exe=$0"
    for a in "$@"; do printf 'arg=%s\n' "$a"; done
    echo "WSLENV=${WSLENV:-}"
    echo "OP_FORMAT=${OP_FORMAT:-}"
} > "${RECORD}"
FAKE
cat > "${LINUXBIN}/op" <<'FAKE'
#!/bin/sh
for a in "$@"; do printf 'linux-arg=%s\n' "$a"; done > "${RECORD}"
FAKE
chmod +x "${BIN}/wslpath" "${BIN}/cmd.exe" "${WINBIN}/op.exe" "${LINUXBIN}/op"

SHELLS="bash"
command -v zsh >/dev/null 2>&1 && SHELLS="bash zsh" || echo "SKIP: zsh not installed"

PRELUDE='
log_info()  { echo "[INFO] $*" >&2; }
log_warn()  { echo "[WARN] $*" >&2; }
log_error() { echo "[ERROR] $*" >&2; }
'

# run <shell> <PATH> <script> [<VAR=value>...] — a clean shell on a WSL host
# that sources shell/wsl.sh and then runs <script>. Sets OUT and RC.
run() {
    local shell="$1" path="$2" script="$3"
    shift 3
    rm -f "${RECORD}" "${RECORD}.cmd"
    OUT="$(cd "${WORK}" && env -i HOME="${HOMEDIR}" PATH="${path}" CDRIVE="${CDRIVE}" RECORD="${RECORD}" \
        WORKBENCH_WSL=true "$@" \
        "$(command -v "${shell}")" -f -c "${PRELUDE}
source '${REPO_ROOT}/shell/wsl.sh'
${script}" 2>&1)"
    RC=$?
    REC="$(cat "${RECORD}" 2>/dev/null)"
}
has_line() { grep -qxF -- "$1" <<< "${REC}"; }

: > "${WORK}/tpl.json"
: > "${WORK}/doc.txt"
# shellcheck disable=SC1003  # tr's escape for one backslash
WIN="W:$(printf '%s' "${WORK}" | tr '/' '\\')"

for sh in ${SHELLS}; do
    run "${sh}" "${BIN}" 'typeset -f op >/dev/null && echo defined || echo none' WORKBENCH_WSL=false
    [[ "${OUT}" == "none" ]] && ok "${sh}: not WSL: no op function" || fail "${sh}: not WSL: ${OUT}"

    run "${sh}" "${BIN}" 'typeset -f op >/dev/null && echo defined || echo none' WORKBENCH_OP_WSL_MODE=linux
    [[ "${OUT}" == "none" ]] && ok "${sh}: mode linux: no op function" || fail "${sh}: mode linux: ${OUT}"

    run "${sh}" "${WINBIN}:${BIN}" 'export OP_FORMAT=json; op whoami'
    { has_line "arg=whoami" && has_line "OP_FORMAT=json" && grep -q '^WSLENV=.*OP_FORMAT' <<< "${REC}"; } \
        && ok "${sh}: OP_FORMAT reaches op.exe and is named in WSLENV" \
        || fail "${sh}: env: ${REC} ${OUT}"

    run "${sh}" "${WINBIN}:${BIN}" 'OP_FORMAT=json op whoami; echo "after=${WSLENV:-unset}"'
    { grep -q '^WSLENV=.*OP_FORMAT' <<< "${REC}" && [[ "${OUT}" == *"after=unset"* ]]; } \
        && ok "${sh}: a one-off OP_ variable is forwarded, and WSLENV is left alone" \
        || fail "${sh}: one-off env: ${REC} / ${OUT}"

    run "${sh}" "${WINBIN}:${BIN}" 'export OP_FORMAT=json WSLENV=FOO/p:OP_FORMAT/u; op whoami'
    has_line "WSLENV=FOO/p:OP_FORMAT/u" && ok "${sh}: an existing WSLENV entry isn't repeated" \
        || fail "${sh}: WSLENV: ${REC}"

    run "${sh}" "${WINBIN}:${BIN}" "op item create --template '${WORK}/tpl.json' --vault Secrets"
    { has_line "arg=${WIN}\\tpl.json" && has_line "arg=--template" && has_line "arg=Secrets"; } \
        && ok "${sh}: --template <path> is translated, other values aren't" \
        || fail "${sh}: --template: ${REC} ${OUT}"

    run "${sh}" "${WINBIN}:${BIN}" 'op item edit "an item" --template=tpl.json'
    { has_line "arg=--template=${WIN}\\tpl.json" && has_line "arg=an item"; } \
        && ok "${sh}: --template=<relative path> is made absolute and translated" \
        || fail "${sh}: --template=: ${REC} ${OUT}"

    run "${sh}" "${WINBIN}:${BIN}" 'op read op://v/i/f --out-file new.txt; true'
    has_line "arg=${WIN}\\new.txt" && ok "${sh}: an --out-file that doesn't exist yet is translated" \
        || fail "${sh}: --out-file: ${REC} ${OUT}"

    run "${sh}" "${WINBIN}:${BIN}" 'op --account me document create doc.txt --title "doc.txt"'
    { has_line "arg=${WIN}\\doc.txt" && has_line "arg=doc.txt" && has_line "arg=me"; } \
        && ok "${sh}: document create: the file is translated, the title isn't" \
        || fail "${sh}: document create: ${REC} ${OUT}"

    run "${sh}" "${WINBIN}:${BIN}" 'op document edit doc.txt doc.txt'
    { has_line "arg=doc.txt" && has_line "arg=${WIN}\\doc.txt"; } \
        && ok "${sh}: document edit: only the file argument is translated" \
        || fail "${sh}: document edit: ${REC} ${OUT}"

    run "${sh}" "${WINBIN}:${BIN}" 'op inject -i - ; op item get run'
    has_line "arg=run" && ok "${sh}: an item called 'run' is not op run" || fail "${sh}: item run: ${REC} ${OUT}"

    run "${sh}" "${WINBIN}:${BIN}" 'op run --env-file tpl.json -- env; echo "rc=$?"'
    { [[ "${OUT}" == *"rc=1"* && "${OUT}" == *"op read"* && "${OUT}" == *"WORKBENCH_OP_WSL_MODE=linux"* ]] && [[ -z "${REC}" ]]; } \
        && ok "${sh}: op run is refused with alternatives, and op.exe isn't called" \
        || fail "${sh}: op run: ${OUT} / ${REC}"

    run "${sh}" "${WINBIN}:${BIN}" 'op --account me plugin list; echo "rc=$?"'
    [[ "${OUT}" == *"rc=1"* && -z "${REC}" ]] && ok "${sh}: op plugin is refused" || fail "${sh}: op plugin: ${OUT}"

    run "${sh}" "${BIN}" 'unset -f op; op() { echo "mine $*"; }; source '"'${REPO_ROOT}/shell/wsl.sh'"'; source '"'${REPO_ROOT}/shell/wsl.sh'"'; op x'
    { [[ "${OUT}" == *"mine x"* ]] && [[ "$(grep -c "already have an 'op' function" <<< "${OUT}")" -eq 1 ]]; } \
        && ok "${sh}: your own op function is left alone, with one warning" \
        || fail "${sh}: user function: ${OUT}"

    # Aliases on, and the alias on an earlier line: the case where defining
    # op() would be a syntax error.
    run "${sh}" "${BIN}" '[ -n "${BASH_VERSION:-}" ] && shopt -s expand_aliases
unset -f op
alias op="echo aliased"
source '"'${REPO_ROOT}/shell/wsl.sh'"'
alias op'
    [[ "${OUT}" == *"already have an 'op' alias"* && "${OUT}" == *"echo aliased"* && "${OUT}" != *"syntax error"* ]] \
        && ok "${sh}: your own op alias is left alone, with a warning" \
        || fail "${sh}: user alias: ${OUT}"

    run "${sh}" "${BIN}" 'source '"'${REPO_ROOT}/shell/wsl.sh'"'; typeset -f op'
    [[ "${OUT}" == *_wb_op_run* && "${OUT}" != *"already have"* ]] \
        && ok "${sh}: reloading keeps workbench's own op without a warning" \
        || fail "${sh}: reload: ${OUT}"

    run "${sh}" "${BIN}" 'op whoami; echo "rc=$?"'
    [[ "${OUT}" == *"rc=127"* && "${OUT}" == *"winget.exe install --id AgileBits.1Password.CLI"* ]] \
        && ok "${sh}: no op.exe and no Linux op: an error naming the install command" \
        || fail "${sh}: missing: ${OUT}"

    run "${sh}" "${LINUXBIN}:${BIN}" 'op vault list; op whoami'
    { has_line "linux-arg=whoami" && [[ "$(grep -c "this is the Linux op" <<< "${OUT}")" -eq 1 ]]; } \
        && ok "${sh}: no op.exe: the Linux op runs, warning once" \
        || fail "${sh}: linux fallback: ${REC} / ${OUT}"

    # Found at the winget link, with the Windows user asked for once.
    cp "${WINBIN}/op.exe" "${CDRIVE}/Users/alex/AppData/Local/Microsoft/WinGet/Links/op.exe"
    run "${sh}" "${BIN}" 'op whoami; _WB_OP_EXE=""; op whoami; op whoami'
    { has_line "exe=${CDRIVE}/Users/alex/AppData/Local/Microsoft/WinGet/Links/op.exe" \
        && [[ "$(grep -c . "${RECORD}.cmd")" -eq 1 ]]; } \
        && ok "${sh}: found at the winget link; Windows is asked for the user once" \
        || fail "${sh}: winget link: ${REC} / $(cat "${RECORD}.cmd" 2>/dev/null) ${OUT}"
    rm -f "${CDRIVE}/Users/alex/AppData/Local/Microsoft/WinGet/Links/op.exe"

    mkdir -p "${CDRIVE}/Program Files/1Password CLI"
    cp "${WINBIN}/op.exe" "${CDRIVE}/Program Files/1Password CLI/op.exe"
    run "${sh}" "${BIN}" 'op whoami'
    has_line "exe=${CDRIVE}/Program Files/1Password CLI/op.exe" \
        && ok "${sh}: found under Program Files" || fail "${sh}: Program Files: ${REC} ${OUT}"
    rm -rf "${CDRIVE}/Program Files"
done

# ── The installer, as `wb tools` sources it (bash, no shell function) ────────
installer() {
    local path="$1" script="$2"
    shift 2
    rm -f "${RECORD}"
    OUT="$(env -i HOME="${HOMEDIR}" PATH="${path}" CDRIVE="${CDRIVE}" RECORD="${RECORD}" \
        WORKBENCH_WSL=true WORKBENCH_OS=Linux WORKBENCH_DISTRO=rhel "$@" \
        "$(command -v bash)" -c "${PRELUDE}
_wb_have_tty() { return 1; }
_str_lower() { printf '%s' \"\$1\" | tr '[:upper:]' '[:lower:]'; }
source '${REPO_ROOT}/shell/installers.sh'
${script}" 2>&1)"
    RC=$?
}

installer "${WINBIN}:${BIN}" 'installed-op-cli'
[[ "${RC}" -eq 0 ]] && ok "installed-op-cli: true when op.exe resolves" || fail "installed-op-cli: ${OUT}"

installer "${LINUXBIN}:${BIN}" 'installed-op-cli'
[[ "${RC}" -ne 0 ]] && ok "installed-op-cli: a Linux op alone doesn't count on WSL" || fail "installed-op-cli linux only"

installer "${LINUXBIN}:${BIN}" 'installed-op-cli' WORKBENCH_OP_WSL_MODE=linux
[[ "${RC}" -eq 0 ]] && ok "installed-op-cli: mode linux looks for the Linux op" || fail "installed-op-cli mode linux: ${OUT}"

printf '#!/bin/sh\necho "winget $*" >> "${RECORD}"\n' > "${WORK}/winget.exe"
chmod +x "${WORK}/winget.exe"
mkdir -p "${WORK}/wingetbin"
cp "${WORK}/winget.exe" "${WORK}/wingetbin/winget.exe"

installer "${WORK}/wingetbin:${LINUXBIN}:${BIN}" 'install-op-cli'
{ [[ "${RC}" -ne 0 && "${OUT}" == *"winget.exe install --id AgileBits.1Password.CLI"* \
    && "${OUT}" == *"sudo dnf remove 1password-cli"* ]] && [[ ! -f "${RECORD}" ]]; } \
    && ok "install-op-cli without a terminal prints the command, runs nothing, and names how to remove the Linux op" \
    || fail "install-op-cli no tty: rc ${RC} ${OUT}"

installer "${WORK}/wingetbin:${BIN}" '_wb_have_tty() { return 0; }; _read_prompt() { eval "$2=y"; }; install-op-cli'
grep -qx "winget install --id AgileBits.1Password.CLI" "${RECORD}" \
    && ok "install-op-cli runs winget once you agree" || fail "install-op-cli yes: ${OUT}"

installer "${WORK}/wingetbin:${WINBIN}:${BIN}" '_wb_have_tty() { return 0; }; _read_prompt() { eval "$2="; }; install-op-cli'
[[ "${RC}" -eq 0 && "${OUT}" == *"winget.exe upgrade"* && ! -f "${RECORD}" ]] \
    && ok "install-op-cli with op.exe present offers an upgrade; Enter declines" \
    || fail "install-op-cli upgrade declined: rc ${RC} ${OUT}"

echo
echo "==============================="
echo "Total OK/FAIL checks: ${check_no}, failed: ${FAILED}"
echo "==============================="
[[ "${FAILED}" -eq 0 ]]
