script_author("Melvin Costra & drankwater")
script_name("SRP Launcher")
script_description("Позволяет подключатся к серверам Samp-Rp с SA-MP клиента будто вы играете на лаунчере (лутаете по 40 SRP COINS в час). Хендлинг лаунчерного транспорта, войс чат, удобный интерфейс.")
script_version("v1.1.0")
script_url("https://github.com/melvin-costra/srp-launcher.git")

local ffi = require 'ffi'
local bit = require 'bit'
local sampev = require 'samp.events'
local memory = require 'memory'
local vkeys = require 'vkeys'
local imgui = require 'mimgui'

-- ============================================================================
-- Config
-- ============================================================================

local CONFIG = {
    DIR = getWorkingDirectory() .. "\\config\\srp_launcher",
    MIGRATION = "19.12.2026",
}
CONFIG.PATH = CONFIG.DIR .. "\\settings.json"

local PANELS = {
    { id = "player",       label = "Панель игрока" },
    { id = "vehicle",      label = "Панель транспорта" },
    { id = "voiceOverlay", label = "Список говорящих" },
}

local cfg

function getDefaultConfig()
    return {
        migration = CONFIG.MIGRATION,
        panel = {
            player = { enabled = true },
            vehicle = { enabled = true },
            voiceOverlay = { enabled = true },
        },
        voiceState = {
            key = vkeys.VK_Z,
            micEnabled = true,
            micAlwaysOn = false,
            audioEnabled = true,
            distanceEnabled = true,
            hearInAfk = false,
            audioSource = 0,
        }
    }
end

function saveConfig()
    if not doesDirectoryExist(CONFIG.DIR) then createDirectory(CONFIG.DIR) end

    local f = io.open(CONFIG.PATH, "w")
    if not f then return end
    f:write(encodeJson(cfg))
    f:close()
end

function loadConfig()
    local f = io.open(CONFIG.PATH, "r")
    if f then
        local ok, data = pcall(decodeJson, f:read("*a"))
        f:close()
        if ok and type(data) == "table" and data.migration == CONFIG.MIGRATION then
            cfg = data
            return
        end
    end

    cfg = getDefaultConfig()
    saveConfig()
end

loadConfig()

-- ----------------------------------------------------------------------------
-- Settings window state
-- ----------------------------------------------------------------------------

local settingsWindow = imgui.new.bool(false)
local pickingPttKey = false
local moving = nil -- { id, pending, backupX, backupY }

local ui = { enabled = {}, voice = {} }

function syncUiFromConfig()
    for _, p in ipairs(PANELS) do
        ui.enabled[p.id] = imgui.new.bool(cfg.panel[p.id].enabled)
    end

    ui.voice.micEnabled = imgui.new.bool(cfg.voiceState.micEnabled)
    ui.voice.micAlwaysOn = imgui.new.bool(cfg.voiceState.micAlwaysOn)
    ui.voice.audioEnabled = imgui.new.bool(cfg.voiceState.audioEnabled)
    ui.voice.hearEveryone = imgui.new.bool(not cfg.voiceState.distanceEnabled)
    ui.voice.hearInAfk = imgui.new.bool(cfg.voiceState.hearInAfk)
    ui.voice.loopback = imgui.new.bool(cfg.voiceState.audioSource == 1)
end

syncUiFromConfig()

function toggleSettings()
    settingsWindow[0] = not settingsWindow[0]
    if not settingsWindow[0] then
        pickingPttKey = false
        stopMoving(false)
    end
end

function startMoving(id)
    local c = cfg.panel[id]
    moving = { id = id, pending = true, backupX = c.x, backupY = c.y }
end

function stopMoving(save)
    if not moving then return end
    if save then
        saveConfig()
    else
        local c = cfg.panel[moving.id]
        c.x, c.y = moving.backupX, moving.backupY
    end
    moving = nil
end

function updateMoving()
    if not moving then return end
    if not sampIsLocalPlayerSpawned() then return stopMoving(false) end

    if moving.pending then
        if not isKeyDown(1) then moving.pending = false end
    elseif isKeyJustPressed(1) then
        stopMoving(true)
    elseif isKeyJustPressed(2) then
        stopMoving(false)
    end
end

function updatePttPicking()
    if not pickingPttKey then return end
    if not settingsWindow[0] then pickingPttKey = false return end

    if isKeyJustPressed(vkeys.VK_RETURN) then
        pickingPttKey = false
        return
    end

    for vk = vkeys.VK_BACK, vkeys.VK_OEM_CLEAR do
        if vk ~= vkeys.VK_SHIFT and vk ~= vkeys.VK_CONTROL and vk ~= vkeys.VK_MENU
            and vk ~= vkeys.VK_ESCAPE and vk ~= vkeys.VK_RETURN
            and vkeys.key_names[vk] and isKeyJustPressed(vk) then
            cfg.voiceState.key = vk
            saveConfig()
            pickingPttKey = false
            return
        end
    end
end

-- ============================================================================
-- Launcher vehicles
-- ============================================================================

local VEHICLES_FILE = CONFIG.DIR .. "\\vehicles.json"
local vehicles = {}

function loadVehicles()
    local f = io.open(VEHICLES_FILE, "r")
    if not f then
        print("[SRP] vehicles.json not found: " .. VEHICLES_FILE)
        return false
    end
    local content = f:read("*a")
    f:close()

    local ok, list = pcall(decodeJson, content)
    if not ok or type(list) ~= "table" then
        print("[SRP] vehicles.json decode error: " .. tostring(list))
        return false
    end

    local parsed, count = {}, 0
    for _, v in pairs(list) do
        if type(v) == "table" then
            local id = tonumber(v.id)
            if id and tonumber(v.model) then
                parsed[id] = v
                count = count + 1
            end
        end
    end
    if count == 0 then
        print("[SRP] vehicles.json is empty")
        return false
    end

    vehicles = parsed
    print(("[SRP] loaded %d vehicles"):format(count))
    return true
end

loadVehicles()

-- ============================================================================
-- Launcher emulation (SRP)
-- ============================================================================

local CLIENT_VERSION = "SRP-1.0.0"

function sampev.onSendClientJoin(version, mod, nickname, challenge_response, join_auth_key, clientVer, challenge_response2)
    return {version, mod, nickname, challenge_response, join_auth_key, CLIENT_VERSION, challenge_response2}
end

local launcherType, launcherTexts = {}, {}

function destroyLauncherTexts()
    for _, t in pairs(launcherTexts) do pcall(sampDestroy3dText, t) end
    launcherTexts = {}
end

-- ============================================================================
-- Voice chat (samp_rp.dll, minimal)
-- ============================================================================

local voice = require("samp_rp")

local VOICE_RPC_CUSTOM = 223
local VOICE_RPC_INIT = 14

local VOICE_CURVE_DISTANCE = 35.0
local VOICE_GAIN_CURVE = {
    {0.0, 1.0},
    {0.1, 0.7},
    {0.6, 0.3},
    {1.0, 0.0},
}
local VOICE_GAIN_EPS = 0.02

local voiceState = {
    nextTry = 0,
    enabledByServer = true,
    anyoneSpeaking = false,
    failCount = 0,
    lastState = nil,
    shutdownSent = false,
    lastPtt = nil,
    lastId = nil,
    spawnedAt = nil,
    frozen = false,
    initUnlocked = false,
    gains = {},
    suspended = false,
}

function voiceLog(msg)
    voice.log(tostring(msg))
end

function sampev.onTogglePlayerControllable(controllable)
    voiceState.frozen = not controllable
end

function canInitVoice(now)
    if voiceState.initUnlocked then return true end
    if not voiceState.spawnedAt then return false end
    if now - voiceState.spawnedAt < 1 then return false end
    if voiceState.frozen then return false end
    voiceState.initUnlocked = true
    return true
end

function voiceScheduleRetry(reason)
    voiceState.failCount = voiceState.failCount + 1
    local delay = math.min(2 ^ voiceState.failCount, 30)
    voiceState.nextTry = os.clock() + delay
    voiceLog(("retry in %d s (%s)"):format(delay, tostring(reason)))
end

function getLocalPlayerIdSafe()
    local ok, id = sampGetPlayerIdByCharHandle(PLAYER_PED)
    if ok then return id end
    return nil
end

