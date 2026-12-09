
-- 7SINS HUB | LUMA UI + AUTO COOK
-- Original UI dimensions, position, image, and styling preserved.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")

local Player = Players.LocalPlayer
local Modules = ReplicatedStorage:WaitForChild("Modules")

local Master = require(Modules:WaitForChild("MasterGamesClient"))
local Simmer = require(Modules:WaitForChild("SimmerClient"))

local Enabled = false
local Closed = false

--==================================================
-- CLEANUP
--==================================================

local oldGui = CoreGui:FindFirstChild("7sinsUI")

if oldGui then
    oldGui:Destroy()
end

--==================================================
-- ORIGINAL COLORS
--==================================================

local colors = {
    bg = Color3.fromRGB(198, 91, 25),
    panel = Color3.fromRGB(116, 52, 15),
    row = Color3.fromRGB(116, 52, 15),
    border = Color3.fromRGB(255, 140, 0),
    border2 = Color3.fromRGB(242, 138, 66),
    text = Color3.fromRGB(255, 255, 255),
    muted = Color3.fromRGB(217, 138, 82),
    accent = Color3.fromRGB(255, 140, 0),
    selected = Color3.fromRGB(72, 30, 10),
    topSelected = Color3.fromRGB(170, 76, 22),
    topHover = Color3.fromRGB(85, 37, 12),
    bottomHover = Color3.fromRGB(170, 76, 22),
    searchBg = Color3.fromRGB(65, 28, 12),
    hubText = Color3.fromRGB(58, 22, 7)
}

local function create(class, props, parent)
    local obj = Instance.new(class)

    for k, v in pairs(props) do
        obj[k] = v
    end

    if obj:IsA("TextLabel")
        or obj:IsA("TextButton")
        or obj:IsA("TextBox") then

        obj.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
        obj.TextStrokeTransparency = 0.25
    end

    obj.Parent = parent
    return obj
end

--==================================================
-- MAIN GUI
--==================================================

local gui = Instance.new("ScreenGui")
gui.Name = "7sinsUI"
gui.ResetOnSpawn = false
gui.Parent = CoreGui

local window = create("Frame", {
    Name = "MainWindow",
    Size = UDim2.fromOffset(500, 600),
    Position = UDim2.new(0.5, -308.5, 0.5, -370.5),
    BackgroundColor3 = colors.bg,
    BorderSizePixel = 0
}, gui)

-- ORIGINAL ANIME IMAGE

local animeGirl = Instance.new("ImageLabel")
animeGirl.Name = "AnimeGirl"
animeGirl.Parent = window
animeGirl.BackgroundTransparency = 1
animeGirl.Size = UDim2.fromOffset(250, 250)
animeGirl.Position = UDim2.new(0.5, -125, 0, -251)
animeGirl.Image = "rbxassetid://86575735230563"
animeGirl.ScaleType = Enum.ScaleType.Fit
animeGirl.ZIndex = 5

create("UIStroke", {
    Color = colors.border,
    Thickness = 2
}, window)

--==================================================
-- HEADER
--==================================================

local header = create("TextButton", {
    Size = UDim2.new(1, 0, 0, 30),
    BackgroundColor3 = colors.panel,
    BorderSizePixel = 0,
    Text = "",
    TextColor3 = colors.text,
    TextSize = 17,
    Font = Enum.Font.Gotham,
    AutoButtonColor = false
}, window)

local titleHolder = create("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, -35, 0, 0),
    Size = UDim2.fromOffset(120, 30),
    BackgroundTransparency = 1
}, header)

create("TextLabel", {
    Size = UDim2.fromOffset(65, 30),
    BackgroundTransparency = 1,
    Text = "7sins ",
    TextColor3 = colors.text,
    TextSize = 17,
    Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Right
}, titleHolder)

create("TextLabel", {
    Position = UDim2.fromOffset(65, 0),
    Size = UDim2.fromOffset(55, 30),
    BackgroundTransparency = 1,
    Text = "hub",
    TextColor3 = colors.hubText,
    TextSize = 17,
    Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left
}, titleHolder)

local search = create("TextBox", {
    Size = UDim2.fromOffset(140, 23),
    Position = UDim2.new(1, -150, 0, 3),
    BackgroundColor3 = colors.searchBg,
    BorderSizePixel = 0,
    Text = "",
    PlaceholderText = "search...",
    TextColor3 = colors.text,
    PlaceholderColor3 = colors.text,
    TextSize = 15,
    Font = Enum.Font.Gotham,
    ClearTextOnFocus = false
}, window)

