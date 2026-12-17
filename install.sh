#!/usr/bin/env bash
# batou-shell installer: Hyprland + Quickshell desktop in the Batou theme.
#
#   ./install.sh               interactive install
#   ./install.sh --help        all options
#
# Re-running is safe: packages are installed with --needed, files that already
# match are skipped, and anything that would be overwritten is backed up first
# to ~/.local/share/batou-shell/backup-<timestamp>/ (see uninstall.sh).
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"
STATE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/batou-shell"
BACKUP_DIR="$STATE_DIR/backup-$STAMP"
MANIFEST="$BACKUP_DIR/manifest.txt"

DRY_RUN=0
ASSUME_YES=0
GAMING=0
DO_PACKAGES=1
DO_SERVICES=1
LINK=0

HYPRPM_REPOS=(
  "https://github.com/hyprwm/hyprland-plugins"
)
HYPRPM_PLUGINS=(hyprbars)

# Omarchy shell plugins hosted by local/share/omarchy-plugins-shell:
# id|upstream|pinned commit. patch-plugins.py is written against these commits.
OMARCHY_PLUGINS=(
  "expose.window-overview|https://github.com/kristofferr/omarchy-expose|ca5aeffde7c42871b9686a5369d6fd44d414080d"
  "renanmt.switch-magic|https://github.com/renanmt/switch-magic|936b6a311ec1706fe61aa43d76a90f3e6a6c5d28"
)

# ---------------------------------------------------------------- output ----
if [[ -t 1 ]]; then
  C_RESET=$'\e[0m' C_BOLD=$'\e[1m' C_DIM=$'\e[2m'
  C_ACC=$'\e[38;2;154;148;136m' C_OK=$'\e[38;2;165;162;151m'
  C_WARN=$'\e[38;2;225;158;116m' C_ERR=$'\e[38;2;204;101;40m'
else
  C_RESET="" C_BOLD="" C_DIM="" C_ACC="" C_OK="" C_WARN="" C_ERR=""
fi

step() { printf '\n%s==>%s %s%s%s\n' "$C_ACC" "$C_RESET" "$C_BOLD" "$*" "$C_RESET"; }
info() { printf '  %s->%s %s\n' "$C_ACC" "$C_RESET" "$*"; }
ok()   { printf '  %s ok%s %s\n' "$C_OK" "$C_RESET" "$*"; }
warn() { printf '  %s!!%s %s\n' "$C_WARN" "$C_RESET" "$*" >&2; }
die()  { printf '%serror:%s %s\n' "$C_ERR" "$C_RESET" "$*" >&2; exit 1; }

usage() {
  cat <<EOF
${C_BOLD}batou-shell installer${C_RESET}

Usage: ./install.sh [options]

  --dry-run       show what would happen, change nothing
  --yes, -y       answer yes to every question (non-interactive)
  --gaming        also install Steam, gamemode, gamescope, ProtonUp-Qt
  --no-packages   skip installing packages (only deploy configs)
  --no-services   skip enabling services, firewall, timers and /etc files
  --link          symlink configs into place instead of copying them
                  (edits in ~/.config then land in this repo)
  --help, -h      this help

Files that would be overwritten are backed up to
  ${STATE_DIR/#$HOME/\~}/backup-<timestamp>/
and can be restored with ./uninstall.sh.
EOF
}

while (($#)); do
  case "$1" in
    --dry-run)     DRY_RUN=1 ;;
    --yes|-y)      ASSUME_YES=1 ;;
    --gaming)      GAMING=1 ;;
    --no-packages) DO_PACKAGES=0 ;;
    --no-services) DO_SERVICES=0 ;;
    --link)        LINK=1 ;;
    --help|-h)     usage; exit 0 ;;
    *)             usage >&2; die "unknown option: $1" ;;
  esac
  shift
done

# Run a command, or only print it with --dry-run.
run() {
  if ((DRY_RUN)); then
    printf '  %s[dry-run]%s' "$C_DIM" "$C_RESET"
    printf ' %q' "$@"
    printf '\n'
  else
    "$@"
  fi
}

