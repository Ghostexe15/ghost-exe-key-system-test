-- Ghost.exe KEY SYSTEM (HWID locked)
-- ============================================================
-- SETUP FOR YOU (seller):
-- 1. Upload keys_example.json to GitHub raw / your host
-- 2. Put that raw URL in KEY_URL below
-- 3. Give buyers a key like GHOST-XXXX-XXXX-XXXX
-- 4. First time they use it, hwid binds automatically
-- 5. When bound, edit your JSON and set "hwid" to the value
--    OR use auto-save if you have a backend (basic version
--    stores bind client-side + checks server list)
--
-- Buyer loadstring:
--   loadstring(game:HttpGet("URL_TO_THIS_FILE"))()
-- ============================================================

local KEY_URL = "https://raw.githubusercontent.com/YOUR_USER/YOUR_REPO/main/keys.json" -- CHANGE THIS
local SCRIPT_URL = "https://raw.githubusercontent.com/YOUR_USER/YOUR_REPO/main/Ghost.exe.lua" -- main script
local LOCAL_BIND = "GhostExe/keybind.json"

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer

----------------------------------------------------------------
-- HWID
----------------------------------------------------------------
local function GetHWID()
    local id = ""
    pcall(function()
        if type(gethwid) == "function" then id = tostring(gethwid()) end
    end)
    if id == "" then
        pcall(function()
            if type(get_hwid) == "function" then id = tostring(get_hwid()) end
        end)
    end
    if id == "" then
        -- fallback fingerprint (weaker but better than nothing)
        local parts = {
            tostring(game:GetService("RbxAnalyticsService"):GetClientId()),
            tostring(LocalPlayer.UserId),
        }
        pcall(function()
            table.insert(parts, tostring(game.JobId))
        end)
        id = HttpService:GenerateGUID(false) -- last resort random - will bind per install via file
        -- prefer stable client id
        pcall(function()
            id = game:GetService("RbxAnalyticsService"):GetClientId()
        end)
        id = "FB-" .. tostring(id) .. "-" .. tostring(LocalPlayer.UserId)
    end
    return id
end

local function EnsureFolder()
    pcall(function()
        if isfolder and not isfolder("GhostExe") then makefolder("GhostExe") end
    end)
end

local function ReadLocalBind()
    EnsureFolder()
    local ok, data = pcall(function()
        if isfile and isfile(LOCAL_BIND) then
            return HttpService:JSONDecode(readfile(LOCAL_BIND))
        end
    end)
    if ok and type(data) == "table" then return data end
    return nil
end

local function WriteLocalBind(key, hwid)
    EnsureFolder()
    pcall(function()
        writefile(LOCAL_BIND, HttpService:JSONEncode({
            key = key,
            hwid = hwid,
            bound_at = os.date("%Y-%m-%d %H:%M:%S"),
        }))
    end)
end

local function FetchKeyDB()
    local ok, body = pcall(function()
        return game:HttpGet(KEY_URL)
    end)
    if not ok or type(body) ~= "string" or #body < 5 then
        return nil, "could not fetch key list (check KEY_URL)"
    end
    local ok2, data = pcall(function()
        return HttpService:JSONDecode(body)
    end)
    if not ok2 or type(data) ~= "table" or type(data.keys) ~= "table" then
        return nil, "invalid keys.json format"
    end
    return data.keys, nil
end

local function CheckExpiry(exp)
    if not exp or exp == "" then return true end
    -- expects YYYY-MM-DD
    local y, m, d = exp:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    if not y then return true end
    local expTime = os.time({year=tonumber(y), month=tonumber(m), day=tonumber(d), hour=23, min=59})
    return os.time() <= expTime
end

-- returns ok, message
local function ValidateKey(inputKey)
    inputKey = tostring(inputKey or ""):gsub("%s+", ""):upper()
    if inputKey == "" then return false, "enter a key" end

    local keys, err = FetchKeyDB()
    if not keys then return false, err end

    local entry = keys[inputKey]
    if not entry then
        -- try case-sensitive original
        entry = keys[tostring(inputKey)]
    end
    -- also try as typed
    if not entry then
        for k, v in pairs(keys) do
            if tostring(k):upper() == inputKey then entry = v; inputKey = tostring(k) break end
        end
    end
    if not entry then return false, "invalid key" end
    if type(entry) ~= "table" then return false, "invalid key data" end

    if not CheckExpiry(entry.expires) then
        return false, "key expired"
    end

    local hwid = GetHWID()
    local bound = tostring(entry.hwid or "")

    if bound == "" then
        -- first use: accept and save local bind
        -- IMPORTANT: you must paste this hwid into keys.json for permanent lock
        WriteLocalBind(inputKey, hwid)
        return true, "OK_FIRST_BIND:" .. hwid
    end

    if bound ~= hwid then
        return false, "key locked to another PC"
    end

    WriteLocalBind(inputKey, hwid)
    return true, "OK"