create("UIStroke", {
    Color = Color3.fromRGB(0, 0, 0),
    Thickness = 1
}, search)

--==================================================
-- DRAGGING
--==================================================

local dragging = false
local dragStart
local startPos

header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = true
        dragStart = input.Position
        startPos = window.Position
    end
end)

UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = false
    end
end)

UIS.InputChanged:Connect(function(input)
    if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
        local delta = input.Position - dragStart

        window.Position = UDim2.new(
            startPos.X.Scale,
            startPos.X.Offset + delta.X,
            startPos.Y.Scale,
            startPos.Y.Offset + delta.Y
        )
    end
end)

-- ALT TO HIDE / SHOW

UIS.InputBegan:Connect(function(input, processed)
    if processed then return end

    if input.KeyCode == Enum.KeyCode.LeftAlt
        or input.KeyCode == Enum.KeyCode.RightAlt then

        window.Visible = not window.Visible
    end
end)

--==================================================
-- TAB LAYOUT
--==================================================

local mainTabs = {
    "Auto",
    "Settings",
    "Config"
}

local tabBar = create("Frame", {
    Position = UDim2.fromOffset(8, 32),
    Size = UDim2.new(1, -16, 0, 20),
    BackgroundTransparency = 1
}, window)

local content = create("Frame", {
    Position = UDim2.fromOffset(10, 53),
    Size = UDim2.new(1, -20, 1, -69),
    BackgroundTransparency = 1
}, window)

-- Preserve the original sub-bar space and separator.
-- Subcategory buttons have been removed.

local subBar = create("Frame", {
    Size = UDim2.new(1, 0, 0, 15),
    BackgroundColor3 = colors.panel,
    BorderSizePixel = 0
}, content)

create("Frame", {
    Name = "SubTabTopLine",
    Size = UDim2.new(1, 0, 0, 2),
    Position = UDim2.fromOffset(0, 0),
    BackgroundColor3 = colors.border,
    BorderSizePixel = 0,
    ZIndex = 3
}, subBar)

