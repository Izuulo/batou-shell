# batou-shell

A complete Hyprland desktop for Arch Linux, built around a hand-written
[Quickshell](https://quickshell.org) shell, in the earthy dark **Batou** palette.

One look everywhere: the bar, dock, app menu, runner, notifications, OSDs,
lock screen, GTK and Qt apps, the file manager, PDF/image viewers, the editor
and mpv all share the same colours, font and the same 4 px corner radius as
the Hyprland windows.

![Desktop](screenshots/desktop.png)

| | |
|---|---|
| ![Files](screenshots/files.png) | ![Clean desktop](screenshots/clean.png) |
| Luciole file manager, cbonsai | Wallpaper, bar and dock |
| ![App menu](screenshots/appmenu.png) | ![Runner](screenshots/runner.png) |
| App menu with favourites grid | Runner (Super+Space) |
| ![Exposé](screenshots/expose.png) | ![Switch Magic](screenshots/switch-magic.png) |
| Exposé window overview (Super+Tab) | Switch Magic, current workspace (Ctrl+Alt+Tab) |
| ![Switch Magic spaces](screenshots/switch-magic-spaces.png) | ![Switch Magic fan](screenshots/switch-magic-fan.png) |
| Switch Magic, workspaces (Alt+Super+Tab) | Switch Magic, this monitor (Alt+Shift+Tab) |
| ![Power menu](screenshots/power.png) | |
| Power menu (Super+Escape) | |

**Bar flyouts**

| | | |
|---|---|---|
| ![Calendar](screenshots/flyouts/calendar.png) | ![Media](screenshots/flyouts/media.png) | ![Claude usage](screenshots/flyouts/claude.png) |
| Calendar | Media player | Claude usage limits |
| ![Volume mixer](screenshots/flyouts/volume.png) | ![Bluetooth](screenshots/flyouts/bluetooth.png) | ![Power](screenshots/flyouts/power.png) |
| Volume mixer | Bluetooth | Power menu |


## What you get

**Shell (Quickshell, `config/quickshell`)**
- Top bar: workspaces, window title, media (MPRIS), clock and calendar,
  system tray, Claude usage, Bluetooth, network, volume, capture menu,
  keep-awake toggle, notification centre, power menu
- Claude usage widget: your Claude plan limits inline in the bar
  (`5: 7%  7: 37%` = 5-hour session and weekly limit), coloured by level.
  Click for a flyout with every limit, reset times, extra usage and the weekly
  split; right-click refreshes. Data comes from `~/.local/bin/claude-usage`,
  which reads the token of a logged-in [Claude Code](https://claude.com/claude-code)
  (`~/.claude/.credentials.json`) locally, never refreshes or stores it, polls
  every 5 minutes and backs off on rate limits. Without Claude Code it just
  shows "not logged in"
- Volume mixer: output/input devices, mic, per-application volume, scroll on
  the icon to change volume
- Media flyout on the bar's now-playing widget: cover, seek bar, transport,
  shuffle/loop, player switcher, the player's own volume and the output
  device. Default mouse bindings: left = flyout, right = play/pause,
  middle = next output device, scroll = the player's app volume
- Dock with window previews and pinned apps
- App menu with a reorderable favourites grid (Windows 11 style) and a runner
  with fuzzy search, calculator and power mode
- Notification daemon with popups and history
- On-screen displays for volume, brightness, mic, Caps Lock and Num Lock
- Clipboard history (text and images) on top of cliphist
- Polkit authentication dialog (no separate agent needed)

**Desktop**
- Hyprland (Lua config, split into `config/hypr/modules/*.lua`) with
  hyprbars titlebars
- [Exposé](https://github.com/kristofferr/omarchy-expose) by Kristoffer Risanger
  (Super+Tab): macOS-style overview of every open window as a live
  preview; type to search, Space to Quick Look, Enter to launch. Top-left hot
  corner and 4-finger swipe up/down too
- [Switch Magic](https://github.com/renanmt/switch-magic) by Renan Tonheiro
  (Alt+Tab family): window switcher with views per scope — all
  workspaces (Alt+Tab, grid), this monitor (Alt+Shift+Tab, fan), current
  workspace (Ctrl+Alt+Tab), workspaces (Alt+Super+Tab); restyled with Batou
  views
- Exposé and Switch Magic are Omarchy shell plugins, run without Omarchy by a
  small separate Quickshell host (`local/share/omarchy-plugins-shell`) that
  matches them to the bar's colours, font, borders and radius. All credit for
  the plugins goes to their authors, see [Credits](#credits)
- Power menus also offer "Reboot to Windows" (one-shot UEFI boot entry, for
  dual boot) and "Reboot to UEFI"
- 3 workspaces per monitor, Super+scroll cycles them on the focused monitor
- Ultrawide-aware tiling: on a 21:9 (or any wider than 2:1) monitor, a lone
  tiled window is centred at 16:9 instead of stretching edge to edge; as soon
  as a second window opens, they tile across the full width again. The ratio
  accounts for the hyprbars titlebar, Firefox (no titlebar) gets its own,
  and 16:9 monitors are left alone
- Idle like Windows: screens turn off after 10 minutes, no dimming, no
  suspend, no auto-lock; fullscreen video and games keep them on
- hyprlock lock screen (Super+L)
- Screenshots (region, full screen, annotate with satty), colour picker
- USB drives auto-mounted with udiskie
- macOS cursor (apple_cursor, size 24) everywhere
- Batou themes for GTK 3/4 (adw-gtk3 + accent overrides), Qt 5/6 (Kvantum +
  qt5ct/qt6ct), kitty, fastfetch, Luciole, zathura, swayimg, Zed, wofi, mpv
  (ModernZ) and an optional Firefox theme with titlebar buttons
  (`extras/firefox`)

**Apps it sets up**

| Role | App |
|---|---|
| Terminal | kitty + fastfetch |
| File manager | Luciole |
| PDF / e-books | zathura |
| Images | swayimg |
| Text editor | Zed |
| Video / audio | mpv (ModernZ, thumbfast, MPRIS) |
| Archives | File Roller |
| Browser | Firefox |

## With hyprswap (this fork)

This fork also runs as a [hyprswap](https://github.com/Izuulo/hyprswap) profile, next to other desktops, instead of
being installed over your setup. Every config links straight from this repo, so edits are live and land in git.

```sh
hyprswap add ~/batou-shell          # registers hyprswap.profile
hyprswap install batou-shell        # this machine's monitors (config/hypr/local.lua) and the Exposé / Switch Magic plugins
hyprswap switch batou-shell
```

Packages still come from `packages/*.txt` (see Install below).
While batou-shell is active, `~/.config/matugen` is an empty config (`config/matugen`), so another desktop's
wallpaper colours don't rewrite Batou's files. The helper scripts in `local/bin` are found on `PATH`
(`~/.local/share/batou/bin` under hyprswap, `~/.local/bin` with install.sh).

## Install

On an existing Arch Linux install (any kernel/GPU driver; set those up first):

```sh
git clone https://github.com/garpu-ng/batou-shell.git
cd batou-shell
./install.sh --dry-run   # see what it would do
./install.sh
```

Then log into Hyprland (for example from a display manager such as `ly`).
If you were not in a Hyprland session while installing, run the hyprpm
commands the installer printed once after the first login.

| Option | Effect |
|---|---|
| `--dry-run` | show what would happen, change nothing |
| `--yes`, `-y` | answer yes to every question |
| `--gaming` | also install Steam, gamemode, gamescope, ProtonUp-Qt |
| `--no-packages` | only deploy the configs |
| `--no-services` | don't touch services, firewall, timers or `/etc` |
| `--link` | symlink the configs instead of copying them |

What the installer does:
- installs the packages in `packages/pacman.txt` and `packages/aur.txt`
  (installs `paru` first if no AUR helper is present)
- copies `config/` to `~/.config`, `local/` to `~/.local`, and fills in your
  keyboard layout (from `localectl`) and home path
- backs up every file it would overwrite to
  `~/.local/share/batou-shell/backup-<timestamp>/`
- enables hypridle, the ufw firewall (asks first), and the fstrim, paccache
  and reflector timers; sets the GTK theme, icons and fonts via gsettings
- adds the hyprbars plugin via hyprpm
- clones the Exposé and Switch Magic plugins into `~/.config/omarchy/plugins`
  at tested commits and applies the Batou patches (`patch-plugins.py`)
- on a dual-boot machine with a Windows boot entry, offers to install
  `reboot-to-windows` to `/usr/local/bin` with a sudoers rule for your user
  (used by the power menus)
- if Quickshell was built against an older Qt than the one installed (this
  happens on Arch between rebuilds and can crash the shell), offers to
  rebuild it from the official PKGBUILD

`./uninstall.sh` removes the deployed files and restores the backup
(`--list`, `--all`, `--dry-run`). It leaves packages and services alone, and
also the plugin checkouts in `~/.config/omarchy/plugins` and
`reboot-to-windows`.

## Keybinds

| Keys | Action |
|---|---|
| Super (tap) / Super+A | App menu |
| Super+Space / Super+R | Runner |
| Super+Escape | Power menu (lock, log out, reboot, shut down) |
| Super+Return | Terminal |
| Super+Shift+Return | Claude Code in a terminal (`~/.local/bin/claude`, permission prompts off) |
| Super+E | File manager |
| Super+B | Firefox |
| Super+C | Claude desktop (focus or launch `claude-desktop`) |
| Super+W / Super+Q | Close window |
| Super+T / Super+V | Toggle floating |
| Super+1…0 / Super+Shift+1…0 | Go to / move to workspace |
| Super+scroll | Next / previous workspace on this monitor |
| Super+Tab | Exposé (all windows) |
| Alt+Tab | Switch Magic: all workspaces |
| Alt+Shift+Tab | Switch Magic: this monitor |
| Ctrl+Alt+Tab | Switch Magic: current workspace |
| Alt+Super+Tab | Switch Magic: workspaces |
| Super+S | Scratchpad workspace |
| Super+^ (key left of 1) | Tray workspace |
| Super+L | Lock |
| Super+Shift+V | Clipboard history |
| Super+Shift+S | Region screenshot (copied and saved) |
| Print | Full-screen screenshot |
| Super+Print | Region screenshot, then annotate |
| Super+Shift+C | Colour picker |
| Super+Ctrl+Escape | Close a stuck password dialog |
| Media / volume / brightness keys | With on-screen display |

## Customising

- Monitors: `config/hypr/modules/monitors.lua` (defaults to
  `preferred,auto,1`; a dual-monitor example is in the comments)
- Keyboard: `config/hypr/modules/input.lua`
- Your own binds and apps: `config/hypr/modules/bindings.lua`; apps that
  should start hidden in the tray workspace: `modules/livetray.lua`
- Colours and geometry of the shell: `config/quickshell/Theme.qml`
- Mouse bindings of the media widget: `config/quickshell/MediaConfig.qml`;
  players whose automatic track changes skip the OSD (Firefox by default):
  `quietPlayers` in `config/quickshell/osd/Osd.qml`
- Idle timeout: `config/hypr/hypridle.conf`
- Exposé and Switch Magic: their settings panels (`qs -p
  ~/.local/share/omarchy-plugins-shell ipc call expose settings open`,
  `... ipc call switch-magic settings`) write to `~/.config/omarchy/shell.json`.
  Switch Magic binds its own shortcuts at runtime, so don't bind Alt+Tab
  combinations in `bindings.lua`. After updating a plugin, re-run
  `~/.local/share/omarchy-plugins-shell/patch-plugins.py` and restart the host
  (see its `README.md`)
- Games: `config/hypr/modules/80-hyprland-gaming.lua` (tearing and direct
  scanout for `steam_app_*`/gamescope); Steam, ProtonUp-Qt and the Claude
  desktop app float (`modules/floaters.lua`)
- Ultrawide single-window centring: `config/hypr/modules/looknfeel.lua`
  (`ULTRAWIDE_CENTER = false` to let a lone window fill the screen; the
  `RATIO_*` values set its shape, `NO_TITLEBAR_CLASSES` lists apps without
  a hyprbars titlebar)

## Notes

- The Claude usage widget uses an undocumented endpoint
  (`api.anthropic.com/api/oauth/usage`) that may change; it only reads.
- NVIDIA: works with `nvidia-open`; the NVIDIA environment variables in
  `config/hypr/hyprland.lua` are only applied when the driver is loaded. Install
  `libva-nvidia-driver` for hardware video decoding.
- The screenshots were taken on a 3440×1440 ultrawide (scaled to 2560 wide); personal details are blurred.

## Credits

- Colour palette and base theme: [Batou for Omarchy](https://github.com/HANCORE-linux/omarchy-batou-theme)
  by HANCORE (MIT), vendored in `local/share/themes-batou`
- **Exposé** (Super+Tab), plugin `expose.window-overview`:
  [kristofferr/omarchy-expose](https://github.com/kristofferr/omarchy-expose)
  by [Kristoffer Risanger](https://github.com/kristofferR) (MIT), with contributions from
  its community. It is based on [Bird's Eye](https://github.com/harel/omarchy-birdseye)
  by [Harel Malka](https://github.com/harel) (MIT), and the idea comes from Apple's
  Exposé / Mission Control on macOS. Fetched by the installer at a pinned commit;
  batou-shell only restyles it (`patch-plugins.py`, plugin settings).
- **Switch Magic** (Alt+Tab family), plugin `renanmt.switch-magic`:
  [renanmt/switch-magic](https://github.com/renanmt/switch-magic)
  by [Renan Tonheiro](https://github.com/renanmt) (MIT), with contributions from
  its community. Fetched by the installer at a pinned commit; batou-shell only
  restyles it (`patch-plugins.py`, custom "Batou" views).
- Omarchy shell `Commons/` and `Ui/` from [Omarchy](https://github.com/basecamp/omarchy)
  by Basecamp (MIT), vendored in `local/share/omarchy-plugins-shell`
  (`LICENSE.omarchy`)
- [Hyprland](https://hyprland.org), [hyprland-plugins](https://github.com/hyprwm/hyprland-plugins)
  (hyprbars),
  [Quickshell](https://quickshell.org), [Luciole](https://github.com/noctalia-dev/luciole),
  [ModernZ](https://github.com/Samillion/ModernZ), [Betterfox](https://github.com/yokoffing/Betterfox)
