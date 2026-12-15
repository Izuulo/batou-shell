-- Polkit (admin password dialog) lives in Quickshell (~/.config/quickshell/polkit).
-- Emergency exit if the full-screen dialog ever gets stuck: SUPER + CTRL + Escape.
hl.bind("SUPER + CTRL + Escape", hl.dsp.exec_cmd("qs ipc call polkit cancel"))
