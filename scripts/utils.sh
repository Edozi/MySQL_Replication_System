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
}

warning() {
    echo "[WARNING] $1"
}

error_exit() {
    echo "[ERROR] $1"
    exit 1
}

check_command() {

    command -v "$1" >/dev/null 2>&1 || \
        error_exit "$1 is not installed."

}