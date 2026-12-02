local mp = require 'mp'
local input = require 'mp.input'
local opts = require 'mp.options'
local utils = require 'mp.utils'

local o = {
    enable     = false,
    cover_size = 1536,
    meta_json  = "",
    duration   = 0,
}
opts.read_options(o, "audiomode")

local bar_ov = mp.create_osd_overlay("ass-events")
local ov = mp.create_osd_overlay("ass-events")
local was_enabled = false

local use_external_cover = false

--- @type {artists: string[] | string, titles: string[], album_name: string, cover_url: string | nil} | nil
local meta = nil

local function parse_meta()
    if o.meta_json == "" then meta = nil end

    local parsed = utils.parse_json(o.meta_json)

    if type(parsed) == "table" and next(parsed) ~= nil then
        meta = parsed
    end
end

--#region Metadata Overlay
local function set_osc_visibility(active)
    if active then
        mp.commandv("script-message", "osc-visibility", "never", "no-osd")
        mp.set_property_bool("osd-bar", false)
    else
        mp.commandv("script-message", "osc-visibility", "auto", "no-osd")
        mp.set_property_bool("osd-bar", true)
    end
end

local function update_meta()
    local current_chapter = (mp.get_property_native("chapter") or 0) + 1

    if current_chapter < 1 then
        current_chapter = 1
    end

    local max_chapter = mp.get_property_native("chapters") or 1

    local playlist_pos = mp.get_property_native("playlist-pos-1")
    local playlist_length = mp.get_property_native("playlist-count")

    local artist = ""
    local album = ""
    local title = ""

    if meta then
        album = meta.album_name

        if type(meta.artists) == "string" then
            ---@diagnostic disable-next-line: cast-local-type
            artist = meta.artists
        else
            artist = meta.artists[current_chapter]
        end

        title = meta.titles[current_chapter]
    else
        album = mp.get_property_osd("metadata/by-key/album") or ""

        artist = mp.get_property_osd("metadata/by-key/artist") or
            mp.get_property_osd("metadata/by-key/album_artist") or ""

        title = mp.get_property_osd("media-title") or ""

        if title:sub(1, 2) == "sr" then
            title = "Audio CD"
        end
    end

    local lines = {}

    if playlist_length > 1 then
        table.insert(lines, "{\\fs36}Track " .. playlist_pos .. " / " .. playlist_length)
    end
    if max_chapter > 1 then
        table.insert(lines,
            "{\\fs36}" .. (o.duration == 0 and "Chapter " or "Track ") .. current_chapter .. " / " .. max_chapter)
    end

    if max_chapter > 1 or playlist_length > 1 then
        table.insert(lines, "")
    end

    if artist ~= "" then
        table.insert(lines, "{\\fs36\\b1}" .. artist .. "{\\b0}")
    end
    if title ~= "" then
        table.insert(lines, "{\\fs48\\b1}" .. title .. "{\\b0}")
    end
    if album ~= "" then
        table.insert(lines, "{\\fs32\\c&HCCCCCC&}" .. album)
    end

    ov.data = "{\\an7\\pos(40,40)}" .. table.concat(lines, "\\N")
    ov:update()
end

local function setup_audio_visuals()
    if not o.enable then
        if was_enabled then
            set_osc_visibility(false)
            was_enabled = false
        end
        return
    end

    was_enabled = true
    set_osc_visibility(true)

    mp.set_property_number("panscan", 1.0)
end

local function apply_graph()
    local track_list = mp.get_property_native("track-list") or {}
    local video_count = 0
    for _, t in ipairs(track_list) do
        if t.type == "video" then
            video_count = video_count + 1
        end
    end

    local cover = 1
    local bg = 2
    if use_external_cover then
        cover = 2
        bg = 1
    end

    if video_count >= 2 then
        local graph = string.format(
            "[vid%d]scale=%d:%d:force_original_aspect_ratio=decrease[cov]; [vid%d][cov]overlay=(W-w)/2:(H-h)/2:shortest=1[vo]",
            cover, o.cover_size, o.cover_size, bg)
        mp.set_property("lavfi-complex", graph)
    else
        mp.set_property("lavfi-complex", "[vid1]null[vo]")
    end
end

local function on_file_loaded()
    update_meta()
    setup_audio_visuals()

    if meta and meta.cover_url then
        use_external_cover = true

        mp.commandv("video-add", meta.cover_url, "auto")
    end

    apply_graph()
end
--#endregion

