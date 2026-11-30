
-- ===== S7 FOOD MOD v1.2 (singleplayer only) =====
-- Appended to the Local.lua map script. Ctrl+Shift+G toggles food markers.
-- Every base building with a food setting gets an icon: plain food = plain icon, fancy food = fancy icon,
-- no food = no icon. Base buildings: Residence, Noble Residence, Farm, Lodge, Mountain Shelter.
-- Workshops have no food setting of their own; they use the setting of the base building they are attached to.
-- Stock section: current stock of plain food (Bread + Fish) and fancy food (Meat), summed from the game's
-- top bar numbers (LogicStats.GetGoodCount), and the real change over the last 30 s, 1 min and 3 min of game time
-- (stock now minus stock then; shorter while data is collected after the panel is turned on).
do
    local ICON_Z = 700               -- icon height above the building position (world units)
    local RESCAN_MS = 500            -- live update interval while the markers are on
    local TEXT_X, TEXT_Y = 115, 18   -- text box position in screen pixels (right of the book button)

    -- display order and labels of the base building types (Data.Groups names)
    local TYPES = {
        { group = "Residence",      label = "Residence" },
        { group = "NobleResidence", label = "Noble Residence" },
        { group = "Farm",           label = "Farm" },
        { group = "Lodge",          label = "Lodge" },
        { group = "Shelter",        label = "Mountain Shelter" },
    }
    -- stock rows: plain food = Bread + Fish, fancy food = Meat (profiles\goods.lua: DeclarePlainFood / DeclareFancyFood)
    local STOCK = {
        { key = "plain", label = "Plain", icon = "PlainFood", goods = { "Bread", "Fish" } },
        { key = "fancy", label = "Fancy", icon = "FancyFood", goods = { "Meat" } },
    }
    local START_DELAY_MS = 2000                    -- wait after the loading screen is gone before doing anything
    -- change columns: stock now minus stock W game seconds ago; until W seconds of data exist, the oldest
    -- sample is used and the header shows the real time span
    local WINDOWS = { { sec = 30, label = "30 s" }, { sec = 60, label = "1 min" }, { sec = 180, label = "3 min" } }
    local MIN_SPAN = 5                           -- show a change only after this many game seconds of data

    local G = _G
    local function g(n) return rawget(G, n) end   -- _G is protected: reading a missing global would throw
    local S = { frame = nil, bg = nil, widgets = {}, sig = nil, on = false, marks = {}, bound = false, err = nil,
                timer = 0, lastScan = -1e9, counts = nil, info = "", step = "start", busy = false, dead = false,
                logged = {}, useCo = false,
                stockSec = nil,      -- game second of the newest sample
                samples = {},        -- { t = game second, s = { plain = n, fancy = n } }, oldest first, at most 3 min
                stockNow = {},
                readyAt = nil }      -- real time (ms) from which the mod may work after a loading screen

    -- diagnostics go to the game log (Documents\THE SETTLERS 7 - History Edition\Logfiles) via Game.Write
    local UIt = rawget(G, "UI")
    local Gm = rawget(G, "Game")
    local wlog = type(Gm) == "table" and rawget(Gm, "Write") or nil
    local function log(t)
        if wlog then wlog("FOODMOD " .. t .. "\n") end
    end
    local function logOnce(t)   -- logs a step the first time it is reached; the last one shows where an error stopped
        if not S.logged[t] then S.logged[t] = true; log("step " .. t) end
    end
    local function step(t) S.step = t; logOnce(t) end

    -- calling pcall throws in this game, so errors are caught with a coroutine (enabled by the self-test below)
    local co = rawget(G, "coroutine")
    local cocreate = type(co) == "table" and rawget(co, "create") or nil
    local coresume = type(co) == "table" and rawget(co, "resume") or nil
    local function ty(n) return type(rawget(G, n)) end
    log("load v1.2 desktop=" .. ty("desktop") .. " frame=" .. ty("frame") .. " label=" .. ty("label") ..
        " scw=" .. ty("streetConnectionWarnings") .. " loadingScreen=" .. ty("loadingScreen") ..
        " game=" .. ty("game") .. " Data=" .. ty("Data") .. " UI=" .. type(UIt))

    local function isMP()
        local gm = g("game")
        return gm ~= nil and rawget(gm, "isMultiplayerGame") == true
    end

    -- Panel in the top left: a header line and, while ON, one row per building type that has food set:
    -- name | plain icon + count | fancy icon + count, in aligned columns on a semi-transparent black box.
    -- Text markup: {outline}, {color:#RRGGBBAA} (colors as in the game's core.lua color table).
    local C = { gold = "{color:#FFD383FF}", white = "{color:#FFFFFFFF}", gray = "{color:#AAAAAAFF}",
                green = "{color:#BBFF55FF}", red = "{color:#FF5555FF}" }
    local PAD, ICON, GAP = 8, 20, 4   -- box padding, small icon size, gap between icon and number (pixels)

    local function addLabel(x, y, text)
        local l = g("label").create(S.frame, { x = x, y = y }, "{outline}" .. text, g("font") and g("font").tiny or nil)
        S.widgets[#S.widgets + 1] = l
        local w, h = g("ui").getSize(l)
        return l, w, h
    end

    local function addIcon(x, y, good)
        local icf, A = g("iconFactory"), g("UI").Anchor
        local img = g("image").create(S.frame, { x = x, y = y }, icf.getGoodTexture(good, icf.textureKeys.small),
                                      A.Top, A.Left, false)
        g("ui").setSize(img, ICON, ICON)
        S.widgets[#S.widgets + 1] = img
    end

    -- Change over a window: stock now minus the sample w.sec game seconds ago (or the oldest sample while
    -- less data exists). Returns the change per good and the real span in game seconds, or nil (too little data).
    local function windowChange(w)
        local n = #S.samples
        if n == 0 then return nil end
        local newest = S.samples[n].t
        local base = S.samples[1]   -- oldest sample while less than w.sec of data exists
        for i = n, 1, -1 do         -- newest sample that is at least w.sec old (seconds can be skipped at high speed)
            if S.samples[i].t <= newest - w.sec then base = S.samples[i]; break end
        end
        local span = newest - base.t
        if span < MIN_SPAN then return nil end
        local d = {}
        for _, c in ipairs(STOCK) do d[c.key] = (S.stockNow[c.key] or base.s[c.key]) - base.s[c.key] end
        return d, span
    end

    local function windowHeader(w, span)
        if span and span < w.sec then
            return "last " .. g("math").floor(span / 60) .. ":" .. g("string").format("%02d", span % 60)
        end
        return "last " .. w.label
    end

    local function render()
        if not S.frame then return end
        local rows = {}
        if S.on and S.counts then
            for _, tp in ipairs(TYPES) do
                local c = S.counts[tp.group]
                if c and c.plain + c.fancy > 0 then rows[#rows + 1] = { tp.label, c.plain, c.fancy } end
            end
        end
        -- rebuild the widgets only when the content changed
        local sig = (S.on and "1" or "0") .. (S.bound and "b" or "") .. (S.err or "") .. S.info .. (S.counts and "c" or "")
        for _, r in ipairs(rows) do sig = sig .. "|" .. r[1] .. r[2] .. "/" .. r[3] end
        local changes = {}
        if S.on then
            for wi, w in ipairs(WINDOWS) do
                local d, span = windowChange(w)
                changes[wi] = { d = d, header = windowHeader(w, span) }
                sig = sig .. "|" .. changes[wi].header
            end
            for _, c in ipairs(STOCK) do
                local k = c.key
                sig = sig .. "|" .. k .. (S.stockNow[k] or "?")
                for wi = 1, #WINDOWS do sig = sig .. "/" .. (changes[wi].d and changes[wi].d[k] or "c") end
            end
        end
        if sig == S.sig then return end
        S.sig = sig
        local ui, D = g("ui"), g("Data")
        for _, w in ipairs(S.widgets) do ui.destroyWidget(w) end
        S.widgets = {}

        local x0, y = TEXT_X, TEXT_Y
        local _, right, h = addLabel(x0, y, C.gold .. "Food  " .. (S.on and (C.green .. "ON") or (C.gray .. "OFF")) ..
                                     C.gray .. "   Ctrl+Shift+G" .. (S.bound and "" or "  (key not ready)"))
        right = x0 + right
        y = y + h + 4
        if S.on and S.counts and #rows == 0 then
            local _, w, hh = addLabel(x0, y, C.gray .. "no buildings with food set")
            if x0 + w > right then right = x0 + w end
            y = y + hh + 4
        end
        if #rows > 0 then
            local ROW = ICON + 2
            local nameW = 0
            for i, r in ipairs(rows) do
                local _, w = addLabel(x0, y + (i - 1) * ROW + 2, C.white .. r[1])
                if w > nameW then nameW = w end
            end
            local col1 = x0 + nameW + 14
            local numW = 0
            for i, r in ipairs(rows) do
                local ry = y + (i - 1) * ROW
                addIcon(col1, ry, D.Goods.PlainFood)
                local _, w = addLabel(col1 + ICON + GAP, ry + 2, C.white .. r[2])
                if w > numW then numW = w end
            end
            local col2 = col1 + ICON + GAP + g("math").max(numW, 14) + 14
            for i, r in ipairs(rows) do
                local ry = y + (i - 1) * ROW
                addIcon(col2, ry, D.Goods.FancyFood)
                local _, w = addLabel(col2 + ICON + GAP, ry + 2, C.white .. r[3])
                if col2 + ICON + GAP + w > right then right = col2 + ICON + GAP + w end
            end
            y = y + #rows * ROW + 2
        end
        if S.on then
            -- stock section: icon + name | now | change over the last 30 s | 1 min | 3 min
            local ROW = ICON + 2
            y = y + 4
            local headY = y
            local _, hw, hh = addLabel(x0, headY, C.gold .. "Stock")
            y = y + hh + 2
            local nameW = hw
            for i, c in ipairs(STOCK) do
                local ry = y + (i - 1) * ROW
                addIcon(x0, ry, D.Goods[c.icon])   -- same icons as the building table above
                local _, w = addLabel(x0 + ICON + GAP, ry + 2, C.white .. c.label)
                if ICON + GAP + w > nameW then nameW = ICON + GAP + w end
            end
            local colNow = x0 + nameW + 14
            local _, nowHeadW = addLabel(colNow, headY, C.gray .. "now")
            local nowW = nowHeadW
            for i, c in ipairs(STOCK) do
                local _, w = addLabel(colNow, y + (i - 1) * ROW + 2, C.white .. (S.stockNow[c.key] or "?"))
                if w > nowW then nowW = w end
            end
            -- change columns: green +n, red -n, gray 0 (the game font has no arrow glyphs)
            local col = colNow + nowW + 14
            for wi = 1, #WINDOWS do
                local ch = changes[wi]
                local _, colW = addLabel(col, headY, C.gray .. ch.header)
                for i, c in ipairs(STOCK) do
                    local text
                    if not ch.d then
                        text = C.gray .. "collecting data"
                    else
                        local d = ch.d[c.key]
                        if d > 0 then text = C.green .. "+" .. d
                        elseif d < 0 then text = C.red .. d
                        else text = C.gray .. "0" end
                    end
                    local _, w = addLabel(col, y + (i - 1) * ROW + 2, text)
                    if w > colW then colW = w end
                end
                if col + colW > right then right = col + colW end
                col = col + colW + 14
            end
            y = y + #STOCK * ROW + 2
        end
        local extra = S.err and ("ERROR: " .. S.err) or (S.info ~= "" and S.info or nil)
        if extra then
            local _, w, hh = addLabel(x0, y, C.red .. extra)
            if x0 + w > right then right = x0 + w end
            y = y + hh + 4
        end
        ui.setPosition(S.bg, x0 - PAD, TEXT_Y - PAD / 2)
        ui.setSize(S.bg, right - x0 + 2 * PAD, y - TEXT_Y + PAD / 2)
    end

    -- Last resort when even render() fails: a plain label on the desktop frame.
    local function showFallback(msg)
        local desktop, label = g("desktop"), g("label")
        if desktop and desktop.frame and label then
            local l = label.create(desktop.frame, { x = 20, y = 140 }, "food mod ERROR: " .. msg, nil)
            label.setContent(l, "food mod ERROR: " .. msg, true, 900)
        end
    end

    -- An error must never leave this function: the game calls loadingScreen.update() right after
    -- streetConnectionWarnings.update() in the same frame, so an escaped error would freeze the loading screen.
    -- If a previous call did not finish (error without protection), the mod switches itself off for good.
    local function safe(fn, ...)
        if S.dead then return end
        if S.busy then S.dead = true; log("DEAD: previous call did not finish, last step=" .. S.step); return end
        S.busy = true
        if S.useCo then
            local ok, e = coresume(cocreate(fn), ...)
            if not ok then
                S.err = S.step .. ": " .. (type(e) == "string" and e or type(e))
                log("ERROR " .. S.err)
                local ok2, e2 = coresume(cocreate(render))
                if not ok2 then
                    log("ERROR in render: " .. (type(e2) == "string" and e2 or type(e2)))
                    S.dead = true
                    coresume(cocreate(showFallback), S.err)
                end
            end
        else
            fn(...)
        end
        S.busy = false
    end

    local function ensureUI()
        if S.frame then return true end
        local desktop, frame, label = g("desktop"), g("frame"), g("label")
        if not (desktop and desktop.frame and frame and label) then
            logOnce("ensureUI waiting")
            return false
        end
        step("frame.create")
        local w, h = g("system").getScreenSize()
        local prio = g("defaultPriorities") and g("defaultPriorities").streetWarning or 20
        S.frame = frame.create("s7FoodModFrame", desktop.frame, 0, 0, w, h, prio)
        step("background")   -- whitepixel colored black, as the game does for black screens
        local A = g("UI").Anchor
        S.bg = g("image").create(S.frame, { x = TEXT_X - 8, y = TEXT_Y - 4 }, { name = "whitepixel", u = 0, v = 0, w = 1, h = 1 },
                                 A.Top, A.Left, false)
        g("image").setColor(S.bg, 0, 0, 0, 160)
        if not S.useCo then S.info = "error protection: none" end
        step("render")
        render()
        return true
    end

    local function removeMark(key)
        local m = S.marks[key]
        if not m then return end
        local im = g("image")
        if im and im.destroy then im.destroy(m.img) else g("ui").destroyWidget(m.img) end
        S.marks[key] = nil
    end

    local function clearMarks()
        for k in pairs(S.marks) do removeMark(k) end
    end

    -- All own base buildings with plain or fancy food set (the SET food, Data.GetUsedFoodType, as the building
    -- panel shows it), and per-type counts.
    local function scan()
        local B, D, GUI = g("Buildings"), g("Data"), g("GUI")
        local player = GUI.GetCurrentPlayer()
        local PLAIN, FANCY = D.Goods.PlainFood, D.Goods.FancyFood
        local seen, out, counts = {}, {}, {}
        for _, tp in ipairs(TYPES) do
            local c = { total = 0, plain = 0, fancy = 0 }
            counts[tp.group] = c
            local grp = D.Groups[tp.group]   -- all five names are used by the game's own UI code
            if grp then
                for _, b in pairs(B.Find(player, grp, nil) or {}) do
                    local key = b.category .. ":" .. b.id
                    if not seen[key] then
                        seen[key] = true
                        c.total = c.total + 1
                        local food = D.GetUsedFoodType(b.category, b.id)
                        if food == PLAIN then
                            c.plain = c.plain + 1; out[#out + 1] = { category = b.category, id = b.id, kind = "plain", key = key }
                        elseif food == FANCY then
                            c.fancy = c.fancy + 1; out[#out + 1] = { category = b.category, id = b.id, kind = "fancy", key = key }
                        end
                    end
                end
            else
                logOnce("group missing: " .. tp.group)
            end
        end
        return out, counts
    end

    local function syncMarks(list)
        local D, icf = g("Data"), g("iconFactory")
        local want = {}
        for _, b in ipairs(list) do want[b.key] = b end
        for k, m in pairs(S.marks) do
            if not want[k] or want[k].kind ~= m.kind then removeMark(k) end
        end
        for k, b in pairs(want) do
            if not S.marks[k] then
                -- building position from Entities.GetPos (GFX.GetEntityPosition does not work for buildings)
                local x, y, z = g("Entities").GetPos(b.category, b.id)
                if type(x) == "number" and type(y) == "number" and type(z) == "number" then
                    local good = b.kind == "plain" and D.Goods.PlainFood or D.Goods.FancyFood
                    local tex = icf.getGoodTexture(good, icf.textureKeys.large)
                    local A = g("UI").Anchor
                    local img = g("image").create(S.frame, { x = 0, y = 0 }, tex, A.Center, A.Center, false)
                    S.marks[k] = { img = img, kind = b.kind, x = x, y = y, z = z + ICON_Z }
                end
            end
        end
    end

    -- current stock as the game's top bar shows it (gameInfo.lua uses village.getGoodCount = LogicStats.GetGoodCount)
    -- per stock row: sum of its goods (plain = Bread + Fish, fancy = Meat)
    local function readStock()
        local LS, D, player = g("LogicStats"), g("Data"), g("GUI").GetCurrentPlayer()
        local t = {}
        for _, c in ipairs(STOCK) do
            local n = 0
            for _, k in ipairs(c.goods) do n = n + LS.GetGoodCount(D.Goods[k], player) end
            t[c.key] = n
        end
        return t
    end

    -- Called every frame while the panel is ON (nothing is read while it is OFF).
    -- Once per game second: store a stock sample and drop samples older than the longest window.
    -- No samples are added while game time stands still.
    local function stockTick()
        local sec = g("math").floor(g("Game").GetGameTime() / 1000)
        if sec == S.stockSec then return end
        S.stockSec = sec
        local now = readStock()
        S.stockNow = now
        local smp = S.samples
        smp[#smp + 1] = { t = sec, s = now }
        local maxSec = WINDOWS[#WINDOWS].sec
        while #smp > 1 and smp[2].t <= sec - maxSec do g("table").remove(smp, 1) end
        render()
    end

    local function refresh()
        local list, counts = scan()
        S.counts = counts
        S.stockNow = readStock()
        syncMarks(list)
        render()
    end

    local function onKey()
        safe(function()
            if isMP() then return end
            S.on = not S.on
            -- the change windows start fresh at every ON (no data is collected while OFF)
            S.samples, S.stockSec = {}, nil
            if S.on then refresh() else clearMarks(); S.counts = nil; render() end
        end)
    end

    local function onFrame()
        step("onFrame")
        local ls = g("loadingScreen")   -- do nothing while a loading screen is shown
        if ls and ls.isCreated and ls.isCreated() then S.readyAt = nil; return end
        local gm0 = g("game")           -- do nothing while the game is not running (game.destroy sets started=false)
        if not gm0 or rawget(gm0, "started") ~= true then return end
        local nowReal = g("Game").GetRealTime()
        if S.readyAt == nil then S.readyAt = nowReal + START_DELAY_MS end
        if nowReal < S.readyAt then return end   -- let the game settle after loading
        step("started")
        if isMP() then
            clearMarks()
            if S.frame then g("ui").hide(S.frame) end
            return
        end
        if not ensureUI() then return end
        local gm = g("game")
        if not S.bound and gm and rawget(gm, "formManager") then
            step("hotkey")
            gm.subToHotkey(gm.hotkeys.dev.toggleMouseHighlight, onKey)   -- action Custom24 = Ctrl+Shift+G
            S.bound = true
            render()
        end
        step("update")
        if S.on then stockTick() end
        S.timer = S.timer + g("system").getFrameDuration()
        if S.on and S.timer - S.lastScan > RESCAN_MS then
            S.lastScan = S.timer
            refresh()
        end
        local UI, ui = g("UI"), g("ui")
        for _, m in pairs(S.marks) do
            local vis, sx, sy = UI.GetBaseCoordinatesFromWorldPosition(m.x, m.y, m.z)
            if vis == true then ui.show(m.img); ui.setPosition(m.img, sx, sy) else ui.hide(m.img) end
        end
    end

    -- per-frame hook: the game calls streetConnectionWarnings.update() every frame through the global table
    local scw = g("streetConnectionWarnings")
    if scw and type(scw.update) == "function" then
        local orig = scw.update
        rawset(scw, "update", function(...)
            orig(...)
            safe(onFrame)
        end)
        log("hook installed")
    else
        log("hook NOT installed: scw=" .. type(scw))
    end

    -- self-test last, so a failing call cannot block the hook above
    if cocreate and coresume then
        local ok, r = coresume(cocreate(function() return 7 end))
        local ok2 = coresume(cocreate(function() error("x") end))
        if ok == true and r == 7 and ok2 == false then
            S.useCo = true
            log("protection: coroutine")
        end
    end
end
-- ===== END S7 FOOD MOD =====
