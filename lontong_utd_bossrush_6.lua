-- Lontong Hub | Ultimate Toilet Defense - Boss Rush (layout 6) one-click autoplay (kaitun, no GUI)
-- Run it once. Everything below is switched on and keeps running by itself.
-- Running it again replaces the old copy, so it never doubles up.
-- The stats box (top left) shows farming time, games, Gems / Coins gained,
-- and has the Auto Execute on/off button and Reset session.

-------------------------------------------------- SETTINGS (true = on)

local CONFIG = {
    AutoBuild  = true,   -- place and upgrade towers (see BUILD below)
    AutoReplay = true,   -- replay when the end screen shows
    AutoVote   = true,   -- vote for MAP while the map vote is open
    AutoSpeed  = true,   -- game speed SPEED
    AutoSkip   = true,   -- the game's own Auto Skip setting
    AutoSkill  = true,   -- use tower skills (see SKILL_TOWERS) whenever they are ready
    HideMob    = true,
    ShakeOff   = true,
    Log        = true,   -- print progress to the F9 console
}

local MAP = "BossRush"
local SPEED = "2"

-- Where each tower goes (taken from your Boss Rush log, layout 6: Evil Agent + 3 DJ Alliance)
local SPOTS = {
    { name = "Sinister Large Tv man",       pos = Vector3.new(61.8025551, -38.3383789, 115.435089) },  -- 1
    { name = "Sinister Large Tv man",       pos = Vector3.new(57.5977058, -38.3383751, 116.717636) },  -- 2
    { name = "Regenerative Speaker Ship",   pos = Vector3.new(50.1044693, -38.5500984, 120.860466) },  -- 3
    { name = "DJ Alliance",                 pos = Vector3.new(20.6813412, -39.7595978, 129.210388) },  -- 4
    { name = "DJ Alliance",                 pos = Vector3.new(21.4817543, -39.7595978, 122.730804) },  -- 5
    { name = "DJ Alliance",                 pos = Vector3.new(22.9021912, -39.7595978, 116.754265) },  -- 6
    { name = "Evil Agent",                  pos = Vector3.new(22.4290676, -40.0679817, 110.727448) },  -- 7
    { name = "Golden Titan Speakerman",     pos = Vector3.new(22.5305557, -34.548008,  105.974457) },  -- 8
    { name = "Titan Clock man",             pos = Vector3.new(28.3691063, -35.5677376, 97.8662415) },  -- 9
    { name = "Upgrade Watch Man Of Doom",   pos = Vector3.new(29.8720474, -35.5675583, 106.607529) },  -- 10
}

-- Build order from your log. { spot = N, upgrades = X } places spot N then upgrades it X times
-- (99 = until maxed). { sell = N } sells spot N once everything before it is done.
-- A step stuck for too long is skipped for a while so the rest keeps building.
-- When the list is finished, everything is upgraded to max, cheapest first.
local BUILD = {
    { spot = 1,  upgrades = 3 },
    { spot = 2,  upgrades = 2 },
    { spot = 3,  upgrades = 2 },
    { spot = 4,  upgrades = 2 },
    { spot = 5,  upgrades = 2 },
    { spot = 6,  upgrades = 2 },
    { spot = 7,  upgrades = 2 },
    { spot = 8,  upgrades = 4 },
    { spot = 9,  upgrades = 3 },
    { spot = 10, upgrades = 2 },
}

-- Towers whose skill is used (like pressing the Skill button).
local SKILL_TOWERS = {
    ["Golden Titan Speakerman"] = true,
}
-- ...but only when the final boss shows up: a mob with this name appears,
-- or the wave reaches SKILL_WAVE (Boss Rush final wave = 19).
local SKILL_BOSS = "Titan Astro Duchess"
local SKILL_WAVE = 19

-------------------------------------------------- START UP

if not game:IsLoaded() then game.Loaded:Wait() end

-- Only run in Ultimate Toilet Defense (an Auto Execute can follow you into another game)
if game.GameId ~= 7690924667 then
    if type(clear_teleport_queue) == "function" then pcall(clear_teleport_queue) end
    return
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
while not player do
    task.wait(0.5)
    player = Players.LocalPlayer
end

-- Only the newest copy of this script keeps running
local env = (type(getgenv) == "function" and getgenv()) or _G
env.LONTONG_KAITUN = (env.LONTONG_KAITUN or 0) + 1
local myRun = env.LONTONG_KAITUN
local function alive() return env.LONTONG_KAITUN == myRun end

local lastNote = ""
local function note(text)
    if CONFIG.Log and text ~= lastNote then
        lastNote = text
        print("[Lontong] " .. text)
    end
end

-- Runs a loop body forever, and keeps going if it errors
local function loop(label, delay, body)
    task.spawn(function()
        local failed = false
        while alive() do
            local ok, err = pcall(body)
            if not ok and not failed then
                failed = true
                warn("[Lontong] " .. label .. " error: " .. tostring(err))
            elseif ok then
                failed = false
            end
            task.wait(delay)
        end
    end)
end




-- Saves the last 40 events to lontong_events.txt so an error 256 comes with a record of what happened just before
local trailLines = {}
local function trail(text)
    table.insert(trailLines, os.date("%H:%M:%S") .. "  " .. text)
    while #trailLines > 40 do table.remove(trailLines, 1) end
    if type(writefile) == "function" then pcall(writefile, "lontong_events.txt", table.concat(trailLines, "\n")) end
end
trail("Script started, PlaceId " .. tostring(game.PlaceId) .. ", JobId " .. tostring(game.JobId))

-------------------------------------------------- finding the game's parts

player:WaitForChild("PlayerGui")

local function wait(parent, name)
    return parent and parent:WaitForChild(name, 30)
end

local Functions = wait(ReplicatedStorage, "Functions")
local Events = wait(ReplicatedStorage, "Events")
local ReplayRemote = wait(ReplicatedStorage, "ReplayButtonPressed")
local TowerTemplates = wait(ReplicatedStorage, "Towers")
local Gold = wait(player, "Gold")

