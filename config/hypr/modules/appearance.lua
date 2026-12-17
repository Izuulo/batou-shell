-- App theming (Batou): cursor, GTK and Qt. The same values are in
-- ~/.config/environment.d/90-appearance.conf for apps started by D-Bus/systemd.
-- GTK: adw-gtk3-dark + ~/.config/gtk-{3,4}.0/gtk.css (Batou accent, rounding 4).
-- Qt:  qt5ct/qt6ct + Kvantum theme ~/.config/Kvantum/Batou (recolored KvGnomeDark).
-- Quickshell is started without the Qt vars (see bar.lua); it has its own Theme.qml.

hl.env("XCURSOR_THEME", "macOS")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

hl.env("QT_QPA_PLATFORMTHEME", "qt6ct") -- qt6ct.conf picks the Kvantum style (Batou); no QT_STYLE_OVERRIDE needed

