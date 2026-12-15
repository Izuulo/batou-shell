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
| ![Terminal and file manager](screenshots/apps.png) | ![App menu](screenshots/appmenu.png) |
| kitty with fastfetch, Luciole | App menu with favourites grid |
| ![Runner](screenshots/runner.png) | ![Clipboard history](screenshots/clipboard.png) |
| Runner: window switcher (`@`) | Clipboard history (Super+Shift+V) |
| ![Notifications](screenshots/notifications.png) | ![Dock preview](screenshots/dock.png) |
| Notifications | Dock window preview |
| ![Calculator](screenshots/runner-calc.png) | ![zathura](screenshots/zathura.png) |
| Runner: calculator (`=`) | zathura |


## What you get

**Shell (Quickshell, `config/quickshell`)**
- Top bar: workspaces, window title, media (MPRIS), system stats, clock and
  calendar, network, Bluetooth, system tray, capture menu, keep-awake toggle,
  notification centre, power menu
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
  hyprbars titlebars and hyprexpo overview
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
- adds the hyprbars and hyprexpo plugins via hyprpm
- if Quickshell was built against an older Qt than the one installed (this
  happens on Arch between rebuilds and can crash the shell), offers to
  rebuild it from the official PKGBUILD

`./uninstall.sh` removes the deployed files and restores the backup
(`--list`, `--all`, `--dry-run`). It leaves packages and services alone.

## Keybinds

| Keys | Action |
|---|---|
| Super (tap) / Super+A | App menu |
| Super+Space / Super+R | Runner |
| Super+Escape | Power menu (lock, log out, reboot, shut down) |
| Super+Return | Terminal |
| Super+E | File manager |
| Super+B | Firefox |
| Super+W / Super+Q | Close window |
| Super+T / Super+V | Toggle floating |
| Super+1…0 / Super+Shift+1…0 | Go to / move to workspace |
| Super+scroll | Next / previous workspace on this monitor |
| Super+Tab | Overview (hyprexpo) |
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
- Ultrawide single-window centring: `config/hypr/modules/looknfeel.lua`
  (`ULTRAWIDE_CENTER = false` to let a lone window fill the screen; the
  `RATIO_*` values set its shape, `NO_TITLEBAR_CLASSES` lists apps without
  a hyprbars titlebar)

## Notes

- NVIDIA: works with `nvidia-open`; the NVIDIA environment variables in
  `config/hypr/hyprland.lua` are only applied when the driver is loaded. Install
  `libva-nvidia-driver` for hardware video decoding.
- The screenshots were taken in a demo session at 1920×1080.

## Credits

- Colour palette and base theme: [Batou for Omarchy](https://github.com/HANCORE-linux/omarchy-batou-theme)
  by HANCORE (MIT), vendored in `local/share/themes-batou`
- [Hyprland](https://hyprland.org), [hyprland-plugins](https://github.com/hyprwm/hyprland-plugins)
  (hyprbars), [hyprexpo](https://github.com/sandwichfarm/hyprexpo),
  [Quickshell](https://quickshell.org), [Luciole](https://github.com/noctalia-dev/luciole),
  [ModernZ](https://github.com/Samillion/ModernZ), [Betterfox](https://github.com/yokoffing/Betterfox)
