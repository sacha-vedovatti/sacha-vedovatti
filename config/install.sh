#!/usr/bin/env bash

# ============================================================================
#  Installation Oh My Zsh + Powerlevel10k + plugins + outils avec icônes
#  Compatible : Ubuntu/Debian (et WSL), Fedora, Arch, openSUSE, macOS
#  Usage : ./install.sh            (installation complète)
#          ./install.sh --no-font  (sans installer la Nerd Font)
#          ./install.sh --no-tools (sans eza/bat/fzf/zoxide/fd)
# ============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_FONT=1
INSTALL_TOOLS=1
for arg in "$@"; do
  case "$arg" in
    --no-font)  INSTALL_FONT=0 ;;
    --no-tools) INSTALL_TOOLS=0 ;;
    -h|--help)  sed -n '2,8p' "$0"; exit 0 ;;
    *) echo "Option inconnue : $arg"; exit 1 ;;
  esac
done

info() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m ✔\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m !\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m ✘\033[0m %s\n' "$*"; exit 1; }

[[ $EUID -eq 0 ]] && warn "Tu lances le script en root : la config sera installée pour root."
[[ -f "$SCRIPT_DIR/zshrc" ]] || die "Fichier zshrc introuvable à côté de install.sh"

SUDO=""
if [[ $EUID -ne 0 ]] && command -v sudo >/dev/null; then SUDO="sudo"; fi

IS_WSL=0
grep -qi microsoft /proc/version 2>/dev/null && IS_WSL=1

if   [[ "$(uname)" == "Darwin" ]]; then PM=brew
elif command -v apt-get >/dev/null; then PM=apt
elif command -v dnf     >/dev/null; then PM=dnf
elif command -v pacman  >/dev/null; then PM=pacman
elif command -v zypper  >/dev/null; then PM=zypper
else die "Gestionnaire de paquets non supporté (apt, dnf, pacman, zypper ou brew attendu)."
fi
info "Système détecté : $PM$([[ $IS_WSL == 1 ]] && echo ' (WSL)')"

if [[ $PM == brew ]] && ! command -v brew >/dev/null; then
  die "Homebrew requis sur macOS : https://brew.sh"
fi

pkg_update() {
  case $PM in
    apt)    $SUDO apt-get update -qq ;;
    pacman) $SUDO pacman -Sy --noconfirm >/dev/null ;;
    *)      : ;;
  esac
}

pkg_install() {
  local p
  for p in "$@"; do
    case $PM in
      apt)    $SUDO apt-get install -y -qq "$p" >/dev/null 2>&1 ;;
      dnf)    $SUDO dnf install -y -q "$p" >/dev/null 2>&1 ;;
      pacman) $SUDO pacman -S --needed --noconfirm "$p" >/dev/null 2>&1 ;;
      zypper) $SUDO zypper -n -q install "$p" >/dev/null 2>&1 ;;
      brew)   brew install -q "$p" >/dev/null 2>&1 ;;
    esac && ok "$p" || warn "$p non disponible dans les dépôts, ignoré"
  done
}

info "Installation des paquets de base (zsh, git, curl)…"
pkg_update
pkg_install zsh git curl unzip fontconfig

if [[ $INSTALL_TOOLS == 1 ]]; then
  info "Installation des outils : eza, bat, fzf, zoxide, fd…"
  case $PM in
    apt) pkg_install eza bat fzf zoxide fd-find ;;
    *)   pkg_install eza bat fzf zoxide fd ;;
  esac
  if ! command -v zoxide >/dev/null; then
    curl -fsSL https://raw.githubusercontent.com/ajeetdsouza/zoxide/main/install.sh | sh >/dev/null 2>&1 \
      && ok "zoxide (installeur officiel)" || warn "zoxide non installé"
  fi
fi

if [[ -d "$HOME/.oh-my-zsh" ]]; then
  ok "Oh My Zsh déjà installé"
else
  info "Installation d'Oh My Zsh…"
  RUNZSH=no CHSH=no KEEP_ZSHRC=yes \
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
  ok "Oh My Zsh"
