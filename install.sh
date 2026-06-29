#!/usr/bin/env bash
# kwiknote — installer
# Sets up global Git hooks and the CLI so every commit is logged automatically.

set -euo pipefail

# ── Colours (gracefully disabled if the terminal doesn't support them) ────────
if [ -t 1 ] && command -v tput >/dev/null 2>&1; then
    C_GREEN="$(tput setaf 2)"  C_YELLOW="$(tput setaf 3)"
    C_RED="$(tput setaf 1)"    C_BOLD="$(tput bold)"
    C_RESET="$(tput sgr0)"
else
    C_GREEN="" C_YELLOW="" C_RED="" C_BOLD="" C_RESET=""
fi

_ok()   { printf '%s✔%s  %s\n' "$C_GREEN"  "$C_RESET" "$*"; }
_info() { printf '%sℹ%s  %s\n' "$C_YELLOW" "$C_RESET" "$*"; }
_err()  { printf '%s✖%s  %s\n' "$C_RED"    "$C_RESET" "$*" >&2; }
_die()  { _err "$*"; exit 1; }
_hdr()  { printf '\n%s%s%s\n' "$C_BOLD" "$*" "$C_RESET"; }

# ── Locate the directory this script lives in ─────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# ── Configurable paths ────────────────────────────────────────────────────────
NOTES_HOME="${KWIKNOTE_DIR:-$HOME/.kwiknote}"
HOOKS_SRC="$SCRIPT_DIR/hooks"
BIN_SRC="$SCRIPT_DIR/bin"
CONFIG_SRC="$SCRIPT_DIR/config"
VERSION_FILE="$SCRIPT_DIR/.version"

# Destination paths
DEST_HOOKS="$NOTES_HOME/hooks"
DEST_BIN="$NOTES_HOME/bin"
DEST_CONFIG="$NOTES_HOME/config"
DEST_NOTES="$NOTES_HOME/notes"

# ── Preflight checks ──────────────────────────────────────────────────────────
_hdr "kwiknote installer"

command -v git >/dev/null 2>&1 || _die "git is not installed or not in PATH."

GIT_VERSION="$(git --version | awk '{print $3}')"
_ok "Found git $GIT_VERSION"

# core.hooksPath requires git >= 2.9
_major="$(printf '%s' "$GIT_VERSION" | cut -d. -f1)"
_minor="$(printf '%s' "$GIT_VERSION" | cut -d. -f2)"
if [ "$_major" -lt 2 ] || { [ "$_major" -eq 2 ] && [ "$_minor" -lt 9 ]; }; then
    _die "git >= 2.9 is required for core.hooksPath support (you have $GIT_VERSION)."
fi

# ── Check for an existing global core.hooksPath ───────────────────────────────
EXISTING_HOOKS_PATH="$(git config --global core.hooksPath 2>/dev/null || true)"

if [ -n "$EXISTING_HOOKS_PATH" ] && [ "$EXISTING_HOOKS_PATH" != "$DEST_HOOKS" ]; then
    _info "Existing global core.hooksPath detected: $EXISTING_HOOKS_PATH"
    _info "kwiknote will replace this with: $DEST_HOOKS"
    _info "Your previous hooks directory will NOT be deleted."
    _info "To chain the old hooks, copy them into $DEST_HOOKS manually."
    printf '\nContinue? [y/N] '
    read -r _ans
    case "$_ans" in
        [Yy]*) ;;
        *) _info "Aborted."; exit 0 ;;
    esac
    # Save the old path so uninstall.sh can restore it
    printf '%s' "$EXISTING_HOOKS_PATH" > "$NOTES_HOME/.previous_hooks_path" 2>/dev/null || true
fi

# ── Create directory structure ────────────────────────────────────────────────
_hdr "Creating directories"

for _dir in "$NOTES_HOME" "$DEST_HOOKS" "$DEST_BIN" "$DEST_CONFIG" "$DEST_NOTES"; do
    mkdir -p "$_dir"
    _ok "mkdir $( printf '%s' "$_dir" | sed "s|$HOME|~|")"
done

# ── Install hooks ─────────────────────────────────────────────────────────────
_hdr "Installing hooks"

