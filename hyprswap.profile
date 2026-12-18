# hyprswap profile for batou-shell: Hyprland (Lua config) with the Batou Quickshell bar, dock, menus and themes,
# laid over your own setup. Every path links straight into this repo, so edits are live and land in git.
#
# Once, and after pulling plugin changes:  hyprswap install batou-shell
# It writes this machine's monitors to config/hypr/local.lua (not committed) and fetches the Exposé / Switch Magic
# plugins into config/omarchy/plugins (not committed).
#
# Left out on purpose: environment.d (read at login, so every desktop would get it; hyprland.lua sets the same
# variables), mimeapps.list (default apps are shared), mpv and zed (your own configs stay). Packages, hyprpm's
# hyprbars titlebars, gsettings, services and /etc files are install.sh's job, not a switch's.
name=Batou
shell=batou
install=hyprswap-install.sh
requires=Hyprland qs hyprpaper
# One bar per monitor, namespace quickshell-bar (config/quickshell/Bar.qml)
ready=^quickshell-bar$
# automount.lua starts udiskie, which doesn't need Wayland and would outlive Hyprland
stop=udiskie
# <path under your home>   <source>
# the shell (QS_CONFIG_PATH in hyprland.lua points qs here) and its helpers
.config/quickshell/batou            config/quickshell
.config/omarchy                     config/omarchy
.local/share/omarchy-plugins-shell  local/share/omarchy-plugins-shell
.local/share/batou/bin              local/bin
.local/share/themes-batou           local/share/themes-batou
.local/share/wallpapers/batou       local/share/wallpapers/batou
# an empty matugen config: other desktops' wallpaper colours must not rewrite Batou's files (config/matugen)
.config/matugen                     config/matugen
# themes and app configs
.config/Kvantum                     config/Kvantum
.config/qt5ct                       config/qt5ct
.config/qt6ct                       config/qt6ct
.config/gtk-3.0                     config/gtk-3.0
.config/gtk-4.0                     config/gtk-4.0
.config/kitty                       config/kitty
.config/fastfetch                   config/fastfetch
.config/luciole                     config/luciole
.config/satty                       config/satty
.config/swayimg                     config/swayimg
.config/udiskie                     config/udiskie
.config/wofi                        config/wofi
.config/zathura                     config/zathura
# Hyprland last (Hyprland reloads on every change it sees there)
.config/hypr                        config/hypr
