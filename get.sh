#!/usr/bin/env bash
# kwiknote — quick installer
# Usage: curl -fsSL https://raw.githubusercontent.com/YOUR_USERNAME/kwiknote/main/get.sh | bash

set -euo pipefail

REPO="YOUR_USERNAME/kwiknote"
TMP="$(mktemp -d)"

# ── Colours ───────────────────────────────────────────────────────────────────
if [ -t 1 ] && command -v tput >/dev/null 2>&1; then
    C_GREEN="$(tput setaf 2)" C_YELLOW="$(tput setaf 3)"
    C_RED="$(tput setaf 1)"   C_BOLD="$(tput bold)" C_RESET="$(tput sgr0)"
else
    C_GREEN="" C_YELLOW="" C_RED="" C_BOLD="" C_RESET=""
fi

_ok()   { printf '%s✔%s  %s\n' "$C_GREEN"  "$C_RESET" "$*"; }
_info() { printf '%sℹ%s  %s\n' "$C_YELLOW" "$C_RESET" "$*"; }
_die()  { printf '%s✖%s  %s\n' "$C_RED"    "$C_RESET" "$*" >&2; exit 1; }

cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT

# ── Preflight ─────────────────────────────────────────────────────────────────
command -v curl >/dev/null 2>&1 || _die "curl is required but not found in PATH."
command -v git  >/dev/null 2>&1 || _die "git is required but not found in PATH."

printf '\n%skwiknote installer%s\n\n' "$C_BOLD" "$C_RESET"

# ── Resolve latest version via GitHub API ─────────────────────────────────────
_info "Fetching latest release info..."

VERSION="$(curl -fsSL "https://api.github.com/repos/${REPO}/releases/latest" \
    | grep '"tag_name"' \
    | head -1 \
    | sed 's/.*"tag_name": *"v\([^"]*\)".*/\1/')"

[ -z "$VERSION" ] && _die "Could not determine latest version. Check your internet connection or visit: https://github.com/${REPO}/releases"

_ok "Latest version: v${VERSION}"

# ── Download and extract ──────────────────────────────────────────────────────
TARBALL_URL="https://github.com/${REPO}/releases/download/v${VERSION}/kwiknote-${VERSION}.tar.gz"
_info "Downloading kwiknote-${VERSION}.tar.gz..."

curl -fsSL "$TARBALL_URL" | tar xz -C "$TMP" || \
    _die "Download failed. Check: $TARBALL_URL"

_ok "Downloaded and extracted."

# ── Run installer ─────────────────────────────────────────────────────────────
cd "$TMP/kwiknote-${VERSION}"
bash install.sh
