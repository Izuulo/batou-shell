# Firefox: Batou look + hyprbars buttons (optional)

Firefox draws its tab bar as the window titlebar, so Hyprland's hyprbars bar is
switched off for it (`config/hypr/modules/titlebars.lua`). These files give it
the same look and the same three buttons (tile/float, maximize, close) at the
right end of the tab strip.

| Path here | Goes to |
|---|---|
| `profile/user.js` | `<your profile>/user.js` (based on [Betterfox](https://github.com/yokoffing/Betterfox), with a few overrides at the bottom: compact UI, dark mode, tabs in the titlebar) |
| `profile/chrome/*.css` | `<your profile>/chrome/` |
| `batou-chrome/` | `~/.config/mozilla/firefox/batou-chrome/` (older Firefox: `~/.mozilla/firefox/batou-chrome/`) |
| `system/config.js` | `/usr/lib/firefox/config.js` (root) |
| `system/defaults/pref/autoconfig.js` | `/usr/lib/firefox/defaults/pref/autoconfig.js` (root) |

`<your profile>` is the folder shown under "Root Directory" in `about:profiles`.

The buttons run `~/.local/bin/firefox-hyprbar`, which this repo installs. The
`system/` files enable Firefox autoconfig (a privileged startup script that
loads `batou-chrome/titlebar.uc.js`); skip them if you only want the colours.
A Firefox update can overwrite `/usr/lib/firefox`, so copy them again after one.
Restart Firefox after changing any of these files.
