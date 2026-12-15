#!/usr/bin/env bash
# batou-shell uninstaller: removes the files install.sh put in your home and
# restores what was there before, from the latest (or a chosen) backup.
# Packages, services and the firewall are left as they are.
#
#   ./uninstall.sh                 restore the latest backup
#   ./uninstall.sh --list          list backups
#   ./uninstall.sh --all           undo every install run, newest first
#   ./uninstall.sh --backup <dir>  restore a specific backup
#   ./uninstall.sh --dry-run       show what would happen
set -euo pipefail

STATE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/batou-shell"
DRY_RUN=0
ASSUME_YES=0
CHOSEN=""
ALL=0

if [[ -t 1 ]]; then
  C_RESET=$'\e[0m' C_BOLD=$'\e[1m' C_DIM=$'\e[2m' C_ACC=$'\e[38;2;154;148;136m' C_ERR=$'\e[38;2;204;101;40m'
else
  C_RESET="" C_BOLD="" C_DIM="" C_ACC="" C_ERR=""
fi
info() { printf '  %s->%s %s\n' "$C_ACC" "$C_RESET" "$*"; }
die()  { printf '%serror:%s %s\n' "$C_ERR" "$C_RESET" "$*" >&2; exit 1; }
run()  { if ((DRY_RUN)); then printf '  %s[dry-run]%s %s\n' "$C_DIM" "$C_RESET" "$*"; else "$@"; fi; }

usage() { sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; }

list_backups() { find "$STATE_DIR" -maxdepth 1 -type d -name 'backup-*' 2>/dev/null | sort; }

while (($#)); do
  case "$1" in
    --dry-run) DRY_RUN=1 ;;
    --yes|-y)  ASSUME_YES=1 ;;
    --list)    list_backups; exit 0 ;;
    --all)     ALL=1 ;;
    --backup)  shift; CHOSEN="${1:-}"; [[ -n "$CHOSEN" ]] || die "--backup needs a directory" ;;
    --help|-h) usage; exit 0 ;;
    *)         die "unknown option: $1" ;;
  esac
  shift
done

((EUID != 0)) || die "run this as your normal user"

restore_one() {
  local BACKUP="$1" MANIFEST="$1/manifest.txt" f src rel d
  [[ -f "$MANIFEST" ]] || { info "skipping $BACKUP (no manifest)"; return 0; }
  info "restoring $BACKUP ($(grep -c . "$MANIFEST" || true) files)"

  # 1. Remove what install.sh wrote (only paths inside $HOME, as recorded).
  while IFS= read -r f; do
    [[ -n "$f" && "$f" == "$HOME"/* ]] || continue
    if [[ -e "$f" || -L "$f" ]]; then run rm -f "$f"; fi
  done <"$MANIFEST"

  # 2. Put the originals back.
  if [[ -d "$BACKUP/home" ]]; then
    while IFS= read -r -d '' src; do
      rel="${src#"$BACKUP/home/"}"
      run mkdir -p "$(dirname "$HOME/$rel")"
      run cp -a "$src" "$HOME/$rel"
    done < <(find "$BACKUP/home" \( -type f -o -type l \) -print0)
  fi
  if [[ -f "$BACKUP/system/reflector.conf" ]]; then
    run sudo install -Dm644 "$BACKUP/system/reflector.conf" /etc/xdg/reflector/reflector.conf
  fi

  # 3. Remove directories left empty, stopping at the XDG base directories.
  ((DRY_RUN)) && return 0
  while IFS= read -r f; do
    d="$(dirname "$f")"
    while [[ "$d" == "$HOME"/* ]]; do
      case "$d" in
        "$HOME/.config"|"$HOME/.local"|"$HOME/.local/bin"|"$HOME/.local/share"|"$HOME/.local/state") break ;;
      esac
      rmdir "$d" 2>/dev/null || break
      d="$(dirname "$d")"
    done
  done <"$MANIFEST"
}

mapfile -t BACKUPS < <(list_backups)
if [[ -n "$CHOSEN" ]]; then
  TARGETS=("$CHOSEN")
elif ((ALL)); then
  mapfile -t TARGETS < <(printf '%s\n' "${BACKUPS[@]}" | sort -r)
elif ((${#BACKUPS[@]})); then
  TARGETS=("${BACKUPS[-1]}")
else
  TARGETS=()
fi
[[ ${#TARGETS[@]} -gt 0 && -n "${TARGETS[0]}" && -d "${TARGETS[0]}" ]] || die "no backup found in $STATE_DIR"

printf '%sbatou-shell uninstall%s\n' "$C_BOLD" "$C_RESET"
info "files written by install.sh are removed and the originals restored"
if ! ((ASSUME_YES || DRY_RUN)); then
  read -r -p "  Continue with ${#TARGETS[@]} backup(s)? [y/N] " reply
  [[ "$reply" =~ ^[Yy] ]] || exit 1
fi
for b in "${TARGETS[@]}"; do restore_one "$b"; done

info "done. Packages, services and firewall rules were not changed."
info "log out and back in to reload the desktop."