for _hook in "$HOOKS_SRC"/*; do
    [ -f "$_hook" ] || continue
    _name="$(basename "$_hook")"
    cp "$_hook" "$DEST_HOOKS/$_name"
    chmod 755 "$DEST_HOOKS/$_name"
    _ok "installed hook: $_name"
done

# ── Install CLI binary ────────────────────────────────────────────────────────
_hdr "Installing CLI"

for _bin in "$BIN_SRC"/*; do
    [ -f "$_bin" ] || continue
    _name="$(basename "$_bin")"
    cp "$_bin" "$DEST_BIN/$_name"
    chmod 755 "$DEST_BIN/$_name"
    _ok "installed binary: $_name"
done

# ── Copy version file ─────────────────────────────────────────────────────────
if [ -f "$VERSION_FILE" ]; then
    cp "$VERSION_FILE" "$NOTES_HOME/.version"
fi

# ── Install example config (do not overwrite existing user config) ────────────
_hdr "Installing config"

DEST_CONFIG_EXAMPLE="$DEST_CONFIG/titles.conf.example"
cp "$CONFIG_SRC/titles.conf.example" "$DEST_CONFIG_EXAMPLE"
_ok "copied titles.conf.example"

if [ ! -f "$DEST_CONFIG/titles.conf" ]; then
    _info "No titles.conf found — create one at:"
    _info "  $DEST_CONFIG/titles.conf"
    _info "  (see titles.conf.example for format)"
fi

# ── Configure global git hooks path ──────────────────────────────────────────
_hdr "Configuring Git"

git config --global core.hooksPath "$DEST_HOOKS"
_ok "git config --global core.hooksPath = $( printf '%s' "$DEST_HOOKS" | sed "s|$HOME|~|")"

# ── Add CLI to PATH ───────────────────────────────────────────────────────────
_hdr "Configuring PATH"

_path_line="export PATH=\"\$PATH:$DEST_BIN\""
_added_to_rc=0

_try_add_to_rc() {
    local _rc="$1"
    [ -f "$_rc" ] || return 1
    if grep -qF "$DEST_BIN" "$_rc" 2>/dev/null; then
        _info "PATH already set in $( printf '%s' "$_rc" | sed "s|$HOME|~|")"
        _added_to_rc=1
        return 0
    fi
    printf '\n# kwiknote\n%s\n' "$_path_line" >> "$_rc"
    _ok "added PATH to $( printf '%s' "$_rc" | sed "s|$HOME|~|")"
    _added_to_rc=1
}

# Prefer ~/.local/bin symlink approach if directory is already in PATH
if [ -d "$HOME/.local/bin" ] && printf '%s' "$PATH" | grep -q "$HOME/.local/bin"; then
    ln -sf "$DEST_BIN/kwiknote" "$HOME/.local/bin/kwiknote"
    _ok "symlinked kwiknote -> ~/.local/bin/kwiknote"
    _added_to_rc=1
else
    # Fall back: inject PATH into shell rc files
    _try_add_to_rc "$HOME/.zshrc"  || true
    _try_add_to_rc "$HOME/.bashrc" || true
    _try_add_to_rc "$HOME/.bash_profile" || true
    _try_add_to_rc "$HOME/.profile" || true
fi

if [ "$_added_to_rc" -eq 0 ]; then
    _info "Could not detect a shell RC file. Add the following line manually:"
    printf '  %s\n' "$_path_line"
fi

# ── Done ──────────────────────────────────────────────────────────────────────
printf '\n%s════════════════════════════════════════%s\n' "$C_GREEN" "$C_RESET"
printf '%s  kwiknote installed successfully!%s\n'        "$C_GREEN" "$C_RESET"
printf '%s════════════════════════════════════════%s\n\n' "$C_GREEN" "$C_RESET"

_info "Notes will be saved to: $( printf '%s' "$DEST_NOTES" | sed "s|$HOME|~|")"
_info "Restart your shell or run:  source ~/.zshrc  (or ~/.bashrc)"
_info "Then test with:             kwiknote help"
_info "Make a commit anywhere and run: kwiknote today"
printf '\n'