local RequestTower = wait(Functions, "RequestTower")
local SpawnTower = wait(Functions, "SpawnTower")
local UpgradeTower = wait(Functions, "UpgradeTower")
local SellTower = wait(Functions, "SellTower")
local VoteSkip = wait(Functions, "VoteSkip")
local VoteRemote = wait(Events, "VoteForMap")
local SpeedRemote = wait(Events, "ChangeSpeed")

do
    local missing = {}
    for label, item in pairs({
        Functions = Functions, Events = Events, ReplayButtonPressed = ReplayRemote,
        Towers = TowerTemplates, Gold = Gold, RequestTower = RequestTower,
        SpawnTower = SpawnTower, UpgradeTower = UpgradeTower, SellTower = SellTower, VoteSkip = VoteSkip,
        VoteForMap = VoteRemote, ChangeSpeed = SpeedRemote,
    }) do
        if not item then table.insert(missing, label) end
    end
    note(#missing == 0 and "Started, everything found" or ("Started, not found: " .. table.concat(missing, ", ")))
end

local function fire(remote, ...)
    if remote and remote:IsA("RemoteEvent") then remote:FireServer(...) end
end

local function dig(root, ...)
    local node = root
    for _, name in ipairs({ ... }) do
        node = node and node:FindFirstChild(name)
    end
    return node
end

-- Same press the game's own buttons listen for
local function press(button)
    if not button then return false end
    if type(firesignal) == "function" then
        return pcall(firesignal, button.MouseButton1Click)
    elseif type(getconnections) == "function" then
        local ok = false
        for _, connection in ipairs(getconnections(button.MouseButton1Click)) do
            ok = pcall(function() connection:Fire() end) or ok
        end
        return ok
    end
    return false
end

-------------------------------------------------- building

local done = {} -- upgrades finished per spot, this match
local retired = {} -- spots that were sold on purpose and must not be built again

local function findTower(spot)
    local folder = workspace:FindFirstChild("Towers")
    if not folder then return nil end
    for _, tower in ipairs(folder:GetChildren()) do
        local ok, position = pcall(function() return tower:GetPivot().Position end)
        if ok then
            local offset = position - spot.pos
            if Vector2.new(offset.X, offset.Z).Magnitude < 2.5 then
                return tower
            end
        end
    end
    return nil
end

-- Same lookup the game uses: first the next "Level", then an evolved model
local function nextUpgrade(tower)
    local stat = tower:FindFirstChild("Stat")
    if stat then
        local level = stat:FindFirstChild("Level" .. ((tower:GetAttribute("Level") or 1) + 1))
        local price = level and level:FindFirstChild("Price")
        if level and price then return { kind = "level", price = price.Value } end
    end

    local config = tower:FindFirstChild("Config")
    local upgrade = config and config:FindFirstChild("Upgrade")
    local model = upgrade and upgrade.Value
    if model then
        local modelConfig = model:FindFirstChild("Config")
        if not modelConfig then
            local modelStat = model:FindFirstChild("Stat")
            modelConfig = modelStat and modelStat:FindFirstChild("Level1")
        end
        local price = modelConfig and modelConfig:FindFirstChild("Price")
        if price then return { kind = "model", price = price.Value, model = model } end
    end
    return nil
end

local function placePrice(name)
    local template = TowerTemplates and TowerTemplates:FindFirstChild(name)
    if not template then return nil end
    local config = template:FindFirstChild("Config")
    if not config then
        local stat = template:FindFirstChild("Stat")
        config = stat and stat:FindFirstChild("Level1")
    end
    local price = config and config:FindFirstChild("Price")
    return price and price.Value
end

local function canAfford(price)
    local gold = Gold and tonumber(Gold.Value)
    if not gold or not price then return true end
    return gold >= price
end

-- A step that keeps failing is put aside for a while, so one stuck step never blocks the rest
local skipUntil = {}
local function skipped(kind, index)
    local untilTime = skipUntil[kind .. index]
    return untilTime ~= nil and os.clock() < untilTime
end

-- upgrades done on this tower: our own count, or what the tower itself says
local function upgradesDone(tower, index)
    local level = tonumber(tower:GetAttribute("Level"))
    return math.max(done[index] or 0, level and (level - 1) or 0)
end

-- The next thing to do, following BUILD, then cheapest upgrade of anything
local function nextAction()
    for _, entry in ipairs(BUILD) do
        if entry.sell then
            local tower = not retired[entry.sell] and findTower(SPOTS[entry.sell])
            if tower and not skipped("sell", entry.sell) then
                return { kind = "sell", index = entry.sell, tower = tower, price = 0 }
            end
        elseif not retired[entry.spot] then
            local spot = SPOTS[entry.spot]
            local tower = findTower(spot)
            if not tower then
                if not skipped("place", entry.spot) then
                    done[entry.spot] = 0
                    return { kind = "place", index = entry.spot, price = placePrice(spot.name) }
                end
            elseif upgradesDone(tower, entry.spot) < entry.upgrades and not skipped("upgrade", entry.spot) then
                local upgrade = nextUpgrade(tower)
                if upgrade then
                    return { kind = "upgrade", index = entry.spot, tower = tower, upgrade = upgrade, price = upgrade.price }
                end
            end
        end
    end

    local best
    for index, spot in ipairs(SPOTS) do
        local tower = not retired[index] and findTower(spot)
        local upgrade = tower and not skipped("upgrade", index) and nextUpgrade(tower)
        if upgrade and (not best or upgrade.price < best.price) then
            best = { kind = "upgrade", index = index, tower = tower, upgrade = upgrade, price = upgrade.price }
        end
    end
    return best
end

local function perform(action)
    local spot = SPOTS[action.index]
    if action.kind == "sell" then
        local ok, result = pcall(function() return SellTower:InvokeServer(action.tower) end)
        if ok then
            task.wait(1)
            -- only count it as sold once the tower is really gone
            if action.tower.Parent == nil then retired[action.index] = true else return false end
        end
        return ok
    end
    if action.kind == "place" then
        local ok, result = pcall(function()
            if RequestTower and not RequestTower:InvokeServer(spot.name) then return false end
            return SpawnTower:InvokeServer(spot.name, CFrame.new(spot.pos))
        end)
        return ok and result
    end

    local tower = action.tower
    local ok, result
    if action.upgrade.kind == "level" then
        ok, result = pcall(function() return UpgradeTower:InvokeServer(tower) end)
    else
        ok, result = pcall(function()
            return SpawnTower:InvokeServer(action.upgrade.model.Name, tower.PrimaryPart.CFrame, tower)
        end)
    end
    if ok and result then done[action.index] = (done[action.index] or 0) + 1 end
    return ok and result
end

-- the stats box shows this line
local function status(text) env.LONTONG_STATUS = text note(text) end
status("Boss Rush 6 v1.0.1 started")

if CONFIG.AutoBuild and SpawnTower and UpgradeTower and SellTower then
    local lastProgress = os.clock()
    loop("Auto Build", 0.5, function()
        local action = nextAction()
        if not action then
            status("All built and maxed")
            lastProgress = os.clock()
            return
        end
        local name = SPOTS[action.index].name
        local waited = os.clock() - lastProgress
        -- if the price we read looks wrong, still try after a few seconds; the game says no if gold is short
        if not canAfford(action.price) and waited < 6 then
            status("Gold for " .. name .. " (" .. tostring(action.price) .. ")")
            return
        end

        local ok = perform(action)
        if ok then
            lastProgress = os.clock()
            status("Did " .. action.kind .. " " .. name)
        else
            status("Retry " .. action.kind .. " " .. name)
            task.wait(1.5)
            -- stuck for 30 seconds: skip this step for a minute and carry on with the rest
            if os.clock() - lastProgress > 30 then
                skipUntil[action.kind .. action.index] = os.clock() + 60
                lastProgress = os.clock()
                status("Skipping " .. action.kind .. " " .. name .. " for now")
            end
        end
    end)
end

-------------------------------------------------- match flow

-- The game shows GameGui.EndScreen only when the match is over
local function endScreenShown()
    local endScreen = dig(player:FindFirstChild("PlayerGui"), "GameGui", "EndScreen")
    return endScreen ~= nil and endScreen.Visible == true
end

-- True only while the map vote is open
local function votingOpen()
    local voting = dig(workspace, "Info", "Voting")
    return voting ~= nil and voting.Value == true
end

if CONFIG.AutoReplay then
    local shownFor = 0
    local lastReplay = -1000
    -- every account waits a different time (5 to 25 s) so several accounts never start their teleport in the same second
    local replayAfter = 5 + math.random(0, 20)
    loop("Auto Replay", 0.5, function()
        if endScreenShown() then
            if shownFor == 0 then trail("End screen up, replay in " .. replayAfter .. "s") end
            retired = {}
            done = {}
            skipUntil = {}
            shownFor = shownFor + 0.5
            -- press replay ONCE like a player does.
            -- Pressing it again and again makes the game start several teleports at the same time.
            if shownFor >= replayAfter and os.clock() - lastReplay > 30 then
                lastReplay = os.clock()
                status("Match ended, replaying")
                trail("Replay pressed")
                fire(ReplayRemote)
            end
        else
            if shownFor > 0 then replayAfter = 5 + math.random(0, 20) end
            shownFor = 0
        end
    end)
end

if CONFIG.AutoVote then
    loop("Auto Vote", 2, function()
        if votingOpen() then trail("Vote " .. MAP) fire(VoteRemote, MAP) end
    end)
end

if CONFIG.AutoSkill then
    local UseSkill = wait(Functions, "UseSkill")
    local nextTry = {}  -- tower -> earliest time to press again
    loop("Auto Skill", 2, function()
        if not UseSkill or endScreenShown() then return end
        -- wait for the boss (or the final wave)
        local bossHere = false
        local mobs = workspace:FindFirstChild("Mobs")
        if mobs then
            for _, mob in ipairs(mobs:GetChildren()) do
                if mob.Name:find(SKILL_BOSS, 1, true) then bossHere = true break end
            end
        end
        local waveValue = dig(workspace, "Info", "Wave")
        local wave = waveValue and tonumber(waveValue.Value) or 0
        if not bossHere and wave < SKILL_WAVE then return end
        for index, spot in ipairs(SPOTS) do
            if SKILL_TOWERS[spot.name] then
                local tower = findTower(spot)
                if tower and tower.Name == spot.name and os.clock() >= (nextTry[tower] or 0) then
                    local readyAt = tower:GetAttribute("SkillReadyAt") or 0
                    if readyAt <= workspace:GetServerTimeNow() then
                        nextTry[tower] = os.clock() + 10   -- also covers towers that cannot use a skill yet
                        local ok, result = pcall(function() return UseSkill:InvokeServer(tower) end)
                        if ok and result then note("Used skill: " .. spot.name) end
                    end
                end
            end
        end
    end)
end

if CONFIG.AutoSpeed then
    loop("Auto Speed", 5, function() fire(SpeedRemote, SPEED) end)
end

-------------------------------------------------- settings the game reads

local lastSkipWave
loop("Settings", 2, function()
    if CONFIG.HideMob then player:SetAttribute("ShowMobs", false) end
    if CONFIG.ShakeOff then player:SetAttribute("ShakeEnabled", false) end

    if CONFIG.AutoSkip then
        -- the game's own Auto Skip button reads On or Off
        local button = dig(player:FindFirstChild("PlayerGui"), "GameGui", "SettingsFrame",
            "ScrollingFrame", "AutoSkip", "PossibleButtons", "Button")
        if button and button.Text ~= "On" then
            if press(button) then return end
        end

        -- no way to press it? vote to skip ourselves when the skip prompt is up
        local gameGui = dig(player:FindFirstChild("PlayerGui"), "GameGui")
        local prompt = gameGui and gameGui:FindFirstChild("WaveSkipGui")
        local info = workspace:FindFirstChild("Info")
        local wave = info and info:FindFirstChild("Wave")
        local blocked = info and info:FindFirstChild("SkipBlocked")
        if button and button.Text ~= "On" and prompt and prompt.Visible
            and not (blocked and blocked.Value) and VoteSkip
            and (not wave or wave.Value ~= lastSkipWave) then
            lastSkipWave = wave and wave.Value
            pcall(function() VoteSkip:InvokeServer() end)
        end
    end
end)

do
    -------------------------------------------------- FARMCORE: anti-AFK, session counter, currency, auto execute, optimizer
    -- (settings for this part are in the FARM table just below)

    local FARM = {
        -- anti-AFK
        AntiAFK      = true,
        NudgeEvery   = 600,        -- seconds between scheduled nudges (Roblox kicks at 20 min)

        -- session tracker
        Session      = true,
        ResumeWithin = 30 * 60,    -- rejoin within this many seconds and the session continues
        HUD          = true,       -- small stats box in the corner (it also holds the two buttons)

        -- currency tracker: balance and how much was gained this session
        Currency     = true,
        CurrencyData = { "Functions", "GetData" },   -- the game's own "get my data" remote, used only as a lookup

        -- auto execute: start this script again after a teleport / rejoin
        -- the Auto Execute button on the stats box switches it on or off and remembers the choice on this device
        GameId       = 7690924667,          -- when set, the restarted script only runs in this game
        AutoRejoin   = true,       -- after a disconnect (like error 256) go back into the game
        AutoExecute  = true,
        ReloadFiles  = {},         -- files in your executor's workspace folder to start again
        LoaderURL    = "https://raw.githubusercontent.com/bijilontong24-sudo/lontong-utd-bossrush/refs/heads/main/lontong_utd_bossrush_6.lua",   -- restarted from this link after a teleport

        -- auto optimizer
        Optimize     = true,
        LowQuality   = true,       -- lowest render quality and mesh detail
        NoEffects    = true,       -- particles, trails, beams, fire, smoke, sparkles, lights
        NoTextures   = true,       -- decals, textures, surface maps, plain materials
        NoShadows    = true,       -- no shadows anywhere
        NoPostFX     = true,       -- bloom, blur, color, sun rays, depth of field, atmosphere, clouds
        MuteSound    = true,       -- sounds in the game world set to silent
        HideCoreGui  = true,       -- hides Roblox's chat, player list and backpack
        FPSCap       = 30,         -- 0 = leave alone
        Disable3D    = true,       -- stop drawing the 3D world (saves the most). Set false to see the map again
        CleanMemory  = true,       -- clears script memory every 5 minutes

        Log          = true,
    }

    -- How a finished game is detected (Ultimate Toilet Defense: the end screen appears).
    -- For another game, change this function. It must return true while the game is over.
    local function gameIsOver(player)
        local playerGui = player:FindFirstChild("PlayerGui")
        local gameGui = playerGui and playerGui:FindFirstChild("GameGui")
        local endScreen = gameGui and gameGui:FindFirstChild("EndScreen")
        return endScreen ~= nil and endScreen.Visible == true
    end

    -------------------------------------------------- START UP

    if not game:IsLoaded() then game.Loaded:Wait() end

    local Players = game:GetService("Players")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local RunService = game:GetService("RunService")
    local Lighting = game:GetService("Lighting")
    local SoundService = game:GetService("SoundService")
    local StarterGui = game:GetService("StarterGui")
    local HttpService = game:GetService("HttpService")

    local player = Players.LocalPlayer
    while not player do
        task.wait(0.5)
        player = Players.LocalPlayer
    end

    -- Only the newest copy of this script keeps running
    local env = (type(getgenv) == "function" and getgenv()) or _G
    env.FARM_CORE_RUN = (env.FARM_CORE_RUN or 0) + 1
    local myRun = env.FARM_CORE_RUN
    local function alive() return env.FARM_CORE_RUN == myRun end

    local lastNote = ""
    local function note(text)
        if FARM.Log and text ~= lastNote then
            lastNote = text
            print("[FarmCore] " .. text)
        end
    end

    -- Runs a loop body forever, and keeps going if it errors
    local function loop(label, delay, body)
        task.spawn(function()
            local failed = false
            while alive() do
                local ok, err = pcall(body)
                if not ok and not failed then
                    failed = true
                    warn("[FarmCore] " .. label .. " error: " .. tostring(err))
                elseif ok then
                    failed = false
                end
                task.wait(delay)
            end
        end)
    end

    local function hms(seconds)
        seconds = math.max(0, math.floor(seconds))
        return string.format("%02d:%02d:%02d", math.floor(seconds / 3600), math.floor(seconds % 3600 / 60), seconds % 60)
    end

    local canSave = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"

    -------------------------------------------------- auto execute (on/off, remembered on this device)

    local SETTINGS_FILE = "farmcore_settings.json"
    local autoExec = FARM.AutoExecute

    if canSave and isfile(SETTINGS_FILE) then
        local ok, data = pcall(function() return HttpService:JSONDecode(readfile(SETTINGS_FILE)) end)
        if ok and type(data) == "table" and type(data.AutoExecute) == "boolean" then
            autoExec = data.AutoExecute
        end
    end

    local function saveSettings()
        if not canSave then return end
        pcall(writefile, SETTINGS_FILE, HttpService:JSONEncode({ AutoExecute = autoExec }))
    end

    -- The queued code reads the saved choice again after the teleport, so switching it off
    -- really stops the restart even if something was queued earlier.
    local function queueRestart()
        if not autoExec or type(queue_on_teleport) ~= "function" then return end
        local lines = {}
        if canSave then
            for _, file in ipairs(FARM.ReloadFiles) do
                if isfile(file) then
                    table.insert(lines, 'loadstring(readfile("' .. file .. '"))()')
                end
            end
        end
        if FARM.LoaderURL ~= "" then
            table.insert(lines, 'loadstring(game:HttpGet("' .. FARM.LoaderURL .. '"))()')
        end
        if #lines == 0 then return end
        local gameCheck = (FARM.GameId and FARM.GameId ~= 0) and ('if game.GameId ~= ' .. FARM.GameId .. ' then return end ') or ''
        local check = gameCheck .. 'local ok, d = pcall(function() return game:GetService("HttpService"):JSONDecode(readfile("'
            .. SETTINGS_FILE .. '")) end) if ok and type(d) == "table" and d.AutoExecute == false then return end '
        -- clear first so the same code is not queued twice
        if type(clear_teleport_queue) == "function" then pcall(clear_teleport_queue) end
        pcall(queue_on_teleport, check .. table.concat(lines, "\n"))
    end

    local function setAutoExecute(value)
        autoExec = value and true or false
        saveSettings()
        if autoExec then
            queueRestart()
            note("Auto Execute ON")
        else
            if type(clear_teleport_queue) == "function" then pcall(clear_teleport_queue) end
            note("Auto Execute OFF")
        end
    end

    queueRestart()
    pcall(function() player.OnTeleport:Connect(function(state) if alive() then trail("OnTeleport " .. tostring(state)) queueRestart() end end) end)

    -------------------------------------------------- session tracker

    local FILE = "farm_session_" .. player.UserId .. ".json"

    local session = { elapsed = 0, games = 0, rejoins = 0, started = os.time(), cur = {} }
    local loadedAt = os.clock()
    local nudges = 0

    local function farmingTime() return session.elapsed + (os.clock() - loadedAt) end

    local function save()
        if not (FARM.Session and canSave) then return end
        pcall(writefile, FILE, HttpService:JSONEncode({
            elapsed = farmingTime(), games = session.games, rejoins = session.rejoins,
            started = session.started, lastSeen = os.time(), cur = session.cur,
        }))
    end

    -------------------------------------------------- currency tracker

    local CURRENCIES = {
        { key = "Gems",       label = "Gems",        remote = { "Gems" }, names = { gems = true, gem = true } },
        { key = "Coins",      label = "Coins",       remote = { "Coins", "Cash" }, names = { coins = true, coin = true } },
    }
    local balance = {}   -- key -> amount now, or nil when the game's number was not found
    local getters = {}   -- key -> { get = function, source = text }
    local lastSeen = {}  -- key -> amount at the last check, so only increases are counted as gained

    local function norm(text) return (tostring(text):lower():gsub("[^%w]", "")) end

    -- "1,234", "$5", "x20", "1.5K" -> number
    local function parseAmount(value)
        if type(value) == "number" then return value end
        if type(value) ~= "string" then return nil end
        local text = (value:gsub("[,%s%$x]", ""))
        local n = tonumber(text)
        if n then return n end
        local num, suffix = text:match("^([%d%.]+)([KkMmBbTt])$")
        local mult = suffix and ({ k = 1e3, m = 1e6, b = 1e9, t = 1e12 })[suffix:lower()]
        if tonumber(num) and mult then return tonumber(num) * mult end
        return nil
    end

    local function fmt(n)
        local s = tostring(math.floor(n + 0.5))
        local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
        return (out:gsub("^,", ""))
    end

    local function nameMatches(cur, name) return cur.names[norm(name)] == true end

    -- 0) the game's own GetCurrency remote (how the game reads each balance)
    local function findInRemote(cur)
        local fns = ReplicatedStorage:FindFirstChild("Functions")
        local remote = fns and fns:FindFirstChild("GetCurrency")
        if not (remote and remote:IsA("RemoteFunction") and cur.remote) then return nil end
        for _, name in ipairs(cur.remote) do
            local ok, result = pcall(function() return remote:InvokeServer(name) end)
            if ok and parseAmount(result) then
                return function()
                    local ok2, r = pcall(function() return remote:InvokeServer(name) end)
                    return ok2 and parseAmount(r) or nil
                end, "GetCurrency(" .. name .. ")"
            end
        end
        return nil
    end

    -- 1) a number value or attribute on the player (or the game's data folder for this player)
    local function findInInstances(cur)
        local roots = { player }
        for _, child in ipairs(player:GetChildren()) do
            local n = child.Name
            if n ~= "PlayerGui" and n ~= "PlayerScripts" and n ~= "Backpack" and n ~= "StarterGear" then
                table.insert(roots, child)
            end
        end
        for _, holder in ipairs({ ReplicatedStorage, ReplicatedStorage:FindFirstChild("PlayerData"),
            ReplicatedStorage:FindFirstChild("Data"), ReplicatedStorage:FindFirstChild("Players") }) do
            local mine = holder and (holder:FindFirstChild(player.Name) or holder:FindFirstChild(tostring(player.UserId)))
            if mine then table.insert(roots, mine) end
        end

        local function check(item)
            for key, value in pairs(item:GetAttributes()) do
                if nameMatches(cur, key) and parseAmount(value) then
                    return function() return parseAmount(item:GetAttribute(key)) end, "attribute " .. item:GetFullName() .. "." .. key
                end
            end
            if item:IsA("ValueBase") and nameMatches(cur, item.Name) and parseAmount(item.Value) then
                return function() return parseAmount(item.Value) end, "value " .. item:GetFullName()
            end
        end

        for _, root in ipairs(roots) do
            local getter, source = check(root)
            if getter then return getter, source end
            for _, item in ipairs(root:GetDescendants()) do
                getter, source = check(item)
                if getter then return getter, source end
            end
        end
    end

    -- 2) the table the game's own "get data" remote returns
    local dataCache, dataAt = nil, -1000
    local function playerData()
        if os.clock() - dataAt < 10 then return dataCache end
        dataAt = os.clock()
        local node = ReplicatedStorage
        for _, name in ipairs(FARM.CurrencyData) do node = node and node:FindFirstChild(name) end
        if node and node:IsA("RemoteFunction") then
            local ok, result = pcall(function() return node:InvokeServer() end)
            if ok and type(result) == "table" then dataCache = result end
        end
        return dataCache
    end

    local function searchTable(tbl, cur, depth, seen)
        if depth > 5 or seen[tbl] then return nil end
        seen[tbl] = true
        for k, v in pairs(tbl) do
            if type(k) == "string" and nameMatches(cur, k) and parseAmount(v) then return { k } end
        end
        for k, v in pairs(tbl) do
            if type(v) == "table" then
                local path = searchTable(v, cur, depth + 1, seen)
                if path then table.insert(path, 1, k) return path end
            end
        end
        return nil
    end

    local function findInData(cur)
        local data = playerData()
        if type(data) ~= "table" then return nil end
        local path = searchTable(data, cur, 1, {})
        if not path then return nil end
        local text = {}
        for _, k in ipairs(path) do table.insert(text, tostring(k)) end
        return function()
            local t = playerData()
            for _, k in ipairs(path) do t = type(t) == "table" and t[k] or nil end
            return parseAmount(t)
        end, "data " .. table.concat(text, ".")
    end

    -- 3) a number shown on screen (last resort, shortened numbers like 1.2K are rounded)
    local function findInGui(cur)
        local gui = player:FindFirstChild("PlayerGui")
        if not gui then return nil end
        for _, item in ipairs(gui:GetDescendants()) do
            if item:IsA("TextLabel") and not item:FindFirstAncestor("EndScreen")
                and item.Text:match("^%s*%$?[%d,%.]+%s*[KkMmBb]?%s*$")
                and (nameMatches(cur, item.Name) or (item.Parent and nameMatches(cur, item.Parent.Name))) then
                return function() return parseAmount(item.Text) end, "screen " .. item:GetFullName()
            end
        end
        return nil
    end


    local lastScan, missingNoted = -1000, {}
    local function refreshCurrency()
        local scan = os.clock() - lastScan >= 20
        for _, cur in ipairs(CURRENCIES) do
            local got = getters[cur.key]
            local value
            if got then
                local ok, result = pcall(got.get)
                value = ok and result or nil
                if value == nil then getters[cur.key] = nil got = nil end
            end
            if not got and scan then
                local getter, source = findInRemote(cur)
                if not getter then getter, source = findInInstances(cur) end
                if not getter then getter, source = findInData(cur) end
                if not getter then getter, source = findInGui(cur) end
                if getter then
                    getters[cur.key] = { get = getter, source = source }
                    local ok, result = pcall(getter)
                    value = ok and result or nil
                    note(cur.label .. " found: " .. source)
                elseif not missingNoted[cur.key] then
                    missingNoted[cur.key] = true
                    note(cur.label .. " not found yet, counting from the end screen")
                end
            end
            balance[cur.key] = value
            if value then
                local last = lastSeen[cur.key]
                if last and value > last then
                    session.cur[cur.key] = (session.cur[cur.key] or 0) + (value - last)
                end
                lastSeen[cur.key] = value
            end
        end
        if scan then lastScan = os.clock() end
    end

    -- when a number can't be read, Coins and Gems are still added up from each game's end screen
    local function readEndScreenEarnings()
        local gui = player:FindFirstChild("PlayerGui")
        local gameGui = gui and gui:FindFirstChild("GameGui")
        local endScreen = gameGui and gameGui:FindFirstChild("EndScreen")
        local stats = endScreen and endScreen:FindFirstChild("Stats")
        if not stats then return end
        for _, key in ipairs({ "Gems", "Coins" }) do
            if not getters[key] then
                local row = stats:FindFirstChild(key)
                local total = row and row:FindFirstChild("Total")
                local n = total and parseAmount(total.Text)
                if n and n > 0 then
                    session.cur[key] = (session.cur[key] or 0) + n
                    note("End screen: +" .. fmt(n) .. " " .. key)
                end
            end
        end
        save()
    end

    -------------------------------------------------- load the saved session

    if FARM.Session then
        if not canSave then
            warn("[FarmCore] Your executor can't save files, so the session restarts on every rejoin")
        elseif isfile(FILE) then
            local ok, data = pcall(function() return HttpService:JSONDecode(readfile(FILE)) end)
            if ok and type(data) == "table" and type(data.lastSeen) == "number"
                and os.time() - data.lastSeen <= FARM.ResumeWithin then
                session.elapsed = tonumber(data.elapsed) or 0
                session.games = tonumber(data.games) or 0
                session.rejoins = (tonumber(data.rejoins) or 0) + 1
                session.started = tonumber(data.started) or session.started
                if type(data.cur) == "table" then
                    for _, cur in ipairs(CURRENCIES) do
                        session.cur[cur.key] = tonumber(data.cur[cur.key]) or 0
                    end
                end
                note("Resumed session: " .. hms(session.elapsed) .. ", " .. session.games .. " games, rejoin #" .. session.rejoins)
            else
                note("Started a new session")
            end
        else
            note("Started a new session")
        end
        save()

        loop("Save", 5, save)
        pcall(function() player.OnTeleport:Connect(function() if alive() then save() end end) end)

        local lastGameClock = -1000
        local wasOver = false
        loop("Game counter", 0.5, function()
            local over = gameIsOver(player)
            -- counted once when the game ends, not while the end screen stays up
            if over and not wasOver and os.clock() - lastGameClock > 10 then
                lastGameClock = os.clock()
                session.games = session.games + 1
                save()
                note("Game finished. Total games: " .. session.games)
                if FARM.Currency then task.delay(1.2, function() pcall(readEndScreenEarnings) end) end
            end
            wasOver = over
        end)
    end

    if FARM.Currency then
        loop("Currency", 2, refreshCurrency)
    end

    -- Other scripts can use these
    env.FarmCore = {
        GameDone = function() session.games = session.games + 1 save() end,
        Stats = function() return farmingTime(), session.games, session.rejoins end,
        Currency = function() return balance, session.cur end,
        AutoExecute = function(value) if value ~= nil then setAutoExecute(value) end return autoExec end,
        Sources = function()
            for _, cur in ipairs(CURRENCIES) do
                print("[FarmCore] " .. cur.label .. ": " .. (getters[cur.key] and getters[cur.key].source or "not found"))
            end
        end,
        Reset = function()
            session.elapsed, session.games, session.rejoins, session.started = 0, 0, 0, os.time()
            session.cur = {}
            loadedAt = os.clock()
            save()
        end,
    }

    -------------------------------------------------- stats box

    if FARM.HUD then
        local parent
        if type(gethui) == "function" then parent = gethui() else parent = player:WaitForChild("PlayerGui") end
        local old = parent:FindFirstChild("FarmCoreHUD")
        if old then old:Destroy() end

        local gui = Instance.new("ScreenGui")
        gui.Name = "FarmCoreHUD"
        gui.ResetOnSpawn = false
        gui.DisplayOrder = 998
        gui.Parent = parent

        local WIDTH, HEIGHT = 290, FARM.Currency and 126 or 90
        local label = Instance.new("TextLabel")
        label.Size = UDim2.fromOffset(WIDTH, HEIGHT)
        label.Position = UDim2.fromOffset(10, 10)
        label.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
        label.BackgroundTransparency = 0.15
        label.BorderSizePixel = 0
        label.TextColor3 = Color3.new(1, 1, 1)
        label.Font = Enum.Font.Code
        label.TextSize = 13
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.TextYAlignment = Enum.TextYAlignment.Top
        label.Active = true
        label.Draggable = true
        label.Parent = gui

        local function makeButton(x, width)
            local button = Instance.new("TextButton")
            button.Size = UDim2.fromOffset(width, 20)
            button.Position = UDim2.new(0, x, 1, -26)
            button.TextColor3 = Color3.new(1, 1, 1)
            button.Font = Enum.Font.Code
            button.TextSize = 12
            button.BorderSizePixel = 0
            button.Parent = label
            return button
        end

        -- Auto Execute on / off
        local execBtn = makeButton(6, 138)
        local function showExec()
            execBtn.Text = "Auto Execute: " .. (autoExec and "ON" or "OFF")
            execBtn.BackgroundColor3 = autoExec and Color3.fromRGB(40, 90, 55) or Color3.fromRGB(80, 45, 45)
        end
        showExec()
        execBtn.MouseButton1Click:Connect(function()
            setAutoExecute(not autoExec)
            showExec()
        end)

        -- Reset session (two clicks)
        local resetBtn = makeButton(WIDTH - 144, 138)
        resetBtn.BackgroundColor3 = Color3.fromRGB(70, 40, 40)
        resetBtn.Text = "Reset session"
        local armed = 0
        resetBtn.MouseButton1Click:Connect(function()
            if os.clock() - armed < 3 then
                armed = 0
                resetBtn.Text = "Reset session"
                nudges = 0
                if env.FarmCore then env.FarmCore.Reset() end
            else
                armed = os.clock()
                resetBtn.Text = "Click again"
                task.delay(3, function() if armed ~= 0 and os.clock() - armed >= 3 then resetBtn.Text = "Reset session" end end)
            end
        end)

        local function currencyLine(cur)
            local gained = session.cur[cur.key] or 0
            local name = string.format("%-11s", cur.label)
            local amount = balance[cur.key]
            if amount then
                return string.format(" %s %s (+%s)", name, fmt(amount), fmt(gained))
            end
            return string.format(" %s +%s", name, fmt(gained))
        end

        loop("Stats box", 1, function()
            local time, games = farmingTime(), session.games
            local average = games > 0 and (hms(time / games):sub(4)) or "--:--"
            local text = string.format(" Farming  %s\n Games    %d  (avg %s)\n Rejoins  %d  Nudges %d",
                hms(time), games, average, session.rejoins, nudges)
            if FARM.Currency then
                text = text .. "\n " .. string.sub(tostring(env.LONTONG_STATUS or ""), 1, 36)
                for _, cur in ipairs(CURRENCIES) do text = text .. "\n" .. currencyLine(cur) end
            end
            label.Text = text
            showExec()
            if not alive() then gui:Destroy() end
        end)
    end

    -------------------------------------------------- anti-AFK

    if FARM.AntiAFK then
        local ok, VirtualUser = pcall(game.GetService, game, "VirtualUser")
        if not ok then VirtualUser = nil end
        local lastNudge = os.clock()

        local function nudge(reason)
            local done = false
            if VirtualUser then
                done = pcall(function()
                    VirtualUser:CaptureController()
                    VirtualUser:ClickButton2(Vector2.new())
                end)
            end
            -- only if VirtualUser is blocked: a tiny mouse move
            if not done and type(mousemoverel) == "function" then
                pcall(mousemoverel, 3, 0)
                pcall(mousemoverel, -3, 0)
                done = true
            end
            nudges = nudges + 1
            lastNudge = os.clock()
            note("Anti-AFK nudge #" .. nudges .. " (" .. reason .. ")" .. (done and "" or ", no way to nudge"))
        end

        pcall(function()
            player.Idled:Connect(function()
                if alive() then nudge("idle warning") end
            end)
        end)

        loop("Anti-AFK", 5, function()
            if os.clock() - lastNudge >= FARM.NudgeEvery then nudge("scheduled") end
        end)

        -- anti-idle input: a mouse move, a click in an empty corner and a jump every minute, so the game's
        -- own idle check (and Roblox's 20 minute idle kick) never triggers. VirtualUser above only resets Roblox's warning.
        do
            local UserInputService = game:GetService("UserInputService")
            local VIM
            pcall(function() VIM = game:GetService("VirtualInputManager") end)
            local lastInput = os.clock()

            local function sendInput()
                local sent = false
                if VIM then
                    sent = pcall(function()
                        local pos = UserInputService:GetMouseLocation()
                        VIM:SendMouseMoveEvent(pos.X + 2, pos.Y, game)
                        VIM:SendMouseMoveEvent(pos.X, pos.Y, game)
                        -- click in the bottom right corner, where there is no button
                        local cam = workspace.CurrentCamera
                        local x, y = 2, 2
                        if cam then x, y = cam.ViewportSize.X - 2, cam.ViewportSize.Y - 2 end
                        VIM:SendMouseButtonEvent(x, y, 0, true, game, 1)
                        task.wait(0.05)
                        VIM:SendMouseButtonEvent(x, y, 0, false, game, 1)
                        VIM:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
                        task.wait(0.1)
                        VIM:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
                    end)
                end
                if not sent and type(mousemoverel) == "function" then
                    sent = pcall(function() mousemoverel(3, 0) mousemoverel(-3, 0) end)
                end
                pcall(function()
                    local character = player.Character
                    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
                    if humanoid then humanoid.Jump = true sent = true end
                end)
                return sent
            end

            loop("Anti-idle input", 5, function()
                if os.clock() - lastInput >= 60 then
                    lastInput = os.clock()
                    if sendInput() then
                        nudges = nudges + 1
                        note("Anti-idle input sent (#" .. nudges .. ")")
                    end
                end
            end)
        end
    end

    -------------------------------------------------- auto rejoin
-- When the connection drops (the replay can shut the old server down and show "Disconnected"),
-- this goes back into the game. Auto Execute then starts the script again.

do
    local GuiService = game:GetService("GuiService")
    local TeleportService = game:GetService("TeleportService")
    local rejoining = false

    local function rejoin(reason)
        if rejoining or not FARM.AutoRejoin or not alive() then return end
        rejoining = true
        note("Disconnected (" .. tostring(reason) .. "), rejoining in 5 seconds")
        trail("DISCONNECTED: " .. tostring(reason))
        env.LONTONG_STATUS = "Disconnected, rejoining"
        task.wait(5)
        pcall(function() TeleportService:Teleport(game.PlaceId, player) end)
        task.wait(25)
        rejoining = false
    end

    pcall(function()
        GuiService.ErrorMessageChanged:Connect(function(message)
            if message and message ~= "" then task.spawn(rejoin, message) end
        end)
    end)
    loop("Auto rejoin", 3, function()
        local message = ""
        pcall(function() message = GuiService:GetErrorMessage() end)
        if message ~= "" then rejoin(message) end
    end)
end

-------------------------------------------------- auto optimizer

    if FARM.Optimize then
        local EFFECTS = { ParticleEmitter = true, Trail = true, Beam = true, Smoke = true, Fire = true, Sparkles = true,
            PointLight = true, SpotLight = true, SurfaceLight = true }
        local POST = { BloomEffect = true, BlurEffect = true, ColorCorrectionEffect = true,
            DepthOfFieldEffect = true, SunRaysEffect = true }

        -- things in the 3D world
        local function optimizeWorld(item)
            pcall(function()
                local class = item.ClassName
                if FARM.NoEffects and EFFECTS[class] then
                    item.Enabled = false
                elseif FARM.NoTextures and (class == "Decal" or class == "Texture") then
                    item.Transparency = 1
                elseif FARM.NoTextures and class == "SurfaceAppearance" then
                    item.ColorMap, item.NormalMap, item.MetalnessMap, item.RoughnessMap = "", "", "", ""
                elseif FARM.MuteSound and class == "Sound" then
                    item.Volume = 0
                elseif (FARM.NoTextures or FARM.NoShadows) and class ~= "Terrain" and item:IsA("BasePart") then
                    if FARM.NoTextures then
                        item.Material = Enum.Material.SmoothPlastic
                        item.Reflectance = 0
                        if class == "MeshPart" then item.TextureID = "" end
                    end
                    if FARM.NoShadows then item.CastShadow = false end
                end
            end)
        end

        -- lighting and camera effects
        local function optimizePost(item)
            pcall(function()
                local class = item.ClassName
                if not FARM.NoPostFX then return end
                if POST[class] or class == "Clouds" then
                    item.Enabled = false
                elseif class == "Atmosphere" then
                    item.Density = 0
                    item.Haze = 0
                end
            end)
        end

        if FARM.LowQuality then
            pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
            pcall(function() settings().Rendering.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level01 end)
        end

        if FARM.NoShadows then
            pcall(function() Lighting.GlobalShadows = false end)
            pcall(function() Lighting.ShadowSoftness = 0 end)
        end
        if FARM.NoPostFX then
            pcall(function() Lighting.FogEnd = 9e9 end)
            pcall(function() Lighting.EnvironmentDiffuseScale = 0 end)
            pcall(function() Lighting.EnvironmentSpecularScale = 0 end)
            pcall(function()
                local terrain = workspace.Terrain
                terrain.WaterWaveSize, terrain.WaterWaveSpeed, terrain.WaterReflectance = 0, 0, 0
            end)
        end

        if type(setfpscap) == "function" and FARM.FPSCap > 0 then
            pcall(setfpscap, FARM.FPSCap)
        end

        -- new things that appear later (enemies, attacks, waves) get the same treatment
        workspace.DescendantAdded:Connect(function(item)
            if alive() then optimizeWorld(item) end
        end)
        Lighting.DescendantAdded:Connect(function(item)
            if alive() then optimizePost(item) end
        end)

        -- everything that already exists, in small steps so the game doesn't freeze
        task.spawn(function()
            local count = 0
            local function step() count = count + 1 if count % 300 == 0 then task.wait() end end

            for _, item in ipairs(Lighting:GetDescendants()) do optimizePost(item) step() end
            if workspace.CurrentCamera then
                for _, item in ipairs(workspace.CurrentCamera:GetDescendants()) do optimizePost(item) step() end
            end
            pcall(function()
                for _, item in ipairs(workspace.Terrain:GetChildren()) do optimizePost(item) end
            end)
            if FARM.MuteSound then
                for _, item in ipairs(SoundService:GetDescendants()) do optimizeWorld(item) step() end
            end
            for _, item in ipairs(workspace:GetDescendants()) do
                if not alive() then return end
                optimizeWorld(item)
                step()
            end
            note("Optimizer finished the first pass")
        end)

        if FARM.HideCoreGui then
            loop("Hide core gui", 30, function()
                StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
            end)
        end

        if FARM.Disable3D then
            pcall(function() RunService:Set3dRenderingEnabled(false) end)
        end

        if FARM.CleanMemory then
            loop("Clean memory", 300, function() collectgarbage("collect") end)
        end
    end

    note("FarmCore running")
end

