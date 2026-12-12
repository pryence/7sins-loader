--==================================================
-- 7SINS HUB | COMPACT LUMA UI
-- Auto Cook + Auto Roll + Present Collector (Fixed)
--==================================================

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CoreGui = game:GetService("CoreGui")
local HttpService = game:GetService("HttpService")

local Player = Players.LocalPlayer

local function safeRequire(moduleName)
    local mod = ReplicatedStorage:FindFirstChild("Modules")
    if not mod then
        warn("[7sins] Modules folder not found in ReplicatedStorage")
        return nil
    end
    local child = mod:FindFirstChild(moduleName)
    if not child then
        warn("[7sins] Module not found: " .. moduleName)
        return nil
    end
    local ok, result = pcall(require, child)
    if not ok then
        warn("[7sins] Failed to require " .. moduleName .. ": " .. tostring(result))
        return nil
    end
    return result
end

local Master = safeRequire("MasterGamesClient")
local Simmer = safeRequire("SimmerClient")
local RollClient = safeRequire("RollClient")

print("[7sins] Master: " .. tostring(Master ~= nil))
print("[7sins] Simmer: " .. tostring(Simmer ~= nil))
print("[7sins] RollClient: " .. tostring(RollClient ~= nil))

local Closed = false
local configUiSync = {}
local AutoCookEnabled = false
local lastSpiceStep, lastSpiceAt
local Status

local PresentCollectorEnabled = false
local PresentCollectorCount = 0
local PresentCollectorProcessed = setmetatable({}, {__mode = "k"})
local PresentCollectorAttempts = setmetatable({}, {__mode = "k"})
local PresentCollectorLastAttempt = setmetatable({}, {__mode = "k"})
local PresentCollectorStatus
local PresentCollectorCounter

local FairyAutoEnabled = false
local FairyAutoStatus
local FairyAutoCount = 0
local FairyLastAttempt = setmetatable({}, {__mode = "k"})
local FAIRY_NAME = "FrostFairy"
local FAIRY_TP_OFFSET = Vector3.new(0, 4, 0)
local FAIRY_CATCH_DISTANCE = 25
local FAIRY_SCAN_INTERVAL = 0.3

local FairyRemoteEvents = ReplicatedStorage:FindFirstChild("RemoteEvents")
local FairyCatchRemote = FairyRemoteEvents and FairyRemoteEvents:FindFirstChild("FrostFairy")

--==================================================
-- ROLL SETTINGS
--==================================================

local function getRollUpvalue(index)
    local dbg = debug
    local getter = dbg and dbg.getupvalue
    if type(getter) ~= "function" or type(RollClient.Play) ~= "function" then
        return nil
    end

    local ok, first, second = pcall(getter, RollClient.Play, index)
    if not ok then return nil end

    if second ~= nil then return second end
    return first
end

local RollAutoSettings = getRollUpvalue(5)

local OriginalRollSpeed =
    type(RollAutoSettings) == "table" and RollAutoSettings.QuickSpin or 0.55
local OriginalShowFrom =
    type(RollAutoSettings) == "table" and RollAutoSettings.ShowFrom or "Epic"

local RollSpeed = math.clamp(tonumber(OriginalRollSpeed) or 0.55, 0, 10)
local RollRarity = OriginalShowFrom
local RollControlsEnabled = false

local Rarities = {
    "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mystic"
}

--==================================================
-- CLEANUP
--==================================================

local oldGui = CoreGui:FindFirstChild("7sinsUI")
if oldGui then
    oldGui:Destroy()
end

--==================================================
-- COLORS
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
    searchBg = Color3.fromRGB(65, 28, 12),
    hubText = Color3.fromRGB(58, 22, 7)
}

local function create(class, props, parent)
    local obj = Instance.new(class)
    for k, v in pairs(props) do
        obj[k] = v
    end

    if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
        obj.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
        obj.TextStrokeTransparency = 0.35
    end

    obj.Parent = parent
    return obj
end

local function corner(parent, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 3)
    c.Parent = parent
    return c
end

local function stroke(parent, color, thickness)
    return create("UIStroke", {
        Color = color or colors.border,
        Thickness = thickness or 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    }, parent)
end

local function tween(object, duration, properties)
    local t = TweenService:Create(
        object,
        TweenInfo.new(duration, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
        properties
    )
    t:Play()
    return t
end

--==================================================
-- MAIN WINDOW
--==================================================

local gui = Instance.new("ScreenGui")
gui.Name = "7sinsUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = CoreGui

local window = create("Frame", {
    Name = "MainWindow",
    Size = UDim2.fromOffset(500, 600),
    Position = UDim2.new(0.5, -308.5, 0.5, -370.5),
    BackgroundColor3 = colors.bg,
    BorderSizePixel = 0,
    ClipsDescendants = false
}, gui)
stroke(window, colors.border, 2)

local animeGirl = create("ImageLabel", {
    Name = "AnimeGirl",
    BackgroundTransparency = 1,
    Size = UDim2.fromOffset(250, 250),
    Position = UDim2.new(0.5, -125, 0, -251),
    Image = "rbxassetid://86575735230563",
    ScaleType = Enum.ScaleType.Fit,
    ZIndex = 5
}, window)

--==================================================
-- HEADER
--==================================================

local header = create("Frame", {
    Size = UDim2.new(1, 0, 0, 30),
    BackgroundColor3 = colors.panel,
    BorderSizePixel = 0
}, window)

-- Original centered title: keep "7sins" and "hub" as separate labels
-- so "hub" retains its darker accent color.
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
    PlaceholderColor3 = colors.muted,
    TextSize = 12,
    Font = Enum.Font.Gotham,
    ClearTextOnFocus = false
}, header)
corner(search, 3)
stroke(search, colors.border2, 1)

-- Drag from header; search remains usable.
local dragging, dragStart, startPos = false, nil, nil

local globalConnections = {}

table.insert(globalConnections, header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = true
        dragStart = input.Position
        startPos = window.Position
    end
end))

table.insert(globalConnections, UIS.InputChanged:Connect(function(input)
    if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
        local delta = input.Position - dragStart
        window.Position = UDim2.new(
            startPos.X.Scale, startPos.X.Offset + delta.X,
            startPos.Y.Scale, startPos.Y.Offset + delta.Y
        )
    end
end))

table.insert(globalConnections, UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = false
    end
end))

table.insert(globalConnections, UIS.InputBegan:Connect(function(input, processed)
    if processed then return end
    if input.KeyCode == Enum.KeyCode.LeftAlt or input.KeyCode == Enum.KeyCode.RightAlt then
        window.Visible = not window.Visible
    end
end))

--==================================================
-- TABS + CONTENT
--==================================================

local mainTabs = {"Auto", "Character", "Config", "Settings"}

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

local body = create("ScrollingFrame", {
    Position = UDim2.fromOffset(0, 0),
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 3,
    ScrollBarImageColor3 = colors.border,
    CanvasSize = UDim2.fromOffset(0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ScrollingDirection = Enum.ScrollingDirection.Y
}, content)

local bodyLayout = create("UIListLayout", {
    Padding = UDim.new(0, 6),
    SortOrder = Enum.SortOrder.LayoutOrder
}, body)

local bodyPadding = create("UIPadding", {
    PaddingTop = UDim.new(0, 2),
    PaddingBottom = UDim.new(0, 6),
    PaddingLeft = UDim.new(0, 2),
    PaddingRight = UDim.new(0, 5)
}, body)

local function clearBody()
    for _, child in ipairs(body:GetChildren()) do
        if child ~= bodyLayout and child ~= bodyPadding then
            child:Destroy()
        end
    end
end

local activeTab = "Auto"
local mainButtons = {}
local hoveredMainTabs = {}

local function refreshTabs()
    for name, button in pairs(mainButtons) do
        local selected = name == activeTab
        button.TextColor3 = selected and colors.text or colors.muted
        button.BackgroundColor3 = selected and colors.topSelected
            or (hoveredMainTabs[name] and colors.topHover or colors.panel)
    end
end

--==================================================
-- SHARED CARD HELPERS
--==================================================

local function makeCard(name, height)
    local card = create("Frame", {
        Name = name,
        Size = UDim2.new(1, -2, 0, height),
        BackgroundColor3 = colors.row,
        BorderSizePixel = 0,
        ClipsDescendants = true
    }, body)
    corner(card, 3)
    stroke(card, colors.border2, 1)
    return card
end

local function makeCardTitle(parent, text, subtitle)
    create("TextLabel", {
        Position = UDim2.fromOffset(9, 5),
        Size = UDim2.new(1, -18, 0, 19),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = colors.text,
        TextSize = 13,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left
    }, parent)

    if subtitle then
        create("TextLabel", {
            Position = UDim2.fromOffset(9, 24),
            Size = UDim2.new(1, -18, 0, 15),
            BackgroundTransparency = 1,
            Text = subtitle,
            TextColor3 = colors.muted,
            TextSize = 10,
            Font = Enum.Font.Gotham,
            TextXAlignment = Enum.TextXAlignment.Left
        }, parent)
    end
end

local function makeCheckbox(parent, position)
    local box = create("TextButton", {
        Position = position,
        Size = UDim2.fromOffset(17, 17),
        BackgroundColor3 = colors.selected,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false
    }, parent)
    corner(box, 2)
    stroke(box, colors.border, 1)

    local check = create("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = "",
        TextColor3 = colors.text,
        TextSize = 13,
        Font = Enum.Font.GothamBold
    }, box)

    local function set(value)
        check.Text = value and "✓" or ""
        box.BackgroundColor3 = value and colors.topSelected or colors.selected
    end

    return box, set
