#!/usr/bin/env bash
# hyprswap install batou-shell: what a switch can't do by linking. Safe to re-run.
#
#   config/hypr/local.lua     this machine's monitors, from the running Hyprland (only when missing; not committed)
#   config/omarchy/plugins/   the Exposé and Switch Magic plugins at the tested commits, with the Batou patches
#                             (not committed)
#
# Outside hyprswap's paths it only seeds, when missing: ~/.local/state/quickshell/{appmenu,dock-pinned}.json and
# the ~/.local/state/omarchy/current/background link Exposé reads the wallpaper from.
set -euo pipefail

repo=${HYPRSWAP_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}

OMARCHY_PLUGINS=(   # id|upstream|commit: kept in step with OMARCHY_PLUGINS in install.sh
  "expose.window-overview|https://github.com/kristofferr/omarchy-expose|ca5aeffde7c42871b9686a5369d6fd44d414080d"
  "renanmt.switch-magic|https://github.com/renanmt/switch-magic|936b6a311ec1706fe61aa43d76a90f3e6a6c5d28"
)

say() { printf '  -> %s\n' "$*"; }

# This machine's monitors
local_lua=$repo/config/hypr/local.lua
if [ -e "$local_lua" ]; then
  say "monitors: keeping config/hypr/local.lua"
elif command -v hyprctl >/dev/null && mon=$(hyprctl monitors -j 2>/dev/null) && [ -n "$mon" ]; then
  python3 -I -c '
import json, sys
print("-- This machine'"'"'s monitors (not committed). Written by hyprswap-install.sh from `hyprctl monitors`; edit freely.")
for m in json.loads(sys.argv[1]):
    sc = m["scale"]
    sc = int(sc) if float(sc).is_integer() else sc
    t = ", transform = %d" % m["transform"] if m.get("transform") else ""
    print("hl.monitor({ output = \"%s\", mode = \"%dx%d@%.2f\", position = \"%dx%d\", scale = %s%s })"
          % (m["name"], m["width"], m["height"], m["refreshRate"], m["x"], m["y"], sc, t))
' "$mon" >"$local_lua"
  say "monitors: wrote config/hypr/local.lua"
else
  say "monitors: no running Hyprland; every monitor uses its preferred mode (add config/hypr/local.lua yourself)"
fi

# Exposé and Switch Magic, patched like install.sh does
mkdir -p "$repo/config/omarchy/plugins"
for entry in "${OMARCHY_PLUGINS[@]}"; do
  IFS='|' read -r id url rev <<<"$entry"
  dst=$repo/config/omarchy/plugins/$id
  if [ -d "$dst/.git" ]; then
    say "$id: already there ($(git -C "$dst" rev-parse --short HEAD))"
  else
    git clone --quiet "$url" "$dst" && git -C "$dst" -c advice.detachedHead=false checkout --quiet "$rev" \
      && say "$id: ${rev:0:7} from $url" || echo "  !! could not fetch $id (Exposé / Switch Magic won't work)" >&2
  fi
done
if XDG_CONFIG_HOME=$repo/config python3 -I "$repo/local/share/omarchy-plugins-shell/patch-plugins.py" >/dev/null; then
  say "Batou patches applied to the plugins"
else
  echo "  !! patch-plugins.py couldn't apply every patch; run it by hand to see which" >&2
fi

# Seeds outside hyprswap's paths, only when missing (as install.sh does)
state=${XDG_STATE_HOME:-$HOME/.local/state}
for f in "$repo"/local/state/quickshell/*; do
  [ -e "$state/quickshell/$(basename "$f")" ] || { mkdir -p "$state/quickshell"; cp "$f" "$state/quickshell/"; say "seeded $state/quickshell/$(basename "$f")"; }
done
bg=$state/omarchy/current/background
if [ ! -e "$bg" ] && [ ! -L "$bg" ]; then
  mkdir -p "$(dirname "$bg")"
  ln -s "$HOME/.local/share/wallpapers/batou/arch-copper.png" "$bg"
  say "linked $bg to the Batou wallpaper (Exposé)"
fi
