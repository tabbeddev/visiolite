local mp = require 'mp'
local input = require 'mp.input'
local opts = require 'mp.options'

local o = {
    support_eject = false
}
opts.read_options(o, "visiolite")

local audioO = {
    enable = false,
    meta_json = ""
}
opts.read_options(audioO, "audiomode")

---@param menu [string,string,boolean][]
local function showNormalMenu(menu)
    local labels = {}
    local commands = {}

    for _, entry in ipairs(menu) do
        if entry[3] then
            table.insert(labels, entry[1])
            table.insert(commands, entry[2])
        end
    end

    input.select({
        items = labels,
        keep_open = true,
        submit = function(i)
            mp.command(commands[i])
        end,
    })
end

mp.add_key_binding(nil, "eject", function()
    print("%%eject%%")
    mp.command("quit")
end)

mp.add_key_binding(nil, "menu", function()
    local sub_track_count = 0
    local audio_track_count = 0
    local video_track_count = 0

    for _, track in pairs(mp.get_property_native("track-list")) do
        if track.type == "sub" then
            sub_track_count = sub_track_count + 1
        elseif track.type == "audio" then
            audio_track_count = audio_track_count + 1
        elseif track.type == "video" then
            video_track_count = video_track_count + 1
        end
    end

    local chapters = mp.get_property_native("chapters") or 0

    local menu = {
        { "Subtitles",           "script-binding select/select-sid",      sub_track_count > 0 },
        -- Yes technically it is not only language, but it almost always is
        -- If you want to cry, there's the corner ->
        { "Audio Language",      "script-binding select/select-aid",      audio_track_count > 1 },
        { "Video tracks",        "script-binding select/select-vid",      video_track_count > 1 and not audioO.enable },
        { "Chapters",            "script-binding select/select-chapter",  chapters > 1 and audioO.meta_json == "" },
        { "Tracks",              "script-binding audio/select-track",     chapters > 1 and audioO.meta_json ~= "" },
        { "Playlist",            "script-binding select/select-playlist", mp.get_property_native("playlist-count") > 1 },
        { "More options",        "script-binding select/menu",            true },
        { "Exit",                "quit",                                  true },
        { "Exit and eject Disc", "script-binding visiolite/eject",        o.support_eject }
    }

    showNormalMenu(menu)
end)

mp.add_key_binding(nil, "playlist-chapter-prev", function()
    local chapters = mp.get_property_native("chapters") or 0
    if chapters > 1 then
        mp.command("no-osd add chapter -1")
    else
        mp.command("playlist-prev")
    end
end)

mp.add_key_binding(nil, "playlist-chapter-next", function()
    local chapters = mp.get_property_native("chapters") or 0
    if chapters > 1 then
        mp.command("no-osd add chapter 1")
    else
        mp.command("playlist-next")
    end
end)