function bsReadFixedString(bs, n)
    local chars = {}
    for i = 1, n do
        local b = raknetBitStreamReadInt8(bs)
        if b < 0 then b = b + 256 end
        chars[#chars + 1] = string.char(b)
    end
    return table.concat(chars)
end

function sendVoiceInitRequest()
    if not sampIsLocalPlayerSpawned() then return false end
    local bs = raknetNewBitStream()
    if not bs then
        voiceLog("raknetNewBitStream failed")
        return false
    end
    raknetBitStreamWriteInt8(bs, VOICE_RPC_CUSTOM)
    raknetBitStreamWriteInt8(bs, VOICE_RPC_INIT)
    raknetSendBitStream(bs)
    raknetDeleteBitStream(bs)
    voiceLog("init request sent")
    return true
end

function onVoiceInitFailed(code)
    voiceLog("server refused voice init, code=" .. tostring(code))
    voiceScheduleRetry("init failed")
end

function onVoiceServerEnable(enabled)
    voiceState.enabledByServer = enabled and true or false
    voiceLog("server voice enabled = " .. tostring(voiceState.enabledByServer))
    if not voiceState.enabledByServer then
        voice.set_ptt(false)
        voiceState.lastPtt = false
    end
end

function isPlayerSpeaking(id)
    return voice.is_player_speaking(id)
end

function getVoiceCurveGain(distance)
    local t = clamp(distance / VOICE_CURVE_DISTANCE, 0, 1)
    for i = 2, #VOICE_GAIN_CURVE do
        local from, to = VOICE_GAIN_CURVE[i - 1], VOICE_GAIN_CURVE[i]
        if t <= to[1] then
            local f = (t - from[1]) / (to[1] - from[1])
            return from[2] + (to[2] - from[2]) * f
        end
    end
    return 0.0
end

function getPlayerVoicePosition(id)
    local ok, ped = sampGetCharHandleBySampPlayerId(id)
    if ok and doesCharExist(ped) then
        return getCharCoordinates(ped)
    end
    local okStreamed, streamedOut, x, y, z = pcall(sampGetStreamedOutPlayerPos, id)
    if okStreamed and streamedOut then return x, y, z end
    return nil
end

function getVoiceDistanceGain(id, camX, camY, camZ)
    if not cfg.voiceState.distanceEnabled then return 1.0 end
    local x, y, z = getPlayerVoicePosition(id)
    if not x then return 0.0 end
    return getVoiceCurveGain(getDistanceBetweenCoords3d(x, y, z, camX, camY, camZ))
end

function setVoicePlayerGain(id, gain)
    local prev = voiceState.gains[id]
    if prev and math.abs(prev - gain) < VOICE_GAIN_EPS then return end
    voiceState.gains[id] = gain
    voice.set_player_gain(id, gain)
end

function updateVoiceGains()
    local camX, camY, camZ = getActiveCameraCoordinates()
    for id = 0, 999 do
        if sampIsPlayerConnected(id) then
            setVoicePlayerGain(id, getVoiceDistanceGain(id, camX, camY, camZ))
        else
            voiceState.gains[id] = nil
        end
    end
end

function onVoiceInitSuccess(sharedHex, authHex, ip, port)
    local myId = getLocalPlayerIdSafe() or 0
    voiceLog(("init response: server %s:%s, my id=%s"):format(tostring(ip), tostring(port), tostring(myId)))
    local ok, err = voice.init(sharedHex, authHex, ip, port, myId)
    if not ok then
        voiceLog("voice.init error: " .. tostring(err))
        voiceScheduleRetry("init error")
    else
        voiceState.lastId = myId
        voiceState.nextTry = os.clock() + 15
    end
end

function canUseVoicePtt()
    if pickingPttKey then return false end
    if not cfg.voiceState.micEnabled then return false end
    if not voiceState.enabledByServer then return false end
    if isGameWindowForeground and not isGameWindowForeground() then return false end
    if isPauseMenuActive and isPauseMenuActive() then return false end
    if sampIsChatInputActive and sampIsChatInputActive() then return false end
    if sampIsDialogActive and sampIsDialogActive() then return false end
    if sampIsCursorActive and sampIsCursorActive() then return false end
    if isSampfuncsConsoleActive and isSampfuncsConsoleActive() then return false end
    return true
end

function isGameSuspended()
    if isGameWindowForeground and not isGameWindowForeground() then return true end
    if isGamePaused and isGamePaused() then return true end
    if isPauseMenuActive and isPauseMenuActive() then return true end
    return false
end

function getVoiceSuspendState()
    local suspended = isGameSuspended()
    if suspended and cfg.voiceState.hearInAfk then
        return false
    end
    return suspended
end

function updateVoice()
    local now = os.clock()

    voice.set_afk_listen(cfg.voiceState.hearInAfk)

    if not sampIsLocalPlayerSpawned() then
        if voiceState.lastPtt then
            voiceState.lastPtt = false
            voice.set_ptt(false)
        end
        if not voiceState.shutdownSent and voice.get_state() ~= "stopped" then
            voiceLog("player not spawned -> shutdown")
            voice.shutdown()
            voiceState.shutdownSent = true
            voiceState.lastState = "stopped"
        end
        voiceState.nextTry = 0
        voiceState.failCount = 0
        voiceState.spawnedAt = nil
        voiceState.gains = {}
        return
    end
    voiceState.shutdownSent = false

    if not voiceState.spawnedAt then voiceState.spawnedAt = now end

    local suspended = isGameSuspended()
    local voiceSuspended = getVoiceSuspendState()
    if voiceSuspended ~= voiceState.suspended then
        voiceState.suspended = voiceSuspended
        voice.set_suspended(voiceSuspended)
        voiceLog("suspended = " .. tostring(voiceSuspended))
    end

    local state = voice.get_state()
    if state ~= voiceState.lastState then
        voiceLog(("state: %s -> %s"):format(tostring(voiceState.lastState), state))
        if state == "stopped" and (voiceState.lastState == "auth" or voiceState.lastState == "ready") then
            voiceScheduleRetry("session dropped")
        end
        if state == "ready" then
            voiceState.failCount = 0
            voiceState.nextTry = 0
            voiceState.gains = {}
            voice.set_audio_enabled(cfg.voiceState.audioEnabled)
            voice.set_audio_source(cfg.voiceState.audioSource)
        end
        voiceState.lastState = state
    end

    if state == "stopped" and now >= voiceState.nextTry and canInitVoice(now) then
        if sendVoiceInitRequest() then
            voiceState.nextTry = now + 5
        else
            voiceState.nextTry = now + 2
        end
    end

    local myId = getLocalPlayerIdSafe()
    if myId and myId ~= voiceState.lastId then
        voiceState.lastId = myId
        voice.set_local_id(myId)
    end

    local loopback = cfg.voiceState.audioSource == 1
    local pttActive
    if cfg.voiceState.micAlwaysOn then
        local keyDown = isKeyDown(cfg.voiceState.key)
        if loopback then
            pttActive = not keyDown
        else
            pttActive = canUseVoicePtt() and not keyDown
        end
    else
        if loopback then
            pttActive = true
        else
            pttActive = canUseVoicePtt() and isKeyDown(cfg.voiceState.key)
        end
    end
    local ptt = (state == "ready" and voiceState.enabledByServer and not suspended
        and cfg.voiceState.micEnabled and pttActive) and true or false
    if ptt ~= voiceState.lastPtt then
        voiceState.lastPtt = ptt
        voice.set_ptt(ptt)
    end

    if state == "ready" then updateVoiceGains() end
    voice.tick()
end

function voiceThread()
    voiceLog("voice thread started")
    while true do
        wait(0)
        local ok, err = pcall(updateVoice)
        if not ok then
            voiceLog("updateVoice error: " .. tostring(err))
            wait(1000)
        end
    end
end

-- ============================================================================
-- Launcher state (custom packet 223)
-- ============================================================================

local launcherData

function resetLauncherData()
    launcherData = {
        player = {
            satiety = nil,
            srpCoins = nil,
            hasDisease = false,
            hasFracture = false,
        },
        vehicle = {},
    }
end
resetLauncherData()

function getPlayerCar()
    if isCharInAnyCar(PLAYER_PED) then
        return storeCarCharIsInNoSave(PLAYER_PED)
    end
    return nil
end

function parseLauncherPacket(bs)
    raknetBitStreamIgnoreBits(bs, 8)
    local ptype = raknetBitStreamReadInt8(bs)

    if ptype == 2 then
        local subtype = raknetBitStreamReadInt8(bs)
        if subtype == 3 then
            launcherData.vehicle.fuel = raknetBitStreamReadInt16(bs)
        elseif subtype == 4 then
            launcherData.vehicle.speedLimit = raknetBitStreamReadBool(bs)
        end
    elseif ptype == 3 then
        local flags = raknetBitStreamReadInt8(bs)
        launcherData.player.hasFracture = bit.band(flags, 64) ~= 0
        launcherData.player.hasDisease = bit.band(flags, 128) ~= 0
    elseif ptype == 4 then
        launcherData.player.srpCoins = raknetBitStreamReadInt32(bs)
    elseif ptype == 5 then
        launcherData.player.satiety = raknetBitStreamReadInt16(bs)
    elseif ptype == 14 then
        local action = raknetBitStreamReadInt8(bs)
        if action == 0 then
            local code = raknetBitStreamReadInt8(bs)
            onVoiceInitFailed(code)
        elseif action == 1 then
            local sharedHex = bsReadFixedString(bs, 64)
            local authHex = bsReadFixedString(bs, 32)
            local ipSize = raknetBitStreamReadInt8(bs)
            if ipSize < 0 then ipSize = ipSize + 256 end
            local ip = bsReadFixedString(bs, ipSize)
            local port = raknetBitStreamReadInt16(bs)
            if port < 0 then port = port + 65536 end
            onVoiceInitSuccess(sharedHex, authHex, ip, port)
        elseif action == 2 then
            local enabled = raknetBitStreamReadInt8(bs)
            onVoiceServerEnable(enabled ~= 0)
        end
    end
end

addEventHandler("onReceivePacket", function(id, bs)
    if id ~= 223 then return end
    local readOffset = raknetBitStreamGetReadOffset(bs)
    pcall(parseLauncherPacket, bs)
    raknetBitStreamSetReadOffset(bs, readOffset)
end)

function setLauncherTag(playerId, enabled)
    if not sampIsPlayerConnected(playerId) then return end
    local name = sampGetPlayerNickname(playerId)
    if enabled then
        if name:sub(1, 4) == "[L] " or #name > 20 then return end
        name = "[L] " .. name
    elseif name:sub(1, 4) == "[L] " then
        name = name:sub(5)
    else
        return
    end

    local bs = raknetNewBitStream()
    raknetBitStreamWriteInt16(bs, playerId)
    raknetBitStreamWriteInt8(bs, #name)
    raknetBitStreamWriteString(bs, name)
    raknetBitStreamWriteInt8(bs, 1)
    raknetEmulRpcReceiveBitStream(11, bs)
    raknetDeleteBitStream(bs)
end

addEventHandler("onReceiveRpc", function(rpcId, bs)
    if rpcId ~= 32 then return end
    local readOffset = raknetBitStreamGetReadOffset(bs)
    pcall(function()
        local bytes = raknetBitStreamGetNumberOfBytesUsed(bs)
        local dataPtr = raknetBitStreamGetDataPtr(bs)
        raknetBitStreamSetReadOffset(bs, 0)
        local playerId = raknetBitStreamReadInt16(bs)
        local flagsByte = bytes > 50 and tonumber(ffi.cast("uint8_t*", dataPtr + 1)[49]) or 0
        local hasLauncher = bit.band(flagsByte, 0x01) ~= 0
        setLauncherTag(playerId, hasLauncher)
    end)
    raknetBitStreamSetReadOffset(bs, readOffset)
end)

function createLauncherText(id, typeId, name)
    for _ = 1, 20 do
        wait(100)
        if launcherType[id] ~= typeId then return end
        if sampGetCarHandleBySampVehicleId(id) then
            if not launcherTexts[id] then
                launcherTexts[id] = sampCreate3dText(name, 0x64FFFFFF, 0.0, 0.0, 0.0, 15, false, -1, id)
            end
            return
        end
    end
end

function spawnLauncherText(id, typeId)
    local info = vehicles[typeId]
    lua_thread.create(createLauncherText, id, typeId, info and info.name or "Unknown launcher vehicle")
end

function sampev.onVehicleStreamIn(id, data)
    if data.type <= 611 then
        launcherType[id] = nil
        return
    end
    local info = vehicles[data.type]
    launcherType[id] = data.type
    spawnLauncherText(id, data.type)
    data.type = info and info.model or 579
    return {id, data}
end

function sampev.onVehicleStreamOut(id)
    launcherType[id] = nil
    if launcherTexts[id] then
        sampDestroy3dText(launcherTexts[id])
        launcherTexts[id] = nil
    end
end

function sampev.onInitGame()
    destroyLauncherTexts()
    launcherType = {}
    resetLauncherData()
    voiceState.spawnedAt = nil
    voiceState.frozen = false
    voiceState.initUnlocked = false
    voiceState.gains = {}
end

local CONST = {
    fontName = "Arial",
    satietyMax = 100,
    fuelMax = 200,
    fuelBlink = 20,
    hpMin = 300,
    hpMax = 1000,
    minScale = 0.75,
    nametagDistance = VOICE_CURVE_DISTANCE,
}

local HUD_ICON_B64 = {}

local COL = {
    bg       = 0xCC0E1118,
    border   = 0x24FFFFFF,
    divider  = 0x1FFFFFFF,
    track    = 0x26FFFFFF,
    chipIdle = 0x14FFFFFF,
    text     = 0xFFF3F5F9,
    dim      = 0xFF8B94A6,
    off      = 0xFF566074,
    gold     = 0xFFFFC94D,
    red      = 0xFFF87171,
    yellow   = 0xFFFACC15,
    green    = 0xFF4ADE80,
    fracture = 0xFFFF6B6B,
    disease  = 0xFFB794F6,
    mic      = 0xFF4ADE80,
    engine   = 0xFF4ADE80,
    locked   = 0xFFFBBF24,
    limiter  = 0xFF38BDF8,
}

local HUD = {
    tex = {}, fonts = {},
    scale = 0, sh = 0,
    ox = 0, oy = 0, S = 1, alpha = 1,
    vis = 0, lastClock = nil,
    sat = 0, fuel = 0, hp = 0, vehKey = nil,
    veh = nil,
    lastError = nil,
}

-- ----------------------------------------------------------------------------
-- Utils
-- ----------------------------------------------------------------------------

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64MAP = {}
for i = 1, 64 do B64MAP[B64:byte(i)] = i - 1 end

function b64decode(data)
    local out, n, acc, bits = {}, 0, 0, 0
    for i = 1, #data do
        local v = B64MAP[data:byte(i)]
        if v then
            acc = acc * 64 + v
            bits = bits + 6
            if bits >= 8 then
                bits = bits - 8
                local p = 2 ^ bits
                local byte = math.floor(acc / p)
                acc = acc - byte * p
                n = n + 1
                out[n] = string.char(byte)
            end
        end
    end
    return table.concat(out)
end

function clamp(v, a, b)
    if v < a then return a elseif v > b then return b end
    return v
end

function mulAlpha(color, k)
    local a = math.floor(bit.band(bit.rshift(color, 24), 255) * clamp(k, 0, 1) + 0.5)
    return a * 16777216 + bit.band(color, 0xFFFFFF)
end

function colorChannel(c, shift)
    return bit.band(bit.rshift(c, shift), 255)
end

function lerpColor(c1, c2, t)
    t = clamp(t, 0, 1)
    local r = math.floor(colorChannel(c1, 16) + (colorChannel(c2, 16) - colorChannel(c1, 16)) * t + 0.5)
    local g = math.floor(colorChannel(c1, 8)  + (colorChannel(c2, 8)  - colorChannel(c1, 8))  * t + 0.5)
    local b = math.floor(colorChannel(c1, 0)  + (colorChannel(c2, 0)  - colorChannel(c1, 0))  * t + 0.5)
    return 0xFF000000 + r * 65536 + g * 256 + b
end

function levelColor(f)
    f = clamp(f, 0, 1)
    if f < 0.5 then return lerpColor(COL.red, COL.yellow, f / 0.5) end
    return lerpColor(COL.yellow, COL.green, (f - 0.5) / 0.5)
end

function pulse(speed, lo)
    return lo + (1 - lo) * (0.5 + 0.5 * math.sin(os.clock() * speed))
end

function fmtInt(n)
    local s = tostring(math.floor(math.abs(n))):reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", "")
    return (n < 0 and "-" or "") .. s
end

function loadTextures()
    for name, b64 in pairs(HUD_ICON_B64) do
        if not HUD.tex[name] then
            local data = b64decode(b64)
            local ok, t = pcall(renderLoadTextureFromFileInMemory, memory.strptr(data), #data)
            if ok and t then HUD.tex[name] = t end
        end
    end
end

function releaseFonts()
    for k, f in pairs(HUD.fonts) do
        pcall(renderReleaseFont, f)
        HUD.fonts[k] = nil
    end
end

function buildFonts(S)
    releaseFonts()
    local name = CONST.fontName
    HUD.fonts.speed = renderCreateFont(name, math.floor(27 * S + 0.5), 1)
    HUD.fonts.val   = renderCreateFont(name, math.floor(11 * S + 0.5), 1)
    HUD.fonts.lbl   = renderCreateFont(name, math.floor(7.5 * S + 0.5), 1)
    HUD.fonts.voice = renderCreateFont(name, math.floor(10 * S + 0.5), 1)
end

function X(v) return math.floor(HUD.ox + v * HUD.S + 0.5) end
function Y(v) return math.floor(HUD.oy + v * HUD.S + 0.5) end

function fade(c)
    if HUD.alpha >= 0.999 then return c end
    return mulAlpha(c, HUD.alpha)
end

function fillBox(x, y, w, h, c)
    local x1, y1, x2, y2 = X(x), Y(y), X(x + w), Y(y + h)
    local pw, ph = x2 - x1, y2 - y1
    if w > 0 and pw < 1 then pw = 1 end
    if h > 0 and ph < 1 then ph = 1 end
    if pw > 0 and ph > 0 then renderDrawBox(x1, y1, pw, ph, fade(c)) end
end

function roundRect(x, y, w, h, r, c)
    local x1, y1, x2, y2 = X(x), Y(y), X(x + w), Y(y + h)
    local pw, ph = x2 - x1, y2 - y1
    if pw <= 0 or ph <= 0 then return end
    c = fade(c)
    local rp = math.min(math.floor(r * HUD.S + 0.5), math.floor(pw / 2), math.floor(ph / 2))
    local t = HUD.tex
    if rp < 1 or not (t.corner_tl and t.corner_tr and t.corner_bl and t.corner_br) then
        renderDrawBox(x1, y1, pw, ph, c)
        return
    end
    renderDrawBox(x1 + rp, y1, pw - 2 * rp, ph, c)
    if ph - 2 * rp > 0 then
        renderDrawBox(x1, y1 + rp, rp, ph - 2 * rp, c)
        renderDrawBox(x2 - rp, y1 + rp, rp, ph - 2 * rp, c)
    end
    renderDrawTexture(t.corner_tl, x1,      y1,      rp, rp, 0, c)
    renderDrawTexture(t.corner_tr, x2 - rp, y1,      rp, rp, 0, c)
    renderDrawTexture(t.corner_bl, x1,      y2 - rp, rp, rp, 0, c)
    renderDrawTexture(t.corner_br, x2 - rp, y2 - rp, rp, rp, 0, c)
end

function icon(name, x, y, size, c)
    local t = HUD.tex["icon_" .. name]
    if not t then return end
    local x1, y1, x2, y2 = X(x), Y(y), X(x + size), Y(y + size)
    renderDrawTexture(t, x1, y1, x2 - x1, y2 - y1, 0, fade(c))
end

function fontH(font) return renderGetFontDrawHeight(font) / HUD.S end
function textW(font, s) return renderGetFontDrawTextLength(font, s) / HUD.S end

function text(font, s, x, y, c, align)
    local px, py = X(x), Y(y)
    if align == "r" then
        px = px - renderGetFontDrawTextLength(font, s)
    end
    local so = math.max(1, math.floor(HUD.S + 0.5))
    renderFontDrawText(font, s, px + so, py + so, fade(0x99000000))
    renderFontDrawText(font, s, px, py, fade(c))
end

function bar(x, y, w, h, frac, c)
    roundRect(x, y, w, h, h / 2, COL.track)
    frac = clamp(frac, 0, 1)
    if frac > 0.001 then
        roundRect(x, y, math.max(w * frac, h), h, h / 2, c)
    end
end

function chip(x, y, size, name, active, color)
    local bg = active and mulAlpha(color, 0.20) or COL.chipIdle
    roundRect(x, y, size, size, size * 0.3, bg)
    local isz = size * 0.58
    icon(name, x + (size - isz) / 2, y + (size - isz) / 2, isz, active and color or COL.dim)
end

function strikeThrough(x, y, size)
    renderDrawLine(X(x + size * 0.28), Y(y + size * 0.72), X(x + size * 0.72), Y(y + size * 0.28),
        math.max(2, 2 * HUD.S), fade(0xFFFF5C66))
end

function panelBackground(w, h)
    roundRect(0, 0, w, h, 12, COL.border)
    roundRect(1, 1, w - 2, h - 2, 11, COL.bg)
end

function placePanel(id, w, h, sw, sh, defaultOX, defaultOY)
    local S = HUD.S
    local c = cfg.panel[id]
    local pw, ph = math.floor(w * S + 0.5), math.floor(h * S + 0.5)

    if moving and moving.id == id and not moving.pending then
        local cx, cy = getCursorPos()
        c.x = math.floor(clamp(cx - pw / 2, 0, math.max(0, sw - pw)) / S + 0.5)
        c.y = math.floor(clamp(cy - ph / 2, 0, math.max(0, sh - ph)) / S + 0.5)
    end

    local ox = c.x ~= nil and math.floor(c.x * S + 0.5) or defaultOX
    local oy = c.y ~= nil and math.floor(c.y * S + 0.5) or defaultOY
    if c.x ~= nil then ox = clamp(ox, 0, math.max(0, sw - pw)) end
    if c.y ~= nil then oy = clamp(oy, 0, math.max(0, sh - ph)) end
    return ox, oy
end

-- ----------------------------------------------------------------------------
-- Player panel
-- ----------------------------------------------------------------------------

function drawPlayerPanel(sw, sh, dt)
    local p = launcherData.player
    local fv, fl = HUD.fonts.val, HUD.fonts.lbl
    local valH, lblH = fontH(fv), fontH(fl)

    local pad, gap, panelH = 12, 12, 48
    local icoS = 22
    local coinsStr = p.srpCoins ~= nil and fmtInt(p.srpCoins) or "--"
    local coinsLbl = "SRP COINS"
    local coinW = icoS + 9 + math.max(textW(fv, coinsStr), textW(fl, coinsLbl))
    local satBarW = 64
    local satW = icoS + 9 + satBarW
    local chipS, chipGap = 30, 6
    local statusCount = (p.hasFracture and 1 or 0) + (p.hasDisease and 1 or 0)
    local statusW = statusCount > 0 and (chipS * statusCount + chipGap * (statusCount - 1)) or 0
    local voiceW = chipS * 2 + chipGap
    local panelW = pad + coinW + gap + 1 + gap + satW + gap + 1 + gap + voiceW + pad
    if statusCount > 0 then panelW = panelW + gap + 1 + gap + statusW end

    local defaultOX = sw - math.floor(26 * HUD.S + 0.5) - math.floor(panelW * HUD.S + 0.5)
    local defaultOY = math.floor(340 * HUD.S + 0.5)
    HUD.ox, HUD.oy = placePanel("player", panelW, panelH, sw, sh, defaultOX, defaultOY)
    panelBackground(panelW, panelH)

    local textBlockH = valH + lblH - 2
    local ty = (panelH - textBlockH) / 2
    local x = pad

    icon("coin", x, (panelH - icoS) / 2, icoS, COL.gold)
    text(fv, coinsStr, x + icoS + 9, ty, COL.text)
    text(fl, coinsLbl, x + icoS + 9, ty + valH - 2, COL.dim)
    x = x + coinW + gap
    fillBox(x, 12, 1, panelH - 24, COL.divider)
    x = x + 1 + gap

    local satFrac = p.satiety ~= nil and clamp(p.satiety / CONST.satietyMax, 0, 1) or 0
    HUD.sat = HUD.sat + (satFrac - HUD.sat) * (1 - math.exp(-dt * 8))
    local satCol = p.satiety ~= nil and levelColor(HUD.sat) or COL.off
    icon("food", x, (panelH - icoS) / 2, icoS, satCol)
    text(fv, p.satiety ~= nil and tostring(p.satiety) or "--", x + icoS + 9, ty, COL.text)
    bar(x + icoS + 9, ty + valH + 3, satBarW, 5, HUD.sat, satCol)
    x = x + satW + gap
    fillBox(x, 12, 1, panelH - 24, COL.divider)
    x = x + 1 + gap

    local cy = (panelH - chipS) / 2
    chip(x, cy, chipS, "audio", voiceState.anyoneSpeaking, COL.mic)
    if not cfg.voiceState.audioEnabled then strikeThrough(x, cy, chipS) end
    x = x + chipS + chipGap
    chip(x, cy, chipS, "mic", voiceState.lastPtt, COL.mic)
    if not cfg.voiceState.micEnabled then strikeThrough(x, cy, chipS) end
    x = x + chipS

    if statusCount > 0 then
        x = x + gap
        fillBox(x, 12, 1, panelH - 24, COL.divider)
        x = x + 1 + gap
        if p.hasFracture then
            chip(x, cy, chipS, "bone", true, COL.fracture)
            x = x + chipS + chipGap
        end
        if p.hasDisease then
            chip(x, cy, chipS, "virus", true, COL.disease)
        end
    end
end

-- ----------------------------------------------------------------------------
-- Vehicle panel
-- ----------------------------------------------------------------------------

function readVehicleState()
    local car = getPlayerCar()
    if not car then return nil end

    return {
        key        = car,
        fuel       = launcherData.vehicle.fuel,
        speedLimit = launcherData.vehicle.speedLimit,
        locked     = getCarDoorLockStatus(car) ~= 0,
        speed      = math.floor(getCarSpeed(car) * 2.0 + 0.5),
        hp         = getCarHealth(car),
        engine     = isCarEngineOn(car),
        isDriver   = getDriverOfCar(car) == PLAYER_PED
    }
end

function drawVehicleRow(x, y, w, iconName, label, valueStr, frac, color, alertGlow)
    local fv, fl = HUD.fonts.val, HUD.fonts.lbl
    local valH, lblH = fontH(fv), fontH(fl)
    local icoS = 20
    local tx = x + icoS + 8
    local tw_ = w - icoS - 8

    icon(iconName, x, y + (valH + 10 - icoS) / 2, icoS, mulAlpha(color, alertGlow))
    text(fl, label, tx, y + (valH - lblH) / 2 + 1, COL.dim)
    text(fv, valueStr, tx + tw_, y, COL.text, "r")
    bar(tx, y + valH + 4, tw_, 6, frac, color)
end

function drawVehiclePanel(sw, sh, dt, st)
    local ff, fv, fl = HUD.fonts.speed, HUD.fonts.val, HUD.fonts.lbl
    local speedH, valH, lblH = fontH(ff), fontH(fv), fontH(fl)

    local pad, cs, cg = 14, 26, 6
    local chipsW = cs * 3 + cg * 2
    local numW, kmhW = textW(ff, "888"), textW(fl, "KM/H")
    local leftW = math.max(chipsW, numW + 5 + kmhW)
    local rowH, rowGap = valH + 4 + 6, 10
    local rightW = 128
    local speedTop = 5
    local leftH = speedTop + speedH * 0.86 + 8 + cs
    local rightH = rowH * 2 + rowGap
    local panelH = math.floor(math.max(leftH, rightH) + pad * 2 - 4 + 0.5)
    local dx = pad + leftW + 16
    local panelW = dx + 1 + 16 + rightW + pad

    local defaultOX = sw - math.floor(26 * HUD.S + 0.5) - math.floor(panelW * HUD.S + 0.5)
    local defaultOY = sh - math.floor(26 * HUD.S + 0.5) - math.floor(panelH * HUD.S + 0.5)
    HUD.ox, HUD.oy = placePanel("vehicle", panelW, panelH, sw, sh, defaultOX, defaultOY)
    HUD.oy = HUD.oy + math.floor((1 - HUD.vis) * 14 * HUD.S + 0.5)
    panelBackground(panelW, panelH)

    local fuelFrac = st.fuel ~= nil and clamp(st.fuel / CONST.fuelMax, 0, 1) or 0
    local hpFrac   = clamp((st.hp - CONST.hpMin) / (CONST.hpMax - CONST.hpMin), 0, 1)
    if HUD.vehKey ~= st.key then
        HUD.vehKey = st.key
        HUD.fuel, HUD.hp = fuelFrac, hpFrac
    end
    local k = 1 - math.exp(-dt * 8)
    HUD.fuel = HUD.fuel + (fuelFrac - HUD.fuel) * k
    HUD.hp   = HUD.hp   + (hpFrac   - HUD.hp)   * k

    local sy = speedTop + 4
    text(ff, tostring(st.speed), pad, sy, COL.text)
    text(fl, "KM/H", pad + numW + 5, sy + speedH * 0.79 - lblH * 0.79, COL.dim)

    local cy = panelH - pad - cs + 2
    chip(pad,                 cy, cs, "engine", st.engine, COL.engine)
    chip(pad + (cs + cg),     cy, cs, st.locked and "lock" or "unlock", st.locked, COL.locked)
    chip(pad + (cs + cg) * 2, cy, cs, "gauge", st.speedLimit, COL.limiter)

    fillBox(dx, 14, 1, panelH - 28, COL.divider)

    local rx = dx + 1 + 16
    local top = (panelH - rightH) / 2

    local fuelCol = st.fuel ~= nil and levelColor(HUD.fuel) or COL.off
    local fuelGlow = (st.fuel ~= nil and st.fuel <= CONST.fuelBlink) and pulse(7, 0.2) or 1
    drawVehicleRow(rx, top, rightW, "fuel", "FUEL", st.fuel ~= nil and (tostring(st.fuel) .. " L") or "--", HUD.fuel, fuelCol, fuelGlow)

    local hpCol = levelColor(HUD.hp)
    local hpGlow = st.hp <= CONST.hpMin and pulse(7, 0.2) or 1
    drawVehicleRow(rx, top + rowH + rowGap, rightW, "wrench", "HP", tostring(math.floor(st.hp + 0.5)), HUD.hp, hpCol, hpGlow)
end

-- ----------------------------------------------------------------------------
-- Main loop HUD
-- ----------------------------------------------------------------------------

function drawVoiceOverlay(names, sw, sh)
    if #names == 0 then return end
    local font = HUD.fonts.voice
    local lineH = math.max(18, fontH(font) + 4)
    local iconS = lineH * 0.72

    local maxW = 0
    for _, name in ipairs(names) do maxW = math.max(maxW, textW(font, name)) end
    local boxH = #names * lineH + 6
    local panelW = iconS + maxW + 18

    local defaultOX = math.floor(420 * HUD.S + 0.5)
    local defaultOY = sh - math.floor(80 * HUD.S + 0.5) - math.floor(boxH * HUD.S + 0.5)
    HUD.ox, HUD.oy = placePanel("voiceOverlay", panelW, boxH, sw, sh, defaultOX, defaultOY)
    fillBox(0, 0, panelW, boxH, 0x8C0E1118)

    for i, name in ipairs(names) do
        local y = 3 + (i - 1) * lineH
        icon("mic", 6, y + (lineH - iconS) / 2, iconS, COL.mic)
        text(font, name, iconS + 12, y + (lineH - fontH(font)) / 2, COL.text)
    end
end

local VOICE_DEMO_NAMES = { "Nick_Name [0]", "Another_Nick [12]", "John_Doe [15]", "Vasya_Pupkin [228]" }

function drawNametagOverlays(sw, sh)
    voiceState.anyoneSpeaking = false
    local speakers = {}
    local showOverlay = cfg.panel.voiceOverlay.enabled or (moving and moving.id == "voiceOverlay")
    local mic = HUD.tex.icon_mic
    local size = math.max(12, math.floor(sh * 0.018 + 0.5))
    local camX, camY, camZ = getActiveCameraCoordinates()

    for id = 0, 999 do
        if sampIsPlayerConnected(id) and isPlayerSpeaking(id)
            and getVoiceDistanceGain(id, camX, camY, camZ) >= 0.01 then
            voiceState.anyoneSpeaking = true
            if showOverlay and #speakers < 5 then
                speakers[#speakers + 1] = sampGetPlayerNickname(id) .. " [" .. tostring(id) .. "]"
            end
            local ok, ped = sampGetCharHandleBySampPlayerId(id)
            if mic and ok and doesCharExist(ped) and isCharOnScreen(ped) then
                local x, y, z = getCharCoordinates(ped)
                local dx, dy, dz = x - camX, y - camY, z - camZ
                if dx * dx + dy * dy + dz * dz <= CONST.nametagDistance * CONST.nametagDistance
                    and isLineOfSightClear(camX, camY, camZ, x, y, z + 0.8, true, false, false, true, false) then
                    local sx, sy = convert3DCoordsToScreen(x, y, z + 1.05)
                    renderDrawTexture(mic, math.floor(sx - size / 2 + 0.5), math.floor(sy - size - 19 + 0.5), size, size, 0, COL.mic)
                end
            end
        end
    end

    if showOverlay then
        if #speakers == 0 and moving and moving.id == "voiceOverlay" then speakers = VOICE_DEMO_NAMES end
        drawVoiceOverlay(speakers, sw, sh)
    end
end

local DEMO_VEHICLE = {
    key = -1, fuel = 120, speedLimit = true, locked = false,
    speed = 87, hp = 850, engine = true, isDriver = true,
}

function drawHud()
    local sw, sh = getScreenResolution()
    local S = math.max(sh / 1080, CONST.minScale)
    if HUD.sh ~= sh or HUD.scale ~= S then
        HUD.sh, HUD.scale = sh, S
        buildFonts(S)
    end
    HUD.S = S

    local now = os.clock()
    local dt = clamp(now - (HUD.lastClock or now), 0, 0.1)
    HUD.lastClock = now

    if not sampIsLocalPlayerSpawned() or isGamePaused() then return end

    local movingId = moving and moving.id

    HUD.alpha = 1
    if cfg.panel.player.enabled or movingId == "player" then
        drawPlayerPanel(sw, sh, dt)
    end

    local st = readVehicleState()
    local isDriver = st and st.isDriver
    if isDriver then HUD.veh = st end
    local showVehicle = isDriver or movingId == "vehicle"
    HUD.vis = clamp(HUD.vis + (showVehicle and dt or -dt) * 6, 0, 1)

    local vehSt = HUD.veh
    if movingId == "vehicle" and not isDriver then vehSt = DEMO_VEHICLE end
    if (cfg.panel.vehicle.enabled or movingId == "vehicle") and HUD.vis > 0.01 and vehSt then
        HUD.alpha = HUD.vis
        drawVehiclePanel(sw, sh, dt, vehSt)
        HUD.alpha = 1
    end

    drawNametagOverlays(sw, sh)
end

function hudThread()
    while not sampIsLocalPlayerSpawned() do wait(100) end
    loadTextures()
    while true do
        wait(0)
        if HUD.reloadTextures then
            HUD.reloadTextures = false
            loadTextures()
        end
        local ok, err = pcall(drawHud)
        if not ok and err ~= HUD.lastError then
            HUD.lastError = err
            print("HUD error: " .. tostring(err))
        end
    end
end

function releaseTextures()
    for name, t in pairs(HUD.tex) do
        pcall(renderReleaseTexture, t)
        HUD.tex[name] = nil
    end
end

function hudCleanup()
    releaseFonts()
    releaseTextures()
end

function onD3DDeviceLost()
    releaseTextures()
end

function onD3DDeviceReset()
    HUD.reloadTextures = true
end

-- ============================================================================
-- Addresses / offsets (GTA SA 1.0 US)
-- ============================================================================

local ADDR = {
    HANDLING_MGR   = 0xC2B9C8,
    CONVERT_DATA   = 0x6F5080,
    SETUP_SUSP_CAR = 0x6A65D0,
}
local HANDLING_SIZE = 0xE0

local VEH = {
    HANDLING_PTR = 0x384,
    RT_FLAGS     = 0x38C,
    CUR_GEAR     = 0x4B4,
    GEAR_CHANGE  = 0x4B8,
    MASS         = 0x8C,
    TURN_MASS    = 0x90,
    AIR_RES      = 0x98,
    BUOYANCY     = 0xA0,
    COM          = 0xA4,
}

local H = {
    MASS              = 0x04,
    TURN_MASS         = 0x0C,
    DRAG_MULT         = 0x10,
    COM_X             = 0x14,
    COM_Y             = 0x18,
    COM_Z             = 0x1C,
    PERCENT_SUBMERGED = 0x20,
    BUOYANCY          = 0x24,
    TRACTION_MULT     = 0x28,
    DRIVE_TYPE        = 0x74,
    ENGINE_TYPE       = 0x75,
    NUM_GEARS         = 0x76,
    TRANS_FLAGS       = 0x78,
    ENGINE_ACCEL      = 0x7C,
    ENGINE_INERTIA    = 0x80,
    MAX_VELOCITY      = 0x84,
    BRAKE_DECEL       = 0x94,
    BRAKE_BIAS        = 0x98,
    HAS_ABS           = 0x9C,
    STEERING_LOCK     = 0xA0,
    TRACTION_LOSS     = 0xA4,
    TRACTION_BIAS     = 0xA8,
    SUSP_FORCE        = 0xAC,
    SUSP_DAMPING      = 0xB0,
    SUSP_HIGH_DAMP    = 0xB4,
    SUSP_UPPER        = 0xB8,
    SUSP_LOWER        = 0xBC,
    SUSP_BIAS         = 0xC0,
    SUSP_ANTIDIVE     = 0xC4,
    COLLISION_DAMAGE  = 0xC8,
    MODEL_FLAGS       = 0xCC,
    HANDLING_FLAGS    = 0xD0,
    SEAT_OFFSET       = 0xD4,
    MONETARY_VALUE    = 0xD8,
    FRONT_LIGHTS      = 0xDC,
    REAR_LIGHTS       = 0xDD,
    ANIM_GROUP        = 0xDE,
}

local driveTypes  = {front = 'F', rear = 'R', full = '4'}
local engineTypes = {petrol = 'P', diesel = 'D', electric = 'E'}

-- ============================================================================
-- Memory access
-- ============================================================================

function rf(a)      return ffi.cast('float*', a)[0] end
function wf(a, v)   ffi.cast('float*', a)[0] = v end
function r8(a)      return ffi.cast('uint8_t*', a)[0] end
function w8(a, v)   ffi.cast('uint8_t*', a)[0] = v end
function ri32(a)    return ffi.cast('int32_t*', a)[0] end
function wi32(a, v) ffi.cast('int32_t*', a)[0] = v end
function ru32(a)    return ffi.cast('uint32_t*', a)[0] end
function wu32(a, v) ffi.cast('uint32_t*', a)[0] = v end

-- ============================================================================
-- Custom handling record
-- ============================================================================

local customBuf = ffi.new('uint8_t[?]', HANDLING_SIZE)
local CUSTOM    = tonumber(ffi.cast('uintptr_t', customBuf))

local driveIdCache = {}

function findDriveId(stock, driveByte)
    local cached = driveIdCache[driveByte]
    if cached then return cached end
    local stockId = ri32(stock)
    local base = stock - stockId * HANDLING_SIZE
    for i = 0, 209 do
        if r8(base + i * HANDLING_SIZE + H.DRIVE_TYPE) == driveByte then
            driveIdCache[driveByte] = i
            return i
        end
    end
    return stockId
end

function build(d, stock)
    local tc, tr, br, su, com = d.traction, d.transmission, d.brake, d.suspension, d.com
    local drive, engine = driveTypes[tr[5]], engineTypes[tr[6]]
    if not drive or not engine then return false end
    if not (d.mass and d.mass > 0) then return false end

    local c = CUSTOM
    ffi.copy(customBuf, ffi.cast('void*', stock), HANDLING_SIZE)

    wf(c + H.MASS, d.mass)
    wf(c + H.TURN_MASS, d.turnMass)
    wf(c + H.DRAG_MULT, d.drag)
    wf(c + H.COM_X, com[1]); wf(c + H.COM_Y, com[2]); wf(c + H.COM_Z, com[3])
    w8(c + H.PERCENT_SUBMERGED, d.submerged)
    wf(c + H.TRACTION_MULT, tc[1])
    wf(c + H.TRACTION_LOSS, tc[2])
    wf(c + H.TRACTION_BIAS, tc[3])
    w8(c + H.NUM_GEARS, tr[1])
    wf(c + H.MAX_VELOCITY, tr[2])
    wf(c + H.ENGINE_ACCEL, tr[3] * 0.4)
    wf(c + H.ENGINE_INERTIA, tr[4])
    w8(c + H.DRIVE_TYPE, drive:byte())
    w8(c + H.ENGINE_TYPE, engine:byte())
    wf(c + H.BRAKE_DECEL, br[1])
    wf(c + H.BRAKE_BIAS, br[2])
    w8(c + H.HAS_ABS, br[3] and 1 or 0)
    wf(c + H.STEERING_LOCK, d.steering)
    wf(c + H.SUSP_FORCE, su[1])
    wf(c + H.SUSP_DAMPING, su[2])
    wf(c + H.SUSP_HIGH_DAMP, su[3])
    wf(c + H.SUSP_UPPER, su[4])
    wf(c + H.SUSP_LOWER, su[5])
    wf(c + H.SUSP_BIAS, su[6])
    wf(c + H.SUSP_ANTIDIVE, su[7])
    wf(c + H.SEAT_OFFSET, d.seat)
    wf(c + H.COLLISION_DAMAGE, d.damage)
    wu32(c + H.MONETARY_VALUE, d.cost)
    wu32(c + H.MODEL_FLAGS, d.modelFlags)
    wu32(c + H.HANDLING_FLAGS, d.handlingFlags)
    wu32(c + H.TRANS_FLAGS, d.handlingFlags)
    w8(c + H.FRONT_LIGHTS, d.lights[1])
    w8(c + H.REAR_LIGHTS, d.lights[2])
    w8(c + H.ANIM_GROUP, d.animation)

    callMethod(ADDR.CONVERT_DATA, ADDR.HANDLING_MGR, 1, 0, c)

    if d.type ~= "bike" then
        wi32(c + 0x00, findDriveId(stock, drive:byte()))
    end

    local mv, acc = rf(c + H.MAX_VELOCITY), rf(c + H.ENGINE_ACCEL)
    return mv > 0 and mv < 100 and acc > 0 and acc < math.huge
end

-- ============================================================================
-- Swap / restore
-- ============================================================================

function refreshCache(carPtr, h, isAuto, airRes)
    wf(carPtr + VEH.MASS, rf(h + H.MASS))
    wf(carPtr + VEH.TURN_MASS, rf(h + H.TURN_MASS))
    wf(carPtr + VEH.AIR_RES, airRes)
    wf(carPtr + VEH.BUOYANCY, rf(h + H.BUOYANCY))
    wf(carPtr + VEH.COM,     rf(h + H.COM_X))
    wf(carPtr + VEH.COM + 4, rf(h + H.COM_Y))
    wf(carPtr + VEH.COM + 8, rf(h + H.COM_Z))

    if isAuto then callMethod(ADDR.SETUP_SUSP_CAR, carPtr, 0, 0) end

    local maxGear = r8(h + H.NUM_GEARS)
    if r8(carPtr + VEH.CUR_GEAR) > maxGear then
        w8(carPtr + VEH.CUR_GEAR, maxGear)
        wf(carPtr + VEH.GEAR_CHANGE, 0.0)
    end
end

function syncFlags(carPtr, from, to)
    local diff = bit.bxor(from, to)
    if diff == 0 then return end
    local cur = ri32(carPtr + VEH.RT_FLAGS)
    wi32(carPtr + VEH.RT_FLAGS, bit.bor(bit.band(cur, bit.bnot(diff)), bit.band(to, diff)))
end

local active = nil

function apply(car, d)
    local carPtr = getCarPointer(car)
    if carPtr == 0 then return false end

    local stock = ru32(carPtr + VEH.HANDLING_PTR)
    if stock == 0 or stock == CUSTOM then return false end
    if not build(d, stock) then return false end

    local stockDrag, stockAir = rf(stock + H.DRAG_MULT), rf(carPtr + VEH.AIR_RES)
    local customDrag = rf(CUSTOM + H.DRAG_MULT)
    local airRes = stockDrag > 0 and customDrag * (stockAir / stockDrag) or stockAir

    active = {
        car = car,
        stock = stock,
        stockAir = stockAir,
        stockFlags = ru32(stock + H.HANDLING_FLAGS),
        customFlags = ru32(CUSTOM + H.HANDLING_FLAGS),
        isAuto = not (isCharInAnyBoat(PLAYER_PED) or isCharInAnyHeli(PLAYER_PED) or isCharInAnyPlane(PLAYER_PED) or isCharOnAnyBike(PLAYER_PED)),
    }
    wu32(carPtr + VEH.HANDLING_PTR, CUSTOM)
    syncFlags(carPtr, active.stockFlags, active.customFlags)
    refreshCache(carPtr, CUSTOM, active.isAuto, airRes)
    return true
end

function restore()
    local st = active
    active = nil
    if not st or not doesVehicleExist(st.car) then return end
    local carPtr = getCarPointer(st.car)
    if carPtr == 0 then return end

    wu32(carPtr + VEH.HANDLING_PTR, st.stock)
    syncFlags(carPtr, st.customFlags, st.stockFlags)
    refreshCache(carPtr, st.stock, st.isAuto, st.stockAir)
end

function tryApply(car)
    local ok, sampId = sampGetVehicleIdByCarHandle(car)
    local d = ok and vehicles[launcherType[sampId]]
    if not d then return true end
    return apply(car, d)
end

-- ============================================================================
-- State persistence (survives script reload)
-- ============================================================================

pcall(ffi.cdef, [[ unsigned long __stdcall GetCurrentProcessId(void); ]])

local STATE_FILE = getWorkingDirectory() .. "\\config\\srp_launcher_state.json"

function sessionKey()
    local ip, port = sampGetCurrentServerAddress()
    return ("%d|%s:%d"):format(tonumber(ffi.C.GetCurrentProcessId()), ip, port)
end

function saveState()
    local state = {
        key = sessionKey(),
        player = launcherData.player,
        vehicle = launcherData.vehicle,
        vehicles = {},
    }
    for id, typeId in pairs(launcherType) do
        state.vehicles[tostring(id)] = { type = typeId }
    end
    local f = io.open(STATE_FILE, "w")
    if f then
        f:write(encodeJson(state))
        f:close()
    end
end

function loadState()
    local f = io.open(STATE_FILE, "r")
    if not f then return end
    local ok, state = pcall(decodeJson, f:read("*a"))
    f:close()
    os.remove(STATE_FILE)
    if not ok or type(state) ~= "table" or state.key ~= sessionKey() then return end

    launcherData.player = state.player or launcherData.player
    launcherData.vehicle = state.vehicle or {}
    for sid, v in pairs(state.vehicles or {}) do
        local id = tonumber(sid)
        if sampGetCarHandleBySampVehicleId(id) then
            launcherType[id] = v.type
            spawnLauncherText(id, v.type)
        end
    end
end

-- ============================================================================
-- Mimgui
-- ============================================================================

function onWindowMessage(msg, wparam)
    if msg ~= 0x100 or wparam ~= vkeys.VK_ESCAPE then return end

    if moving then
        consumeWindowMessage(true)
        stopMoving(false)
    elseif settingsWindow[0] then
        consumeWindowMessage(true)
        if pickingPttKey then
            pickingPttKey = false
        else
            settingsWindow[0] = false
        end
    end
end

imgui.OnInitialize(function()
    imgui.GetIO().IniFilename = nil
end)

local WINDOW_WIDTH = 390

function drawPanelSettings(p)
    local c = cfg.panel[p.id]

    if imgui.Checkbox(p.label .. "##en_" .. p.id, ui.enabled[p.id]) then
        c.enabled = ui.enabled[p.id][0]
        saveConfig()
    end

    if c.x ~= nil then
        imgui.SameLine(236)
        if imgui.Button("Сброс##rst_" .. p.id) then
            c.x, c.y = nil, nil
            saveConfig()
        end
    end

    imgui.SameLine(290)
    if imgui.Button("Переместить##mv_" .. p.id) then
        startMoving(p.id)
    end
end

function drawVoiceSettings()
    if imgui.Checkbox("Микрофон", ui.voice.micEnabled) then
        cfg.voiceState.micEnabled = ui.voice.micEnabled[0]
        if not cfg.voiceState.micEnabled then
            voiceState.lastPtt = false
            voice.set_ptt(false)
        end
        saveConfig()
    end
    if imgui.IsItemHovered() then
        imgui.SetTooltip("Разрешает передачу голоса в войс-чат.\nЕсли выключено, микрофон не будет активироваться\nни клавишей, ни режимом 'Включить микрофон'.")
    end

    if imgui.Checkbox("Звук", ui.voice.audioEnabled) then
        cfg.voiceState.audioEnabled = ui.voice.audioEnabled[0]
        voice.set_audio_enabled(cfg.voiceState.audioEnabled)
        saveConfig()
    end
    if imgui.IsItemHovered() then
        imgui.SetTooltip("Включает или выключает звук голосового чата.")
    end

    if imgui.Checkbox("Звук твоего ПК в voice", ui.voice.loopback) then
        cfg.voiceState.audioSource = ui.voice.loopback[0] and 1 or 0
        voice.set_audio_source(cfg.voiceState.audioSource)
        voiceLog("audio source = " .. tostring(cfg.voiceState.audioSource))
        saveConfig()
    end
    if imgui.IsItemHovered() then
        imgui.SetTooltip("Передаёт в войс звук с твоего ПК вместо микрофона.\nГлушит войс от других")
    end

    if imgui.Checkbox("Слышать всех в зоне стрима", ui.voice.hearEveryone) then
        cfg.voiceState.distanceEnabled = not ui.voice.hearEveryone[0]
        saveConfig()
    end
    if imgui.IsItemHovered() then
        imgui.SetTooltip("Отключает ограничение по расстоянию:\nбудешь слышать всех игроков в зоне стрима на полной громкости.")
    end

    if imgui.Checkbox("Слышать voice в AFK", ui.voice.hearInAfk) then
        cfg.voiceState.hearInAfk = ui.voice.hearInAfk[0]
        voice.set_afk_listen(cfg.voiceState.hearInAfk)
        saveConfig()
    end
    if imgui.IsItemHovered() then
        imgui.SetTooltip("Позволяет слышать голосовой чат,\nкогда игра свёрнута или находится в паузе/AFK.")
    end

    if imgui.Checkbox("Включить микрофон", ui.voice.micAlwaysOn) then
        cfg.voiceState.micAlwaysOn = ui.voice.micAlwaysOn[0]
        saveConfig()
    end
    if imgui.IsItemHovered() then
        imgui.SetTooltip("Если включено: микрофон работает постоянно,\nа выбранная клавиша временно выключает его (режим mute).\nЕсли выключено: микрофон работает только\nпри удержании выбранной клавиши (режим push-to-talk).")
    end
    imgui.SameLine(290)
    local keyName = vkeys.id_to_name(cfg.voiceState.key) or tostring(cfg.voiceState.key)
    if imgui.Button((pickingPttKey and "..." or keyName) .. "##ptt_key", imgui.ImVec2(90, 0)) then
        pickingPttKey = not pickingPttKey
    end
end

imgui.OnFrame(
    function() return settingsWindow[0] and not moving end,
    function()
        local sw, sh = getScreenResolution()
        imgui.SetNextWindowPos(imgui.ImVec2(sw / 2, sh / 2), imgui.Cond.FirstUseEver, imgui.ImVec2(0.5, 0.5))
        imgui.SetNextWindowSizeConstraints(imgui.ImVec2(WINDOW_WIDTH, 0), imgui.ImVec2(WINDOW_WIDTH, 1000))

        imgui.Begin("SRP Launcher", settingsWindow, imgui.WindowFlags.NoCollapse + imgui.WindowFlags.AlwaysAutoResize)

        imgui.Text("Панели")
        imgui.Separator()
        for _, p in ipairs(PANELS) do
            drawPanelSettings(p)
        end

        imgui.Spacing()
        imgui.Text("Войс")
        imgui.Separator()
        drawVoiceSettings()

        imgui.End()
    end
)

imgui.OnFrame(
    function() return moving ~= nil end,
    function()
        if not moving then return end
        local sw, sh = getScreenResolution()
        imgui.SetNextWindowPos(imgui.ImVec2(sw / 2, sh - 40), imgui.Cond.Always, imgui.ImVec2(0.5, 0))

        local flags = imgui.WindowFlags.NoDecoration + imgui.WindowFlags.NoInputs
            + imgui.WindowFlags.NoFocusOnAppearing + imgui.WindowFlags.NoBringToFrontOnFocus
            + imgui.WindowFlags.AlwaysAutoResize
        imgui.Begin("##srp_move_hint", nil, flags)
        imgui.Text(moving.pending and "Отпустите ЛКМ..." or "ЛКМ - сохранить позицию   |   ПКМ / Esc - отмена")
        imgui.End()
    end
)

-- ============================================================================
-- Main
-- ============================================================================

function main()
    while not isSampfuncsLoaded() or not isSampLoaded() do wait(100) end
    while not isSampAvailable() or not isOpcodesAvailable() do wait(100) end

    repeat wait(0) until sampGetCurrentServerName() ~= "SA-MP"
    local serverName = sampGetCurrentServerName()
    if not (serverName:find("Samp%-Rp%.Ru") or serverName:find("SRP")) then
        thisScript():unload()
        return
    end

    sampRegisterChatCommand("srp", toggleSettings)
    voice.set_audio_source(cfg.voiceState.audioSource)
    voice.set_afk_listen(cfg.voiceState.hearInAfk)

    pcall(loadState)

    lua_thread.create(hudThread)
    lua_thread.create(voiceThread)

    local failedCar = nil
    local lastCar = getPlayerCar()

    while true do
        wait(0)

        updatePttPicking()
        updateMoving()

        local car = getPlayerCar()

        if active and active.car ~= car then pcall(restore) end

        if car ~= lastCar then
            launcherData.vehicle = {}
            if car then
                HUD.vehKey = nil
                HUD.vis = 0
            else
                failedCar = nil
            end
        end

        if car and not active and car ~= failedCar then
            local ok, res = pcall(tryApply, car)
            if not ok or res == false then
                failedCar = car
                if active then pcall(restore) end
            end
        end

        lastCar = car
    end
end

function onScriptTerminate(script, quitGame)
    if script ~= thisScript() or quitGame then return end
    pcall(saveState)
    voice.destroy()
    pcall(restore)
    pcall(hudCleanup)
    destroyLauncherTexts()
end

-- ============================================================================
-- HUD icons (PNG, base64)
-- ============================================================================
HUD_ICON_B64.corner_bl = "iVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAYAAABzenr0AAABk0lEQVR42sWXLUsEURSGnzuzCzZZwTXahPWjiEWwGCwGswgi2NS/4G9QsAs2LXabBovFpAiaTCbFYJHdmdfguXAZZF3X3XsPXObMhLnPfc/XjJMkEloGlKkBXs1XKoD31Ao8m1+mArhLrcCt+S4VwA3wab5SADwBD6kqwZ/6MlUiZnY9r9xHMyfJ2cb3wJQpksVUIAcK4NgqoUyhAMAY8Ag0YpalT8LcZsKRbVzEVCA8baOiQharCnzivQH7Mce0C75HXBCSa2DRQpHHAgg/UFo2I+r2zA07BASdMLfWvGN+J0YOhFYANeAEODQV2rFCEOaDP/0psG4Q9VgAHsLH/gJYGQZEtzpXMJ5XgTPbvDPIsf1bo/EQBbABHFh+DK5bSuplOUmZ+duSPvRtbUml/mH8YTlJNfPnJF0F7+kbhD5WLQDak/RSASn+AuD6/DXMgvxoArvWuJpB7hRBF3X9lGEvlgfJOAFsAZvA7A8dVhUYNwiAatPy6iwBa8AyMA2MDEuBbiDeWsACMA/MAJPAKDAOZF8L975U4sKYDQAAAABJRU5ErkJggg=="
HUD_ICON_B64.corner_br = "iVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAYAAABzenr0AAABlElEQVR42sWWsS5EQRSGvzv3ehWNUKg9gHgDap3EE3gGEgUVIRqNRqugkGhkq0VCtZUgaykkZN37a84kk2tZu3ZnTjKZuTe59//Pf2b+OZkkkTAcaaNKRcCr3k6twEsqApXNrdQKNFMRyGxuZAmOoYzABzDjEp6AG+DOJdyAp4BcQvM7Aoi9Byqr/y0wlcIJPYEdoATymAp4nA4wCTzHvoxKy34TaAM5oFgKVLXsO14VF7H2Dlgz6Z0vSQwFSpP7ApizMlSxCMjAusCsuZ8LSkIx5uw/gQlg2cBzUyRKS9Y18A1gz5Itv12LYyqBBz8EFgNwxSDgwU+A+WAvaNxdsYKaHwIL/cBHScC7XAGsA0uB5L8qXIwg69L+8wasAruB0fQvr4aLSlI3eD6TNC0JSYWkzNZ9x6AEyhrwvaSVALD4K7Af/U6BAjfLg272EdgGtmydBRY7WHscEFANNOuxSZvAAbAPPNi7vJfBDEOgV7wD19ZAHgPnQZY/mssgUQTX5RPwCrSAK6ABXJqH178p7cz/O74A/b955YnUN8gAAAAASUVORK5CYII="
HUD_ICON_B64.corner_tl = "iVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAYAAABzenr0AAABpklEQVR42sWXPU7DQBCFv10bgUTBn4CSClAgNBESIKWhoKWhoUGgFEiAOArcIKJAXIGaE9DRcAEuQBecoZkVK0OCHdu7T7K8suy8N2+eJ2sjItQEAyTAV+56C9gFOsA2sAbMAcuANTUIyBNboAscA4fAFjAz8uGKAhIg0/UqcA6cAe3cfUNAVKzxhE8swOoPCrACXANXukavZ3qfT/obIlL2SPVsRORGRD7kBwMRyaQEyhAbj3xHRF5yxEOZAGXIra57IvJZldjBFky56+sd0Admtcfp2P4WQFqA3GiYHoFTfd0SPSojLUAO8AwcAQNgihph/xkuQ+CpKfJxAtxku1fbGyEfNYjcdLsAHpok/0uAVdtbwKsS26pJL9oCP/F97w+kMfK8AKvWXwIH3uvWKFwLXJULwLuex4W0dgcSnXS3wJLmoHFy54CrfjFXvQkhwHrV91REForcd8ACb8CGirGhBLidzT6wGZrcD+GJt3cjtACju1dCV+8I13X0EjJ8voA9YFrtjyKg4225iCGgTURY/VaLEkBHOh/TASMiWazqnQM2pgPf94mlrxf1FVQAAAAASUVORK5CYII="
HUD_ICON_B64.corner_tr = "iVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAYAAABzenr0AAABqElEQVR42sXWPYvVQBTG8d9k76JgI/oB7LTwpdhGLS0EexsbC7fYRvwoWmolKCJY21poYSlWvoCdlaigCBbK3ZtjMwOz1yh72ZvJA2GSEJI/z3nOyaSICPT4ih/4iLd4jVd4b69mWCCsQSkD/Eu/8A7P8RQvM+zaQGqAeg0kdEvPv8EjPMTnfG8jg4ziQIHp84dSvv8F93A3n6d89CsTxGpaRMS8uv4UETcjIkWEiJjldd/HqgBF/RLIi4g4W0GksQGGQH5GxHZ+cbdfiO6gXVR1wxHcx+0q0OmgIVwpThlkhie4nkMZ/2vVdQIUzbGJZ7iy1E1/qbN+bWaIy3g80MKjA9QQ13AHuxmiSQmGynEDD4am5tgAZYrOsZV/bF09MTvjqtT9cG7RrhrbTQDKz2oXF7GTS9C1KkFRsfw7TuYVooUDqrofx62cjY2WDtT7jeLCt1YZqAO5wDFsFxdaOlCykPABp9G3dKA4HjiFCy1DONQRV1tnYHn2XEJqnQHVjvs3zk3hQNk9H8L5KQDqmbA1FUDRmakAyndPTO3A0Sm6YM9MmNqB7g9JC92BTh0L8gAAAABJRU5ErkJggg=="
HUD_ICON_B64.icon_bone = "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"
HUD_ICON_B64.icon_coin = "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"
HUD_ICON_B64.icon_engine = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAEk0lEQVR42u2bTcgVVRjHf2fmvi6C1w9aiCJqCGq1il4VFyUtaisY7aUPqHatpEWrFr0tUwRFW7QUFArc+AFCESpFiyDUSMtFBAkV2pf33pmnxfsceDzMjPdjztzJOwcOZ+7c+84553+ej//zPPM6EWGeW8Kctw6ADoAOgA6ADoAOgDluvQjPdJHXLG0GIAHyBqS2tjlcjVTYmdNZG2nzfxTM1QoJ8KfyIvAhsDWCKgjwE3AIuFCXJNQhAYkubhPwHbAYWQXuAk8DPyvI+ay9gAdgl25+oJ9j9AGwGljSz0kbVMCfwA86Lui9pECEsxGfmRaoUK7PBrgVzD1TCfCb/RZYrniuU8BH6a5irR/oXK2xAaEXeBI4BjxvTjwFPgfe1+us4uQz4L2Sv38TuFanF0jaSlAaI1wiUkdPdFyW+O2wmdNNu/Y6VMCL7RLwlbHYdRtB+9yTwBvGA0kbqPAmHYf6XCnZ2KQq5QEZAK/rtQehyCZIU0bQL2w9cB1YE0nnrWv1IHtJqOIn0oQXiEWF/ck+BqyqAOFd/c67xQy4F1sCnFlMHojd2pot/UbgDLBDN5cGUnE34AR94AvgbeDXKs5QBYCr0CVXoqMuYji8BThXAUJR+xQ4ULWuIgDCjYTo+c0vAC/ovUtqnPx3LkIOIFMQzgPbjQpQYgBFw+etwJ+l5KnCR642186MTkQ2ishV45uviMgG8z0ReqrjFhG5ofMOtQ9EJDPryXX8XUTWBXt4oCcFrHA9cBr4HvhGDZv3v6levwXsVl3rA3uUpsqYrm6c5sX+NvAScFU/pyoJySQMtVcg/seB/QaMM8BTJv4G2BnoXq4xQOyW6Zy3geeAfcDjOv9e4B3zm7GIkNf5RROEOB0X9YQ/U1ckBbahyeyyB34AXDT3/1IAZBom6CloaoyZAP+o0Rnq7+7POJudGze8oOtajEGFPc08CDyrEtAHnmkwC1xFlb2kDiddR2/EcPkV7bNIg9OGwkgebDRtoADSuspQMs+lsWRea4PeE9wCfjPJj23AuhmkwWi6OuwzOIdYyfvv1fFi8P0jA4ArkYJHVgXCjf2tkVNuKjwOuNNg+XucXEFqagnJNAD4IOY+cFTvr1KW9SVw2VBjacnBeSL0rxKhe0xpBD29XAZ+0SjwJvCRTuJGOBHX0OZ9mSwMhsaW0F5J2PiJ9nGyrP0G7EVqEiOnNEgr+o1M6wXSh9TpisRxD7BZgUgjb/6czpdpr4oF3CQAZCb6k5LTzgMAtunCNpvkhauph5vfoWtLTXdBKT1TQ96vk+F5MM4GeXefs9sZgFDXewFZQVK0F9gu23326pLmCZIytZgkLe6N0AlWKjQDU7f3J38deFmN6TSF0zrS4nfGzQozorXPWSlKvBZkaP2i+sor3JQATFIYyRWUaIURC8LHwKslILS+NNab8l2ARCUABWFgWJlEIj9DVTlbIS5Ss7yJ4miRJOQRs0QJNZfH6yhYOPOCxJF5fEEirBUuAU9EkoAfga8fUrec2UtS/8t3hXuRLHUSsR5QK8Cu+79Buv8Y6QDoAOgA6ADoAJjX9h9F8xPtj5pcxwAAAABJRU5ErkJggg=="
HUD_ICON_B64.icon_food = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAFT0lEQVR42u2bTYgcRRTHf93T7kYiuzDRXBIFiYheAibmEBVBNupBT148iCgiHtSDGvTgQQkeFBeR4BeIxxzEg/gVwYO6EowEPxMVRPAQDCtmEYwx7OzO9DwP+yp5Vqp7enZmd7o7U1BMbdebmnr/fvU+tyIRIaNFQKzjLpBJqHSx0qTkt4au3dU+7BZ5XfL2H2UAEAW+EGUsEnuMRDlg+XPxkECIFNg8UIP7CgHgCC8CbtFnnwPtwCLu763ALuB34Jsem70euBz4GjjRA7AijMee1F2s618BTAGngbmM/YOI2B5pv1REDsu59qU+c/OISEM/7xCRBUP7klnLrRvr5wuG7qSIzHhr9dPtdzaLyEMi8oGIHBeRJfl/Oywim7z9IyLnAZDo53P6xSWz2D5D4xZKROQnnW+JSFfHO8wm3UZ36lxXaUVEfvTW65f5KRF5RkTm5fyWikgnY/9n10oyROsaPUtWCV7r0QhwCbBFxxMqig1gG/Cdipxr24ySnNDxFmAjcMqj7aVEU2AGeB24Wp+nnhKMzT5D+z+rhEJNvLm4wFkMjf01owxtTZ/MPwJ8osx3dG1rXYry2ZOxMrVEmX8SeFWZTfW5G8fm70KtKgA09E0/ALyoY2f6xEjAPDALHDFHt/IAOLHfrmfe6SYn7u4YzQI7gKeA34oCkFQAAPd23wAmjaJ1QCyoZHxkeJro51xV4e3fDdxgmHcK9RRwK3BUHTfU4ZE66AAn4g0Va/GkAuA+w3x7NR5lmQFwwdVOPdtWImLgXeB9leL2ID9SZgkAuM04Os4/WQaeHTCOKD0AjrFd3pGIgG+Bnz0PsFYAWMfmykA4e8T4AdRVAlxouyngYp8YVPSrAkCiIPjtj2FqWkquCEN+/fKFAkCR6POCBIAqAhBVHQAZALBojVLgQ9GyoXYm8OYuM755YqK0LGATs34H2BygWxzEjV1LCZg3dtZFX7s1Imtr7wB/Zdjj0zrf0r4BeNDz8QFOKgilkQC3sTngae/cbgA+BPYDvyjtRi/2dvR7dC5WR+Z+4DpzjDr6+ZVKVaLPRg6A87XngGOahUmNqDeBfT2qMwCPaw8lRW1y9M2imZv1OgLuDbWBJzxg3HzH9KxApOvRdQ3zbQXqFeD7IZbHhqYD3Bv/FHhMx7FhJNZnjRwdEhmahlGErn7wMbDX6JfSKUEHwn7gXuBPPS4Nk5DMy+n7FVpnFWLgNeAuA6iU0QxiwtEDwGfAPcDtrFR4pg1zUwEgzhjztshK0fQQ8DbniqfRqJkvkhTtevn2WY3OJnV+mpWc3LQpeyXAo8B7Om4B/wZSXSNnvmhWOPXq74vGdncyGPkH+DvwW92yeYRJH25wxzvfYlLRoXUjY99lADsvaxnHxKvckPQQ4yI0RVpLvUofiO3GIiWBXvnaoHOWWqpAbf1PgIfVLV/2/I2Wfi7VoTLkCqIHgRs9T7Kp3uoXqmvEsyy7vTpCJQFwG39LnaamEXunf/YMmoOIK1AUXVCRj4ypteNOoEtdUmLOI31HY5OGMcfpMHyJKuQEHQgvA3cCP+Ro/76tQBX+P8CCcFADqZuAm4GrNO9AQAluLSIhVQHAgpBqXHEoh/aAxi5pnQCwbnmcIebO85ys2xHwrUPem62VFahVYWQMwBiAMQBjAMYAjAEYAzAGYAzAGIAaARBKfUtJeOtmjIcGQMRKyeu4jpfNxaVfR1z3P2bK7q7kfzT8Cvu/sOjf3ZvxLk4+712WXM/u7h82Axc/m6H7iVHO5emiUhC6OjvKym8/V38HBqDfy9PrDQKruTy9WhCKXp9fTxB6Xv//D0ZW1HvicBO7AAAAAElFTkSuQmCC"
HUD_ICON_B64.icon_fuel = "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"
HUD_ICON_B64.icon_gauge = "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"
HUD_ICON_B64.icon_lock = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAFGElEQVR42u2bTYgcRRTHf9Uz2Y2oMaK7RPzARDE3E5EsePYjB+M3+HUSRdB40EsQPejV6EUE9WIQcoiCRgh6EQ+eclAT9RJRwSgmsLpuSJZBspmd6eehX+Gj7Jnpmame7cEuKHqmu/rVe/969fX+1U5EmHByQQaQIE8sNSdodANINfczMtHcnQQYrmQPcMYYny4CrgWuAy7Vey3gd+AUcD5ooFKBKBOAhjF8HrgfuBvYCWwBZoLybeAP4HvgM+AIsJQjayoA8ApvAl4AngGuCsrYruA9xaZF4F3gTfWQUkAoAwCv6O3AO8BNer8bDIJ5yQ6CDb3+COwFviwFBBGJmRt6fU5EOpKlNRFJ9XdX/3flvyl8lup/UVnPBnVEyTGNb+p1nzGoYwzsBAa3RaSluR08C9/zAO4L6ho7x+oC3jWfBA4AHb3ngn5+GjgMfA78CpzVZ5cDW4HdwEPANcF7ovKbWsf70bpDRLe/WURWteW7xgt8el1E5grImxORN4KuIUbuqtYVpTvEACBRRY4G7usVXxKRPUFXaeh7TrOXYV17j4gsB7K87KNGxroC4FvgkUDBVPM5EdmhZTaosYNkOi2LiNwiIisKQBrU8XAMLxjHeN96DRE5rgra1k9F5D5j/LDy/TsP5HhBKiLHAi+aOAAe+QXT6raFPo4wYvt3D+d4mIjIrnG9IBlznQ9wl1noiK7o2sCrwSww0hitMl5RmYmZEWzdbtQKkjGVA9hllEj1ehw4EawAR0n+3RPAt0Edtm6ZNABOlUt0/iZo7a/MFjjGGsMBXwdeAXC92W26SXuA39pekeOGpyNvYUW3ymGaUx1Yjy7g9+t5CiyWsMNczBl/No4b1EkihbfI2dvHThd66O/WE4BBM0TVZZYGwNSkGoD/OwDNEQBzZkXW6FOuGSns3hzQWA0t40ycMY0NgA8+pMEK7UyP+b6lQZFOBAA6Rmbe+uBMgaj0yAC4wOAbgG3AZfrs4iC87cvfoc9iRG28jNtyZoMZ4AngbwVjBTgJ/BKsDmWUqLBd2j4OPA/sAGYr3q0vKLfwFnAox5ZCADiz1D0APBrE89OA8iIn5p8Sf8BOemyYpEeZD4Gn+JdtkiIAODPYfQLco/3QTdGs4QfDJvAp8KAZHGXQNOh3Vy+r8W0V1DA7sSpnMTNDW214yexe+3qAF7AF+Am4JBDsu8a5irb85mDL7JmmFrAd+DMcD5o5I25H4/ObDGqpXr8AXgR+mzSPX3CvsBV4DbjT6JzqrLUbOGhs7DsN7jTo+QjMKSUtWhXu+2dVxx+Aq02fF7XpYNF1wLxx91TLfaPGb4i0wClrZdsCjpGxS5aQnR9mITTTY7px63GMZYQg6lrOs9lhNkMy5P2qgVD4fr0drgGoAagBqAGoAagBqAGoAagBqAGoAagBqAGoAaAfFy9lcfTEjw1K0fMFvSJC7ZwXZ4OweJWN35gDRnsYAP4K2BYBFsiiqysVbv01stD4gjmz6JmjpWEA+C4gG1KyT14+ovph8f1kvEZqGC5Hds6QosTIlcDP2uLWC6aNGEmNvtuB5UHEiKeVlskIhv3ad2aMwMRUREV5wcScLZhRW5bz6Pp+5Chk5Oi9U06OHiEjS8gjR4vQ4+8Bj5VMfZdFoR8CnmZIerzXAYm9wK1miqlqWiU7rP028MGoByRCT/CFtgE3khGnroKEyArZ8ZiTPfQf+cPJRoGPnqs2JSZFzicN+9lcUvGVoAx7TO4fhI7oFGcT7FoAAAAASUVORK5CYII="
HUD_ICON_B64.icon_unlock = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAFCklEQVR42u2bTYgdRRDHfzPvZXejohFkicSDJoacxIVgrlFRg0I8qCzqTUQFDxEvEXMVMbmJEPCgF8UYUCLiRRBEErxoNF4MqNkgCIKaD9cVjbvvzT+Hqcai8+Z97cy+WTINw5s3011d9e/uquqqnkQSa1yS6AIITGTufk1Kew2FTu2+O0DI1OqvCRhJxTMgCN6NQN8C3A5cb8/+Ai4AZ4AlV7dVNRBVAtBygl8DPADMA3PArcDGHm1+BU4Bx4APHBipAVF+kVTF1bLfKUn7JZ3RlaUrqWNXt8f7BUn7JLUjmqVeVQgfGN4t6WQPgbuSsj5XACWUr4xWJSBUJfyzblRX3H03+u9Lx95lUd1A46kqQKhC+BejEZcbWV/+kXRR0lIPQDoOCH+/P+pr1VdZSjAovMdMeXWdOZOz9z8D7wFfAD8Bi8AMMAtsA+41RTnr/INAI7N+ngCORkp2okowtd/tNqLdaMpL0iVJr0jaNAS9zZJej5aCn1FLku6QlJSxHMoCIJF03E1Zz/gFSfdES6Xl2iV234qm9kMGqBwYQSeciMCfGAAtx6xnMDMAFiXttDobTNhBNBOri6S7JP3tLIQH+MEylGIZo9+S9GWk6ILimnfCj0o7tJkvoH3CzZ6JABA6noumaWD0o1UIH1uWDyPamc227atdCukq9Gdouzva5ATf/1W3qRlbRxuN15xlkd23zWp4XsYWYlzmAO52G5/A8PfANw6YcUto+y1wOupXDnwmAUBgbot7Fkb7c2OwVZKPIeBTA3cZ6Nj9TATKmgEQHJsp4MboGcBCifu1zGi/CZwzoWfs+eFJB0Q2FgBwvmQAUuCsLbd99v9d4Lj1250UAEnBNF8pedeeOd3yXNS/6hgSS6oIXdjIp+5/d73EBMucCaVGhlKu8nLVA9AeA7DEeWStPvXaE1hicrGDUgEIwYcscoLOF2jhJXNWOhMc3KECJu0htXkgtA3YCtxg7641Zyiuf5+9KydqM/zoL5q/sGD9JoM8xX4hMW9jnwReAO4Epmu+rP8DvgPeAI4M8heKAEicp/c28HiBKSpyhEo3VyPoKK/YjwJPA/8WzYReACRO2R0D9rrNR7qO/AXZEv8EeMQpRw0yg2E/f8CEXzZCLbfdrfMVrFPbeN8LvOziCX1nQCCwGfgBuC4iHJbGnzUd+U09wukyq7QD+C3WB+0epqMD7CHP3HZdYjIFPgNesvi+aiZ8AtwGHATudzxnZrX2AO84GfuawbnIqUiAX4BHo/R13cpF4/G0BWoyJ8ecATCUHzDrpntm9b424TdM2MEZ5NcsASeBW5wPkrhs01AATBWEwPy6qmMJa79XPGJ6lM2QRnxeNxCGft5shxsAGgAaABoAGgAaABoAGgAaABoAGgAaABoAGgDol99XRXl/KogNatgzC0URoeUeDaejsHidhZ/pAcbyKAD84RqGTPAu8ujqYo1Hf4U8NL4rOrMo4PdRADgVJRsy4Gbyo/B1D4sfIs9rZC7DlZCfNWTYxMhNwI824n4WrLfESOb43UF+zK5vYiSklc6RJxgO2dqZcgRT1xE1zQsG5d4x3g+aTFek6/slRyFPjj68zpOjH5MnS3p+mTpMevwt8s9UJp36Hic9fgR4hhHT40UHJJ4HdjoTU9dyifyg9mHg/XEPSMQzIVTayv+fvCY1TIgskh+POVvA/9ifzrYm8WV3yd8sl/LtcFpzT3DkY3KXAZiLdJI3tv90AAAAAElFTkSuQmCC"
HUD_ICON_B64.icon_virus = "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"
HUD_ICON_B64.icon_wrench = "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"
HUD_ICON_B64.icon_mic = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAAOySURBVHhe7ZstUBwxFMeRSCQSiUQikUimCtVBVJxEInGVlZXISiQSiURWIpHIOujvv3nc3F2S3e3dy3Kh+c1kts17eR+5fOxulp1Go9FoNKbn7e3tkHKyUI5M9Ll5fX29pPwm4Qjqn7hcU3ZN/fNAUock+KBEh1AHUY6taf2Q0wUJ/Qnp/RNXZqJeSEK//DrJv3Nipupk7LDPQftnLntmri4I/jKksRnYuTGTdUHgWtU3BjuaQnWNAgI+6qL348xM1wG/2rkF7kVdO4LX/F/g2kzXgQIOcbvROsBM14ECDnG70TrATNeBAg5xu9E6wEzXgQIOcbuxHR1AIEfs8d0LDa56UEk+rSlg6TiS7ADqR8XjBk6W7u/5/wuX6D6dukk6YGw8LmA4d38f9Tp1V0HkRtQB1I2OxwUZDvYjUh1wEURupDpgdDwuyHCwHxE5ZCgem8wF7J2b6TlUT94BepWd4sJU5lC3a/PRiwMzPYe6yafAXrAfkVugfpp8I7DzaCaXoP7UVFYpd8aQ+lWVqImXQLSPTFvT2tBeb4OSCSGbBa2IaLS4gdPoUIO6exNHID4LWmuTfRGC3xvTWcLEZcDprflZZd9UImiz1lSg3Z2ZSII8Gl3UPZm4DPhIbm84nplKElR0ODJqUURPw773FRjy5A5A2++mUgZ87FmAS1CnqdF7podca8J91yCD7FAGj8XQyY3EMjvAIji/M2dLUH9pKr2geoCuFjDdLndFbbkemkov6OV+/WdTKQu+kgubAuBSbgUG7Ov+4rFzuAL1ZYf/IjhLDkELrtghRo9fdf50x+o4yx58EIymiHsnYDe7myAbNf1cwekv8x+BTIviqDk9BHa08GYXT2QPpjot+NZ8zJ7+Inuh9G6PQ9D+lJI9YzRZ0XWnF5zr1+k9BEWurU1HZaOnBfpKfGjL1H3Fx39bRBDa1no74R30tD7oZYm2MpX9938jm1FuKYMfVKCj0XVqIXw8xNQ7Tz3Bj9v64g7B/QhhlgH72gaLbbMuEKDe1LqOBuzp/qKubwQIWPN6o46gvdaW6I1TVZCAHoK6Ba7LagD0tLVqodzOeb4pJPily3QF6qMXn58Sck0+zUH5R9ltQImGfCNaB5hK3ZDIgZLJFeZ68gMqq0+2sfJx9/xjIMD5SW0psF/+BHhdCG7U88Cm4KfcCfC6EFDu2KwU2zUKCEjvBgaf4hzZvvWADvD+PDYJfqZ//TUW4lv9Y6hsIZGvSobyLSXPlP/jj6sajcYE7Oz8BW2S/MjlS5TvAAAAAElFTkSuQmCC"
HUD_ICON_B64.icon_audio = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAATWSURBVHhe7ZtbqFVVFIaPkqWlkhaiRRJaEtFD1EsGRU8hVASVPRRIF3pKKEKNLhSRFpHdpHqIIKKHRIMyJAJJSqwHK6NCS8MSje6FPXSz4vSNPf4TzbXm3mutufZlVeuDHw57/OOfY89z9j5nrT3PWEtLS0vLEBgfHz8LXYGWo9XoabRZsq/tMauZ50y1/XvhSUxBS9CT6CCqygH0OLoQTVFs82HYE5F9R39C/cKynkInaJnmwXCz0cPoVzQofkEPolladvQwzNHoLvQjGhaH0B3oGI0xGhjAftz3ohR+QO9I9nUKH6F5Gme4sPBCtN+mKMEH6FF0KTodTVXM3/DYNNUuQ4+hD1EZ9qH5ihkOLGiDfmmr9+B7dCM6Tm2VsV5kvxotqxdfoNPUNlhYaAH6zlbtgf1On6GW2pA1E91nwT34Fi1Qy2BgARtkt63WhbfRSbL3HbLno3dtoS7YbNNl7y8ET0Kv2ypdeAkdJfvAsDW0VjdeRZNk7x+EruvEx7lHtqHBmvf60lEeka0/EHie50a5W7ahY2v7CFHOl60+hO3yzBwvyDIymGGTj5Jjlyz1IOgGz8vxPjpStpHBDFPRezZQhGtlS4MA++Pkm05UyB9ooWwjh1lO1UxZbPZpslWH5jWdmDzrZGkMzPSEj5Yj7Q2axsnILjqy2EXPsbI1BmaapdmyHJKlGjR2e+e/RZbGwWwrfcQci2UpD033e2+Avc7SX1MDhtns0jz2XrBalvLQZFdwWbao3FiYcauPGrBT5XLQMM/7ctwsS2NhxhU+ao7jZSkG88Xek2ORLI2FGe1SPcYSWYrBfJ33BBxWufEw628+csAylYvBfKv3BOxXufEw6+c+csAKlYvB/JD3BOxQufEw604fOeABlYvB/Jz3BGxWufEwq90TyPKMysVg3ug9ARtVbjw2q48cUH5+M3tPwP9+A+x22AURnaG2oWNrZ2aZUOzWXaUNeNl7KvExWqmIgcEat6E9tmBFNimiGMz2ZFLZjk5WVN8g8xT0li2QyG5FFYPZPpquw9dotuJqQ5Zd6lpmHQ4orhjMKZ/nZ3lRcbUhq9dt8LIcVFwxZvae2lylyGTIWOZRtam9AdEAHp+LVnUcebbKlgwZ2zwqx01ormwBPF56/ihm9p6AngHU7RPdLHtUToaMzzwqYK3KUaiPZAOucVvAzyono5wsV6schfpINmCp20JUTkYxWZaqHIV6uwFuC2g3QOVizOw9Ae0GqByF+n9qAz71noB9Kkeh3qQNqDx/AObYRcd2laNQb9IGVJ4/APN67wnYoHIU6k3agA1uC1ivcjGYYyeytqkchbr9aZplr8rJkPGJRwUsVzkK9TfdFrBG5WIwX+k9Oc6WJYDHZ6DYwcbnZUmGjNh3006KRY/J8vjijiPP5bIUg3mR90R5A9ktp3/qKxRjlSKTIeN2j8phBzWzc9hs3ah2hpCGutfgtim1b4qQMUdZdah+Q5em6Sj2+ivD7+gcRdWGrHPRnxacgD2HtI/0abQD0Xb6swp2qqT8660kZNq/0sROrPRiB6p3fJaAI9Cd6DAq4hU0R619x7LRFluoAPtw1P6fYLJa60OYnRO+BK1Fr6GJN55n0fVoOKe1wdbSmrb2xBw2k812EZopa0tLS0tLd8bG/gLR2EIrFjQ8egAAAABJRU5ErkJggg=="