# omarchy-plugins-shell

A small, separate Quickshell config that hosts two Omarchy shell plugins
without Omarchy. The batou-shell bar (`~/.config/quickshell`) is not involved;
this instance only draws the plugins' overlays.

| Plugin | Author | Upstream | Licence |
|---|---|---|---|
| `expose.window-overview` (Exposé) | Kristoffer Risanger | <https://github.com/kristofferr/omarchy-expose> | MIT |
| `renanmt.switch-magic` (Switch Magic) | Renan Tonheiro | <https://github.com/renanmt/switch-magic> | MIT |

The plugins are not stored in this repo. `install.sh` clones them into
`~/.config/omarchy/plugins/<id>` at the commits listed in `install.sh`
(`OMARCHY_PLUGINS`) and runs `patch-plugins.py`.

## Files

- `shell.qml`: the host. Loads `~/.config/omarchy/plugins/{expose.window-overview,renanmt.switch-magic}`,
  injects `shell` (hide/updateEntryInline shim; writes back to `~/.config/omarchy/shell.json`) and `manifest`.
- `Commons/`, `Ui/`: copied from [Omarchy](https://github.com/basecamp/omarchy) 4.6.1
  (MIT, see `LICENSE.omarchy`). Changes: `Commons/Color.qml` takes the palette from
  `~/.local/share/themes-batou/colors.toml`, then forces the bar's roles (accent #9a9488,
  foreground #d8d4cc, muted #8a8575, warning #cc6528); `Commons/Style.qml` uses the bar's font
  "JetBrainsMono Nerd Font". Radius = Hyprland rounding (4), read live.
- `theme/shell.toml`: the bar's design tokens (surfaces #222220@0.95, 2px #9a9488@0.93 borders,
  control states: hover accent@0.18, selected/pressed accent@0.32, focus = accent outline; heading 13px).
- Plugin settings (`~/.config/omarchy/shell.json`, shipped as `config/omarchy/shell.json`): Exposé
  `windowFooterStyle: integrated`, Glide 280 ms. Switch Magic: custom views "Batou Grid/Fan/Carousel"
  + restyled "My Grid" (radius 4, border 2, no shadow/badge, 12/11px, 200 ms outCubic, entry 150 ms
  @0.97, dim 0.7), logo off.
- `patch-plugins.py`: idempotent; (1) qualifies `Color.` as `Commons.Color.` in plugin QML
  (Qt 6.12 QtQuick's own `Color` singleton shadows qs.Commons' one); (2) Batou look: exact-snippet
  replacements (marked `batou` in the plugin source) for hard-coded radii, Switch Magic's gradient
  selection, hint size, prefs frame/wordmark, Exposé search glyph/height, plus a radius regex over
  Switch Magic's prefs components. Exits 1 and names the snippet if upstream changed it.
  Re-run after updating a plugin, then restart this instance.

## Running

- Started by the Hyprland module `~/.config/hypr/modules/omarchy-plugins.lua` (on hyprland.start).
- Manual: `env -u QT_QPA_PLATFORMTHEME -u QT_STYLE_OVERRIDE setsid qs -n -p ~/.local/share/omarchy-plugins-shell &`
- IPC: `qs -p ~/.local/share/omarchy-plugins-shell ipc call expose toggle|open|close|toggleApplication|settings ...`
  and `qs -p ~/.local/share/omarchy-plugins-shell ipc call -- switch-magic show all|monitor|workspace|spaces|app`,
  `... ipc call switch-magic cancel|settings`
- Logs: `qs log -p ~/.local/share/omarchy-plugins-shell`
- Exposé's wallpaper (Glide/strip) is read from `~/.local/state/omarchy/current/background`;
  `install.sh` links it to the Batou wallpaper if it doesn't exist.

## Not available without Omarchy

Exposé's "Desktop"/Show Desktop, the hot-corner actions Notifications/Apps/Screensaver/Lock and
its toast notifications call Omarchy-only commands. All windows / App windows / Command corners
and the gestures work.
