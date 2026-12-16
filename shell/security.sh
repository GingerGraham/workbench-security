#!/usr/bin/env bash
# shell/security.sh — workbench-security
# Security tool configuration — ClamAV, sonar-scanner and its keyring token
# helpers, netcat compat.
# Registered at tier: tools (workbench.yml), sourced unconditionally;
# each block guards on `command -v`. No installer exists for ClamAV in the
# precursor repo (assumed package-managed).
# Ported from workbench-precursor's tools/security.sh.

# Availability (workbench-core docs/guide/module-authoring.md). The names below are
# defined only when their tool exists, but listings read this file
# statically, so each one declares what it needs.
_wb_declare_availability clamscan      av clam scan clam-home av-home
_wb_declare_availability freshclam     clam-update av-update
_wb_declare_availability sonar-scanner sq
_wb_declare_availability secret-tool   sonar-token-set sonar-token-get sonar-token-clear
_wb_declare_availability nc            netcat telnet
_wb_declare_availability bw            bw-unlock bw-lock

# ── ClamAV aliases ────────────────────────────────────────────────────────────
if command -v clamscan &>/dev/null; then
    workbench_alias_define av security "sudo clamscan -r"
    workbench_alias_define clam security "sudo clamscan -r"
    workbench_alias_define scan security "sudo clamscan -r"
    workbench_alias_define clam-home security "echo '[INFO] Scanning /home'; sudo nice -n 15 clamscan --bell -i -r /home"
    workbench_alias_define av-home security "echo '[INFO] Scanning /home'; sudo nice -n 15 clamscan --bell -i -r /home"
    workbench_alias_define clam-update security "sudo freshclam"
    workbench_alias_define av-update security "sudo freshclam"
fi

# ── SonarQube token (keyring) ─────────────────────────────────────────────────
# The token lives in the desktop keyring (libsecret), under these attributes.
# Same values as _SONAR_TOKEN_SERVICE/_ACCOUNT in shell/installers.sh, which
# is sourced separately; tests/check-sonar.sh asserts they match.
_sonar_token_service="sonarqube"
_sonar_token_account="scanner"

# Prints the stored token, or nothing. No message: `sq` calls this on every run.
_sonar_token_lookup() {
    secret-tool lookup service "${_sonar_token_service}" account "${_sonar_token_account}" 2>/dev/null
}

# Stores a token read from the terminal (hidden) or stdin. It reaches
# secret-tool on stdin, never in an argument list.
sonar-token-set() {
    if ! command -v secret-tool &>/dev/null; then
        log_error "secret-tool not found — install it with: wb tools install secret-tool"
        return 1
    fi
    local token
    printf 'SonarQube token (input hidden): ' >&2
    IFS= read -r -s token || { printf '\n' >&2; return 1; }
    printf '\n' >&2
    if [[ -z "${token}" ]]; then
        log_error "No token entered — nothing stored"
        return 1
    fi
    printf '%s' "${token}" | secret-tool store --label="SonarQube token" \
        service "${_sonar_token_service}" account "${_sonar_token_account}"
    local rc=$?
    token=""
    return ${rc}
}

# Prints the stored token. Meant for capturing, e.g.
# SONAR_TOKEN="$(sonar-token-get)" some-command
sonar-token-get() {
    if ! command -v secret-tool &>/dev/null; then
        log_error "secret-tool not found — install it with: wb tools install secret-tool"
        return 1
    fi
    local token
    token="$(_sonar_token_lookup)"
    if [[ -z "${token}" ]]; then
        log_error "No SonarQube token stored — store one with: sonar-token-set"
        return 1
    fi
    if [[ -t 1 ]]; then
        printf '%s\n' "${token}"
    else
        printf '%s' "${token}"
    fi
}

sonar-token-clear() {
    if ! command -v secret-tool &>/dev/null; then
        log_error "secret-tool not found — install it with: wb tools install secret-tool"
        return 1
    fi
    secret-tool clear service "${_sonar_token_service}" account "${_sonar_token_account}"
}

# ── Bitwarden CLI session ─────────────────────────────────────────────────────
# `bw` keeps the vault unlocked only for processes that have BW_SESSION. These
# set and clear it in this shell; it is never written to disk.

# bw-unlock [--no-sync]
# Logs in or unlocks, whichever the CLI needs, then syncs so that items added
# elsewhere are there. bw asks for the password and two-step code itself.
bw-unlock() {
    local sync=true state key
    case "${1:-}" in
        '') ;;
        --no-sync) sync=false ;;
        -h|--help) echo "Usage: bw-unlock [--no-sync]"; return 0 ;;
        *) log_error "bw-unlock: unknown option '$1'. Usage: bw-unlock [--no-sync]"; return 2 ;;
    esac
    if ! command -v bw &>/dev/null; then
        log_error "bw-unlock: Bitwarden CLI (bw) is not installed. Install it with: wb tools install bw-cli"
        return 1
    fi
    if ! _wb_have_tty; then
        log_error "bw-unlock: needs a terminal, to ask for your password"
        return 1
    fi

    # "state", not "status": zsh reserves that name.
    state="$(bw status 2>/dev/null | sed -n 's/.*"status":"\([^"]*\)".*/\1/p')"
    case "${state}" in
        unlocked)
            log_info "Bitwarden is already unlocked in this shell"
            return 0
            ;;
        unauthenticated)
            key="$(bw login --raw)" || { log_error "bw-unlock: login failed"; return 1; }
            ;;
        locked)
            key="$(bw unlock --raw)" || { log_error "bw-unlock: unlock failed"; return 1; }
            ;;
        *)
            log_error "bw-unlock: couldn't read the vault's status from 'bw status'"
            return 1
            ;;
    esac
    if [[ -z "${key}" ]]; then
        log_error "bw-unlock: bw gave no session key"
        return 1
    fi
    export BW_SESSION="${key}"

    if [[ "${sync}" == true ]] && ! bw sync >/dev/null 2>&1; then
        log_warn "bw-unlock: 'bw sync' failed, so items changed elsewhere may be missing"
    fi
    log_info "Bitwarden unlocked in this shell. Other shells need their own bw-unlock."
}

# bw-lock — lock the vault and forget this shell's session key.
bw-lock() {
    local rc=0
    if command -v bw &>/dev/null; then
        bw lock >/dev/null 2>&1 || rc=1
    fi
    unset BW_SESSION
    if [[ ${rc} -ne 0 ]]; then
        log_warn "bw-lock: 'bw lock' failed. BW_SESSION is cleared from this shell."
        return 1
    fi
    log_info "Bitwarden locked"
}

# ── Sonar scanner ─────────────────────────────────────────────────────────────
# A function, not an alias with the token baked in at definition time — an
# alias like `alias sq="sonar-scanner -Dsonar.token=$(secret-tool lookup ...)"`
# evaluates the command substitution once, when the file is sourced, and
# bakes that token into the alias for the rest of the shell session, even if
# the secret rotates. A function re-reads it on every invocation instead.
# The token goes in SONAR_TOKEN in the scanner's environment, not
# -Dsonar.token=<token> in its argv (security review M5).
if command -v sonar-scanner &>/dev/null; then
    # SonarScanner reads SONAR_TOKEN natively.
    sq() {
        SONAR_TOKEN="$(_sonar_token_lookup)" sonar-scanner -X "$@"
    }
fi

# ── netcat compatibility ──────────────────────────────────────────────────────
if command -v nc &>/dev/null; then
    workbench_alias_define netcat security "nc"
    workbench_alias_define telnet security "nc"
fi
