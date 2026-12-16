#!/usr/bin/env bash
# shell/op-wsl.sh — workbench-security
# Finds the Windows 1Password CLI (op.exe) from WSL. Not registered itself:
# shell/wsl.sh (the `op` function in a shell) and shell/installers.sh
# (install-op-cli, run by `wb tools`) source it, so both find op.exe the same
# way. Function definitions only.

# True on WSL unless the user opted out. `wb tools` installers see exported
# variables only, which is why the docs say to export the setting.
_wb_op_wsl_windows_mode() {
    [[ "${WORKBENCH_WSL:-false}" == "true" && "${WORKBENCH_OP_WSL_MODE:-windows}" != "linux" ]]
}

# The WSL path of the Windows C: drive, /mnt/c unless automount says otherwise.
_wb_op_windows_drive() {
    local drive=""
    if command -v wslpath &>/dev/null; then
        drive="$(wslpath -u "C:\\" 2>/dev/null)"
    fi
    [[ -n "${drive}" ]] || drive="/mnt/c"
    printf '%s' "${drive%/}"
}

# Sets _WB_OP_WIN_USER, asking Windows once. stdin is /dev/null on purpose:
# a Windows program started from WSL reads it, which would swallow whatever
# was being piped into `op`.
_wb_op_windows_user() {
    local cmd_exe
    [[ -n "${_WB_OP_WIN_USER:-}" ]] && return 0
    if command -v wslvar &>/dev/null; then
        _WB_OP_WIN_USER="$(wslvar USERNAME 2>/dev/null </dev/null | tr -d '\r')"
    fi
    if [[ -z "${_WB_OP_WIN_USER:-}" ]]; then
        cmd_exe="$(command -v cmd.exe 2>/dev/null)"
        [[ -n "${cmd_exe}" ]] || cmd_exe="$(_wb_op_windows_drive)/Windows/System32/cmd.exe"
        if [[ -x "${cmd_exe}" ]]; then
            _WB_OP_WIN_USER="$("${cmd_exe}" /c 'echo %USERNAME%' 2>/dev/null </dev/null | tr -d '\r')"
        fi
    fi
    # cmd.exe echoes the variable's name back when it isn't set.
    [[ "${_WB_OP_WIN_USER:-}" == "%USERNAME%" ]] && _WB_OP_WIN_USER=""
    [[ -n "${_WB_OP_WIN_USER:-}" ]]
}

# Sets _WB_OP_EXE and returns 0 when op.exe is there. A found path is kept for
# the session; a miss is looked for again, so installing it takes effect in the
# same shell.
_wb_op_resolve() {
    local found drive link
    [[ -n "${_WB_OP_EXE:-}" && -e "${_WB_OP_EXE}" ]] && return 0
    _WB_OP_EXE=""
    found="$(command -v op.exe 2>/dev/null)"
    if [[ -z "${found}" ]]; then
        drive="$(_wb_op_windows_drive)"
        if _wb_op_windows_user; then
            link="${drive}/Users/${_WB_OP_WIN_USER}/AppData/Local/Microsoft/WinGet/Links/op.exe"
            [[ -e "${link}" ]] && found="${link}"
        fi
        if [[ -z "${found}" && -e "${drive}/Program Files/1Password CLI/op.exe" ]]; then
            found="${drive}/Program Files/1Password CLI/op.exe"
        fi
    fi
    [[ -n "${found}" ]] || return 1
    _WB_OP_EXE="${found}"
}

# The Linux `op` on PATH, ignoring the shell function of the same name.
_wb_op_linux_path() {
    if [[ -n "${ZSH_VERSION:-}" ]]; then
        whence -p op
    else
        type -P op
    fi
}
