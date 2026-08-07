#!/bin/bash

print_header() {
    echo
    echo "========================================"
    echo "$1"
    echo "========================================"
}

info() {
    echo "[INFO] $1"
}

success() {
    echo "[SUCCESS] $1"
    log_action "SUCCESS" "$1"
}

warning() {
    echo "[WARNING] $1"
    log_action "WARNING" "$1"
}

error_exit() {

    local message="$1"

    log_action "ERROR" "$message"

    {
        echo
        echo "Operation Result : FAILED"
        echo "================================================================================"
        echo
    } >> "$LOG_FILE"

    echo "[ERROR] $message"

    exit 1
}

check_command() {

    command -v "$1" >/dev/null 2>&1 || \
        error_exit "$1 is not installed."

}

########################################
# Log audit entry
########################################
log_action() {

    local level="$1"
    shift

    local message="$*"

    printf "[%s] [%s] [%s] %s\n" \
        "$(date '+%Y-%m-%d %H:%M:%S')" \
        "$OPERATION_ID" \
        "$level" \
        "$message" \
        >> "$LOG_FILE"

}