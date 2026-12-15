// Firefox autoconfig (first line must be a comment). Registers ~/.config/mozilla/firefox/batou-chrome
// as chrome://batou-chrome/ and runs its autoconfig.js (loads titlebar.uc.js = hyprbar buttons in the tab bar).
try {
  const { Services } = globalThis.Services ? globalThis : ChromeUtils.importESModule("resource://gre/modules/Services.sys.mjs");
  const dir = Services.dirsvc.get("Home", Ci.nsIFile);
  for (const part of [".config", "mozilla", "firefox", "batou-chrome"]) dir.append(part);
  const manifest = dir.clone();
  manifest.append("chrome.manifest");
  if (manifest.exists()) {
    Components.manager.QueryInterface(Ci.nsIComponentRegistrar).autoRegister(manifest);
    Services.scriptloader.loadSubScript("chrome://batou-chrome/content/autoconfig.js", this, "UTF-8");
  }
} catch (e) {
  Components.utils.reportError("batou-chrome config.js: " + e);
}