end

--==================================================
-- AUTO COOK CARD
--==================================================

local function setStatus(text)
    if Status and Status.Parent and Status.Text ~= text then
        Status.Text = text
    end
end

local function addAutoCookCard()
    local card = makeCard("AutoCookCard", 82)
    makeCardTitle(card, "AUTO COOK", "Automatically handles cooking minigames")

    Status = create("TextLabel", {
        Position = UDim2.fromOffset(9, 46),
        Size = UDim2.new(1, -100, 0, 18),
        BackgroundTransparency = 1,
        Text = AutoCookEnabled and "Enabled" or "Paused",
        TextColor3 = colors.muted,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left
    }, card)

    local toggle = create("TextButton", {
        Position = UDim2.new(1, -84, 0, 43),
        Size = UDim2.fromOffset(75, 24),
        BackgroundColor3 = AutoCookEnabled and colors.topSelected or colors.selected,
        BorderSizePixel = 0,
        Text = AutoCookEnabled and "ON" or "OFF",
        TextColor3 = colors.text,
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false
    }, card)
    corner(toggle, 3)
    stroke(toggle, colors.border, 1)

    configUiSync.AutoCook = function()
        if not toggle.Parent then return end
        toggle.Text = AutoCookEnabled and "ON" or "OFF"
        toggle.BackgroundColor3 = AutoCookEnabled and colors.topSelected or colors.selected
        setStatus(AutoCookEnabled and "Enabled" or "Paused")
    end

    toggle.Activated:Connect(function()
        if Closed then return end
        AutoCookEnabled = not AutoCookEnabled

        configUiSync.AutoCook()

        if not AutoCookEnabled then
            lastSpiceStep = nil
            lastSpiceAt = nil
        end
    end)
end

--==================================================
-- AUTO ROLL CARD
--==================================================

local function addAutoRollCard()
    local card = makeCard("AutoRollCard", 75)
    makeCardTitle(card, "AUTO ROLL SPEED", "Adjust roll reveal timing and rarity threshold")

    local enabledLabel = create("TextLabel", {
        Position = UDim2.fromOffset(9, 47),
        Size = UDim2.new(1, -55, 0, 17),
        BackgroundTransparency = 1,
        Text = "Enable roll controls",
        TextColor3 = colors.text,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left
    }, card)

    local checkbox, setCheck = makeCheckbox(
        card,
        UDim2.new(1, -29, 0, 45)
    )

    local controls = create("Frame", {
        Position = UDim2.fromOffset(9, 75),
        Size = UDim2.new(1, -18, 0, 155),
        BackgroundTransparency = 1,
        Visible = false
    }, card)

    create("TextLabel", {
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(1, -60, 0, 18),
        BackgroundTransparency = 1,
        Text = "Roll speed",
        TextColor3 = colors.text,
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left
    }, controls)

    local speedValue = create("TextLabel", {
        Position = UDim2.new(1, -55, 0, 0),
        Size = UDim2.fromOffset(55, 18),
        BackgroundTransparency = 1,
        TextColor3 = colors.text,
        TextSize = 11,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Right
    }, controls)

    local slider = create("Frame", {
        Position = UDim2.fromOffset(2, 28),
        Size = UDim2.new(1, -4, 0, 6),
        BackgroundColor3 = colors.selected,
        BorderSizePixel = 0
    }, controls)
    corner(slider, 4)

    local fill = create("Frame", {
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = colors.accent,
        BorderSizePixel = 0
    }, slider)
    corner(fill, 4)

    local knob = create("Frame", {
        Size = UDim2.fromOffset(13, 13),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        BackgroundColor3 = colors.text,
        BorderSizePixel = 0
    }, slider)
    corner(knob, 7)

    local hitbox = create("TextButton", {
        Position = UDim2.new(0, 0, 0.5, -12),
        Size = UDim2.new(1, 0, 0, 24),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false
    }, slider)

    create("TextLabel", {
        Position = UDim2.fromOffset(0, 39),
        Size = UDim2.fromOffset(20, 14),
        BackgroundTransparency = 1,
        Text = "0",
        TextColor3 = colors.muted,
        TextSize = 9,
        Font = Enum.Font.Gotham
    }, controls)

    create("TextLabel", {
        Position = UDim2.new(1, -20, 0, 39),
        Size = UDim2.fromOffset(20, 14),
        BackgroundTransparency = 1,
        Text = "10",
        TextColor3 = colors.muted,
        TextSize = 9,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Right
    }, controls)

    create("TextLabel", {
        Position = UDim2.fromOffset(0, 61),
        Size = UDim2.new(1, 0, 0, 17),
        BackgroundTransparency = 1,
        Text = "Tease",
        TextColor3 = colors.text,
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left
    }, controls)

    local rarityButton = create("TextButton", {
        Position = UDim2.fromOffset(0, 82),
        Size = UDim2.new(1, 0, 0, 25),
        BackgroundColor3 = colors.selected,
        BorderSizePixel = 0,
        Text = tostring(RollRarity) .. "  ▾",
        TextColor3 = colors.text,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        AutoButtonColor = false
    }, controls)
    corner(rarityButton, 3)
    stroke(rarityButton, colors.border, 1)

    local dropdown = create("Frame", {
        Position = UDim2.fromOffset(0, 110),
        Size = UDim2.new(1, 0, 0, 0),
        BackgroundColor3 = colors.panel,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Visible = false,
        ZIndex = 20
    }, controls)
    corner(dropdown, 3)
    stroke(dropdown, colors.border2, 1)

    local dropdownLayout = create("UIListLayout", {
        Padding = UDim.new(0, 1),
        SortOrder = Enum.SortOrder.LayoutOrder
    }, dropdown)

    local dropdownOpen = false
    local expanded = false
    local function closeDropdown()
        dropdownOpen = false
        tween(dropdown, 0.16, {Size = UDim2.new(1, 0, 0, 0)})
        tween(controls, 0.16, {Size = UDim2.new(1, -18, 0, 155)})
        if expanded then
            tween(card, 0.16, {Size = UDim2.new(1, -2, 0, 240)})
        end
        task.delay(0.17, function()
            if dropdown and dropdown.Parent and not dropdownOpen then
                dropdown.Visible = false
            end
        end)
    end

    for _, rarity in ipairs(Rarities) do
        local option = create("TextButton", {
            Size = UDim2.new(1, 0, 0, 22),
            BackgroundColor3 = colors.selected,
            BorderSizePixel = 0,
            Text = rarity,
            TextColor3 = colors.text,
            TextSize = 10,
            Font = Enum.Font.Gotham,
            AutoButtonColor = false,
            ZIndex = 21
        }, dropdown)

        option.Activated:Connect(function()
            RollRarity = rarity
            rarityButton.Text = rarity .. "  ▾"

            if RollControlsEnabled and type(RollAutoSettings) == "table" then
                RollAutoSettings.ShowFrom = rarity
            end

            closeDropdown()
        end)
    end

    rarityButton.Activated:Connect(function()
        dropdownOpen = not dropdownOpen

        if dropdownOpen then
            dropdown.Visible = true
            tween(dropdown, 0.18, {
                Size = UDim2.new(1, 0, 0, 137)
            })
            tween(controls, 0.18, {
                Size = UDim2.new(1, -18, 0, 275)
            })
            tween(card, 0.18, {
                Size = UDim2.new(1, -2, 0, 350)
            })
        else
            closeDropdown()
        end
    end)

    -- Slider
    local sliderDragging = false

    local function setSpeed(value)
        value = math.clamp(value, 0, 10)
        value = math.floor(value * 20 + 0.5) / 20
        RollSpeed = value

        local percent = value / 10
        fill.Size = UDim2.new(percent, 0, 1, 0)
        knob.Position = UDim2.new(percent, 0, 0.5, 0)
        speedValue.Text = string.format("%.2f", value)

        if RollControlsEnabled and type(RollAutoSettings) == "table" then
            RollAutoSettings.QuickSpin = value
        end
    end

    local function setFromInput(input)
        local width = slider.AbsoluteSize.X
        if width <= 0 then return end
        local percent = math.clamp(
            (input.Position.X - slider.AbsolutePosition.X) / width,
            0, 1
        )
        setSpeed(percent * 10)
    end

    hitbox.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            sliderDragging = true
            setFromInput(input)
        end
    end)

    local sliderChangedConnection = UIS.InputChanged:Connect(function(input)
        if sliderDragging and (
            input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch
        ) then
            setFromInput(input)
        end
    end)

    local sliderEndedConnection = UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            sliderDragging = false
        end
    end)

    card.Destroying:Connect(function()
        sliderChangedConnection:Disconnect()
        sliderEndedConnection:Disconnect()
    end)

    local function setExpanded(value)
        expanded = value
        controls.Visible = true

        if expanded then
            setCheck(true)
            tween(card, 0.24, {Size = UDim2.new(1, -2, 0, 240)})
            tween(controls, 0.20, {
                BackgroundTransparency = 1
            })
        else
            setCheck(false)
            closeDropdown()
            tween(card, 0.22, {Size = UDim2.new(1, -2, 0, 75)})
            task.delay(0.23, function()
                if controls and controls.Parent and not expanded then
                    controls.Visible = false
                end
            end)
        end
    end

    checkbox.Activated:Connect(function()
        if Closed then return end

        RollControlsEnabled = not RollControlsEnabled

        if RollControlsEnabled then
            if type(RollAutoSettings) == "table" then
                RollAutoSettings.QuickSpin = RollSpeed
                RollAutoSettings.ShowFrom = RollRarity
            end
            setExpanded(true)
        else
            if type(RollAutoSettings) == "table" then
                RollAutoSettings.QuickSpin = OriginalRollSpeed
                RollAutoSettings.ShowFrom = OriginalShowFrom
            end
            setExpanded(false)
        end
    end)

    configUiSync.AutoRoll = function()
        if not card.Parent then return end
        setSpeed(RollSpeed)
        setCheck(RollControlsEnabled)
        setExpanded(RollControlsEnabled)
        if type(RollAutoSettings) == "table" then
            if RollControlsEnabled then
                RollAutoSettings.QuickSpin = RollSpeed
                RollAutoSettings.ShowFrom = RollRarity
            else
                RollAutoSettings.QuickSpin = OriginalRollSpeed
                RollAutoSettings.ShowFrom = OriginalShowFrom
            end
        end
        rarityButton.Text = tostring(RollRarity) .. "  ▾"
    end

    setSpeed(RollSpeed)
    setCheck(RollControlsEnabled)
    if RollControlsEnabled then
        setExpanded(true)
    end
