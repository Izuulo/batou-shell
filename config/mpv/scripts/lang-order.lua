-- mpv prefers external tracks over alang/slang. This script enforces the
-- language order when a file loads, also against external files.
-- External tracks without a language tag are left alone.
local function pick(kind, langs_prop, track_prop)
    local current = mp.get_property_native("current-tracks/" .. kind)
    if not current or (current.external and not current.lang) then return end

    local tracks = mp.get_property_native("track-list")
    for _, want in ipairs(mp.get_property_native(langs_prop)) do
        for _, t in ipairs(tracks) do
            local lang = t.lang and t.lang:lower():match("^[^-_]+")
            if t.type == kind and lang == want then
                if t.id ~= current.id then mp.set_property_number(track_prop, t.id) end
                return
            end
        end
    end
end

mp.register_event("file-loaded", function()
    pick("audio", "alang", "aid")
    pick("sub", "slang", "sid")
end)
