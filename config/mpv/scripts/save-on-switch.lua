-- save-position-on-quit only applies when quitting. This script also saves the
-- position when switching files in a playlist. For files that are almost
-- finished the saved position is deleted, so they start from the beginning.
mp.add_hook("on_unload", 50, function()
    if not mp.get_property_bool("save-position-on-quit") then return end
    local remaining = mp.get_property_number("time-remaining")
    if remaining and remaining > 2 then
        mp.commandv("write-watch-later-config")
    else
        mp.commandv("delete-watch-later-config")
    end
end)