-- triggered by main visiolite.lua
mp.add_key_binding(nil, "select-track", function()
    local chapters = {}
    local current_chapter = mp.get_property_native("chapter")

    for i = 1, mp.get_property_native("chapters") do
        if meta then
            chapters[i] = string.format("%d: %s – %s", i, meta.titles[i],
                type(meta.artists) == "string" and meta.artists or meta.artists[i])
        else
            chapters[i] = string.format("%d: Track %d", i, i)
        end
    end

    input.select({
        prompt = "Select a track:",
        items = chapters,
        default_item = current_chapter + 1,
        submit = function(chapter_index)
            mp.set_property("chapter", chapter_index - 1)
        end
    })
end)

--#region Custom Seekbar OSD
local function fmt_time(sec, duration)
    local fmt = math.max(sec, duration or 0) >= 3600 and "%H:%M:%S" or "%M:%S"
    return mp.format_time(sec, fmt)
end

local function ass_rect(w, h)
    w = math.max(1, math.floor(w))
    h = math.max(1, math.floor(h))
    return string.format("{\\p1}m 0 0 l %d 0 l %d %d l 0 %d{\\p0}", w, w, h, h)
end

local symbols = {
    pause = "\238\128\130",
    play = "\238\132\129",
    skip_back = "\238\132\132",
    skip_forw = "\238\132\133",
    waiting = "\238\128\134"
}

local seek_box = { x1 = 0, x2 = 0, y1 = 0, y2 = 0 }
local btn_boxes = {}

local function calc_duration(current_chapter, current_start_time)
    local max_chapter = mp.get_property_native("chapters") or 1

    if current_chapter == max_chapter - 1 then
        return o.duration - current_start_time
    else
        local next_start_time = mp.get_property_native("chapter-list/" .. current_chapter + 1 .. "/time") or 0
        return next_start_time - current_start_time
    end
end

local function render_bottom_bar()
    local global_pos = mp.get_property_native("playback-time") or 0

    local pos
    local duration
    if o.duration then
        local current_chapter = mp.get_property_native("chapter") or 0
        local current_start_time = mp.get_property_native("chapter-list/" .. current_chapter .. "/time") or 0

        pos = global_pos - current_start_time
        duration = calc_duration(current_chapter, current_start_time)
    else
        pos = global_pos
        duration = mp.get_property_native("duration") or 0
    end

    local dims = mp.get_property_native("osd-dimensions")
    if not dims then
        return
    end

    local sw = math.floor(dims.w)
    local sh = math.floor(dims.h)

    bar_ov.res_x = sw
    bar_ov.res_y = sh

    local scale = sh / 720

    local margin_bottom = math.floor(24 * scale)
    local bar_h = math.max(6, math.floor(24 * scale))
    local bar_w = math.floor(sw * (3 / 5))
    local bar_x = math.floor((sw - bar_w) / 2)
    local bar_y = sh - margin_bottom - bar_h

    local frac = 0
    if duration > 0 then
        frac = math.min(1, math.max(0, pos / duration))
    end
    local fill_w = math.floor(bar_w * frac)

    seek_box = {
        x1 = bar_x,
        x2 = bar_x + bar_w,
        y1 = bar_y - 10,
        y2 = bar_y + bar_h + 10,
    }

    local parts = {}

    local font_size = math.floor(48 * scale)

    -- 1. Seekbar Background
    table.insert(parts, string.format(
        "{\\an7\\pos(%d,%d)\\1c&H805050&\\1a&H70&\\bord0\\shad0}%s",
        bar_x, bar_y, ass_rect(bar_w, bar_h)
    ))

    -- 2. Seekbar Foreground (Progress)
    if fill_w > 0 then
        table.insert(parts, string.format(
            "{\\an7\\pos(%d,%d)\\1c&HFFFFFF&\\1a&H00&\\bord0\\shad0}%s",
            bar_x, bar_y, ass_rect(fill_w, bar_h)
        ))
    end

    -- 3. Elapsed Time Text
    local time_y = bar_y + math.floor(bar_h / 2)
    local elapsed_str = fmt_time(pos, duration)
    table.insert(parts, string.format(
        "{\\an6\\pos(%d,%d)\\fs%d\\1c&HFFFFFF&\\3c&H000000&\\shad0}%s",
        bar_x - 14, time_y, font_size, elapsed_str
    ))

    -- 4. Total Time
    local total_str = fmt_time(duration)
    table.insert(parts, string.format(
        "{\\an4\\pos(%d,%d)\\fs%d\\1c&HFFFFFF&\\3c&H000000&\\shad0}%s",
        bar_x + bar_w + 14, time_y, font_size, total_str
    ))

    -- 5. Buttons
    local left_x = math.floor(24 * scale)
    local step_x = math.floor(40 * scale)
    local btn_fs = math.max(14, math.floor(28 * scale))
    local btn_y = sh - margin_bottom - math.floor(bar_h / 2)

    local function draw_sym(x, sym)
        return string.format(
            "{\\an4\\pos(%d,%d)\\fnmpv-osd-symbols\\fs%d\\1c&HFFFFFF&\\3c&H000000&\\shad0}%s",
            x, btn_y, btn_fs, sym
        )
    end

    local main_sym = symbols.pause
    if mp.get_property_native("seeking") then
        main_sym = symbols.waiting
    elseif mp.get_property_native("pause") then
        main_sym = symbols.play
    end

    btn_boxes = {
        prev = { x1 = left_x - 6, x2 = left_x + 34, y1 = btn_y - 18, y2 = btn_y + 18, cmd = "cycle pause" },
        play = { x1 = left_x + 42, x2 = left_x + 82, y1 = btn_y - 18, y2 = btn_y + 18, cmd = "script-binding visiolite/playlist-chapter-prev" },
        next = { x1 = left_x + 90, x2 = left_x + 130, y1 = btn_y - 18, y2 = btn_y + 18, cmd = "script-binding visiolite/playlist-chapter-next" },
    }

    table.insert(parts, draw_sym(left_x, main_sym))
    table.insert(parts, draw_sym(left_x + step_x, symbols.skip_back))
    table.insert(parts, draw_sym(left_x + 2 * step_x, symbols.skip_forw))

    bar_ov.data = table.concat(parts, "\n")
    bar_ov:update()
