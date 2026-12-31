--[[
    Threshold v0.2.3

    Zone-line markers only: a row of small shaded sphere dots along each zone transition
    in the current zone, hugging the terrain. No labels, signs, schedules
    or other extras.

    Data: zones_data.lua / terrain_heights.lua / supplemental_zones.lua
    from SQLCommit's ZoneLines (Ashita), MIT licensed -- see
    LICENSE-ZoneLines.txt. Rendering: ffxi_world_draw (Genoxd), 0BSD --
    see LICENSE-worlddraw.txt and libs/.

    Commands (//thr is the short alias; //th belongs to TreasureHunter):
        //threshold            toggle markers on/off
        //threshold on|off     show / hide markers
        //threshold status     zone, line and dot counts, library version
        //threshold redraw     rebuild markers for the current zone
        //threshold color      show current colour and choices
        //threshold color <name|RRGGBB>
                               set marker colour (saved, all clients)
        //threshold here       test ring + pillar at your feet (DLL check)
        //threshold help       this list
]]

_addon.name = 'threshold'
_addon.author = 'Bruno'
_addon.version = '0.2.3'
_addon.commands = {'threshold', 'thr'}

local wd = require('libs.worlddraw')
local draw = wd.new('threshold')

-- Tuning -------------------------------------------------------------------

local DOT_SPACING = 0.6     -- yalms between dots
local DOT_SIZE    = 0.13    -- round marker diameter
local HOVER       = 0.35    -- dot centre height above ground
local MAX_DOTS    = 500     -- per line
-- Marker colour: dot.png is greyscale, so the tint can be any colour.
-- Presets plus custom RRGGBB hex via //threshold color; choice is saved to
-- %TEMP%\threshold_settings.txt, shared by every client (others pick
-- it up within a few seconds, no reload needed). TEMP, not the addon
-- folder: Windower often lives under Program Files, where the game
-- cannot create data/settings.txt, which silently broke saving/sync.
local COLOR_PRESETS = {
    {name = 'red',    hex = 'FF5A5A'},
    {name = 'orange', hex = 'FF9F43'},
    {name = 'yellow', hex = 'FFE14D'},
    {name = 'green',  hex = '5AFF7A'},
    {name = 'cyan',   hex = '4DE8FF'},
    {name = 'blue',   hex = '5A8CFF'},
    {name = 'purple', hex = 'B45AFF'},
    {name = 'pink',   hex = 'FF5AC8'},
    {name = 'white',  hex = 'FFFFFF'},
}
local COLOR_ALIASES = {lightred = 'red', magenta = 'pink',
    grey = 'BFBFBF', gray = 'BFBFBF'}
local color_name = 'red'
local color_hex = 'FF5A5A'
local color_value = 0xFFFF5A5A

local function parse_color(arg)
    if not arg then return nil end
    arg = arg:lower():gsub('^#', '')
    for _, preset in ipairs(COLOR_PRESETS) do
        if arg == preset.name then return preset.name, preset.hex end
    end
    local alias = COLOR_ALIASES[arg]
    if alias then
        if #alias == 6 then return arg, alias end
        return parse_color(alias)
    end
    if arg:match('^%x%x%x%x%x%x$') then
        return 'custom', arg:upper()
    end
    return nil
end

local function set_color(name, hex)
    color_name, color_hex = name, hex
    color_value = 0xFF000000 + tonumber(hex, 16)
end

local function settings_path()
    local temp = os.getenv('TEMP') or os.getenv('TMP')
    if temp and temp ~= '' then
        return temp .. '\\threshold_settings.txt'
    end
    return windower.addon_path .. 'data/settings.txt'
end

local function legacy_settings_path()
    return windower.addon_path .. 'data/settings.txt'
end

local function load_settings()
    local f = io.open(settings_path(), 'r')
        or io.open(legacy_settings_path(), 'r')
    if not f then return false end
    local name, hex
    for line in f:lines() do
        local k, v = line:match('^%s*([%w_]+)%s*=%s*(%S+)%s*$')
        if k == 'color' then hex = v
        elseif k == 'color_name' then name = v end
    end
    f:close()
    local parsed_name, parsed_hex = parse_color(hex)
    if not parsed_hex then return false end
    -- Keep a saved preset name only if it still matches the hex.
    if name then
        local n, h = parse_color(name)
        if h == parsed_hex then parsed_name = n end
    end
    if parsed_hex == color_hex and parsed_name == color_name then
        return false
    end
    set_color(parsed_name, parsed_hex)
    return true
end

local function save_settings()
    local f = io.open(settings_path(), 'w')
    if not f then
        if windower.create_dir then
            pcall(windower.create_dir, windower.addon_path .. 'data')
        end
        f = io.open(legacy_settings_path(), 'w')
    end
    if not f then return false end
    f:write('-- Threshold settings (shared by all clients)\n')
    f:write('color_name=' .. color_name .. '\n')
    f:write('color=' .. color_hex .. '\n')
    f:close()
    return true
end

load_settings()

local DOT_TEXTURE = draw:load_texture(windower.addon_path .. 'dot.png')
local MAX_GRADIENT = 0.9    -- max terrain rise per yalm before flattening

-- Built-in per-line tweaks from upstream ZoneLines (data.lua), MIT.
local OVERRIDES = {
    ['846018170']  = { trim = 1.5 },
    ['846083706']  = { trim = 1.3 },
    ['846214778']  = { height = 0.5 },
    ['846737530']  = { trim = 0.1, flatten = 0.1, height = 4.1 },
    ['812529274']  = { trim = 1.7 },
    ['813119098']  = { trim = 2.9 },
    ['879572602']  = { trim = 0.4 },
    ['879769210']  = { trim = 4.9 },
    ['946287482']  = { trim = 4.5 },
    ['946287738']  = { height = 0.5 },
    ['1634088570'] = { hide = true },
    ['1634153338'] = { trim = 3.9, flatten = 0.1 },
    ['1869770106'] = { trim = 3.7 },
    ['1936878970'] = { trim = 3.7 },
    ['1970433402'] = { trim = 3.7 },
    ['923901']     = { pole_height = 1.7 },
    ['924201']     = { pole_height = 1.7 },
}

-- DAT entries to skip (upstream data.lua).
local SKIP = {
    [243] = { zmrm = true },  -- Ru'Lude Gardens Mog House
}

-- Data ---------------------------------------------------------------------
-- Native data coords: x east, y height (down positive), z north.
-- Windower/worlddraw coords: x east, y north, z height (down positive).
-- So native (x, y, z) -> worlddraw (x, z, y).

local zones, terrain, supplemental
do
    local path = windower.addon_path
    local ok, z = pcall(dofile, path .. 'zones_data.lua')
    zones = ok and z or {}
    local ok2, t = pcall(dofile, path .. 'terrain_heights.lua')
    terrain = ok2 and t or {}
    local ok3, s = pcall(dofile, path .. 'supplemental_zones.lua')
    supplemental = ok3 and s or {}

    -- Attach terrain heights to DAT entries before any filtering/merging,
    -- so indices stay aligned.
    for zone_id, entries in pairs(zones) do
        local zt = terrain[zone_id]
        for i, entry in ipairs(entries) do
            if zt and zt[i] then
                entry.heights = zt[i]
            end
        end
    end
end

local function zone_entries(zone_id)
    local out = {}
    local skip = SKIP[zone_id]
    for _, entry in ipairs(zones[zone_id] or {}) do
        if not (skip and skip[entry.ident]) then
            out[#out + 1] = entry
        end
    end
    for _, entry in ipairs(supplemental[zone_id] or {}) do
        out[#out + 1] = entry
    end
    return out
end

-- Geometry -----------------------------------------------------------------

-- Which side of the box the player is on, for edge + height selection.
-- Player given in native coords (px east, pz north).
local function depth_sign(entry, px, pz)
    local cr = math.cos(-(entry.ry or 0))
    local sr = math.sin(-(entry.ry or 0))
    local dx, dz = px - entry.x, pz - entry.z
    local lx = dx * cr + dz * sr
    local lz = -dx * sr + dz * cr
    if (entry.sx or 0) >= (entry.sz or 0) then
        return lz >= 0 and 1 or -1, cr, sr
    else
        return lx >= 0 and 1 or -1, cr, sr
    end
end

-- Dot positions for one curtain line, native coords {x, y(height), z}.
local function curtain_dots(entry, sign, cr, sr, ovr)
    local along_x = (entry.sx or 0) >= (entry.sz or 0)
    local wall_half = (along_x and entry.sx or entry.sz) / 2
    local depth_half = (along_x and entry.sz or entry.sx) / 2
    local depth_offset = sign * depth_half
    local wall_len = wall_half * 2

    local num_dots = math.max(2, math.floor(wall_len / DOT_SPACING) + 1)
    if num_dots > MAX_DOTS then num_dots = MAX_DOTS end

    local synth_ground = entry.y + (entry.sy or 10) / 2 - 2

    local th
    if entry.heights then
        th = sign >= 0 and entry.heights.pos_heights
            or entry.heights.neg_heights or entry.heights.pos_heights
    end
    local th_n = th and #th or 0

    local col_start, col_end = 0, num_dots - 1
    local trim_yalms = ovr.trim or 0
    if trim_yalms > 0 and wall_len > 4.0 then
        local trim = math.min(trim_yalms, (wall_len - 4.0) / 2)
        local t_trim = trim / wall_len
        col_start = math.ceil(t_trim * math.max(1, num_dots - 1))
        col_end = math.floor((1.0 - t_trim) * math.max(1, num_dots - 1))
    end

    local dots = {}
    for col = col_start, col_end do
        local t = col / math.max(1, num_dots - 1)
        local wall_pos = -wall_half + wall_len * t
        local lx, lz
        if along_x then lx, lz = wall_pos, depth_offset
        else lx, lz = depth_offset, wall_pos end
        local wx = entry.x + lx * cr - lz * sr
        local wz = entry.z + lx * sr + lz * cr

        local ground
        if th_n >= 2 then
            local th_t = t * (th_n - 1)
            local lo = math.floor(th_t) + 1
            local hi = math.min(lo + 1, th_n)
            local frac = th_t - (lo - 1)
            local h_lo, h_hi = th[lo], th[hi]
            if type(h_lo) == 'number' and type(h_hi) == 'number' then
                ground = h_lo + (h_hi - h_lo) * frac
            elseif type(h_lo) == 'number' then
                ground = h_lo
            elseif type(h_hi) == 'number' then
                ground = h_hi
            end
        end
        if ground == nil and th_n < 2 then
            ground = synth_ground
        end
        if ground ~= nil then
            dots[#dots + 1] = { x = wx, y = ground, z = wz }
        end
    end

    -- Auto-flatten near-flat terrain, then smooth (upstream behaviour).
    local n = #dots
    if n >= 2 then
        local min_y, max_y = dots[1].y, dots[1].y
        for i = 2, n do
            if dots[i].y < min_y then min_y = dots[i].y end
            if dots[i].y > max_y then max_y = dots[i].y end
        end
        if max_y - min_y < 1.5 then
            local mid = min_y + (max_y - min_y) / 2
            for i = 1, n do dots[i].y = mid end
        end
    end
    if n >= 3 then
        for _ = 1, 3 do
            local prev = dots[1].y
            for i = 2, n - 1 do
                local curr = dots[i].y
                dots[i].y = prev * 0.25 + curr * 0.5 + dots[i + 1].y * 0.25
                prev = curr
            end
        end
        -- Flatten steep runs away from centre so dots do not spike.
        local gradient = (ovr.flatten and ovr.flatten > 0) and ovr.flatten or MAX_GRADIENT
        local center = math.floor(n / 2) + 1
        local threshold = gradient * DOT_SPACING
        local max_dev = gradient * 3
        local center_y = dots[center].y
        for i = center + 1, n do
            if math.abs(dots[i].y - dots[i - 1].y) > threshold
                or math.abs(dots[i].y - center_y) > max_dev then
                local flat = dots[i - 1].y
                for j = i, n do dots[j].y = flat end
                break
            end
        end
        for i = center - 1, 1, -1 do
            if math.abs(dots[i].y - dots[i + 1].y) > threshold
                or math.abs(dots[i].y - center_y) > max_dev then
                local flat = dots[i + 1].y
                for j = i, 1, -1 do dots[j].y = flat end
                break
            end
        end
    end

    local h_offset = ovr.height or 0
    if h_offset ~= 0 then
        for i = 1, n do dots[i].y = dots[i].y - h_offset end
    end

    return dots
end

local function is_curtain(entry)
    if not entry.sx or not entry.sz or entry.sx <= 0 or entry.sz <= 0 then
        return false
    end
    if entry.shape == 'circle' then return false end
    -- Square boxes are area triggers, not lines.
    local lo = math.min(entry.sx, entry.sz)
    local hi = math.max(entry.sx, entry.sz)
    if lo / hi > 0.6 and hi > 20 then return false end
    return true
end

-- State --------------------------------------------------------------------

local enabled = true
local current_zone = nil
local pending_rebuild = true
local last_lines, last_dots = 0, 0
local built_signs = {}   -- rect_id -> depth sign used at build time
local last_check = 0
local last_settings_check = 0

local function player_native()
    local me = windower.ffxi.get_mob_by_target('me')
    if not me then return nil end
    -- Windower (x east, y north, z down) -> native (x, z north)
    return me.x, me.y
end

local function rebuild()
    local info = windower.ffxi.get_info()
    local zone_id = info and info.zone
    if not zone_id then return end
    local px, pz = player_native()
    if not px then
        pending_rebuild = true
        return
    end
    pending_rebuild = false
    current_zone = zone_id
    built_signs = {}
    last_lines, last_dots = 0, 0

    if not enabled then
        draw:clear()
        return
    end

    draw:begin()
    for _, entry in ipairs(zone_entries(zone_id)) do
        local ovr = OVERRIDES[tostring(entry.rect_id)] or {}
        if not ovr.hide then
            if is_curtain(entry) then
                local sign, cr, sr = depth_sign(entry, px, pz)
                built_signs[entry.rect_id] = sign
                local dots = curtain_dots(entry, sign, cr, sr, ovr)
                for _, d in ipairs(dots) do
                    -- native (x, y=height, z=north) -> worlddraw (x, y=north, z=height)
                    if DOT_TEXTURE then
                        draw:billboard(d.x, d.z, d.y - HOVER,
                            DOT_SIZE, DOT_SIZE, DOT_TEXTURE, color_value)
                    else
                        draw:pillar(d.x, d.z, d.y - HOVER + DOT_SIZE / 2,
                            DOT_SIZE, DOT_SIZE, color_value)
                    end
                end
                if #dots > 0 then
                    last_lines = last_lines + 1
                    last_dots = last_dots + #dots
                end
            elseif entry.shape == 'circle' then
                local r = math.max(entry.sx or 4, entry.sz or 4) / 2
                local ground = entry.y + (entry.sy or 2) / 2
                draw:ring(entry.x, entry.z, ground - HOVER + 0.11, r, 0.22, color_value)
                local pole_h = ovr.pole_height or 0
                if pole_h > 0 then
                    draw:pillar(entry.x, entry.z, ground - pole_h,
                        0.12, pole_h, color_value)
                end
                last_lines = last_lines + 1
                last_dots = last_dots + 1
            end
        end
    end
    draw:commit()
end

local function chat(msg)
    windower.add_to_chat(207, '[threshold] ' .. msg)
end

-- Events -------------------------------------------------------------------

windower.register_event('load', 'login', function()
    pending_rebuild = true
end)

windower.register_event('zone change', function()
    pending_rebuild = true
    draw:clear()
end)

-- Rebuild once the player exists after zoning; afterwards, once a second,
-- check whether the player crossed to the other side of a nearby line
-- (its dots belong on the facing edge) and rebuild only if one flipped.
windower.register_event('prerender', function()
    if pending_rebuild then
        rebuild()
        return
    end
    if not enabled or not current_zone then return end
    local now = os.clock()
    if now - last_check < 1.0 then return end
    last_check = now
    -- Another client may have changed the colour; pick it up live.
    if now - last_settings_check >= 5.0 then
        last_settings_check = now
        local ok, changed = pcall(load_settings)
        if ok and changed then
            rebuild()
            return
        end
    end
    local px, pz = player_native()
    if not px then return end
    for _, entry in ipairs(zone_entries(current_zone)) do
        local built = built_signs[entry.rect_id]
        if built then
            local dx, dz = px - entry.x, pz - entry.z
            if dx * dx + dz * dz < 60 * 60 then
                local sign = depth_sign(entry, px, pz)
                if sign ~= built then
                    rebuild()
                    return
                end
            end
        end
    end
end)

windower.register_event('addon command', function(cmd, arg)
    cmd = (cmd or ''):lower()
    if cmd == '' or cmd == 'toggle' then
        enabled = not enabled
        chat('markers ' .. (enabled and 'on' or 'off'))
        rebuild()
    elseif cmd == 'on' then
        enabled = true
        chat('markers on')
        rebuild()
    elseif cmd == 'off' then
        enabled = false
        chat('markers off')
        draw:clear()
    elseif cmd == 'color' or cmd == 'colour' then
        if not arg or arg:lower() == 'list' then
            local names = {}
            for _, preset in ipairs(COLOR_PRESETS) do
                names[#names + 1] = preset.name
            end
            chat(string.format('color %s (#%s) - choices: %s, or RRGGBB hex',
                color_name, color_hex, table.concat(names, ' ')))
        else
            local name, hex = parse_color(arg)
            if not hex then
                chat('unknown color "' .. arg .. '" - //thr color lists choices')
            else
                set_color(name, hex)
                local saved = save_settings()
                rebuild()
                chat(string.format('color %s (#%s)%s', color_name, color_hex,
                    saved and '' or ' (could not save settings)'))
            end
        end
    elseif cmd == 'redraw' then
        rebuild()
        chat(string.format('redrawn: zone %s, %d lines, %d dots',
            tostring(current_zone), last_lines, last_dots))
    elseif cmd == 'status' then
        local info = windower.ffxi.get_info()
        chat(string.format('%s, zone %s, %d lines, %d dots, color %s (#%s), %s',
            enabled and 'on' or 'off', tostring(info and info.zone),
            last_lines, last_dots, color_name, color_hex, wd.version()))
        local err = draw:last_error()
        if err then chat('last error: ' .. err) end
    elseif cmd == 'here' then
        local me = windower.ffxi.get_mob_by_target('me')
        if me then
            draw:begin()
            draw:ring(me.x, me.y, me.z, 2.0, 0.25, 0xFFFFAA00)
            draw:pillar(me.x, me.y, me.z, 0.15, 3.0, 0xFF00FFFF)
            draw:commit()
            chat('test marker at your feet - //thr redraw restores markers')
        else
            chat('no player position yet')
        end
    elseif cmd == 'help' then
        chat('//threshold (or //thr) toggle | on | off | color [name|RRGGBB] | status | redraw | here')
    else
        chat('unknown command - //thr help')
    end
end)
