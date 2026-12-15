// Run by /usr/lib/firefox/config.js (Firefox autoconfig, enabled in
// /usr/lib/firefox/defaults/pref/autoconfig.js) at every Firefox start, for all
// profiles: loads titlebar.uc.js (the hyprbars buttons) into each browser
// window. Not in safe mode.
if (!Services.appinfo.inSafeMode) {
  Services.obs.addObserver({
    observe(window) {
      window.addEventListener("DOMContentLoaded", () => {
        if (window.location.href !== "chrome://browser/content/browser.xhtml") return;
        try {
          Services.scriptloader.loadSubScript("chrome://batou-chrome/content/titlebar.uc.js", window, "UTF-8");
        } catch (e) {
          Components.utils.reportError("batou-chrome titlebar: " + e);
        }
      }, { once: true });
    },
  }, "chrome-document-global-created");
}