# ask "question" -> 0 for yes. --yes answers yes; no terminal answers no.
ask() {
  ((ASSUME_YES)) && return 0
  [[ -t 0 ]] || return 1
  local reply
  read -r -p "  ${C_ACC}??${C_RESET} $1 [Y/n] " reply
  [[ -z "$reply" || "$reply" =~ ^[Yy] ]]
}

have() { command -v "$1" >/dev/null 2>&1; }

# Package names from a list file: drop comments and blank lines.
read_list() {
  [[ -f "$1" ]] || return 0
  sed -e 's/#.*//' -e 's/[[:space:]]//g' "$1" | grep -v '^$' || true
}

# ---------------------------------------------------------------- checks ----
preflight() {
  ((EUID != 0)) || die "run this as your normal user, not root (sudo is used where needed)"
  if [[ ! -f /etc/arch-release ]] || ! have pacman; then
    die "this installer is for Arch Linux"
  fi
  [[ -d "$REPO/config" ]] || die "config/ not found next to install.sh"
  if ((DO_PACKAGES || DO_SERVICES)) && ! ((DRY_RUN)); then
    have sudo || die "sudo is required"
  fi
  ((DRY_RUN)) && warn "dry run: nothing will be changed"
  return 0
}

# -------------------------------------------------------------- packages ----
install_paru() {
  have paru && return 0
  step "Installing paru (AUR helper)"
  info "paru is built from the AUR (paru-bin) with makepkg."
  ask "Build and install paru now?" || die "paru is needed for the AUR packages (or use --no-packages)"
  run sudo pacman -S --needed --noconfirm base-devel git
  local tmp
  tmp="$(mktemp -d)"
  run git clone --depth 1 https://aur.archlinux.org/paru-bin.git "$tmp/paru-bin"
  if ((DRY_RUN)); then
    printf '  %s[dry-run]%s (cd %s && makepkg -si --noconfirm)\n' "$C_DIM" "$C_RESET" "$tmp/paru-bin"
  else
    (cd "$tmp/paru-bin" && makepkg -si --noconfirm)
  fi
  rm -rf "$tmp"
}