local body = create("ScrollingFrame", {
    Position = UDim2.fromOffset(0, 27),
    Size = UDim2.new(1, 0, 1, -27),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 3,
    ScrollBarImageColor3 = colors.border,
    CanvasSize = UDim2.fromOffset(0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y
}, content)

local layout = create("UIListLayout", {
    Padding = UDim.new(0, 3),
    SortOrder = Enum.SortOrder.LayoutOrder
}, body)

local function clearBody()
    for _, child in ipairs(body:GetChildren()) do
        if child ~= layout then
            child:Destroy()
        end
    end
end

--==================================================
-- AUTO COOK STATE
--==================================================

local lastSpiceStep = nil
local lastSpiceAt = nil
local Status

local function setStatus(text)
    if Status and Status.Parent then
        Status.Text = text
    end
end

--==================================================
-- AUTO COOK UI
--==================================================

local function addAutoControls()
    local row = create("Frame", {
        Size = UDim2.new(1, 0, 0, 82),
        BackgroundColor3 = colors.row,
        BorderSizePixel = 0
    }, body)

    create("TextLabel", {
        Size = UDim2.new(1, -10, 0, 23),
        Position = UDim2.fromOffset(5, 0),
        BackgroundTransparency = 1,
        Text = "AUTO COOK",
        TextColor3 = colors.text,
        TextSize = 14,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left
    }, row)

    Status = create("TextLabel", {
        Size = UDim2.new(1, -10, 0, 18),
        Position = UDim2.fromOffset(5, 22),
        BackgroundTransparency = 1,
        Text = Enabled and "Auto cook enabled" or "Auto cook paused",
        TextColor3 = colors.muted,
        TextSize = 11,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left
    }, row)

    local toggle = create("TextButton", {
        Size = UDim2.new(1, -10, 0, 27),
        Position = UDim2.fromOffset(5, 49),
        BackgroundColor3 = Enabled and colors.topSelected or colors.selected,
        BorderSizePixel = 0,
        Text = Enabled and "AUTO: ON" or "AUTO: OFF",
        TextColor3 = colors.text,
        TextSize = 12,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false
    }, row)

    create("UIStroke", {
        Color = colors.border,
        Thickness = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    }, toggle)

    toggle.Activated:Connect(function()
        if Closed then return end

        Enabled = not Enabled

        if Enabled then
            toggle.Text = "AUTO: ON"
            toggle.BackgroundColor3 = colors.topSelected
            setStatus("Auto cook enabled")
        else
            toggle.Text = "AUTO: OFF"
            toggle.BackgroundColor3 = colors.selected
            setStatus("Auto cook paused")

            lastSpiceStep = nil
            lastSpiceAt = nil
        end
    end)
end

--==================================================
-- ORIGINAL UI HELPERS
--==================================================

local function addPlaceholder(text)
    create("TextLabel", {
        Size = UDim2.new(1, 0, 0, 25),
        BackgroundColor3 = colors.row,
        BorderSizePixel = 0,
        Text = text,
        TextColor3 = colors.muted,
        TextSize = 13,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left
    }, body)
end

--==================================================
-- ACTIVE TAB / RENDER
--==================================================

local activeTab = "Auto"

local mainButtons = {}
local hoveredMainTabs = {}

local function render()
    clearBody()
    Status = nil

    if activeTab == "Auto" then
        addAutoControls()
    else
        addPlaceholder("Nothing here yet.")
    end
end

local function refreshTabs()
    for name, button in pairs(mainButtons) do
        button.TextColor3 = name == activeTab and colors.text or colors.muted

        button.BackgroundColor3 =
            (name == activeTab and colors.topSelected)
            or (hoveredMainTabs[name] and colors.topHover)
            or colors.panel
    end
end

for i, name in ipairs(mainTabs) do
    local button = create("TextButton", {
        Size = UDim2.new(1 / #mainTabs, -2, 1, 0),
        Position = UDim2.new((i - 1) / #mainTabs, 0, 0, 0),
        BackgroundColor3 = colors.panel,
        BorderSizePixel = 0,
        Text = name,
        TextColor3 = colors.muted,
        TextSize = 11,
        Font = Enum.Font.Gotham,
        AutoButtonColor = false
    }, tabBar)

    create("Frame", {
        Name = "Underline",
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 0, 1, 0),
        Size = UDim2.new(1, 0, 0, 2),
        BackgroundColor3 = colors.border2,
        BorderSizePixel = 0,
        ZIndex = 3
    }, button)

    mainButtons[name] = button

    button.MouseEnter:Connect(function()
        hoveredMainTabs[name] = true
        refreshTabs()
    end)

    button.MouseLeave:Connect(function()
        hoveredMainTabs[name] = nil
        refreshTabs()
    end)

    button.MouseButton1Click:Connect(function()
        activeTab = name
        refreshTabs()
        render()
    end)
end

-- SEARCH FILTER

search:GetPropertyChangedSignal("Text"):Connect(function()
    local query = string.lower(search.Text)

    for _, item in ipairs(body:GetChildren()) do
        if item:IsA("Frame") or item:IsA("TextLabel") then
            local found = query == ""

            for _, descendant in ipairs(item:GetDescendants()) do
                if descendant:IsA("TextLabel")
                    or descendant:IsA("TextButton") then

                    if string.find(
                        string.lower(descendant.Text),
                        query,
                        1,
                        true
                    ) then
                        found = true
                    end
                end
            end

            item.Visible = found
        end
    end
end)

--==================================================
-- AUTO COOK STATE READER
--==================================================

local function findState(fn)
    if type(fn) ~= "function" then
        return nil, "IsPlaying is not a function"
    end

    local dbg = debug

    if dbg and type(dbg.getupvalues) == "function" then
        local ok, values = pcall(dbg.getupvalues, fn)

        if ok and type(values) == "table" then
            for _, value in pairs(values) do
                if type(value) == "table"
                    and value.Game
                    and value.Module then

                    return value
                end
            end
        end
    end

    local getter = getupvalue or (dbg and dbg.getupvalue)

    if type(getter) == "function" then
        for i = 1, 50 do
            local ok, name, value = pcall(getter, fn, i)

            if not ok or name == nil then
                break
            end

            if type(value) == "table"
                and value.Game
                and value.Module then

                return value
            end
        end
    end

    return nil, "Active state not found"
end

local function getMasterState()
    return findState(Master.IsPlaying)
end

--==================================================
-- HARD-GATED ACTION HELPERS
--==================================================

local function safePress(value)
    if not Enabled or Closed then return false end

    return pcall(function()
        if Enabled and not Closed then
            Master:Press(value)
        end
    end)
end

local function safePick(value)
    if not Enabled or Closed then return false end

    return pcall(function()
        if Enabled and not Closed then
            Master:Pick(value)
        end
    end)
end

local function safeFlip()
    if not Enabled or Closed then return false end

    return pcall(function()
        if Enabled and not Closed then
            Simmer:Flip()
        end
    end)
end

local function angleDifference(a, b)
    return math.abs(((a - b + 180) % 360) - 180)
end

--==================================================
-- MINIGAME HANDLERS
--==================================================

local handlers = {}

handlers.Chop = function(s)
    if not Enabled or Closed or not s.Live then return end

    if math.abs(s.X - s.LineX) <= 8 then
        safePress(true)
    end
end

handlers.Toss = function(s)
    if not Enabled or Closed or not s.Live then return end

    if os.clock() >= s.Start + s.Air then
        safePress(true)
    end
end

handlers.Heat = function(s)
    if not Enabled or Closed or not s.Live then return end

    local rarityValues = {
        Common = 1,
        Uncommon = 1.05,
        Rare = 1.12,
        Epic = 1.2,
        Legendary = 1.28,
        Mystic = 1.36,
        Mythic = 1.4
    }

    local rarityScale = rarityValues[s.Rarity] or 1
    local stepScale = 1 + 0.06 * ((s.Step or 1) - 1)

    local drift = math.sin(
        os.clock() * 0.9 * rarityScale * stepScale + s.Phase
    ) * 0.12

    local center = math.clamp(s.Center + drift, 0.12, 0.88)

    safePress(s.Heat < center)
end

handlers.Spice = function(s)
    if not Enabled or Closed then return end

    if not s.Live then
        lastSpiceStep = nil
        lastSpiceAt = nil
        return
    end

    local currentStep = s.Step
    local currentAt = s.At

    if lastSpiceStep == currentStep
        and lastSpiceAt == currentAt then
        return
    end

    local expected = s.Order and s.Order[currentAt]

    if not expected or not s.Jars or not s.Jars[expected] then
        return
    end

    local ok = safePick(expected)

    if ok then
        lastSpiceStep = currentStep
        lastSpiceAt = currentAt
    end
end

handlers.Garnish = function(s)
    if not Enabled or Closed or not s.Live then return end

    if not s.Start or not s.Fall or s.Fall <= 0 then
        return
    end

    local elapsed = os.clock() - s.Start
    local progress = math.clamp(elapsed / s.Fall, 0, 1)
    local predictedX = s.FromX + (s.ToX - s.FromX) * progress

    local width = s.Plate.Parent.AbsoluteSize.X
    local halfPlate = s.PlateW / 2

    s.Target = math.clamp(predictedX, halfPlate, width - halfPlate)
end

handlers.Stir = function(s)
    if not Enabled or Closed or not s.Live then return end

    if s.Travel < 90 then return end

    if angleDifference(s.Angle, s.MarkAngle) <= 12 then
        safePress(true)
    end
end

--==================================================
-- MAIN CONTROLLER
--==================================================

RunService.Heartbeat:Connect(function()
    if Closed then return end

    -- Hard stop while OFF.
    if not Enabled then
        return
    end

    local state, reason = getMasterState()

    if not Enabled or Closed then return end

    if state and state.Module and not state.Done then
        local handler = handlers[state.Game]

        if not handler then
            setStatus("Unsupported: " .. tostring(state.Game))
            return
        end

        setStatus("Playing: " .. tostring(state.Game))

        local ok, err = pcall(handler, state)

        if not ok then
            setStatus("Handler error")
            warn("[AutoCook] " .. tostring(err))
        end

        return
    end

    if not Enabled or Closed then return end

    local simmerPlaying = false

    if type(Simmer.IsPlaying) == "function" then
        local ok, result = pcall(function()
            return Simmer:IsPlaying()
        end)

        simmerPlaying = ok and result == true
    end

    if simmerPlaying then
        if Enabled and not Closed then
            setStatus("Simmer detected")
        end

        return
    end

    if Enabled and not Closed then
        setStatus("Waiting for minigame...")
    end
end)

--==================================================
-- SHUTDOWN
--==================================================

gui.Destroying:Connect(function()
    Closed = true
    Enabled = false
end)

refreshTabs()
render()

print("[7sins] LUMA UI + Auto Cook loaded.")