end

local function TryAutoLogin()
    local bind = ReadLocalBind()
    if not bind or not bind.key then return false end
    local ok, msg = ValidateKey(bind.key)
    return ok, msg, bind.key
end

----------------------------------------------------------------
-- KEY UI
----------------------------------------------------------------
local function ShowKeyUI(onSuccess)
    local gui = Instance.new("ScreenGui")
    gui.Name = "GhostKeyUI"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    pcall(function() gui.Parent = CoreGui end)
    if not gui.Parent then gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, 340, 0, 200)
    frame.Position = UDim2.new(0.5, -170, 0.5, -100)
    frame.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
    frame.BorderSizePixel = 0
    frame.Parent = gui
    Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 12)
    local st = Instance.new("UIStroke")
    st.Color = Color3.fromRGB(90, 50, 180)
    st.Thickness = 1
    st.Parent = frame

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -20, 0, 30)
    title.Position = UDim2.new(0, 10, 0, 12)
    title.BackgroundTransparency = 1
    title.Text = "Ghost.exe — License"
    title.TextColor3 = Color3.fromRGB(200, 160, 255)
    title.TextSize = 16
    title.Font = Enum.Font.GothamBold
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = frame

    local box = Instance.new("TextBox")
    box.Size = UDim2.new(1, -24, 0, 36)
    box.Position = UDim2.new(0, 12, 0, 55)
    box.BackgroundColor3 = Color3.fromRGB(28, 26, 36)
    box.BorderSizePixel = 0
    box.PlaceholderText = "enter key..."
    box.Text = ""
    box.TextColor3 = Color3.fromRGB(230, 230, 240)
    box.PlaceholderColor3 = Color3.fromRGB(100, 100, 120)
    box.TextSize = 14
    box.Font = Enum.Font.Gotham
    box.ClearTextOnFocus = false
    box.Parent = frame
    Instance.new("UICorner", box).CornerRadius = UDim.new(0, 8)

    local status = Instance.new("TextLabel")
    status.Size = UDim2.new(1, -24, 0, 20)
    status.Position = UDim2.new(0, 12, 0, 100)
    status.BackgroundTransparency = 1
    status.Text = ""
    status.TextColor3 = Color3.fromRGB(220, 100, 100)
    status.TextSize = 12
    status.Font = Enum.Font.Gotham
    status.TextXAlignment = Enum.TextXAlignment.Left
    status.Parent = frame

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -24, 0, 36)
    btn.Position = UDim2.new(0, 12, 0, 130)
    btn.BackgroundColor3 = Color3.fromRGB(90, 50, 180)
    btn.BorderSizePixel = 0
    btn.Text = "Activate"
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.TextSize = 14
    btn.Font = Enum.Font.GothamBold
    btn.Parent = frame
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)

    local busy = false
    local function try()
        if busy then return end
        busy = true
        status.TextColor3 = Color3.fromRGB(180, 180, 200)
        status.Text = "checking..."
        task.spawn(function()
            local ok, msg = ValidateKey(box.Text)
            if ok then
                status.TextColor3 = Color3.fromRGB(80, 220, 120)
                if tostring(msg):find("OK_FIRST_BIND:") then
                    local hwid = tostring(msg):gsub("OK_FIRST_BIND:", "")
                    status.Text = "activated (first bind)"
                    print("[Ghost Key] FIRST BIND HWID (paste into keys.json):")
                    print(hwid)
                    print("[Ghost Key] key:", box.Text:gsub("%s+",""):upper())
                else
                    status.Text = "activated"
                end
                task.wait(0.4)
                gui:Destroy()
                onSuccess()
            else
                status.TextColor3 = Color3.fromRGB(220, 100, 100)
                status.Text = tostring(msg)
                busy = false
            end
        end)
    end

    btn.MouseButton1Click:Connect(try)
    box.FocusLost:Connect(function(enter)
        if enter then try() end
    end)
end

----------------------------------------------------------------
-- LOAD MAIN SCRIPT
----------------------------------------------------------------
local function LoadMain()
    print("[Ghost Key] authorized — loading script...")
    local ok, body = pcall(function()
        return game:HttpGet(SCRIPT_URL)
    end)
    if not ok or type(body) ~= "string" or #body < 50 then
        warn("[Ghost Key] failed to fetch main script. Check SCRIPT_URL")
        return
    end
    local fn, err = loadstring(body)
    if not fn then
        warn("[Ghost Key] loadstring error:", err)
        return
    end
    fn()
end

-- boot
local auto, autoMsg = TryAutoLogin()
if auto then
    print("[Ghost Key] auto-login ok")
    LoadMain()
else
    ShowKeyUI(LoadMain)
end
