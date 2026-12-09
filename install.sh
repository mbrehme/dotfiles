#!/usr/bin/env bash
set -euo pipefail

REPO_URL="${DOTFILES_REPO_URL:-https://github.com/mbrehme/dotfiles.git}"
DEFAULT_TARGET_DIR="${DOTFILES_TARGET_DIR:-$HOME/dotfiles}"

SCRIPT_SOURCE="${BASH_SOURCE[0]:-}"
if [ -n "$SCRIPT_SOURCE" ] && [ -f "$SCRIPT_SOURCE" ]; then
  DOTFILES_DIR="$(cd "$(dirname "$SCRIPT_SOURCE")" && pwd)"
else
  DOTFILES_DIR=""
fi

info() {
  printf '[dotfiles] %s\n' "$*"
}

warn() {
  printf '[dotfiles][warn] %s\n' "$*" >&2
}

run_as_root() {
  if [ "$(id -u)" -eq 0 ]; then
    "$@"
  elif command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; then
    sudo "$@"
  else
    return 1
  fi
}

install_packages() {
  local packages=("$@")
  if [ "${#packages[@]}" -eq 0 ]; then
    return 0
  fi

  if command -v apt-get >/dev/null 2>&1; then
    run_as_root apt-get update -qq && \
      run_as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends "${packages[@]}"
  elif command -v apk >/dev/null 2>&1; then
    run_as_root apk add --no-cache "${packages[@]}"
  elif command -v dnf >/dev/null 2>&1; then
    run_as_root dnf install -y -q "${packages[@]}"
  elif command -v yum >/dev/null 2>&1; then
    run_as_root yum install -y -q "${packages[@]}"
  else
    return 1
  fi
}

bootstrap_if_needed() {
  if [ -n "$DOTFILES_DIR" ] && [ -f "$DOTFILES_DIR/shell/.zshrc" ]; then
    return 0
  fi

  info "Bootstrap-Modus erkannt — klone Dotfiles nach $DEFAULT_TARGET_DIR"

  if ! command -v git >/dev/null 2>&1; then
    info "Installiere fehlendes Paket: git"
    if ! install_packages git; then
      warn "git fehlt und konnte nicht installiert werden. Abbruch."
      exit 1
    fi
  fi

  if [ -d "$DEFAULT_TARGET_DIR/.git" ]; then
    info "Aktualisiere bestehendes Repo in $DEFAULT_TARGET_DIR..."
    git -C "$DEFAULT_TARGET_DIR" pull --ff-only || warn "git pull fehlgeschlagen — fahre mit lokalem Stand fort."
  elif [ ! -e "$DEFAULT_TARGET_DIR" ]; then
    git clone "$REPO_URL" "$DEFAULT_TARGET_DIR"
  else
    warn "$DEFAULT_TARGET_DIR existiert bereits und ist kein Git-Repository. Abbruch."
    exit 1
  fi

  exec bash "$DEFAULT_TARGET_DIR/install.sh" "$@"
}

ensure_zsh() {
  local missing=()
  command -v zsh >/dev/null 2>&1 || missing+=(zsh)
  command -v curl >/dev/null 2>&1 || missing+=(curl)
  command -v git >/dev/null 2>&1 || missing+=(git)

  if [ "${#missing[@]}" -gt 0 ]; then
    info "Installiere fehlende Pakete: ${missing[*]}"
    if ! install_packages "${missing[@]}"; then
      warn "Konnte Pakete (${missing[*]}) nicht automatisch installieren (kein unterstützter Paketmanager oder keine root/sudo-Rechte)."
    fi
  fi
}

ensure_oh_my_zsh() {
  if [ -d "$HOME/.oh-my-zsh" ]; then
    info "oh-my-zsh ist bereits installiert."
    return 0
  fi

  if ! command -v curl >/dev/null 2>&1 || ! command -v git >/dev/null 2>&1; then
    warn "Überspringe oh-my-zsh: curl oder git fehlt."
    return 0
  fi

  info "Installiere oh-my-zsh..."
  if ! RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c \
    "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended; then
    warn "oh-my-zsh konnte nicht installiert werden."
  fi
}