end

--==================================================
-- PLACEHOLDER
--==================================================

local function addPlaceholder(text)
    local card = makeCard("Placeholder", 48)
    create("TextLabel", {
        Position = UDim2.fromOffset(9, 0),
        Size = UDim2.new(1, -18, 1, 0),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = colors.muted,
        TextSize = 11,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left
    }, card)
end


--==================================================
-- CHARACTER FEATURES (FLY / NOCLIP / WALK SPEED)
--==================================================

local FlyEnabled = false
local NoclipEnabled = false
local SpeedEnabled = false

local FlySpeed = 60
local NoclipSpeed = 50
local CharacterWalkSpeed = 32

-- No default hotkeys: each feature starts unbound until the user assigns one.
local CharacterBinds = {}

local waitingForCharacterBind = nil
local characterFeatureCards = {}

local flyConnection = nil
local flyVelocity = nil
local flyGyro = nil

local characterMovementConnection = nil
local originalCanCollide = setmetatable({}, {__mode = "k"})
local originalWalkSpeed = nil

local flyKeys = {
    W = false, A = false, S = false, D = false,
    Space = false, LeftControl = false
}

local function getCharacter()
    return Player.Character
end

local function getCharacterHumanoid()
    local character = getCharacter()
    return character and character:FindFirstChildOfClass("Humanoid")
end

local function getCharacterRoot()
    local character = getCharacter()
    return character and character:FindFirstChild("HumanoidRootPart")
end

local function stopFly()
    FlyEnabled = false

    if flyConnection then
        flyConnection:Disconnect()
        flyConnection = nil
    end

    if flyVelocity then
        pcall(function() flyVelocity:Destroy() end)
        flyVelocity = nil
    end

    if flyGyro then
        pcall(function() flyGyro:Destroy() end)
        flyGyro = nil
    end

    local humanoid = getCharacterHumanoid()
    if humanoid then
        humanoid.PlatformStand = false
    end
end

local function startFly()
    local root = getCharacterRoot()
    local humanoid = getCharacterHumanoid()
    if not root or not humanoid then
        warn("[7sins Character] Fly could not start: character is not ready.")
        return false
    end

    if flyConnection then
        flyConnection:Disconnect()
        flyConnection = nil
    end
    if flyVelocity then flyVelocity:Destroy(); flyVelocity = nil end
    if flyGyro then flyGyro:Destroy(); flyGyro = nil end

    FlyEnabled = true
    humanoid.PlatformStand = true

    flyVelocity = Instance.new("BodyVelocity")
    flyVelocity.Name = "7sinsFlyVelocity"
    flyVelocity.Velocity = Vector3.zero
    flyVelocity.MaxForce = Vector3.new(9000, 9000, 9000)
    flyVelocity.Parent = root

    flyGyro = Instance.new("BodyGyro")
    flyGyro.Name = "7sinsFlyGyro"
    flyGyro.CFrame = root.CFrame
    flyGyro.MaxTorque = Vector3.new(9000, 9000, 9000)
    flyGyro.P = 5000
    flyGyro.Parent = root

    flyConnection = RunService.Heartbeat:Connect(function()
        if Closed or not FlyEnabled then return end

        local currentRoot = getCharacterRoot()
        local currentHumanoid = getCharacterHumanoid()
        local camera = workspace.CurrentCamera

        if not currentRoot or not currentHumanoid or not camera
            or not flyVelocity or not flyGyro
            or not flyVelocity.Parent or not flyGyro.Parent then
            return
        end

        currentHumanoid.PlatformStand = true

        local direction = Vector3.zero
        local cameraCF = camera.CFrame

        if flyKeys.W then direction += cameraCF.LookVector end
        if flyKeys.S then direction -= cameraCF.LookVector end
        if flyKeys.A then direction -= cameraCF.RightVector end
        if flyKeys.D then direction += cameraCF.RightVector end
        if flyKeys.Space then direction += Vector3.new(0, 1, 0) end
        if flyKeys.LeftControl then direction -= Vector3.new(0, 1, 0) end

        if direction.Magnitude > 0 then
            direction = direction.Unit
        end

        pcall(function()
            flyVelocity.Velocity = direction * FlySpeed
            flyGyro.CFrame = cameraCF
        end)
    end)

    return true
end

local function restoreCharacterMovement()
    for part, oldValue in pairs(originalCanCollide) do
        if part and part.Parent then
            pcall(function()
                part.CanCollide = oldValue
            end)
        end
    end
    table.clear(originalCanCollide)

    local humanoid = getCharacterHumanoid()
    if humanoid and originalWalkSpeed ~= nil then
        pcall(function()
            humanoid.WalkSpeed = originalWalkSpeed
        end)
    end
    originalWalkSpeed = nil
end

local function applyCharacterMovement()
    local character = getCharacter()
    local humanoid = getCharacterHumanoid()
    if not character or not humanoid then return end

    if originalWalkSpeed == nil then
        originalWalkSpeed = humanoid.WalkSpeed
    end

    if NoclipEnabled then
        for _, object in ipairs(character:GetDescendants()) do
            if object:IsA("BasePart") then
                if originalCanCollide[object] == nil then
                    originalCanCollide[object] = object.CanCollide
                end
                object.CanCollide = false
            end
        end
    else
        for part, oldValue in pairs(originalCanCollide) do
            if part and part.Parent then
                pcall(function()
                    part.CanCollide = oldValue
                end)
            end
        end
        table.clear(originalCanCollide)
    end

    if SpeedEnabled then
        humanoid.WalkSpeed = CharacterWalkSpeed
    elseif NoclipEnabled then
        humanoid.WalkSpeed = NoclipSpeed
    end
end

local function refreshCharacterMovementLoop()
    local needsLoop = NoclipEnabled or SpeedEnabled

    if needsLoop and not characterMovementConnection then
        characterMovementConnection = RunService.Heartbeat:Connect(function()
            if Closed then return end
            local ok, err = pcall(applyCharacterMovement)
            if not ok then
                warn("[7sins Character] Movement update failed: " .. tostring(err))
            end
        end)
    elseif not needsLoop and characterMovementConnection then
        characterMovementConnection:Disconnect()
        characterMovementConnection = nil
        restoreCharacterMovement()
    end
end