end

local function in_box(mx, my, b)
    return mx >= b.x1 and mx <= b.x2 and my >= b.y1 and my <= b.y2
end

local function handle_mouse_click()
    local pos = mp.get_property_native("mouse-pos")
    if not pos then return false end
    local mx, my = pos.x, pos.y

    -- Seekbar
    if in_box(mx, my, seek_box) then
        local w = math.max(1, seek_box.x2 - seek_box.x1)
        local ratio = math.min(1, math.max(0, (mx - seek_box.x1) / w))

        if o.duration then
            local current_chapter = mp.get_property_native("chapter") or 0
            local current_start_time = mp.get_property_native("chapter-list/" .. current_chapter .. "/time") or 0

            local duration = calc_duration(current_chapter, current_start_time)
            mp.set_property_number("playback-time", current_start_time + duration * ratio)
        else
            mp.set_property_number("percent-pos", 100 * ratio)
        end
        return true
    end

    -- Buttons
    for key, b in pairs(btn_boxes) do
        if in_box(mx, my, b) then
            mp.command(b.cmd)
            return true
        end
    end

    return false
end

local click_bound = false

local function set_bar_click_active(active)
    if active and not click_bound then
        mp.add_forced_key_binding("MOUSE_BTN0", "custom-bar-click", function()
            if not handle_mouse_click() then
                mp.remove_key_binding("custom-bar-click")
                click_bound = false
                mp.commandv("keypress", "MOUSE_BTN0")
            end
        end)
        click_bound = true
    elseif not active and click_bound then
        mp.remove_key_binding("custom-bar-click")
        click_bound = false
    end
end

local function handle_mouse_movement(_, pos)
    if not pos then
        set_bar_click_active(false)
        return
    end
    local over_bar = in_box(pos.x, pos.y, seek_box)
    if not over_bar then
        for _, b in pairs(btn_boxes) do
            if in_box(pos.x, pos.y, b) then
                over_bar = true
                break
            end
        end
    end
    set_bar_click_active(over_bar)
end
--#endregion

if o.enable then
    parse_meta()

    if not meta then
        mp.observe_property("media-title", "string", update_meta)
        mp.observe_property("metadata/by-key/artist", "string", update_meta)
        mp.observe_property("metadata/by-key/album", "string", update_meta)
    end

    mp.observe_property("playlist-count", "native", update_meta)
    mp.observe_property("chapters", "native", update_meta)
    mp.observe_property("playlist-pos-1", "native", update_meta)
    mp.observe_property("chapter", "native", update_meta)

    mp.add_hook("on_preloaded", 50, on_file_loaded)

    -- Custom Seekbar
    mp.observe_property("osd-dimensions", "native", render_bottom_bar)
    mp.observe_property("duration", "native", render_bottom_bar)
    mp.observe_property("playback-time", "native", render_bottom_bar)
    mp.observe_property("pause", "native", render_bottom_bar)
    mp.observe_property("seeking", "native", render_bottom_bar)
    mp.observe_property("mouse-pos", "native", handle_mouse_movement)
    mp.register_event("file-loaded", render_bottom_bar)
end

mp.register_event("shutdown", function()
    if was_enabled then
        set_osc_visibility(false)
    end
end)