fi
ZSH_CUSTOM="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"

clone_or_update() {
  local url=$1 dest=$2
  if [[ -d "$dest/.git" ]]; then
    git -C "$dest" pull -q --ff-only && ok "$(basename "$dest") (mis à jour)" || warn "$(basename "$dest") : mise à jour impossible"
  else
    git clone -q --depth=1 "$url" "$dest" && ok "$(basename "$dest")"
  fi
}

info "Installation du thème Powerlevel10k et des plugins…"
clone_or_update https://github.com/romkatv/powerlevel10k.git                  "$ZSH_CUSTOM/themes/powerlevel10k"
clone_or_update https://github.com/zsh-users/zsh-autosuggestions.git          "$ZSH_CUSTOM/plugins/zsh-autosuggestions"
clone_or_update https://github.com/zsh-users/zsh-syntax-highlighting.git      "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting"
clone_or_update https://github.com/zsh-users/zsh-completions.git              "$ZSH_CUSTOM/plugins/zsh-completions"
clone_or_update https://github.com/zsh-users/zsh-history-substring-search.git "$ZSH_CUSTOM/plugins/zsh-history-substring-search"
clone_or_update https://github.com/MichaelAquilina/zsh-you-should-use.git     "$ZSH_CUSTOM/plugins/you-should-use"

if [[ $INSTALL_FONT == 1 ]]; then
  info "Installation de la police MesloLGS NF (icônes)…"
  if [[ $PM == brew ]]; then
    FONT_DIR="$HOME/Library/Fonts"
  else
    FONT_DIR="$HOME/.local/share/fonts"
  fi
  mkdir -p "$FONT_DIR"
  base="https://github.com/romkatv/powerlevel10k-media/raw/master"
  for f in "MesloLGS NF Regular.ttf" "MesloLGS NF Bold.ttf" "MesloLGS NF Italic.ttf" "MesloLGS NF Bold Italic.ttf"; do
    [[ -f "$FONT_DIR/$f" ]] || curl -fsSL -o "$FONT_DIR/$f" "$base/${f// /%20}"
  done
  command -v fc-cache >/dev/null && fc-cache -f "$FONT_DIR" >/dev/null 2>&1 || true
  ok "MesloLGS NF installée dans $FONT_DIR"
  if [[ $IS_WSL == 1 ]]; then
    warn "WSL : la police doit être installée côté WINDOWS (voir README), puis choisie dans Windows Terminal."
  fi
fi

if [[ -f "$HOME/.zshrc" ]]; then
  backup="$HOME/.zshrc.backup-$(date +%Y%m%d-%H%M%S)"
  cp "$HOME/.zshrc" "$backup"
  ok "Ancien .zshrc sauvegardé : $backup"
fi
cp "$SCRIPT_DIR/zshrc" "$HOME/.zshrc"
ok "Nouveau .zshrc installé"

if [[ -f "$SCRIPT_DIR/p10k.zsh" && ! -f "$HOME/.p10k.zsh" ]]; then
  cp "$SCRIPT_DIR/p10k.zsh" "$HOME/.p10k.zsh"
  ok "Configuration Powerlevel10k copiée"
fi

ZSH_BIN="$(command -v zsh)"
if [[ "${SHELL:-}" != "$ZSH_BIN" ]]; then
  info "Passage de zsh en shell par défaut (mot de passe demandé)…"
  grep -qx "$ZSH_BIN" /etc/shells 2>/dev/null || echo "$ZSH_BIN" | $SUDO tee -a /etc/shells >/dev/null
  chsh -s "$ZSH_BIN" && ok "zsh est le shell par défaut" \
    || warn "chsh a échoué — lance manuellement : chsh -s $ZSH_BIN"
fi

echo
ok "Terminé !"
cat <<EOF

  Étapes suivantes :
   1. Règle la police de ton terminal sur « MesloLGS NF ».
   2. Ouvre un nouveau terminal (ou lance : exec zsh).
   3. L'assistant Powerlevel10k démarre tout seul pour choisir ton style.
      Pour le relancer plus tard : p10k configure

EOF