local function setFlyEnabled(value)
    value = value == true
    if FlyEnabled == value then return end

    if value then
        -- Keep the requested state enabled even if the character is still
        -- spawning. CharacterAdded will retry once the character is ready.
        FlyEnabled = true
        if not startFly() then
            task.spawn(function()
                local deadline = os.clock() + 10
                while FlyEnabled and not Closed and os.clock() < deadline do
                    if getCharacterRoot() and getCharacterHumanoid() then
                        startFly()
                        return
                    end
                    task.wait(0.15)
                end
            end)
        end
    else
        stopFly()
    end
end

local function setNoclipEnabled(value)
    NoclipEnabled = value == true
    refreshCharacterMovementLoop()
end

local function setSpeedEnabled(value)
    SpeedEnabled = value == true
    refreshCharacterMovementLoop()
end

local function setCharacterFeatureEnabled(name, value)
    if name == "Fly" then
        setFlyEnabled(value)
    elseif name == "Noclip" then
        setNoclipEnabled(value)
    elseif name == "Speed" then
        setSpeedEnabled(value)
    end

    local cardData = characterFeatureCards[name]
    if cardData and cardData.setEnabled and cardData.card and cardData.card.Parent then
        local isEnabled = false
        if name == "Fly" then
            isEnabled = FlyEnabled
        elseif name == "Noclip" then
            isEnabled = NoclipEnabled
        elseif name == "Speed" then
            isEnabled = SpeedEnabled
        end
        cardData.setEnabled(isEnabled)
    end
end

local function toggleCharacterFeature(name)
    if name == "Fly" then
        setCharacterFeatureEnabled(name, not FlyEnabled)
    elseif name == "Noclip" then
        setCharacterFeatureEnabled(name, not NoclipEnabled)
    elseif name == "Speed" then
        setCharacterFeatureEnabled(name, not SpeedEnabled)
    end
end

local function addCharacterFeatureCard(name, titleText, subtitle, defaultValue, minValue, maxValue, valueGetter, valueSetter, enabledGetter)
    local enabled = enabledGetter()
    local card = makeCard(name .. "Card", enabled and 165 or 75)
    makeCardTitle(card, titleText, subtitle)

    local enabledLabel = create("TextLabel", {
        Position = UDim2.fromOffset(9, 46),
        Size = UDim2.new(1, -120, 0, 17),
        BackgroundTransparency = 1,
        Text = enabled and "Enabled" or "Disabled",
        TextColor3 = enabled and colors.text or colors.muted,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left
    }, card)

    local checkbox, setCheck = makeCheckbox(card, UDim2.new(1, -28, 0, 45))

    local controls = create("Frame", {
        Position = UDim2.fromOffset(9, 72),
        Size = UDim2.new(1, -18, 0, 84),
        BackgroundTransparency = 1,
        Visible = enabled
    }, card)

    local valueLabel = create("TextLabel", {
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(1, -65, 0, 17),
        BackgroundTransparency = 1,
        Text = titleText .. " value",
        TextColor3 = colors.text,
        TextSize = 10,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left
    }, controls)

    local valueNumber = create("TextLabel", {
        Position = UDim2.new(1, -60, 0, 0),
        Size = UDim2.fromOffset(60, 17),
        BackgroundTransparency = 1,
        Text = tostring(valueGetter()),
        TextColor3 = colors.text,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Right
    }, controls)

    local slider = create("Frame", {
        Position = UDim2.fromOffset(2, 25),
        Size = UDim2.new(1, -4, 0, 6),
        BackgroundColor3 = colors.selected,
        BorderSizePixel = 0
    }, controls)
    corner(slider, 4)

    local fill = create("Frame", {
        Size = UDim2.new((valueGetter() - minValue) / (maxValue - minValue), 0, 1, 0),
        BackgroundColor3 = colors.accent,
        BorderSizePixel = 0
    }, slider)
    corner(fill, 4)

    local knob = create("Frame", {
        Size = UDim2.fromOffset(13, 13),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new((valueGetter() - minValue) / (maxValue - minValue), 0, 0.5, 0),
        BackgroundColor3 = colors.text,
        BorderSizePixel = 0
    }, slider)
    corner(knob, 7)

    local hitbox = create("TextButton", {
        Position = UDim2.new(0, 0, 0.5, -12),
        Size = UDim2.new(1, 0, 0, 24),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false
    }, slider)

    local bindLabel = create("TextLabel", {
        Position = UDim2.fromOffset(0, 48),
        Size = UDim2.new(1, -105, 0, 22),
        BackgroundTransparency = 1,
        Text = "Toggle bind",
        TextColor3 = colors.muted,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left
    }, controls)

    local bindButton = create("TextButton", {
        Position = UDim2.new(1, -96, 0, 46),
        Size = UDim2.fromOffset(96, 24),
        BackgroundColor3 = colors.selected,
        BorderSizePixel = 0,
        Text = CharacterBinds[name] and CharacterBinds[name].Name or "Unbound",
        TextColor3 = colors.text,
        TextSize = 10,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false
    }, controls)
    corner(bindButton, 3)
    stroke(bindButton, colors.border, 1)

    local function setValue(value)
        value = math.clamp(math.floor(value + 0.5), minValue, maxValue)
        valueSetter(value)

        local percent = (value - minValue) / (maxValue - minValue)
        fill.Size = UDim2.new(percent, 0, 1, 0)
        knob.Position = UDim2.new(percent, 0, 0.5, 0)
        valueNumber.Text = tostring(value)
    end

    local sliderDragging = false
    local function setFromInput(input)
        local width = slider.AbsoluteSize.X
        if width <= 0 then return end
        local percent = math.clamp(
            (input.Position.X - slider.AbsolutePosition.X) / width,
            0, 1
        )
        setValue(minValue + percent * (maxValue - minValue))
    end

    hitbox.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            sliderDragging = true
            setFromInput(input)
        end
    end)

    local changedConnection = UIS.InputChanged:Connect(function(input)
        if sliderDragging and (
            input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch
        ) then
            setFromInput(input)
        end
    end)

    local endedConnection = UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            sliderDragging = false
        end
    end)

    bindButton.Activated:Connect(function()
        if Closed then return end
        waitingForCharacterBind = name
        bindButton.Text = "Press a key..."
    end)

    local function setEnabled(value)
        value = value == true
        setCheck(value)
        enabledLabel.Text = value and "Enabled" or "Disabled"
        enabledLabel.TextColor3 = value and colors.text or colors.muted

        if value then
            controls.Visible = true
            tween(card, 0.20, {Size = UDim2.new(1, -2, 0, 165)})
            tween(controls, 0.18, {BackgroundTransparency = 1})
        else
            tween(card, 0.18, {Size = UDim2.new(1, -2, 0, 75)})
            task.delay(0.19, function()
                if controls and controls.Parent and not enabledGetter() then
                    controls.Visible = false
                end
            end)
        end
    end

    checkbox.Activated:Connect(function()
        if Closed then return end
        setCharacterFeatureEnabled(name, not enabledGetter())
    end)

    card.Destroying:Connect(function()
        changedConnection:Disconnect()
        endedConnection:Disconnect()
        if waitingForCharacterBind == name then
            waitingForCharacterBind = nil
        end
    end)

    setValue(valueGetter())
    setCheck(enabled)
    characterFeatureCards[name] = {
        card = card,
        setEnabled = setEnabled,
        setValue = setValue,
        setBindText = function(value)
            if bindButton and bindButton.Parent then
                bindButton.Text = value
            end
        end
    }
    return card
end

local function addCharacterTab()
    characterFeatureCards = {}

    addCharacterFeatureCard(
        "Fly",
        "Fly",
        "Flight",
        60, 1, 100,
        function() return FlySpeed end,
        function(value) FlySpeed = value end,
        function() return FlyEnabled end
    )

    addCharacterFeatureCard(
        "Noclip",
        "Noclip",
        "No colissions. Idk how to spell it.",
        50, 1, 100,
        function() return NoclipSpeed end,
        function(value)
            NoclipSpeed = value
            if NoclipEnabled and not SpeedEnabled then
                applyCharacterMovement()
            end
        end,
        function() return NoclipEnabled end
    )

    addCharacterFeatureCard(
        "Speed",
        "Walk Speed",
        "Set a custom character WalkSpeed",
        32, 1, 100,
        function() return CharacterWalkSpeed end,
        function(value)
            CharacterWalkSpeed = value
            if SpeedEnabled then
                applyCharacterMovement()
            end
        end,
        function() return SpeedEnabled end
    )
end

