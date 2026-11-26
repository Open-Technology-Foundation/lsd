#!/usr/bin/env bash
# lsd - Quick Installation Script
# Usually run as: curl -sSL .../install.sh | sudo bash
# Repository: https://github.com/Open-Technology-Foundation/lsd
set -euo pipefail
shopt -s inherit_errexit

# Runs as root: never trust the caller's PATH
declare -rx PATH=/usr/local/bin:/usr/bin:/bin

# No realpath-based script metadata: piped into bash, $0 is just 'bash'
declare -r REPO_URL='https://github.com/Open-Technology-Foundation/lsd.git'
declare -r PREFIX=${PREFIX:-/usr/local}
declare -r COMPLETION_FILE=/etc/bash_completion.d/lsd  # the Makefile's default COMPDIR
declare -- INSTALL_DIR=''

# --- Messaging Functions ---
_msg()    { >&2 printf '%s %s\n' "$1" "${*:2}"; }
info()    { _msg '◉' "$@"; }
success() { _msg '✓' "$@"; }
error()   { _msg '✗' "$@"; }
die()     { (($# < 2)) || error "${@:2}"; exit "${1:-0}"; }

cleanup() {
  local -i exitcode=${1:-$?}
  trap - EXIT
  [[ -z $INSTALL_DIR ]] || rm -rf -- "$INSTALL_DIR"
  exit "$exitcode"
}
trap 'cleanup $?' EXIT

check_root() {
  ((EUID == 0)) || die 13 'This script must be run as root (use sudo)'
}

check_prefix() {
  # PREFIX comes from the environment and reaches make as a variable assignment
  [[ $PREFIX =~ ^/[A-Za-z0-9._/-]*$ ]] || die 22 "Invalid PREFIX ${PREFIX@Q} (absolute path expected)"
}

check_dependencies() {
  info 'Checking dependencies...'
  local -a missing=()
  local -- dep
  for dep in git make tree; do
    command -v "$dep" &>/dev/null || missing+=("$dep")
  done
  if ((${#missing[@]})); then
    error "Missing dependencies: ${missing[*]}"
    die 18 "Install them with: sudo apt install ${missing[*]}"
  fi
  success 'All dependencies satisfied'
}

clone_repo() {
  info 'Cloning repository...'
  # mktemp, not a PID-based name: root builds from this directory
  INSTALL_DIR=$(mktemp -d --tmpdir lsd-install.XXXXXX) || die 1 'Cannot create temporary directory'
  readonly INSTALL_DIR

  local -i rc=0
  timeout 300 git clone --quiet --depth=1 -- "$REPO_URL" "$INSTALL_DIR" || rc=$?
  ((rc != 124)) || die 24 "Timed out cloning ${REPO_URL@Q}"
  ((rc == 0)) || die 1 "Failed to clone ${REPO_URL@Q}"
  success 'Repository cloned'
}

install_lsd() {
  info "Installing lsd to $PREFIX..."
  >&2 make -C "$INSTALL_DIR" --no-print-directory PREFIX="$PREFIX" install \
    || die 1 'make install failed'
}

main() {
  >&2 printf '\n%s\n%s\n\n' 'lsd - List Directory Tree' '=========================='

  check_root
  check_prefix
  check_dependencies
  clone_repo
  install_lsd

  success 'Installation complete!'
  >&2 cat <<'USAGE'

Usage:
  lsd              # List current directory
  lsd -3 /var      # List /var, 3 levels deep
  lsd -A /etc      # All files with detailed listing
  man lsd          # View manual page

USAGE
  # The Makefile skips the completion when its directory does not exist
  if [[ -f $COMPLETION_FILE ]]; then
    >&2 printf '%s\n  %s\n\n' 'To enable bash completion, start a new shell or run:' "source $COMPLETION_FILE"
  fi
}

main "$@"
#fin