install_antigravity() {
  export PATH="$HOME/.local/bin:$PATH"

  if command -v agy >/dev/null 2>&1 || [ -x "$HOME/.local/bin/agy" ]; then
    info "Antigravity CLI (agy) ist bereits installiert."
  elif command -v curl >/dev/null 2>&1; then
    info "Installiere Antigravity CLI (agy)..."
    if ! curl -fsSL https://antigravity.google/cli/install.sh | bash; then
      warn "Antigravity CLI konnte nicht installiert werden."
    fi
  else
    warn "Überspringe Antigravity CLI: curl fehlt."
  fi

  local agy_config_dir="$HOME/.gemini/antigravity-cli"
  local agy_settings_target="$agy_config_dir/settings.json"
  local agy_settings_source="$DOTFILES_DIR/antigravity/settings.json"

  mkdir -p "$agy_config_dir"
  if [ ! -f "$agy_settings_target" ]; then
    cp "$agy_settings_source" "$agy_settings_target"
    info "Antigravity settings.json kopiert nach $agy_settings_target"
  else
    info "Antigravity settings.json existiert bereits — unverändert gelassen."
  fi
}

link_zshrc() {
  local source_file="$DOTFILES_DIR/shell/.zshrc"
  local target_file="$HOME/.zshrc"

  if [ -L "$target_file" ] && [ "$(readlink "$target_file" || true)" = "$source_file" ]; then
    info "$target_file ist bereits korrekt verlinkt."
    return 0
  fi

  if [ -e "$target_file" ] || [ -L "$target_file" ]; then
    local backup_file="${target_file}.bak.$(date +%Y%m%d%H%M%S)"
    mv "$target_file" "$backup_file"
    info "Bestehende $target_file gesichert nach $backup_file"
  fi

  ln -s "$source_file" "$target_file"
  info "Verlinkt: $target_file -> $source_file"
}

set_default_shell() {
  if ! command -v zsh >/dev/null 2>&1; then
    warn "zsh nicht gefunden — Default-Shell bleibt unverändert."
    return 0
  fi

  local zsh_path
  zsh_path="$(command -v zsh)"

  if [ "${SHELL:-}" = "$zsh_path" ]; then
    info "Default-Shell ist bereits $zsh_path."
    return 0
  fi

  local current_user
  current_user="$(id -un)"

  if run_as_root chsh -s "$zsh_path" "$current_user" 2>/dev/null; then
    info "Default-Shell gesetzt auf $zsh_path"
  elif command -v usermod >/dev/null 2>&1 && run_as_root usermod -s "$zsh_path" "$current_user" 2>/dev/null; then
    info "Default-Shell per usermod gesetzt auf $zsh_path"
  else
    warn "Konnte Default-Shell nicht automatisch auf $zsh_path umstellen (fehlende Rechte oder chsh nicht verfügbar)."
  fi
}

configure_git() {
  if ! command -v git >/dev/null 2>&1; then
    warn "git nicht gefunden — Git-Konfiguration übersprungen."
    return 0
  fi

  local include_path="$DOTFILES_DIR/git/gitconfig"
  local existing
  existing="$(git config --global --get-all include.path 2>/dev/null || true)"

  if printf '%s\n' "$existing" | grep -Fxq "$include_path"; then
    info "Git include.path ist bereits eingetragen."
  else
    git config --global --add include.path "$include_path"
    info "Git include.path hinzugefügt: $include_path"
  fi
}

main() {
  bootstrap_if_needed "$@"
  info "Starte Setup aus $DOTFILES_DIR"
  ensure_zsh
  ensure_oh_my_zsh
  install_antigravity
  link_zshrc
  set_default_shell
  configure_git
  info "Fertig."
}

main "$@"