-- Configurable feature hotkeys. Click a bind button, then press any keyboard key.
local characterInputConnection = UIS.InputBegan:Connect(function(input, processed)
    if input.UserInputType ~= Enum.UserInputType.Keyboard then return end

    if waitingForCharacterBind then
        local featureName = waitingForCharacterBind
        waitingForCharacterBind = nil

        if input.KeyCode == Enum.KeyCode.Escape then
            -- Escape cancels the rebind.
        elseif input.KeyCode == Enum.KeyCode.Backspace then
            CharacterBinds[featureName] = nil
        elseif input.KeyCode ~= Enum.KeyCode.Unknown then
            CharacterBinds[featureName] = input.KeyCode
        end

        local data = characterFeatureCards[featureName]
        if data and data.setBindText then
            data.setBindText(
                CharacterBinds[featureName] and CharacterBinds[featureName].Name or "Unbound"
            )
        end

        -- The card can be rebuilt after tab changes; refresh its visible bind button if present.
        local card = body:FindFirstChild(featureName .. "Card")
        if card then
            for _, descendant in ipairs(card:GetDescendants()) do
                if descendant:IsA("TextButton") and descendant.Text == "Press a key..." then
                    descendant.Text = CharacterBinds[featureName]
                        and CharacterBinds[featureName].Name or "Unbound"
                end
            end
        end
        return
    end

    if processed or Closed then return end

    local key = input.KeyCode
    -- Toggle every feature assigned to this key. Do not return after the
    -- first match, so one key can activate/deactivate multiple features.
    for _, featureName in ipairs({"Fly", "Noclip", "Speed"}) do
        if CharacterBinds[featureName] == key then
            toggleCharacterFeature(featureName)
        end
    end

    if key == Enum.KeyCode.W then flyKeys.W = true
    elseif key == Enum.KeyCode.A then flyKeys.A = true
    elseif key == Enum.KeyCode.S then flyKeys.S = true
    elseif key == Enum.KeyCode.D then flyKeys.D = true
    elseif key == Enum.KeyCode.Space then flyKeys.Space = true
    elseif key == Enum.KeyCode.LeftControl then flyKeys.LeftControl = true
    end
end)

local characterInputEndedConnection = UIS.InputEnded:Connect(function(input)
    if input.UserInputType ~= Enum.UserInputType.Keyboard then return end

    local key = input.KeyCode
    if key == Enum.KeyCode.W then flyKeys.W = false
    elseif key == Enum.KeyCode.A then flyKeys.A = false
    elseif key == Enum.KeyCode.S then flyKeys.S = false
    elseif key == Enum.KeyCode.D then flyKeys.D = false
    elseif key == Enum.KeyCode.Space then flyKeys.Space = false
    elseif key == Enum.KeyCode.LeftControl then flyKeys.LeftControl = false
    end
end)

local characterAddedConnection = Player.CharacterAdded:Connect(function()
    task.wait(0.5)
    table.clear(originalCanCollide)
    originalWalkSpeed = nil

    if FlyEnabled then
        startFly()
    end

    if NoclipEnabled or SpeedEnabled then
        refreshCharacterMovementLoop()
    end
end)


--==================================================
-- PRESENT AUTO-COLLECTOR
--==================================================

local function updatePresentCollectorUI(message)
    if PresentCollectorStatus and PresentCollectorStatus.Parent then
        PresentCollectorStatus.Text = message or
            (PresentCollectorEnabled and "Searching for presents..." or "Paused")
        PresentCollectorStatus.TextColor3 = PresentCollectorEnabled
            and colors.text or colors.muted
    end

    if PresentCollectorCounter and PresentCollectorCounter.Parent then
        PresentCollectorCounter.Text = "Collected: " .. tostring(PresentCollectorCount)
    end
end

local function addPresentCollectorCard()
    local card = makeCard("PresentCollectorCard", 105)
    makeCardTitle(card, "PRESENT COLLECTOR", "Automatically finds and collects dropped presents")

    PresentCollectorStatus = create("TextLabel", {
        Position = UDim2.fromOffset(9, 45),
        Size = UDim2.new(1, -105, 0, 17),
        BackgroundTransparency = 1,
        Text = PresentCollectorEnabled and "Searching for presents..." or "Paused",
        TextColor3 = colors.muted,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left
    }, card)

    PresentCollectorCounter = create("TextLabel", {
        Position = UDim2.fromOffset(9, 64),
        Size = UDim2.new(1, -105, 0, 17),
        BackgroundTransparency = 1,
        Text = "Collected: " .. tostring(PresentCollectorCount),
        TextColor3 = colors.muted,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left
    }, card)

    local toggle = create("TextButton", {
        Position = UDim2.new(1, -84, 0, 47),
        Size = UDim2.fromOffset(75, 27),
        BackgroundColor3 = PresentCollectorEnabled and colors.topSelected or colors.selected,
        BorderSizePixel = 0,
        Text = PresentCollectorEnabled and "ON" or "OFF",
        TextColor3 = colors.text,
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false
    }, card)
    corner(toggle, 3)
    stroke(toggle, colors.border, 1)

    configUiSync.PresentCollector = function()
        if not toggle.Parent then return end
        toggle.Text = PresentCollectorEnabled and "ON" or "OFF"
        toggle.BackgroundColor3 = PresentCollectorEnabled
            and colors.topSelected or colors.selected
        updatePresentCollectorUI()
    end

    toggle.Activated:Connect(function()
        if Closed then return end

        PresentCollectorEnabled = not PresentCollectorEnabled
        configUiSync.PresentCollector()
    end)
end

--==================================================
-- FROST FAIRY AUTO-TP + COLLECT
--==================================================

local function updateFairyAutoStatus(message)
    if FairyAutoStatus and FairyAutoStatus.Parent then
        FairyAutoStatus.Text = message or (FairyAutoEnabled
            and "Searching for wild fairies..." or "Paused")
    end
end

local function addFairyAutoCard()
    local card = makeCard("FairyAutoCard", 88)
    makeCardTitle(card, "FROST FAIRY AUTO COLLECT", "Finds wild fairies, teleports nearby, and attempts collection")

    FairyAutoStatus = create("TextLabel", {
        Position = UDim2.fromOffset(9, 46),
        Size = UDim2.new(1, -105, 0, 17),
        BackgroundTransparency = 1,
        Text = FairyAutoEnabled and "Searching for wild fairies..." or "Paused",
        TextColor3 = colors.muted,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left
    }, card)

    local toggle = create("TextButton", {
        Position = UDim2.new(1, -84, 0, 43),
        Size = UDim2.fromOffset(75, 27),
        BackgroundColor3 = FairyAutoEnabled and colors.topSelected or colors.selected,
        BorderSizePixel = 0,
        Text = FairyAutoEnabled and "ON" or "OFF",
        TextColor3 = colors.text,
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false
    }, card)
    corner(toggle, 3)
    stroke(toggle, colors.border, 1)

    configUiSync.FairyAutoCollect = function()
        if not toggle.Parent then return end
        toggle.Text = FairyAutoEnabled and "ON" or "OFF"
        toggle.BackgroundColor3 = FairyAutoEnabled and colors.topSelected or colors.selected
        updateFairyAutoStatus(FairyAutoEnabled and "Searching for wild fairies..." or "Paused")
    end

    toggle.Activated:Connect(function()
        if Closed then return end
        FairyAutoEnabled = not FairyAutoEnabled
        configUiSync.FairyAutoCollect()
    end)
end

local function getFairyRoot()
    local character = Player.Character
    return character and character:FindFirstChild("HumanoidRootPart")
end

local function getFairyPart(fairyObj)
    if not fairyObj or not fairyObj.Parent then return nil end
    if fairyObj:IsA("BasePart") then return fairyObj end

    local ok, primary = pcall(function() return fairyObj.PrimaryPart end)
    if ok and primary and primary:IsA("BasePart") then
        return primary
    end

    local root = fairyObj:FindFirstChild("HumanoidRootPart", true)
    if root and root:IsA("BasePart") then return root end

    for _, descendant in ipairs(fairyObj:GetDescendants()) do
        if descendant:IsA("BasePart") then return descendant end
    end
    return nil
end

local function isFairyCatchable(fairyObj)
    if not fairyObj or not fairyObj.Parent then return false end
    if fairyObj:GetAttribute("Wild") ~= true then return false end

    local owner = fairyObj:GetAttribute("Owner")
    if owner ~= nil and owner ~= Player.UserId then
        return false
    end
    return true
end

