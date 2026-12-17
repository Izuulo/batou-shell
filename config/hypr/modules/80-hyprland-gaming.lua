-- Games: tearing (immediate presentation) and direct scanout for fullscreen games.
hl.config({ render = { direct_scanout = 2 } }) -- 2 = only fullscreen windows with content type "game"
hl.window_rule({
  name  = "games-immediate",
  match = { class = "^(steam_app_.*|gamescope)$" },
  immediate = true,
})
