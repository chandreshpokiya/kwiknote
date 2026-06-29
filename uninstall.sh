#!/usr/bin/env bash
# kwiknote — uninstaller
# Removes hooks and CLI. Notes in ~/.kwiknote/notes/ are NEVER deleted.

set -euo pipefail

# ── Colours ───────────────────────────────────────────────────────────────────
if [ -t 1 ] && command -v tput >/dev/null 2>&1; then
    C_GREEN="$(tput setaf 2)"  C_YELLOW="$(tput setaf 3)"
    C_RED="$(tput setaf 1)"    C_BOLD="$(tput bold)"
    C_RESET="$(tput sgr0)"
else
    C_GREEN="" C_YELLOW="" C_RED="" C_BOLD="" C_RESET=""
fi

_ok()   { printf '%s✔%s  %s\n' "$C_GREEN"  "$C_RESET" "$*"; }
_info() { printf '%sℹ%s  %s\n' "$C_YELLOW" "$C_RESET" "$*"; }
_hdr()  { printf '\n%s%s%s\n' "$C_BOLD" "$*" "$C_RESET"; }

NOTES_HOME="${KWIKNOTE_DIR:-$HOME/.kwiknote}"

_hdr "kwiknote uninstaller"
printf '\n%sYour notes in %s/notes/ will NOT be deleted.%s\n\n' \
    "$C_YELLOW" "$( printf '%s' "$NOTES_HOME" | sed "s|$HOME|~|")" "$C_RESET"

printf 'Continue with uninstall? [y/N] '
read -r _ans
case "$_ans" in
    [Yy]*) ;;
    *) _info "Aborted."; exit 0 ;;
esac

# ── Remove global core.hooksPath (or restore previous value) ──────────────────
_hdr "Removing Git configuration"

PREV_HOOKS="$NOTES_HOME/.previous_hooks_path"
if [ -f "$PREV_HOOKS" ]; then
    _old="$(cat "$PREV_HOOKS")"
    git config --global core.hooksPath "$_old"
    _ok "Restored previous core.hooksPath: $_old"
    rm -f "$PREV_HOOKS"
else
    CURRENT="$(git config --global core.hooksPath 2>/dev/null || true)"
    DEST_HOOKS="$NOTES_HOME/hooks"
    if [ "$CURRENT" = "$DEST_HOOKS" ]; then
        git config --global --unset core.hooksPath || true
        _ok "Removed global core.hooksPath"
    else
        _info "core.hooksPath is '$CURRENT' (not managed by kwiknote; leaving it)."
    fi
fi

# ── Remove hooks ──────────────────────────────────────────────────────────────
_hdr "Removing hooks"

if [ -d "$NOTES_HOME/hooks" ]; then
    rm -rf "$NOTES_HOME/hooks"
    _ok "Removed $( printf '%s' "$NOTES_HOME/hooks" | sed "s|$HOME|~|")"
fi

# ── Remove CLI binary / symlink ───────────────────────────────────────────────
_hdr "Removing CLI"

if [ -f "$NOTES_HOME/bin/kwiknote" ]; then
    rm -f "$NOTES_HOME/bin/kwiknote"
    _ok "Removed $( printf '%s' "$NOTES_HOME/bin/kwiknote" | sed "s|$HOME|~|")"
fi

# Remove ~/.local/bin symlink if we created one
if [ -L "$HOME/.local/bin/kwiknote" ]; then
    _target="$(readlink "$HOME/.local/bin/kwiknote" 2>/dev/null || true)"
    if printf '%s' "$_target" | grep -q "$NOTES_HOME"; then
        rm -f "$HOME/.local/bin/kwiknote"
        _ok "Removed ~/.local/bin/kwiknote symlink"
    fi
fi

# ── Remove PATH entries from shell RC files ───────────────────────────────────
_hdr "Cleaning shell configuration"

_remove_from_rc() {
    local _rc="$1"
    [ -f "$_rc" ] || return 0
    if grep -q "$NOTES_HOME/bin" "$_rc" 2>/dev/null; then
        # Remove the two-line block we added (comment + export line)
        _tmp="$(mktemp)"
        grep -v "kwiknote" "$_rc" | grep -v "$NOTES_HOME/bin" > "$_tmp" || true
        mv "$_tmp" "$_rc"
        _ok "Cleaned $( printf '%s' "$_rc" | sed "s|$HOME|~|")"
    fi
}

_remove_from_rc "$HOME/.zshrc"
_remove_from_rc "$HOME/.bashrc"
_remove_from_rc "$HOME/.bash_profile"
_remove_from_rc "$HOME/.profile"

# ── Remove version and config (keep notes!) ───────────────────────────────────
_hdr "Cleaning up"

rm -f "$NOTES_HOME/.version"
rm -f "$NOTES_HOME/config/titles.conf.example"
[ -d "$NOTES_HOME/bin" ] && rmdir --ignore-fail-on-non-empty "$NOTES_HOME/bin" 2>/dev/null || true
[ -d "$NOTES_HOME/config" ] && rmdir --ignore-fail-on-non-empty "$NOTES_HOME/config" 2>/dev/null || true

_ok "Done."

printf '\n%sNotes are preserved at: %s/notes/%s\n\n' \
    "$C_YELLOW" "$( printf '%s' "$NOTES_HOME" | sed "s|$HOME|~|")" "$C_RESET"
_info "You can safely delete $( printf '%s' "$NOTES_HOME" | sed "s|$HOME|~|") manually to remove everything."
printf '\n'