local function scanForFairy()
    if not FairyAutoEnabled or Closed then return end

    local root = getFairyRoot()
    if not root then
        updateFairyAutoStatus("Waiting for character...")
        return
    end

    local activeThings = workspace:FindFirstChild("ActiveThings")
    if not activeThings then
        updateFairyAutoStatus("Waiting for ActiveThings...")
        return
    end

    local nearest, bestDistance = nil, math.huge
    for _, object in ipairs(activeThings:GetChildren()) do
        if object.Name == FAIRY_NAME and isFairyCatchable(object) then
            local part = getFairyPart(object)
            if part then
                local distance = (root.Position - part.Position).Magnitude
                if distance < bestDistance then
                    bestDistance = distance
                    nearest = {object = object, part = part}
                end
            end
        end
    end

    if not nearest then
        updateFairyAutoStatus("No wild fairies found")
        return
    end

    if not FairyCatchRemote or not FairyCatchRemote.Parent then
        local remoteFolder = ReplicatedStorage:FindFirstChild("RemoteEvents")
        FairyCatchRemote = remoteFolder and remoteFolder:FindFirstChild("FrostFairy")
    end

    if not FairyCatchRemote or not FairyCatchRemote:IsA("RemoteEvent") then
        updateFairyAutoStatus("FrostFairy remote unavailable")
        return
    end

    if not nearest.part.Parent or not nearest.object.Parent then return end

    -- Teleport above the nearest catchable fairy. If it was farther than
    -- the interaction radius, the next scan will handle the catch attempt.
    root.CFrame = CFrame.new(nearest.part.Position + FAIRY_TP_OFFSET)

    if bestDistance <= FAIRY_CATCH_DISTANCE then
        local lastAttempt = FairyLastAttempt[nearest.object] or 0
        if os.clock() - lastAttempt >= 0.75 then
            FairyLastAttempt[nearest.object] = os.clock()
            local ok = pcall(function()
                FairyCatchRemote:FireServer("Catch", nearest.object)
            end)

            if ok then
                FairyAutoCount += 1
                updateFairyAutoStatus("Catch requested | Attempts: " .. tostring(FairyAutoCount))
            else
                updateFairyAutoStatus("Catch request failed")
            end
        end
    else
        updateFairyAutoStatus("Teleporting to wild fairy...")
    end
end

local function getPresentFolder()
    local folder = workspace:FindFirstChild("PresentDrop")
    return folder and folder:FindFirstChild("Presents")
end

local function getCharacter()
    local character = Player.Character
    if not character then return nil end
    return character:FindFirstChild("HumanoidRootPart")
end

local function collectPresent(prompt)
    if not prompt or not prompt.Parent or not prompt.Enabled then
        return false
    end

    local root = getCharacter()
    if not root then return false end

    local parent = prompt.Parent
    local position

    if parent:IsA("Attachment") then
        position = parent.WorldPosition
    elseif parent:IsA("BasePart") then
        position = parent.Position
    end

    if not position then return false end

    root.CFrame = CFrame.new(position + Vector3.new(0, 3, 0))
    task.wait(0.4)

    if not PresentCollectorEnabled or Closed then return false end
    if not prompt.Parent or not prompt.Enabled then return false end

    local began = pcall(function()
        prompt:InputHoldBegin()
    end)
    if not began then return false end

    local holdTime = math.max(tonumber(prompt.HoldDuration) or 0.5, 0.5)
    task.wait(holdTime + 0.2)

    pcall(function()
        prompt:InputHoldEnd()
    end)

    task.wait(0.2)
    return true
end

task.spawn(function()
    while not Closed and gui.Parent do
        if PresentCollectorEnabled then
            local folder = getPresentFolder()

            if folder then
                for _, object in ipairs(folder:GetDescendants()) do
                    if not PresentCollectorEnabled or Closed then break end

                    if object:IsA("ProximityPrompt")
                        and object.Name == "PresentPrompt"
                        and object.Enabled
                        and not PresentCollectorProcessed[object] then

                        local ok = collectPresent(object)
                        if ok then
                            PresentCollectorProcessed[object] = true
                            PresentCollectorCount += 1
                            updatePresentCollectorUI("Present collected")
                        end
                    end
                end
            else
                updatePresentCollectorUI("Searching for presents...")
            end
        end

        task.wait(0.15)
    end
end)

task.spawn(function()
    while not Closed and gui.Parent do
        if FairyAutoEnabled then
            local ok, err = pcall(scanForFairy)
            if not ok then
                warn("[7sins Fairy] " .. tostring(err))
                updateFairyAutoStatus("Scan error; retrying...")
            end
        end
        task.wait(FAIRY_SCAN_INTERVAL)
    end
end)

local render -- Forward declaration used by config load callbacks.

--==================================================
-- CONFIG MANAGER
-- User configs are stored locally on each user's executor.
--==================================================

local CONFIG_ROOT = "7sinsHub"
local CONFIG_FOLDER = CONFIG_ROOT .. "/configs"
local GUI_FOLDER = CONFIG_ROOT .. "/gui"
local THEME_FOLDER = GUI_FOLDER .. "/themes"
local DATA_FOLDER = CONFIG_ROOT .. "/data"
local selectedConfigName = nil

local function fsFunction(name)
    local env = (type(getgenv) == "function" and getgenv()) or _G
    local fn = env and env[name]
    if type(fn) ~= "function" and type(getfenv) == "function" then
        local ok, value = pcall(function() return getfenv()[name] end)
        if ok then fn = value end
    end
    if type(fn) ~= "function" then fn = _G[name] end
    return fn
end

local function ensureConfigFolders()
    local makefolderFn = fsFunction("makefolder")
    local isfolderFn = fsFunction("isfolder")
    if not makefolderFn or not isfolderFn then
        return false, "Executor filesystem is unavailable."
    end
    local ok, err = pcall(function()
        if not isfolderFn(CONFIG_ROOT) then makefolderFn(CONFIG_ROOT) end
        if not isfolderFn(CONFIG_FOLDER) then makefolderFn(CONFIG_FOLDER) end
        if not isfolderFn(GUI_FOLDER) then makefolderFn(GUI_FOLDER) end
        if not isfolderFn(THEME_FOLDER) then makefolderFn(THEME_FOLDER) end
        if not isfolderFn(DATA_FOLDER) then makefolderFn(DATA_FOLDER) end
    end)
    if not ok then return false, tostring(err) end
    return true
end

local function cleanConfigName(name)
    name = tostring(name or "")
    name = name:gsub("%.", ""):gsub("[/\\]", ""):gsub("[^%w _%-]", "")
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    if #name > 32 then name = name:sub(1, 32) end
    return name
end

local function configPath(name)
    return CONFIG_FOLDER .. "/" .. name .. ".json"
end

local function captureConfig()
    local binds = {}
    for feature, keyCode in pairs(CharacterBinds) do
        if typeof(keyCode) == "EnumItem" then binds[feature] = keyCode.Name end
    end

    return {
        version = 1,
        autoCook = AutoCookEnabled,
        autoRoll = RollControlsEnabled,
        rollSpeed = RollSpeed,
        rollRarity = RollRarity,
        presentCollector = PresentCollectorEnabled,
        fairyAutoCollect = FairyAutoEnabled,
        flyEnabled = FlyEnabled,
        noclipEnabled = NoclipEnabled,
        walkSpeedEnabled = SpeedEnabled,
        flySpeed = FlySpeed,
        noclipSpeed = NoclipSpeed,
        characterWalkSpeed = CharacterWalkSpeed,
        characterBinds = binds
    }
end

local function listConfigs()
    local ready, err = ensureConfigFolders()
    if not ready then return nil, err end
    local listFn = fsFunction("listfiles")
    if not listFn then return nil, "Your executor doesn't support listfiles." end
    local ok, files = pcall(listFn, CONFIG_FOLDER)
    if not ok or type(files) ~= "table" then
        return nil, "Couldn't read the config folder."
    end

    local names, seen = {}, {}
    for _, filePath in ipairs(files) do
        local filename = tostring(filePath):match("([^/\\]+)%.json$")
        if filename then
            local cleaned = cleanConfigName(filename)
            if cleaned ~= "" and not seen[cleaned] then
                seen[cleaned] = true
                table.insert(names, cleaned)
            end
        end
    end
    table.sort(names, function(a, b) return string.lower(a) < string.lower(b) end)
    return names
end

local function saveConfig(name)
    name = cleanConfigName(name)
    if name == "" then return false, "Enter a config name first." end
    local ready, err = ensureConfigFolders()
    if not ready then return false, err end
    local writeFn = fsFunction("writefile")
    if not writeFn then return false, "Your executor doesn't support writefile." end
    local ok, encoded = pcall(HttpService.JSONEncode, HttpService, captureConfig())
    if not ok then return false, "Couldn't encode config: " .. tostring(encoded) end
    local wrote, writeErr = pcall(writeFn, configPath(name), encoded)
    if not wrote then return false, "Couldn't save config: " .. tostring(writeErr) end
    selectedConfigName = name
    return true, "Saved " .. name
end

