// The hyprbars buttons, rebuilt at the right end of the tab bar: Firefox has no
// hyprbars bar (hyprbars:no_bar in ~/.config/hypr/modules/titlebars.lua; its
// tabs are the titlebar). Mirrors the buttons there: same Nerd Font icons, same
// order and the same action, run by ~/.local/bin/firefox-hyprbar. Looks: the
// profile's chrome/userChrome.css, "Hyprbar buttons". Loaded into every browser
// window by autoconfig.js here; changes need a Firefox restart.
(function () {
  const HELPER = Services.dirsvc.get("Home", Ci.nsIFile).path + "/.local/bin/firefox-hyprbar";
  const toolbar = document.getElementById("TabsToolbar");
  if (!toolbar || document.getElementById("batou-hyprbar")) return;

  function run(action) {
    const file = Cc["@mozilla.org/file/local;1"].createInstance(Ci.nsIFile);
    file.initWithPath(HELPER);
    if (!file.exists()) return;
    const proc = Cc["@mozilla.org/process/util;1"].createInstance(Ci.nsIProcess);
    proc.init(file);
    proc.runAsync([action], 1);
  }

  const box = document.createXULElement("hbox");
  box.id = "batou-hyprbar";
  // Left to right, as hyprbars shows them (titlebars.lua adds them right to left).
  for (const [action, icon, label] of [
    ["tile", "\u{F05B2}", "Tile / float"],  // 󰖲 window-restore
    ["maximize", "\u{F05AF}", "Maximize"],      // 󰖯 window-maximize
    ["close", "\u{F05AD}", "Close"],          // 󰖭 window-close
  ]) {
    const button = document.createXULElement("toolbarbutton");
    button.className = "batou-hyprbar-button";
    button.setAttribute("action", action);
    button.setAttribute("label", icon);
    button.setAttribute("tooltiptext", label);
    button.addEventListener("command", () => run(action));
    box.append(button);
  }
  toolbar.append(box);
})();
