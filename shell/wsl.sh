#!/usr/bin/env bash
# shell/wsl.sh — workbench-security
# On WSL, `op` in a workbench shell means the Windows 1Password CLI, op.exe. A
# Linux `op` can't talk to the Windows desktop app, so it has its own sign-in
# and no Windows Hello.
#
# Registered at tier: platform (workbench.yml), so core sources it only on
# WSL. It is a shell function and writes no files: scripts started outside a
# workbench shell still find the distro's `op`. Nothing is looked for until
# `op` is first run.
#
#   WORKBENCH_OP_WSL_MODE=linux   leave `op` alone

[[ "${WORKBENCH_WSL:-}" == "true" ]] || return 0

# $0 names the sourced file in zsh, which has no BASH_SOURCE.
_wb_op_wsl_self="${BASH_SOURCE[0]:-$0}"
# shellcheck source=shell/op-wsl.sh
source "${_wb_op_wsl_self%/*}/op-wsl.sh"
unset _wb_op_wsl_self

_wb_op_wsl_windows_mode || return 0

# WSLENV for one call: what it already holds plus every exported OP_* variable.
# WSL passes a Windows program only the variables named there.
_wb_op_wslenv() {
    local list="${WSLENV:-}" name names
    names="$(command env | sed -n 's/^\(OP_[A-Za-z0-9_]*\)=.*/\1/p')"
    while IFS= read -r name; do
        [[ -n "${name}" ]] || continue
        case ":${list}:" in
            *":${name}:"*|*":${name}/"*) continue ;;
        esac
        list="${list:+${list}:}${name}"
    done <<< "${names}"
    printf '%s' "${list}"
}

# A Linux path as Windows names it. "-" (stdin/stdout) is left alone. A file
# that doesn't exist yet (--out-file) is named through its folder.
_wb_op_winpath() {
    local file="$1" win
    if [[ "${file}" == "-" || -z "${file}" ]]; then
        printf '%s' "${file}"
        return 0
    fi
    case "${file}" in
        /*) ;;
        *) file="${PWD}/${file}" ;;
    esac
    if win="$(wslpath -w "${file}" 2>/dev/null)"; then
        printf '%s' "${win}"
        return 0
    fi
    win="${file%/*}"
    win="$(wslpath -w "${win:-/}" 2>/dev/null)" || return 1
    printf '%s\\%s' "${win%\\}" "${file##*/}"
}

# No op.exe: use a Linux op if there is one, and say what that means.
_wb_op_without_exe() {
    if [[ -n "$(_wb_op_linux_path)" ]]; then
        if [[ -z "${_WB_OP_LINUX_WARNED:-}" ]]; then
            log_warn "op: op.exe wasn't found, so this is the Linux op. It can't use the Windows 1Password app. Install op.exe with: wb tools install op-cli"
            _WB_OP_LINUX_WARNED=1
        fi
        command op "$@"
        return $?
    fi
    log_error "op: the Windows 1Password CLI (op.exe) wasn't found. Install it with: wb tools install op-cli (or: winget.exe install --id AgileBits.1Password.CLI)"
    return 127
}

# Runs op.exe with path arguments translated. Only the values of the file
# flags, and the file given to `document create` / `document edit`, are
# rewritten; everything else is passed as typed. The arguments are rebuilt in
# "$@" (no arrays: bash and zsh number them differently).
_wb_op_run() {
    local total i=0 arg out expect="" literal="" positionals=0 command_name="" sub_name="" file_at=0 wslenv

    if ! _wb_op_resolve; then
        _wb_op_without_exe "$@"
        return $?
    fi

    total=$#
    while [[ ${i} -lt ${total} ]]; do
        arg="$1"
        shift
        out="${arg}"
        if [[ "${expect}" == "path" ]]; then
            out="$(_wb_op_winpath "${arg}")" || { log_error "op: can't give Windows the path '${arg}'"; return 1; }
            expect=""
        elif [[ "${expect}" == "value" ]]; then
            expect=""
        elif [[ -z "${literal}" ]]; then
            case "${arg}" in
                --) literal=1 ;;
                --template|--out-file|--in-file|--env-file|-o|-i) expect="path" ;;
                --template=*|--out-file=*|--in-file=*|--env-file=*|-o=*|-i=*)
                    out="$(_wb_op_winpath "${arg#*=}")" || { log_error "op: can't give Windows the path '${arg#*=}'"; return 1; }
                    out="${arg%%=*}=${out}"
                    ;;
                --vault|--title|--file-name|--tags|--account|--format|--session|--config|--encoding) expect="value" ;;
                -?*) ;;
                *)
                    positionals=$((positionals + 1))
                    case "${positionals}" in
                        1) command_name="${arg}" ;;
                        2)
                            sub_name="${arg}"
                            if [[ "${command_name}" == "document" ]]; then
                                case "${sub_name}" in
                                    create) file_at=3 ;;
                                    edit)   file_at=4 ;;
                                esac
                            fi
                            ;;
                    esac
                    if [[ ${positionals} -eq ${file_at} ]]; then
                        out="$(_wb_op_winpath "${arg}")" || { log_error "op: can't give Windows the path '${arg}'"; return 1; }
                    fi
                    ;;
            esac
        fi
        set -- "$@" "${out}"
        i=$((i + 1))
    done

    case "${command_name}" in
        run)
            log_error "op run isn't available through op.exe: it would start your command on Windows, not in WSL. Use 'op read' or 'op inject' instead, or set WORKBENCH_OP_WSL_MODE=linux and sign in to a Linux op."
            return 1
            ;;
        plugin)
            log_error "op plugin isn't available through op.exe: shell plugins wrap Windows programs, not the ones in WSL. Use 'op read' or 'op inject' instead, or set WORKBENCH_OP_WSL_MODE=linux and sign in to a Linux op."
            return 1
            ;;
    esac

    wslenv="$(_wb_op_wslenv)"
    WSLENV="${wslenv}" "${_WB_OP_EXE}" "$@"
}

# An `op` alias or function you defined yourself is left in place. The Linux
# binary being hidden by this function is the point, not a clash.
# `function op` rather than `op()`: bash would expand an alias named op in the
# second form while reading this file, a syntax error.
_wb_op_clash=""
if alias op >/dev/null 2>&1; then
    _wb_op_clash="alias"
else
    case "$(typeset -f op 2>/dev/null)" in
        ''|*_wb_op_run*) ;;
        *) _wb_op_clash="function" ;;
    esac
fi
if [[ -z "${_wb_op_clash}" ]]; then
    function op { _wb_op_run "$@"; }
elif [[ -z "${_WB_OP_CLASH_WARNED:-}" ]]; then
    log_warn "security: you already have an 'op' ${_wb_op_clash}, so it's left as it is: op in this shell isn't pointed at op.exe"
    _WB_OP_CLASH_WARNED=1
fi
unset _wb_op_clash