local function applyConfig(data)
    if type(data) ~= "table" or tonumber(data.version) ~= 1 then
        return false, "This config is invalid or unsupported."
    end

    AutoCookEnabled = data.autoCook == true
    RollControlsEnabled = data.autoRoll == true
    RollSpeed = math.clamp(tonumber(data.rollSpeed) or RollSpeed, 0, 10)
    local rarity = tostring(data.rollRarity or RollRarity)
    local validRarity = false
    for _, option in ipairs(Rarities) do
        if option == rarity then validRarity = true break end
    end
    if validRarity then RollRarity = rarity end

    PresentCollectorEnabled = data.presentCollector == true
    FairyAutoEnabled = data.fairyAutoCollect == true

    FlySpeed = math.clamp(tonumber(data.flySpeed) or FlySpeed, 1, 100)
    NoclipSpeed = math.clamp(tonumber(data.noclipSpeed) or NoclipSpeed, 1, 100)
    CharacterWalkSpeed = math.clamp(tonumber(data.characterWalkSpeed) or CharacterWalkSpeed, 1, 100)

    table.clear(CharacterBinds)
    if type(data.characterBinds) == "table" then
        for feature, keyName in pairs(data.characterBinds) do
            if feature == "Fly" or feature == "Noclip" or feature == "Speed" then
                if type(keyName) == "string" then
                    local keyCode = Enum.KeyCode[keyName]
                    if keyCode then CharacterBinds[feature] = keyCode end
                end
            end
        end
    end

    -- Apply runtime states after values have been restored.
    setCharacterFeatureEnabled("Fly", data.flyEnabled == true)
    setCharacterFeatureEnabled("Noclip", data.noclipEnabled == true)
    setCharacterFeatureEnabled("Speed", data.walkSpeedEnabled == true)

    -- Re-apply movement values even when a feature was already enabled and
    -- its enabled state therefore did not change during this load.
    if NoclipEnabled or SpeedEnabled then
        pcall(applyCharacterMovement)
    end

    -- Refresh any controls that are currently mounted. Controls on other tabs
    -- are rebuilt from these saved values when the user opens that tab.
    for featureName, cardData in pairs(characterFeatureCards) do
        if cardData and cardData.card and cardData.card.Parent then
            local value = featureName == "Fly" and FlySpeed
                or featureName == "Noclip" and NoclipSpeed
                or featureName == "Speed" and CharacterWalkSpeed
            if value and cardData.setValue then cardData.setValue(value) end
            local keyCode = CharacterBinds[featureName]
            if cardData.setBindText then
                cardData.setBindText(keyCode and keyCode.Name or "Unbound")
            end
        end
    end

    for _, sync in pairs(configUiSync) do
        if type(sync) == "function" then
            pcall(sync)
        end
    end

    if type(RollAutoSettings) == "table" then
        if RollControlsEnabled then
            RollAutoSettings.QuickSpin = RollSpeed
            RollAutoSettings.ShowFrom = RollRarity
        else
            RollAutoSettings.QuickSpin = OriginalRollSpeed
            RollAutoSettings.ShowFrom = OriginalShowFrom
        end
    end

    lastSpiceStep = nil
    lastSpiceAt = nil
    return true
end

local function loadConfig(name)
    name = cleanConfigName(name)
    if name == "" then return false, "Select a config first." end
    local ready, err = ensureConfigFolders()
    if not ready then return false, err end
    local isfileFn, readFn = fsFunction("isfile"), fsFunction("readfile")
    if not isfileFn or not readFn or not isfileFn(configPath(name)) then
        return false, "Config not found: " .. name
    end
    local ok, raw = pcall(readFn, configPath(name))
    if not ok then return false, "Couldn't read config: " .. tostring(raw) end
    local decodedOk, data = pcall(HttpService.JSONDecode, HttpService, raw)
    if not decodedOk then return false, "Config JSON is damaged." end
    local applied, message = applyConfig(data)
    if applied then selectedConfigName = name end
    return applied, applied and ("Loaded " .. name) or message
end

local function deleteConfig(name)
    name = cleanConfigName(name)
    if name == "" then return false, "Select a config first." end
    local isfileFn, deleteFn = fsFunction("isfile"), fsFunction("delfile")
    if not deleteFn then return false, "Your executor doesn't support deleting files (delfile)." end
    if not isfileFn or not isfileFn(configPath(name)) then
        return false, "Config not found: " .. name
    end
    local ok, err = pcall(deleteFn, configPath(name))
    if not ok then return false, "Couldn't delete config: " .. tostring(err) end
    if selectedConfigName == name then selectedConfigName = nil end
    return true, "Deleted " .. name
end