install_packages() {
  ((DO_PACKAGES)) || { info "skipping packages (--no-packages)"; return 0; }

  local -a repo aur
  mapfile -t repo < <(read_list "$REPO/packages/pacman.txt")
  mapfile -t aur  < <(read_list "$REPO/packages/aur.txt")
  if ((GAMING)); then
    if ! grep -q '^\[multilib\]' /etc/pacman.conf; then
      warn "--gaming needs the [multilib] repo: enable it in /etc/pacman.conf and run 'sudo pacman -Syu'"
    else
      mapfile -t -O "${#repo[@]}" repo < <(read_list "$REPO/packages/optional-gaming.txt")
      mapfile -t -O "${#aur[@]}"  aur  < <(read_list "$REPO/packages/optional-gaming-aur.txt")
    fi
  fi

  step "Installing ${#repo[@]} packages from the Arch repos"
  if ask "Upgrade the system in the same step (pacman -Syu)? Recommended: Arch doesn't support partial upgrades"; then
    run sudo pacman -Syu --needed --noconfirm "${repo[@]}"
  else
    run sudo pacman -S --needed --noconfirm "${repo[@]}"
  fi

  if ((${#aur[@]})); then
    install_paru
    step "Installing ${#aur[@]} packages from the AUR"
    run paru -S --needed --noconfirm --skipreview "${aur[@]}"
  fi
}

# Quickshell links to Qt's private API: if Arch updated Qt but hasn't rebuilt
# the quickshell package yet, it warns and can crash. Offer a local rebuild.
check_quickshell_qt() {
  have qs || return 0
  local built runtime
  built="$(grep -m1 -E '^6\.[0-9]+\.[0-9]+$' < <(strings /usr/bin/qs 2>/dev/null) || true)"
  runtime="$(pacman -Q qt6-base 2>/dev/null | awk '{print $2}' | cut -d- -f1)"
  [[ -n "$built" && -n "$runtime" ]] || return 0
  if [[ "$built" == "$runtime" ]]; then
    ok "quickshell matches Qt $runtime"
    return 0
  fi
  step "Quickshell was built against Qt $built, but Qt $runtime is installed"
  info "That can crash the shell. It can be rebuilt locally from Arch's own PKGBUILD;"
  info "the next official quickshell update replaces the local build automatically."
  ask "Rebuild quickshell now?" || { warn "skipped; rebuild later or wait for Arch to update quickshell"; return 0; }
  local tmp
  tmp="$(mktemp -d)"
  run git clone --depth 1 https://gitlab.archlinux.org/archlinux/packaging/packages/quickshell.git "$tmp/quickshell"
  if ((DRY_RUN)); then
    printf '  %s[dry-run]%s bump pkgrel to x.1 and makepkg -si in %s\n' "$C_DIM" "$C_RESET" "$tmp/quickshell"
  else
    (
      cd "$tmp/quickshell"
      sed -i -E 's/^pkgrel=([0-9]+)$/pkgrel=\1.1/' PKGBUILD
      makepkg -si --noconfirm --skippgpcheck
    )
  fi
  rm -rf "$tmp"
}

# --------------------------------------------------------------- configs ----
KB_LAYOUT=""
KB_VARIANT=""
HYPR_MODULES="modules"
[[ -d "$REPO/config/hypr/modules" ]] || HYPR_MODULES="personal"

detect_keyboard() {
  if have localectl; then
    KB_LAYOUT="$(localectl status 2>/dev/null | awk -F': ' '/X11 Layout/{print $2; exit}' | xargs || true)"
    KB_VARIANT="$(localectl status 2>/dev/null | awk -F': ' '/X11 Variant/{print $2; exit}' | xargs || true)"
  fi
  [[ -n "$KB_LAYOUT" ]] || KB_LAYOUT="us"
  info "keyboard layout: $KB_LAYOUT${KB_VARIANT:+ ($KB_VARIANT)}  (change it in ~/.config/hypr/$HYPR_MODULES/input.lua)"
}

# Replace the repo's __PLACEHOLDERS__ in a deployed file.
substitute() {
  local f="$1"
  grep -q '__[A-Z_]*__' "$f" 2>/dev/null || return 0
  sed -i \
    -e "s|__KB_LAYOUT__|$KB_LAYOUT|g" \
    -e "s|__KB_VARIANT__|$KB_VARIANT|g" \
    -e "s|__HOME__|$HOME|g" \
    -e "s|__USER__|$USER|g" \
    "$f"
}

has_placeholder() { grep -q '__[A-Z_]*__' "$1" 2>/dev/null; }

# Back up $1 (an existing file/link in $HOME) into the backup dir.
backup() {
  local target="$1" rel
  rel="${target#"$HOME"/}"
  if ((DRY_RUN)); then
    printf '  %s[dry-run]%s back up ~/%s\n' "$C_DIM" "$C_RESET" "$rel"
    return 0
  fi
  mkdir -p "$BACKUP_DIR/home/$(dirname "$rel")"
  cp -a "$target" "$BACKUP_DIR/home/$rel"
}

record() { ((DRY_RUN)) || printf '%s\n' "$1" >>"$MANIFEST"; }

COPIED=0 SKIPPED=0 BACKED_UP=0

# Deploy one file from the repo to $HOME.
deploy_file() {
  local src="$1" dst="$2"
  local placeholder=0
  has_placeholder "$src" && placeholder=1

  # Already in place?
  if ((LINK && !placeholder)) && [[ -L "$dst" && "$(readlink "$dst")" == "$src" ]]; then
    SKIPPED=$((SKIPPED + 1)); return 0
  fi
  if ! ((LINK && !placeholder)) && [[ -f "$dst" && ! -L "$dst" ]]; then
    if ((placeholder)); then
      local tmp
      tmp="$(mktemp)"
      cp "$src" "$tmp"; substitute "$tmp"
      if cmp -s "$tmp" "$dst"; then rm -f "$tmp"; SKIPPED=$((SKIPPED + 1)); return 0; fi
      rm -f "$tmp"
    elif cmp -s "$src" "$dst"; then
      SKIPPED=$((SKIPPED + 1)); return 0
    fi
  fi

  if [[ -e "$dst" || -L "$dst" ]]; then
    backup "$dst"; BACKED_UP=$((BACKED_UP + 1))
  fi
  if ((DRY_RUN)); then
    printf '  %s[dry-run]%s %s ~/%s\n' "$C_DIM" "$C_RESET" \
      "$( ((LINK && !placeholder)) && echo link || echo copy)" "${dst#"$HOME"/}"
    COPIED=$((COPIED + 1)); return 0
  fi
  mkdir -p "$(dirname "$dst")"
  rm -f "$dst"
  if ((LINK && !placeholder)); then
    ln -s "$src" "$dst"
  else
    cp -p "$src" "$dst"
    substitute "$dst"
  fi
  record "$dst"
  COPIED=$((COPIED + 1))
}

# Deploy every file under repo dir $1 into $HOME dir $2. With $3 = seed, files
# that already exist are left alone (app state such as dock pins).
deploy_tree() {
  local from="$REPO/$1" to="$2" mode="${3:-}" src rel
  [[ -d "$from" ]] || return 0
  while IFS= read -r -d '' src; do
    rel="${src#"$from"/}"
    # mimeapps.list is merged, not overwritten.
    [[ "$1/$rel" == "config/mimeapps.list" ]] && continue
    if [[ "$mode" == seed && ( -e "$to/$rel" || -L "$to/$rel" ) ]]; then
      SKIPPED=$((SKIPPED + 1)); continue
    fi
    deploy_file "$src" "$to/$rel"
  done < <(find "$from" -type f -print0 | sort -z)
}

# Merge the repo's default apps into ~/.config/mimeapps.list: the repo wins for
# the types it lists, every other existing association is kept.
merge_mimeapps() {
  local src="$REPO/config/mimeapps.list" dst="$HOME/.config/mimeapps.list"
  [[ -f "$src" ]] || return 0
  if ((DRY_RUN)); then
    printf '  %s[dry-run]%s merge default apps into ~/.config/mimeapps.list\n' "$C_DIM" "$C_RESET"
    return 0
  fi
  mkdir -p "$(dirname "$dst")"
  local merged
  merged="$(mktemp)"
  python3 - "$src" "$dst" "$merged" <<'PY'
import sys, os, re
src, dst, out = sys.argv[1], sys.argv[2], sys.argv[3]

def parse(path):
    sections, order, cur = {}, [], None
    if not os.path.exists(path):
        return sections, order
    for line in open(path, encoding="utf-8"):
        line = line.rstrip("\n")
        m = re.match(r"^\[(.+)\]$", line.strip())
        if m:
            cur = m.group(1)
            if cur not in sections:
                sections[cur] = {}
                order.append(cur)
            continue
        if cur and "=" in line and not line.lstrip().startswith("#"):
            k, v = line.split("=", 1)
            sections[cur][k.strip()] = v.strip()
    return sections, order

new, new_order = parse(src)
old, old_order = parse(dst)
for sec in new_order:
    if sec not in old:
        old[sec] = {}
        old_order.append(sec)
    old[sec].update(new[sec])
with open(out, "w", encoding="utf-8") as f:
    for i, sec in enumerate(old_order):
        if i:
            f.write("\n")
        f.write(f"[{sec}]\n")
        for k, v in old[sec].items():
            f.write(f"{k}={v}\n")
PY
  if [[ -f "$dst" ]] && cmp -s "$merged" "$dst"; then
    rm -f "$merged"
    ok "default apps already set in ~/.config/mimeapps.list"
    return 0
  fi
  [[ -f "$dst" ]] && backup "$dst"
  mv "$merged" "$dst"
  chmod 644 "$dst"
  record "$dst"
  ok "default apps merged into ~/.config/mimeapps.list"
}

deploy_configs() {
  step "Deploying configs ($( ((LINK)) && echo symlinks || echo copies))"
  ((DRY_RUN)) || { mkdir -p "$BACKUP_DIR"; : >"$MANIFEST"; }
  detect_keyboard
  deploy_tree config      "$HOME/.config"
  deploy_tree local/bin   "$HOME/.local/bin"
  deploy_tree local/share "$HOME/.local/share"
  deploy_tree local/state "$HOME/.local/state" seed
  merge_mimeapps
  # Scripts must stay executable (copies keep the repo's mode; be sure anyway).
  if [[ -d "$REPO/local/bin" ]] && ! ((DRY_RUN)); then
    find "$REPO/local/bin" -type f -printf '%f\0' | while IFS= read -r -d '' f; do
      [[ -f "$HOME/.local/bin/$f" ]] && chmod +x "$HOME/.local/bin/$f"
    done
  fi
  ok "$COPIED written, $SKIPPED already up to date, $BACKED_UP backed up"
  if ((BACKED_UP)) && ! ((DRY_RUN)); then
    info "backups: ${BACKUP_DIR/#$HOME/\~}"
  fi
  case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) warn "$HOME/.local/bin is not in your PATH; add it so the helper scripts are found" ;;
  esac
}

# ---------------------------------------------------------------- extras ----
firefox_hint() {
  [[ -d "$REPO/extras/firefox" ]] || return 0
  info "Firefox title-bar buttons and theme: see extras/firefox/ (optional, per profile)"
}

# -------------------------------------------------------------- settings ----
apply_gsettings() {
  have gsettings || return 0
  step "GTK settings (gsettings)"
  local schema=org.gnome.desktop.interface
  if ! gsettings list-keys "$schema" >/dev/null 2>&1; then
    warn "gsettings schema $schema not available; skipped"
    return 0
  fi
  run gsettings set "$schema" gtk-theme 'adw-gtk3-dark'
  run gsettings set "$schema" color-scheme 'prefer-dark'
  run gsettings set "$schema" icon-theme 'Yaru-yellow-dark'
  run gsettings set "$schema" font-name 'Noto Sans 10'
  run gsettings set "$schema" document-font-name 'Noto Sans 10'
  run gsettings set "$schema" monospace-font-name 'JetBrainsMono Nerd Font 10'
  run gsettings set "$schema" cursor-theme 'macOS'
  run gsettings set "$schema" cursor-size 24
  ok "dark GTK theme, Yaru icons, macOS cursor, Noto Sans / JetBrainsMono fonts"
}

apply_flatpak() {
  have flatpak || return 0
  step "Flatpak theming overrides"
  run flatpak override --user \
    --filesystem=xdg-config/gtk-3.0:ro --filesystem=xdg-config/gtk-4.0:ro \
    --filesystem=xdg-config/Kvantum:ro --filesystem=xdg-data/themes:ro \
    --filesystem=xdg-data/icons:ro --filesystem=~/.themes:ro \
    --filesystem=~/.icons:ro --filesystem=/usr/share/icons:ro \
    --filesystem="~/.local/share/themes-batou:ro" \
    --env=GTK_THEME=adw-gtk3-dark --env=XCURSOR_SIZE=24
  ok "flatpak apps get the GTK theme and icons"
}

setup_hyprpm() {
  step "Hyprland plugins (hyprbars)"
  if ! have hyprpm; then warn "hyprpm not installed; skipped"; return 0; fi
  if [[ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    warn "not running inside Hyprland; after your first login run:"
    printf '      hyprpm update\n'
    local r p
    for r in "${HYPRPM_REPOS[@]}"; do printf '      hyprpm add %s\n' "$r"; done
    for p in "${HYPRPM_PLUGINS[@]}"; do printf '      hyprpm enable %s\n' "$p"; done
    printf '      hyprpm reload\n'
    return 0
  fi
  run hyprpm update || warn "hyprpm update failed (headers); plugins may not build"
  local listed r p
  listed="$(hyprpm list 2>/dev/null || true)"
  for r in "${HYPRPM_REPOS[@]}"; do
    if grep -qi "$(basename "$r")" <<<"$listed"; then
      ok "$(basename "$r") already added"
    elif ((DRY_RUN)); then
      run hyprpm add "$r"
    else
      yes | hyprpm add "$r" || warn "could not add $r"
    fi
  done
  for p in "${HYPRPM_PLUGINS[@]}"; do run hyprpm enable "$p" || warn "could not enable $p"; done
  run hyprpm reload || true
}

# Exposé and Switch Magic: clone the plugins into ~/.config/omarchy/plugins at
# the pinned commits, then apply the Batou patches. Existing checkouts are left
# where they are (patching is idempotent and reports what no longer matches).
setup_omarchy_plugins() {
  step "Omarchy shell plugins (Exposé, Switch Magic)"
  local dir="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins"
  local host="$HOME/.local/share/omarchy-plugins-shell"
  local entry id url rev dst cur
  if ! have git; then warn "git not installed; Exposé and Switch Magic skipped"; return 0; fi
  for entry in "${OMARCHY_PLUGINS[@]}"; do
    IFS='|' read -r id url rev <<<"$entry"
    dst="$dir/$id"
    if [[ -d "$dst/.git" ]]; then
      cur="$(git -C "$dst" rev-parse HEAD 2>/dev/null || true)"
      if [[ "$cur" == "$rev" ]]; then
        ok "$id already at ${rev:0:7}"
      else
        info "$id is at ${cur:0:7} (tested: ${rev:0:7}); left as it is"
      fi
      continue
    elif [[ -e "$dst" ]]; then
      warn "$dst exists but is not a git checkout; left alone"
      continue
    fi
    if run git clone --quiet "$url" "$dst" &&
       run git -C "$dst" -c advice.detachedHead=false checkout --quiet "$rev"; then
      ok "$id (${rev:0:7}) from $url"
    else
      warn "could not fetch $id from $url"
    fi
  done
  if [[ -f "$host/patch-plugins.py" || $DRY_RUN -eq 1 ]]; then
    local out=/dev/null
    ((DRY_RUN)) && out=/dev/stdout
    if run python3 "$host/patch-plugins.py" >"$out"; then
      ok "Batou patches applied"
    else
      warn "patch-plugins.py could not apply every patch (plugin changed upstream?); run it by hand to see which"
    fi
  fi

  # Exposé draws the wallpaper from Omarchy's "current background" link.
  local link="$HOME/.local/state/omarchy/current/background"
  local wall="$HOME/.local/share/wallpapers/batou/arch-copper.png"
  if [[ ! -e "$link" && ! -L "$link" ]]; then
    if ((DRY_RUN)); then
      printf '  %s[dry-run]%s link ~/%s -> %s\n' "$C_DIM" "$C_RESET" "${link#"$HOME"/}" "${wall/#$HOME/\~}"
    else
      mkdir -p "$(dirname "$link")"
      ln -s "$wall" "$link"
      record "$link"
      ok "Exposé wallpaper linked to the Batou wallpaper"
    fi
  fi
  info "starts with Hyprland (modules/omarchy-plugins.lua); settings: ~/.config/omarchy/shell.json"
}

# -------------------------------------------------------------- services ----
# Dual boot only: "Reboot to Windows" in the power menus runs
# sudo -n /usr/local/bin/reboot-to-windows (one-shot UEFI BootNext).
install_reboot_to_windows() {
  [[ -f "$REPO/system/reboot-to-windows" ]] || return 0
  have efibootmgr || return 0
  if ! grep -qiE '^Boot[0-9A-F]{4}\*? .*Windows.*Boot Manager' <<<"$(efibootmgr 2>/dev/null || true)"; then
    info "no Windows boot entry found; the power menus' \"Reboot to Windows\" will do nothing"
    return 0
  fi
  local dst=/usr/local/bin/reboot-to-windows rule=/etc/sudoers.d/reboot-to-windows
  if [[ -f "$dst" ]] && cmp -s "$REPO/system/reboot-to-windows" "$dst" && sudo -n test -f "$rule" 2>/dev/null; then
    ok "reboot-to-windows up to date"; return 0
  fi
  ask "Windows boot entry found. Install reboot-to-windows for the power menu (passwordless via sudoers)?" || return 0
  run sudo install -Dm755 "$REPO/system/reboot-to-windows" "$dst"
  if ((DRY_RUN)); then
    printf '  %s[dry-run]%s write %s: %s ALL=(root) NOPASSWD: %s\n' "$C_DIM" "$C_RESET" "$rule" "$USER" "$dst"
    return 0
  fi
  local tmp
  tmp="$(mktemp)"
  printf '%s ALL=(root) NOPASSWD: %s\n' "$USER" "$dst" >"$tmp"
  if sudo visudo -cqf "$tmp"; then
    sudo install -Dm440 "$tmp" "$rule"
    ok "reboot-to-windows installed"
  else
    warn "sudoers rule failed validation; not installed"
  fi
  rm -f "$tmp"
}

install_system_files() {
  install_reboot_to_windows
  [[ -f "$REPO/system/reflector.conf" ]] || return 0
  local dst=/etc/xdg/reflector/reflector.conf
  if [[ -f "$dst" ]] && cmp -s "$REPO/system/reflector.conf" "$dst"; then
    ok "reflector.conf up to date"; return 0
  fi
  info "reflector picks fast HTTPS mirrors; edit $dst for your country"
  if [[ -f "$dst" ]] && ! ((DRY_RUN)); then
    mkdir -p "$BACKUP_DIR/system"
    cp -a "$dst" "$BACKUP_DIR/system/reflector.conf"
  fi
  run sudo install -Dm644 "$REPO/system/reflector.conf" "$dst"
}

enable_services() {
  ((DO_SERVICES)) || { info "skipping services (--no-services)"; return 0; }
  step "Services and timers"
  install_system_files

  if systemctl --user show-environment >/dev/null 2>&1; then
    if run systemctl --user enable --quiet hypridle.service; then
      ok "hypridle (screens off after 10 min idle) enabled for your user"
    fi
  else
    warn "no user systemd session; run later: systemctl --user enable --now hypridle.service"
  fi

  local t
  for t in fstrim.timer paccache.timer reflector.timer; do
    if systemctl list-unit-files "$t" >/dev/null 2>&1; then
      if run sudo systemctl enable --now --quiet "$t"; then ok "$t"; fi
    fi
  done
  local s
  for s in bluetooth.service NetworkManager.service; do
    if run sudo systemctl enable --now --quiet "$s"; then ok "$s"; else warn "could not enable $s"; fi
  done

  if have ufw; then
    if grep -q 'Status: active' <<<"$(sudo -n ufw status 2>/dev/null || true)"; then
      ok "ufw already active (rules left untouched)"
    elif ask "Enable the ufw firewall (deny incoming, allow outgoing)?"; then
      run sudo ufw default deny incoming
      run sudo ufw default allow outgoing
      run sudo ufw --force enable
      run sudo systemctl enable --quiet ufw.service
      ok "ufw enabled"
      info "to trust your home network: sudo ufw allow from 192.168.1.0/24   (use your subnet)"
    fi
  fi
}

# ------------------------------------------------------------------ main ----
main() {
  printf '%s%sbatou-shell%s  Hyprland + Quickshell, Batou theme\n' "$C_BOLD" "$C_ACC" "$C_RESET"
  preflight
  install_packages
  check_quickshell_qt
  deploy_configs
  apply_gsettings
  apply_flatpak
  enable_services
  setup_hyprpm
  setup_omarchy_plugins
  firefox_hint

  # A run that changed nothing leaves no backup behind.
  if [[ -d "$BACKUP_DIR" && ! -s "$MANIFEST" && ! -d "$BACKUP_DIR/home" && ! -d "$BACKUP_DIR/system" ]]; then
    rm -rf "$BACKUP_DIR"
  fi

  step "Done"
  info "log out and pick Hyprland in your display manager (or run 'start-hyprland' from a TTY)"
  info "monitors: edit ~/.config/hypr/$HYPR_MODULES/monitors.lua for your screens"
  ((DRY_RUN)) && info "this was a dry run; nothing was changed"
  return 0
}

main