local function addConfigTab()
    local editor = makeCard("ConfigEditor", 125)
    makeCardTitle(editor, "CONFIG MANAGER", "Save and switch between your own settings profiles")

    local nameBox = create("TextBox", {
        Position = UDim2.fromOffset(9, 47),
        Size = UDim2.new(1, -112, 0, 27),
        BackgroundColor3 = colors.selected,
        BorderSizePixel = 0,
        Text = selectedConfigName or "",
        PlaceholderText = "Config name...",
        TextColor3 = colors.text,
        PlaceholderColor3 = colors.muted,
        TextSize = 11,
        Font = Enum.Font.Gotham,
        ClearTextOnFocus = false
    }, editor)
    corner(nameBox, 3)
    stroke(nameBox, colors.border2, 1)

    local saveButton = create("TextButton", {
        Position = UDim2.new(1, -94, 0, 47),
        Size = UDim2.fromOffset(85, 27),
        BackgroundColor3 = colors.topSelected,
        BorderSizePixel = 0,
        Text = "SAVE CONFIG",
        TextColor3 = colors.text,
        TextSize = 10,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false
    }, editor)
    corner(saveButton, 3)
    stroke(saveButton, colors.border, 1)

    local status = create("TextLabel", {
        Position = UDim2.fromOffset(9, 80),
        Size = UDim2.new(1, -18, 0, 16),
        BackgroundTransparency = 1,
        Text = "Configs are stored locally in 7sinsHub/configs.",
        TextColor3 = colors.muted,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left
    }, editor)

    local listCard = makeCard("ConfigList", 40)
    makeCardTitle(listCard, "SAVED CONFIGS", "Select a profile to load or delete it")

    local listHolder = create("Frame", {
        Position = UDim2.fromOffset(8, 43),
        Size = UDim2.new(1, -16, 1, -49),
        BackgroundTransparency = 1
    }, listCard)
    local listLayout = create("UIListLayout", {
        Padding = UDim.new(0, 4),
        SortOrder = Enum.SortOrder.LayoutOrder
    }, listHolder)

    local function setStatus(message, success)
        status.Text = message
        status.TextColor3 = success and colors.text or colors.muted
    end

    local function refreshList()
        for _, child in ipairs(listHolder:GetChildren()) do
            if child ~= listLayout then child:Destroy() end
        end
        local names, err = listConfigs()
        if not names then
            listCard.Size = UDim2.new(1, -2, 0, 76)
            setStatus(err, false)
            return
        end
        if #names == 0 then
            listCard.Size = UDim2.new(1, -2, 0, 76)
            local empty = create("TextLabel", {
                Size = UDim2.new(1, 0, 0, 22),
                BackgroundTransparency = 1,
                Text = "No saved configs yet.",
                TextColor3 = colors.muted,
                TextSize = 10,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left
            }, listHolder)
            return
        end

        listCard.Size = UDim2.new(1, -2, 0, 43 + (#names * 33) + 10)
        for _, configName in ipairs(names) do
            local row = create("Frame", {
                Size = UDim2.new(1, 0, 0, 29),
                BackgroundColor3 = configName == selectedConfigName and colors.topSelected or colors.selected,
                BorderSizePixel = 0
            }, listHolder)
            corner(row, 3)

            local selectButton = create("TextButton", {
                Position = UDim2.fromOffset(5, 0),
                Size = UDim2.new(1, -145, 1, 0),
                BackgroundTransparency = 1,
                Text = configName,
                TextColor3 = colors.text,
                TextSize = 11,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left,
                AutoButtonColor = false
            }, row)
            selectButton.Activated:Connect(function()
                selectedConfigName = configName
                nameBox.Text = configName
                refreshList()
            end)

            local loadButton = create("TextButton", {
                Position = UDim2.new(1, -135, 0, 3),
                Size = UDim2.fromOffset(62, 23),
                BackgroundColor3 = colors.topSelected,
                BorderSizePixel = 0,
                Text = "LOAD",
                TextColor3 = colors.text,
                TextSize = 9,
                Font = Enum.Font.GothamBold,
                AutoButtonColor = false
            }, row)
            corner(loadButton, 2)
            loadButton.Activated:Connect(function()
                local ok, message = loadConfig(configName)
                setStatus(message, ok)
                if ok then
                    nameBox.Text = configName
                end
                refreshList()
            end)

            local deleteButton = create("TextButton", {
                Position = UDim2.new(1, -67, 0, 3),
                Size = UDim2.fromOffset(62, 23),
                BackgroundColor3 = colors.panel,
                BorderSizePixel = 0,
                Text = "DELETE",
                TextColor3 = colors.text,
                TextSize = 9,
                Font = Enum.Font.GothamBold,
                AutoButtonColor = false
            }, row)
            corner(deleteButton, 2)
            deleteButton.Activated:Connect(function()
                local ok, message = deleteConfig(configName)
                setStatus(message, ok)
                refreshList()
            end)
        end
    end

    saveButton.Activated:Connect(function()
        local ok, message = saveConfig(nameBox.Text)
        setStatus(message, ok)
        if ok then
            nameBox.Text = selectedConfigName
            refreshList()
        end
    end)

    refreshList()
end

--==================================================
-- TAB RENDER
--==================================================

render = function()
    clearBody()
    Status = nil

    if activeTab == "Auto" then
        addAutoCookCard()
        addAutoRollCard()
        addPresentCollectorCard()
        addFairyAutoCard()
    elseif activeTab == "Character" then
        addCharacterTab()
    elseif activeTab == "Settings" then
        addPlaceholder("Settings will be added here.")
    elseif activeTab == "Config" then
        addConfigTab()
    end
end

for i, name in ipairs(mainTabs) do
    local button = create("TextButton", {
        Size = UDim2.new(1 / #mainTabs, -3, 1, 0),
        Position = UDim2.new((i - 1) / #mainTabs, 0, 0, 0),
        BackgroundColor3 = colors.panel,
        BorderSizePixel = 0,
        Text = name,
        TextColor3 = colors.muted,
        TextSize = 11,
        Font = Enum.Font.Gotham,
        AutoButtonColor = false
    }, tabBar)
    corner(button, 2)

    create("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 0, 1, 0),
        Size = UDim2.new(1, 0, 0, 2),
        BackgroundColor3 = colors.border2,
        BorderSizePixel = 0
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

    button.Activated:Connect(function()
        activeTab = name
        refreshTabs()
        render()
    end)
end

local searchQueued = false
local searchConnection
searchConnection = search:GetPropertyChangedSignal("Text"):Connect(function()
    if searchQueued then return end
    searchQueued = true

    task.defer(function()
        searchQueued = false
        if Closed or not search.Parent then return end

        local query = string.lower(search.Text)

        for _, item in ipairs(body:GetChildren()) do
            if item:IsA("Frame") then
                local found = query == ""

                for _, descendant in ipairs(item:GetDescendants()) do
                    if descendant:IsA("TextLabel") or descendant:IsA("TextButton") then
                        if string.find(string.lower(descendant.Text), query, 1, true) then
                            found = true
                            break
                        end
                    end
                end

                item.Visible = found
            end
        end
    end)
end)

table.insert(globalConnections, searchConnection)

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
                if type(value) == "table" and value.Game and value.Module then
                    return value
                end
            end
        end
    end

    local getter = getupvalue or (dbg and dbg.getupvalue)

    if type(getter) == "function" then
        for i = 1, 50 do
            local ok, name, value = pcall(getter, fn, i)
            if not ok or name == nil then break end

            if type(value) == "table" and value.Game and value.Module then
                return value
            end
        end
    end

    return nil, "Active state not found"
end

local CachedMasterState = findState(Master.IsPlaying)
local lastMasterStateRefresh = 0
local MASTER_STATE_REFRESH_INTERVAL = 0.20

local function getMasterState(forceRefresh)
    local now = os.clock()
    if forceRefresh or not CachedMasterState
        or now - lastMasterStateRefresh >= MASTER_STATE_REFRESH_INTERVAL then
        lastMasterStateRefresh = now

        local currentFunction = Master.IsPlaying
        local refreshed = findState(currentFunction)
        if refreshed then
            CachedMasterState = refreshed
        elseif not CachedMasterState then
            CachedMasterState = nil
        end
    end

    return CachedMasterState
end

--==================================================
-- HARD-GATED ACTION HELPERS
--==================================================

local function safePress(value)
    if not AutoCookEnabled or Closed then return false end
    return pcall(function()
        if AutoCookEnabled and not Closed then
            Master:Press(value)
        end
    end)
end

local function safePick(value)
    if not AutoCookEnabled or Closed then return false end
    return pcall(function()
        if AutoCookEnabled and not Closed then
            Master:Pick(value)
        end
    end)
end

local function safeFlip()
    if not AutoCookEnabled or Closed then return false end
    return pcall(function()
        if AutoCookEnabled and not Closed then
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
    if not AutoCookEnabled or Closed or not s.Live then return end
    if math.abs(s.X - s.LineX) <= 8 then
        safePress(true)
    end
end

handlers.Toss = function(s)
    if not AutoCookEnabled or Closed or not s.Live then return end
    if os.clock() >= s.Start + s.Air then
        safePress(true)
    end
end

handlers.Heat = function(s)
    if not AutoCookEnabled or Closed or not s.Live then return end

    local rarityValues = {
        Common = 1, Uncommon = 1.05, Rare = 1.12,
        Epic = 1.2, Legendary = 1.28, Mystic = 1.36, Mythic = 1.4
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
    if not AutoCookEnabled or Closed then return end

    if not s.Live then
        lastSpiceStep = nil
        lastSpiceAt = nil
        return
    end

    local currentStep = s.Step
    local currentAt = s.At

    if lastSpiceStep == currentStep and lastSpiceAt == currentAt then
        return
    end

    local expected = s.Order and s.Order[currentAt]
    if not expected or not s.Jars or not s.Jars[expected] then return end

    local ok = safePick(expected)
    if ok then
        lastSpiceStep = currentStep
        lastSpiceAt = currentAt
    end
end

handlers.Garnish = function(s)
    if not AutoCookEnabled or Closed or not s.Live then return end
    if not s.Start or not s.Fall or s.Fall <= 0 then return end

    local elapsed = os.clock() - s.Start
    local progress = math.clamp(elapsed / s.Fall, 0, 1)
    local predictedX = s.FromX + (s.ToX - s.FromX) * progress
    local width = s.Plate.Parent.AbsoluteSize.X
    local halfPlate = s.PlateW / 2

    s.Target = math.clamp(predictedX, halfPlate, width - halfPlate)
end

handlers.Stir = function(s)
    if not AutoCookEnabled or Closed or not s.Live then return end
    if s.Travel < 90 then return end

    if angleDifference(s.Angle, s.MarkAngle) <= 12 then
        safePress(true)
    end
end

--==================================================
-- MAIN CONTROLLER
--==================================================

local controllerAccumulator = 0
local CONTROLLER_STEP = 1 / 30

local autoCookConnection = RunService.Heartbeat:Connect(function(deltaTime)
    if Closed or not AutoCookEnabled then return end

    controllerAccumulator += deltaTime
    if controllerAccumulator < CONTROLLER_STEP then
        return
    end
    controllerAccumulator %= CONTROLLER_STEP

    local state = getMasterState()
    if Closed or not AutoCookEnabled then return end

    if state and state.Live == true and state.Module and not state.Done then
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

    if Closed or not AutoCookEnabled then return end

    local simmerPlaying = false

    if type(Simmer.IsPlaying) == "function" then
        local ok, result = pcall(function()
            return Simmer:IsPlaying()
        end)
        simmerPlaying = ok and result == true
    end

    if simmerPlaying then
        setStatus("Simmer detected")
    else
        setStatus("Waiting for minigame...")
    end
end)

--==================================================
-- SHUTDOWN / RESTORE
--==================================================

gui.Destroying:Connect(function()
    Closed = true

    if autoCookConnection then
        autoCookConnection:Disconnect()
        autoCookConnection = nil
    end

    for _, connection in ipairs(globalConnections) do
        if connection.Connected then
            connection:Disconnect()
        end
    end
    table.clear(globalConnections)
    AutoCookEnabled = false
    RollControlsEnabled = false
    PresentCollectorEnabled = false
    FairyAutoEnabled = false

    FlyEnabled = false
    NoclipEnabled = false
    SpeedEnabled = false
    waitingForCharacterBind = nil

    if flyConnection then
        flyConnection:Disconnect()
        flyConnection = nil
    end
    if flyVelocity then
        pcall(function() flyVelocity:Destroy() end)
        flyVelocity = nil
    end
    if flyGyro then
        pcall(function() flyGyro:Destroy() end)
        flyGyro = nil
    end
    if characterMovementConnection then
        characterMovementConnection:Disconnect()
        characterMovementConnection = nil
    end
    restoreCharacterMovement()

    if characterInputConnection then
        characterInputConnection:Disconnect()
    end
    if characterInputEndedConnection then
        characterInputEndedConnection:Disconnect()
    end
    if characterAddedConnection then
        characterAddedConnection:Disconnect()
    end

    if type(RollAutoSettings) == "table" then
        RollAutoSettings.QuickSpin = OriginalRollSpeed
        RollAutoSettings.ShowFrom = OriginalShowFrom
    end
end)

refreshTabs()
local configFoldersReady, configFolderError = ensureConfigFolders()
if not configFoldersReady then
    warn("[7sins Config] " .. tostring(configFolderError))
end
render()

print("[7sins] Compact LUMA UI + Auto Cook, Auto Roll Speed, Present Collector, and Frost Fairy Auto Collect loaded.")
print("[7sins Fairy] Remote available: " .. tostring(FairyCatchRemote ~= nil))
