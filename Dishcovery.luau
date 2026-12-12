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
local keybindListening = false
local pendingKeyButton

local function safeRequire(moduleName)
    local mod = ReplicatedStorage:FindFirstChild("Modules")
    if not mod then
        return nil
    end
    local child = mod:FindFirstChild(moduleName)
    if not child then
        return nil
    end
    local ok, result = pcall(require, child)
    if not ok then
        return nil
    end
    return result
end

local Master = safeRequire("MasterGamesClient")
local Simmer = safeRequire("SimmerClient")
local RollClient = safeRequire("RollClient")


local Closed = false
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
    iconOutline = Color3.fromRGB(255, 0, 0),
    text = Color3.fromRGB(255, 255, 255),
    muted = Color3.fromRGB(217, 138, 82),
    accent = Color3.fromRGB(255, 140, 0),
    selected = Color3.fromRGB(72, 30, 10),
    topSelected = Color3.fromRGB(170, 76, 22),
    topHover = Color3.fromRGB(85, 37, 12),
    searchBg = Color3.fromRGB(65, 28, 12),
    hubText = Color3.fromRGB(58, 22, 7)
}

--==================================================
-- UI THEME PACKS
-- Theme packs are individual JSON files in 7sinsHub/ui/.
--==================================================

local UI_FOLDER = "7sinsHub/ui"
local ACTIVE_THEME_FILE = UI_FOLDER .. "/active_theme.json"
local DEFAULT_THEME_NAME = "Default"
local CLASSIC_THEME_NAME = "Classic"
local activeThemeName = DEFAULT_THEME_NAME
local selectedThemeName = DEFAULT_THEME_NAME
local DEFAULT_THEME_SETTINGS = {
    icon = "icon.png", iconX = -224.89996337890626, iconY = -3.5999984741210939, iconSize = 35,
    iconLayer = "Front", iconOutline = false, panelTransparency = 0,
    blur = false, rounded = false, toggleKey = "LeftAlt"
}
local themeSettings = {}
for key, value in pairs(DEFAULT_THEME_SETTINGS) do themeSettings[key] = value end

local DEFAULT_THEME_DATA = {
    name = "Default",
    version = 3,
    settings = {
        icon = "icon.png", iconX = -224.89996337890626, iconY = -3.5999984741210939, iconSize = 35,
        iconLayer = "Front", iconOutline = false, panelTransparency = 0,
        blur = false, rounded = false, toggleKey = "LeftAlt"
    },
    colors = {
        bg = {198, 25, 25},
        panel = {116, 15, 15},
        row = {116, 15, 15},
        border = {255, 0, 0},
        border2 = {242, 66, 66},
        iconOutline = {255, 0, 0},
        text = {255, 255, 255},
        muted = {217, 82, 82},
        accent = {255, 0, 0},
        selected = {72, 10, 10},
        topSelected = {170, 22, 22},
        topHover = {85, 12, 12},
        searchBg = {65, 12, 12},
        hubText = {58, 7, 7},
        sliderTrack = {72, 10, 10},
        sliderFill = {255, 0, 0},
        sliderKnob = {255, 255, 255}
    }
}

-- The previous orange theme remains available as a separate selectable theme.
local CLASSIC_THEME_DATA = {
    name = "Classic",
    version = 3,
    settings = {
        icon = "", iconX = 0, iconY = -251, iconSize = 250,
        iconLayer = "Front", iconOutline = false, panelTransparency = 0,
        blur = false, rounded = false, toggleKey = "LeftAlt"
    },
    colors = {
        bg = {198, 91, 25}, panel = {116, 52, 15}, row = {116, 52, 15},
        border = {255, 140, 0}, border2 = {242, 138, 66}, iconOutline = {255, 140, 0},
        text = {255, 255, 255}, muted = {217, 138, 82}, accent = {255, 140, 0},
        selected = {72, 30, 10}, topSelected = {170, 76, 22}, topHover = {85, 37, 12},
        searchBg = {65, 28, 12}, hubText = {58, 22, 7},
        sliderTrack = {72, 30, 10}, sliderFill = {255, 140, 0}, sliderKnob = {255, 255, 255}
    }
}

local THEME_COLOR_KEYS = {
    "bg", "panel", "row", "border", "border2", "iconOutline", "text", "muted",
    "accent", "selected", "topSelected", "topHover", "searchBg", "hubText",
    "sliderTrack", "sliderFill", "sliderKnob"
}

local function themeFileName(name)
    name = tostring(name or "")
    name = name:gsub("[^%w%-%_ ]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if #name > 32 then name = name:sub(1, 32) end
    return name
end

local function ensureUiFolder()
    if type(isfolder) ~= "function" or type(makefolder) ~= "function" then return false end
    pcall(function() if not isfolder("7sinsHub") then makefolder("7sinsHub") end end)
    pcall(function() if not isfolder(UI_FOLDER) then makefolder(UI_FOLDER) end end)
    pcall(function() if not isfolder(UI_FOLDER .. "/images") then makefolder(UI_FOLDER .. "/images") end end)
    local ok, exists = pcall(isfolder, UI_FOLDER)
    return ok and exists == true
end

local function themePaletteFromData(data)
    if type(data) ~= "table" or type(data.colors) ~= "table" then return nil end
    local palette = {}
    for _, key in ipairs(THEME_COLOR_KEYS) do
        local rgb = data.colors[key]
        if type(rgb) == "table" and #rgb >= 3 then
            local r, g, b = tonumber(rgb[1]), tonumber(rgb[2]), tonumber(rgb[3])
            if r and g and b then
                palette[key] = Color3.fromRGB(
                    math.clamp(math.floor(r), 0, 255),
                    math.clamp(math.floor(g), 0, 255),
                    math.clamp(math.floor(b), 0, 255)
                )
            end
        end
        if palette[key] == nil then
            local fallback = DEFAULT_THEME_DATA.colors[key]
            if type(fallback) ~= "table" then return nil end
            palette[key] = Color3.fromRGB(fallback[1], fallback[2], fallback[3])
        end
    end
    return palette
end

local function readThemeData(name)
    if type(readfile) ~= "function" or type(isfile) ~= "function" then return nil end
    local path = UI_FOLDER .. "/" .. themeFileName(name) .. ".json"
    local existsOk, exists = pcall(isfile, path)
    if not existsOk or not exists then return nil end
    local readOk, raw = pcall(readfile, path)
    if not readOk or type(raw) ~= "string" then return nil end
    local decodeOk, data = pcall(HttpService.JSONDecode, HttpService, raw)
    if not decodeOk then return nil end
    return data
end

local function loadInitialTheme()
    if ensureUiFolder() and type(writefile) == "function" and type(isfile) == "function" then
        local defaultPath = UI_FOLDER .. "/" .. DEFAULT_THEME_NAME .. ".json"
        local existsOk, exists = pcall(isfile, defaultPath)
        local shouldRefreshDefault = not (existsOk and exists)
        if existsOk and exists and type(readfile) == "function" then
            local readOk, raw = pcall(readfile, defaultPath)
            if readOk and type(raw) == "string" then
                local decodeOk, oldData = pcall(HttpService.JSONDecode, HttpService, raw)
                shouldRefreshDefault = not decodeOk or type(oldData) ~= "table" or (tonumber(oldData.version) or 0) < 3
            end
        end
        if shouldRefreshDefault then
            pcall(writefile, defaultPath, HttpService:JSONEncode(DEFAULT_THEME_DATA))
        end

        local classicPath = UI_FOLDER .. "/" .. CLASSIC_THEME_NAME .. ".json"
        local classicOk, classicExists = pcall(isfile, classicPath)
        if classicOk and not classicExists then
            pcall(writefile, classicPath, HttpService:JSONEncode(CLASSIC_THEME_DATA))
        end

        local activeOk, activeExists = pcall(isfile, ACTIVE_THEME_FILE)
        if activeOk and activeExists and type(readfile) == "function" then
            local readOk, raw = pcall(readfile, ACTIVE_THEME_FILE)
            if readOk and type(raw) == "string" then
                local decodeOk, data = pcall(HttpService.JSONDecode, HttpService, raw)
                if decodeOk and type(data) == "table" then
                    local savedName = themeFileName(data.theme)
                    if savedName ~= "" then activeThemeName = savedName end
                end
            end
        end

        local themeData = readThemeData(activeThemeName)
        if activeThemeName == DEFAULT_THEME_NAME and (type(themeData) ~= "table" or type(themeData.settings) ~= "table" or themeData.settings.rounded == nil) then
            themeSettings.rounded = false
        end
        local palette = themePaletteFromData(themeData)
        if palette then
            for key, value in pairs(palette) do colors[key] = value end
            if type(themeData.settings) == "table" then
                for key, defaultValue in pairs(DEFAULT_THEME_SETTINGS) do
                    local value = themeData.settings[key]
                    if value ~= nil and type(value) == type(defaultValue) then
                        themeSettings[key] = value
                    end
                end
            end
        else
            activeThemeName = DEFAULT_THEME_NAME
        end
    end
    selectedThemeName = activeThemeName
end

loadInitialTheme()

local function create(class, props, parent)
    local obj = Instance.new(class)
    for k, v in pairs(props) do
        local roleProperty = type(k) == "string" and k:match("^__ThemeRole_(.+)$")
        if roleProperty then
            obj:SetAttribute("7SinsThemeRole_" .. roleProperty, v)
        else
            obj[k] = v
        end
    end
    if obj:IsA("GuiObject") and props.BorderSizePixel == nil then
        obj.BorderSizePixel = 0
    end

    -- Every text object with an explicitly supplied TextColor3 gets a theme role.
    -- Specific roles (muted, hubText, etc.) supplied above always take priority.
    if (obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox"))
        and props.TextColor3 ~= nil
        and obj:GetAttribute("7SinsThemeRole_TextColor3") == nil then
        obj:SetAttribute("7SinsThemeRole_TextColor3", "text")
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
    -- Individual controls/cards stay square; Rounded is reserved for content.
    c.CornerRadius = UDim.new(0, 0)
    c.Parent = parent
    return c
end

local function stroke(parent, color, thickness)
    local role = (color == colors.border2) and "border2" or "border"
    return create("UIStroke", {
        Color = color or colors.border,
        __ThemeRole_Color = role,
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
    BackgroundColor3 = colors.bg,__ThemeRole_BackgroundColor3="bg",
    BorderSizePixel = 0,
    ClipsDescendants = true,
    ZIndex = 1
}, gui)
stroke(window, colors.border, 2)

local animeGirl = create("ImageLabel", {
    Name = "AnimeGirl",
    BackgroundTransparency = 1,
    Size = UDim2.fromOffset(themeSettings.iconSize, themeSettings.iconSize),
    Position = UDim2.new(0.5, -themeSettings.iconSize / 2 + themeSettings.iconX, 0, themeSettings.iconY),
    Image = "rbxassetid://86575735230563",
    ScaleType = Enum.ScaleType.Fit,
    ZIndex = 2
}, gui)

-- Build the outline from copies of the image itself. Because each copy uses
-- the same PNG alpha channel, transparent areas stay transparent and only
-- the visible silhouette receives an outline (not the rectangular image box).
local iconOutlineImages = {}
local outlineOffsets = {
    Vector2.new(-2, 0), Vector2.new(2, 0), Vector2.new(0, -2), Vector2.new(0, 2),
    Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1)
}
for index, offset in ipairs(outlineOffsets) do
    local outlineImage = Instance.new("ImageLabel")
    outlineImage.Name = "IconSilhouetteOutline_" .. index
    outlineImage.BackgroundTransparency = 1
    outlineImage.BorderSizePixel = 0
    outlineImage.ScaleType = Enum.ScaleType.Fit
    outlineImage.Image = animeGirl.Image
    outlineImage.ImageColor3 = colors.iconOutline
    outlineImage.ImageTransparency = animeGirl.ImageTransparency
    outlineImage.Size = animeGirl.Size
    outlineImage.Position = UDim2.fromOffset(animeGirl.Position.X.Offset + offset.X, animeGirl.Position.Y.Offset + offset.Y)
    outlineImage.ZIndex = math.max(0, animeGirl.ZIndex - 1)
    outlineImage.Visible = themeSettings.iconOutline == true
    outlineImage.Parent = gui
    iconOutlineImages[index] = {image = outlineImage, offset = offset}
end

local function syncIconOutline()
    for _, entry in ipairs(iconOutlineImages) do
        local outlineImage = entry.image
        outlineImage.Image = animeGirl.Image
        outlineImage.ImageColor3 = colors.iconOutline
        outlineImage.ImageTransparency = animeGirl.ImageTransparency
        outlineImage.Size = animeGirl.Size
        outlineImage.Position = UDim2.fromOffset(
            animeGirl.Position.X.Offset + entry.offset.X,
            animeGirl.Position.Y.Offset + entry.offset.Y
        )
        outlineImage.ZIndex = math.max(0, animeGirl.ZIndex - 1)
        outlineImage.Visible = themeSettings.iconOutline == true
    end
end

local function loadLocalImage(path)
    local candidates = {path}
    -- listfiles commonly returns executor-specific absolute paths; try that exact path too.
    if type(listfiles) == "function" then
        local ok, files = pcall(listfiles, UI_FOLDER .. "/images")
        if ok and type(files) == "table" then
            local wanted = tostring(path):match("([^/\\]+)$")
            for _, listedPath in ipairs(files) do
                if type(listedPath) == "string" and listedPath:match("([^/\\]+)$") == wanted then
                    table.insert(candidates, 1, listedPath)
                    break
                end
            end
        end
    end
    for _, candidate in ipairs(candidates) do
        if type(getcustomasset) == "function" then
            local ok, asset = pcall(getcustomasset, candidate)
            if ok and type(asset) == "string" and asset ~= "" then return asset end
        end
        if type(getsynasset) == "function" then
            local ok, asset = pcall(getsynasset, candidate)
            if ok and type(asset) == "string" and asset ~= "" then return asset end
        end
    end
    return nil
end

local content
local body
local blurToggleButton
local roundedToggleButton

local function applyThemeVisuals()
    local iconPath = themeSettings.icon ~= "" and (UI_FOLDER .. "/images/" .. themeSettings.icon) or ""
    local iconAsset = iconPath ~= "" and loadLocalImage(iconPath) or nil
    if iconAsset then animeGirl.Image = iconAsset elseif themeSettings.icon == "" then animeGirl.Image = "rbxassetid://86575735230563" end
    animeGirl.Size = UDim2.fromOffset(themeSettings.iconSize, themeSettings.iconSize)
    local windowPosition = window.AbsolutePosition
    animeGirl.Position = UDim2.fromOffset(
        windowPosition.X + window.AbsoluteSize.X / 2 - themeSettings.iconSize / 2 + themeSettings.iconX,
        windowPosition.Y + themeSettings.iconY
    )
    animeGirl.ZIndex = themeSettings.iconLayer == "Behind Hub" and 1 or 2
    syncIconOutline()

    local transparency = math.clamp(tonumber(themeSettings.panelTransparency) or 0, 0, 0.85)

    -- Apply transparency to panel surfaces AND ordinary controls throughout
    -- the hub. Keep only color-display elements fully opaque so their colors
    -- remain visible while choosing a theme color.
    local protectedColorVisuals = {
        ColorSelector = true,
        ColorHueBar = true,
        ColorHueMarker = true,
        ColorValueSquare = true,
        ColorWhiteOverlay = true,
        ColorBlackOverlay = true,
        ColorPreviewSwatch = true,
        SliderKnob = true,
    }

    local function isColorSwatch(object)
        return object.Name:match("^ColorSwatch_") ~= nil
    end

    local function keepColorVisible(object)
        if isColorSwatch(object) or protectedColorVisuals[object.Name] then
            return true
        end
        return false
    end

    local function applyControlTransparency(object)
        if not object:IsA("GuiObject") or keepColorVisible(object) then return end
        local base = object:GetAttribute("7SinsBaseControlTransparency")
        if base == nil then
            base = object.BackgroundTransparency
            object:SetAttribute("7SinsBaseControlTransparency", base)
        end
        object.BackgroundTransparency = math.max(base, transparency)
    end

    applyControlTransparency(content)
    applyControlTransparency(body)
    for _, descendant in ipairs(content:GetDescendants()) do
        applyControlTransparency(descendant)
    end

    for _, descendant in ipairs(gui:GetDescendants()) do
        for _, property in ipairs({"BackgroundColor3", "TextColor3", "PlaceholderColor3", "ScrollBarImageColor3", "Color"}) do
            local role = descendant:GetAttribute("7SinsThemeRole_" .. property)
            if role and colors[role] then pcall(function() descendant[property] = colors[role] end) end
        end
    end

    -- Apply rounded corners to every currently rendered category panel/card and
    -- its controls. Re-applied after every tab render so newly-created cards get it.
    local outerRadius = UDim.new(0, themeSettings.rounded and 10 or 0)
    local innerRadius = UDim.new(0, themeSettings.rounded and 6 or 0)

    local function setRoundedCorner(guiObject, radius, cornerName)
        local found = false
        for _, child in ipairs(guiObject:GetChildren()) do
            if child:IsA("UICorner") then
                child.CornerRadius = radius
                found = true
            end
        end
        if not found then
            local uiCorner = Instance.new("UICorner")
            uiCorner.Name = cornerName
            uiCorner.CornerRadius = radius
            uiCorner.Parent = guiObject
        end
    end

    setRoundedCorner(content, outerRadius, "ThemeContentRounded")
    setRoundedCorner(body, outerRadius, "ThemeBodyRounded")
    for _, descendant in ipairs(content:GetDescendants()) do
        if descendant:IsA("GuiObject") then
            local radius = descendant.Parent == body and outerRadius or innerRadius
            setRoundedCorner(descendant, radius, "ThemeChildRounded")
        end
    end

    content.ClipsDescendants = true
    body.ClipsDescendants = true

    -- Roblox cannot blur behind one GUI frame independently. Use a restrained
    -- glass tint on every panel surface, including the expanded color picker.
    local function applyGlassSurface(panel, name)
        if not panel or not panel:IsA("GuiObject") then return end
        local glass = panel:FindFirstChild(name)
        if themeSettings.blur then
            if not glass then
                glass = Instance.new("UIGradient")
                glass.Name = name
                glass.Parent = panel
            end
            local base = panel.BackgroundColor3
            glass.Rotation = 90
            glass.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, base:Lerp(colors.text, 0.08)),
                ColorSequenceKeypoint.new(0.5, base:Lerp(colors.bg, 0.12)),
                ColorSequenceKeypoint.new(1, base:Lerp(colors.text, 0.05))
            })
            glass.Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0.14),
                NumberSequenceKeypoint.new(0.5, 0.24),
                NumberSequenceKeypoint.new(1, 0.14)
            })
        elseif glass then
            glass:Destroy()
        end
    end

    applyGlassSurface(content, "ThemeGlassContent")
    applyGlassSurface(body, "ThemeGlassBody")
    for _, descendant in ipairs(content:GetDescendants()) do
        if descendant:IsA("GuiObject") then
            local role = descendant:GetAttribute("7SinsThemeRole_BackgroundColor3")
            if role == "row" or role == "panel" then
                applyGlassSurface(descendant, "ThemeGlassSurface")
            end
        end
    end

    -- Blur ON hides every outline in every category (including the color picker).
    -- Preserve each stroke's original state and restore it exactly when disabled.
    for _, object in ipairs(content:GetDescendants()) do
        if object:IsA("UIStroke") then
            local original = object:GetAttribute("7SinsOriginalStrokeEnabled")
            if original == nil then
                original = object.Enabled
                object:SetAttribute("7SinsOriginalStrokeEnabled", original)
            end
            object.Enabled = not themeSettings.blur and original or false
        end
    end
    if blurToggleButton and blurToggleButton.Parent then
        blurToggleButton.Text = themeSettings.blur and "Blur: ON" or "Blur: OFF"
    end
    if roundedToggleButton and roundedToggleButton.Parent then
        roundedToggleButton.Text = themeSettings.rounded and "Rounded: ON" or "Rounded: OFF"
    end

end

--==================================================
-- HEADER
--==================================================

local header = create("Frame", {
    Size = UDim2.new(1, 0, 0, 30),
    BackgroundColor3 = colors.panel,__ThemeRole_BackgroundColor3="panel",
    BorderSizePixel = 0
}, window)

-- Original centered title: keep "7sins" and "hub" as separate labels
-- so "hub" retains its darker accent color.
local titleHolder = create("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, -35, 0, 0),
    Size = UDim2.fromOffset(120, 30),
    BackgroundColor3 = colors.panel,
    __ThemeRole_BackgroundColor3 = "panel",
    BackgroundTransparency = 0
}, header)

create("TextLabel", {
    Size = UDim2.fromOffset(65, 30),
    BackgroundTransparency = 1,
    Text = "7sins ",
    TextColor3 = colors.text,__ThemeRole_TextColor3="text",
    TextSize = 17,
    Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Right
}, titleHolder)

create("TextLabel", {
    Position = UDim2.fromOffset(65, 0),
    Size = UDim2.fromOffset(55, 30),
    BackgroundTransparency = 1,
    Text = "hub",
    TextColor3 = colors.hubText,__ThemeRole_TextColor3="hubText",
    TextSize = 17,
    Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left
}, titleHolder)

local search = create("TextBox", {
    Size = UDim2.fromOffset(140, 23),
    Position = UDim2.new(1, -150, 0, 3),
    BackgroundColor3 = colors.searchBg,__ThemeRole_BackgroundColor3="searchBg",
    BorderSizePixel = 0,
    Text = "",
    PlaceholderText = "search...",
    TextColor3 = colors.text,__ThemeRole_TextColor3="text",
    PlaceholderColor3 = colors.muted,__ThemeRole_PlaceholderColor3="muted",
    TextSize = 12,
    Font = Enum.Font.Gotham,
    ClearTextOnFocus = false
}, header)
corner(search, 3)
stroke(search, colors.border2, 1)

-- Drag from header; search remains usable.
local dragging, dragStart, startPos = false, nil, nil

local globalConnections = {}

-- Let the user drag the custom image freely across the screen.
local iconDragging, iconDragStart, iconStartPosition = false, nil, nil
animeGirl.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        iconDragging = true
        iconDragStart = input.Position
        iconStartPosition = animeGirl.Position
    end
end)
table.insert(globalConnections, UIS.InputChanged:Connect(function(input)
    if iconDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - iconDragStart
        local newX = iconStartPosition.X.Offset + delta.X
        local newY = iconStartPosition.Y.Offset + delta.Y
        animeGirl.Position = UDim2.fromOffset(newX, newY)
        syncIconOutline()
        local windowPosition = window.AbsolutePosition
        themeSettings.iconX = newX - (windowPosition.X + window.AbsoluteSize.X / 2 - themeSettings.iconSize / 2)
        themeSettings.iconY = newY - windowPosition.Y
    end
end))
table.insert(globalConnections, UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        iconDragging = false
    end
end))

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
        local absolute = window.AbsolutePosition
        animeGirl.Position = UDim2.fromOffset(absolute.X + window.AbsoluteSize.X / 2 - themeSettings.iconSize / 2 + themeSettings.iconX, absolute.Y + themeSettings.iconY)
        syncIconOutline()
    end
end))

table.insert(globalConnections, UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = false
    end
end))

table.insert(globalConnections, UIS.InputBegan:Connect(function(input, processed)
    if keybindListening and input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode ~= Enum.KeyCode.Unknown then
        themeSettings.toggleKey = input.KeyCode.Name
        keybindListening = false
        if pendingKeyButton and pendingKeyButton.Parent then pendingKeyButton.Text = "Toggle key: " .. themeSettings.toggleKey end
        return
    end
    if processed then return end
    local toggleCode = Enum.KeyCode[themeSettings.toggleKey] or Enum.KeyCode.LeftAlt
    if input.KeyCode == toggleCode then gui.Enabled = not gui.Enabled end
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

content = create("Frame", {
    Position = UDim2.fromOffset(10, 53),
    Size = UDim2.new(1, -20, 1, -69),
    BackgroundColor3 = colors.bg,
    __ThemeRole_BackgroundColor3 = "bg",
    BackgroundTransparency = 0,
    BorderSizePixel = 0
}, window)

body = create("ScrollingFrame", {
    Position = UDim2.fromOffset(0, 0),
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = colors.bg,
    __ThemeRole_BackgroundColor3 = "bg",
    BackgroundTransparency = 0,
    BorderSizePixel = 0,
    ScrollBarThickness = 3,
    ScrollBarImageColor3 = colors.border,__ThemeRole_ScrollBarImageColor3="border",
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
        BackgroundColor3 = colors.row,__ThemeRole_BackgroundColor3="row",
        BackgroundTransparency = themeSettings.panelTransparency,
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
        TextColor3 = colors.text,__ThemeRole_TextColor3="text",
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
            TextColor3 = colors.muted,__ThemeRole_TextColor3="muted",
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
        BackgroundColor3 = colors.selected,__ThemeRole_BackgroundColor3="selected",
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
        TextColor3 = colors.text,__ThemeRole_TextColor3="text",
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
        TextColor3 = colors.muted,__ThemeRole_TextColor3="muted",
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
        TextColor3 = colors.text,__ThemeRole_TextColor3="text",
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false
    }, card)
    corner(toggle, 3)
    stroke(toggle, colors.border, 1)

    toggle.Activated:Connect(function()
        if Closed then return end
        AutoCookEnabled = not AutoCookEnabled

        toggle.Text = AutoCookEnabled and "ON" or "OFF"
        toggle.BackgroundColor3 = AutoCookEnabled and colors.topSelected or colors.selected
        setStatus(AutoCookEnabled and "Enabled" or "Paused")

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
        TextColor3 = colors.text,__ThemeRole_TextColor3="text",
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
        TextColor3 = colors.text,__ThemeRole_TextColor3="text",
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left
    }, controls)

    local speedValue = create("TextLabel", {
        Position = UDim2.new(1, -55, 0, 0),
        Size = UDim2.fromOffset(55, 18),
        BackgroundTransparency = 1,
        TextColor3 = colors.text,__ThemeRole_TextColor3="text",
        TextSize = 11,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Right
    }, controls)

    local slider = create("Frame", {
        Position = UDim2.fromOffset(2, 28),
        Size = UDim2.new(1, -4, 0, 6),
        BackgroundColor3 = colors.sliderTrack,__ThemeRole_BackgroundColor3="sliderTrack",
        BorderSizePixel = 0
    }, controls)
    corner(slider, 4)

    local fill = create("Frame", {
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = colors.sliderFill,__ThemeRole_BackgroundColor3="sliderFill",
        BorderSizePixel = 0
    }, slider)
    corner(fill, 4)

    local knob = create("Frame", {
        Name = "SliderKnob",
        Size = UDim2.fromOffset(13, 13),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        BackgroundColor3 = colors.sliderKnob,__ThemeRole_BackgroundColor3="sliderKnob",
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
        TextColor3 = colors.muted,__ThemeRole_TextColor3="muted",
        TextSize = 9,
        Font = Enum.Font.Gotham
    }, controls)

    create("TextLabel", {
        Position = UDim2.new(1, -20, 0, 39),
        Size = UDim2.fromOffset(20, 14),
        BackgroundTransparency = 1,
        Text = "10",
        TextColor3 = colors.muted,__ThemeRole_TextColor3="muted",
        TextSize = 9,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Right
    }, controls)

    create("TextLabel", {
        Position = UDim2.fromOffset(0, 61),
        Size = UDim2.new(1, 0, 0, 17),
        BackgroundTransparency = 1,
        Text = "Tease",
        TextColor3 = colors.text,__ThemeRole_TextColor3="text",
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left
    }, controls)

    local rarityButton = create("TextButton", {
        Position = UDim2.fromOffset(0, 82),
        Size = UDim2.new(1, 0, 0, 25),
        BackgroundColor3 = colors.selected,__ThemeRole_BackgroundColor3="selected",
        BorderSizePixel = 0,
        Text = tostring(RollRarity) .. "  ▾",
        TextColor3 = colors.text,__ThemeRole_TextColor3="text",
        TextSize = 10,
        Font = Enum.Font.Gotham,
        AutoButtonColor = false
    }, controls)
    corner(rarityButton, 3)
    stroke(rarityButton, colors.border, 1)

    local dropdown = create("Frame", {
        Position = UDim2.fromOffset(0, 110),
        Size = UDim2.new(1, 0, 0, 0),
        BackgroundColor3 = colors.panel,__ThemeRole_BackgroundColor3="panel",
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
            BackgroundColor3 = colors.selected,__ThemeRole_BackgroundColor3="selected",
            BorderSizePixel = 0,
            Text = rarity,
            TextColor3 = colors.text,__ThemeRole_TextColor3="text",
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
        TextColor3 = colors.muted,__ThemeRole_TextColor3="muted",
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

end

local function startFly()
    local root = getCharacterRoot()
    local humanoid = getCharacterHumanoid()
    if not root or not humanoid then
        return false
    end

    if flyConnection then
        flyConnection:Disconnect()
        flyConnection = nil
    end
    if flyVelocity then flyVelocity:Destroy(); flyVelocity = nil end
    if flyGyro then flyGyro:Destroy(); flyGyro = nil end

    FlyEnabled = true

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
        if startFly() then
            FlyEnabled = true
        else
            FlyEnabled = false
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
        TextColor3 = colors.text,__ThemeRole_TextColor3="text",
        TextSize = 10,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left
    }, controls)

    local valueNumber = create("TextLabel", {
        Position = UDim2.new(1, -60, 0, 0),
        Size = UDim2.fromOffset(60, 17),
        BackgroundTransparency = 1,
        Text = tostring(valueGetter()),
        TextColor3 = colors.text,__ThemeRole_TextColor3="text",
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Right
    }, controls)

    local slider = create("Frame", {
        Position = UDim2.fromOffset(2, 25),
        Size = UDim2.new(1, -4, 0, 6),
        BackgroundColor3 = colors.sliderTrack,__ThemeRole_BackgroundColor3="sliderTrack",
        BorderSizePixel = 0
    }, controls)
    corner(slider, 4)

    local fill = create("Frame", {
        Size = UDim2.new((valueGetter() - minValue) / (maxValue - minValue), 0, 1, 0),
        BackgroundColor3 = colors.sliderFill,__ThemeRole_BackgroundColor3="sliderFill",
        BorderSizePixel = 0
    }, slider)
    corner(fill, 4)

    local knob = create("Frame", {
        Name = "SliderKnob",
        Size = UDim2.fromOffset(13, 13),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new((valueGetter() - minValue) / (maxValue - minValue), 0, 0.5, 0),
        BackgroundColor3 = colors.sliderKnob,__ThemeRole_BackgroundColor3="sliderKnob",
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
        TextColor3 = colors.muted,__ThemeRole_TextColor3="muted",
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left
    }, controls)

    local bindButton = create("TextButton", {
        Position = UDim2.new(1, -96, 0, 46),
        Size = UDim2.fromOffset(96, 24),
        BackgroundColor3 = colors.selected,__ThemeRole_BackgroundColor3="selected",
        BorderSizePixel = 0,
        Text = CharacterBinds[name] and CharacterBinds[name].Name or "Unbound",
        TextColor3 = colors.text,__ThemeRole_TextColor3="text",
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
        TextColor3 = colors.muted,__ThemeRole_TextColor3="muted",
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left
    }, card)

    PresentCollectorCounter = create("TextLabel", {
        Position = UDim2.fromOffset(9, 64),
        Size = UDim2.new(1, -105, 0, 17),
        BackgroundTransparency = 1,
        Text = "Collected: " .. tostring(PresentCollectorCount),
        TextColor3 = colors.muted,__ThemeRole_TextColor3="muted",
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
        TextColor3 = colors.text,__ThemeRole_TextColor3="text",
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false
    }, card)
    corner(toggle, 3)
    stroke(toggle, colors.border, 1)

    toggle.Activated:Connect(function()
        if Closed then return end

        PresentCollectorEnabled = not PresentCollectorEnabled
        toggle.Text = PresentCollectorEnabled and "ON" or "OFF"
        toggle.BackgroundColor3 = PresentCollectorEnabled
            and colors.topSelected or colors.selected

        updatePresentCollectorUI()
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
        TextColor3 = colors.muted,__ThemeRole_TextColor3="muted",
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
        TextColor3 = colors.text,__ThemeRole_TextColor3="text",
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false
    }, card)
    corner(toggle, 3)
    stroke(toggle, colors.border, 1)

    toggle.Activated:Connect(function()
        if Closed then return end
        FairyAutoEnabled = not FairyAutoEnabled
        toggle.Text = FairyAutoEnabled and "ON" or "OFF"
        toggle.BackgroundColor3 = FairyAutoEnabled and colors.topSelected or colors.selected
        updateFairyAutoStatus(FairyAutoEnabled and "Searching for wild fairies..." or "Paused")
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
                updateFairyAutoStatus("Scan error; retrying...")
            end
        end
        task.wait(FAIRY_SCAN_INTERVAL)
    end
end)

--==================================================
-- CONFIG SYSTEM
--==================================================

local CONFIG_ROOT = "7sinsHub"
local CONFIG_FOLDER = CONFIG_ROOT .. "/configs"
local AUTOLOAD_FILE = CONFIG_ROOT .. "/configs/autoload.json"
local selectedConfig = ""
local autoLoadEnabled = false
local ConfigStatus
local ConfigDropdown
local ConfigDropdownOpen = false
local ConfigNameBox

-- Bottom-right toast notifications for successful config loads.
local notificationHolder = create("Frame", {
    Name = "7sinsNotifications",
    AnchorPoint = Vector2.new(1, 1),
    Position = UDim2.new(1, -22, 1, -22),
    Size = UDim2.fromOffset(280, 180),
    BackgroundTransparency = 1,
    ZIndex = 100
}, gui)
create("UIListLayout", {
    SortOrder = Enum.SortOrder.LayoutOrder,
    VerticalAlignment = Enum.VerticalAlignment.Bottom,
    HorizontalAlignment = Enum.HorizontalAlignment.Right,
    Padding = UDim.new(0, 8)
}, notificationHolder)

local notificationOrder = 0
local function notifyConfigLoaded(configName, customMessage)
    configName = tostring(configName or "Config")
    notificationOrder += 1

    local toast = create("Frame", {
        Name = "ConfigLoadedToast",
        Size = UDim2.fromOffset(0, 58),
        BackgroundColor3 = colors.panel,__ThemeRole_BackgroundColor3="panel",
        BackgroundTransparency = 0.04,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        LayoutOrder = notificationOrder,
        ZIndex = 101
    }, notificationHolder)
    corner(toast, 7)
    stroke(toast, colors.border2, 1)

    create("Frame", {
        Size = UDim2.new(0, 3, 1, -14),
        Position = UDim2.fromOffset(0, 7),
        BackgroundColor3 = colors.accent,__ThemeRole_BackgroundColor3="accent" or colors.topSelected,
        BorderSizePixel = 0,
        ZIndex = 102
    }, toast)
    create("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(14, 7),
        Size = UDim2.new(1, -24, 0, 18),
        Text = "7SINS  /  CONFIG",
        TextColor3 = colors.muted,__ThemeRole_TextColor3="muted",
        TextSize = 9,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 102
    }, toast)
    create("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(14, 25),
        Size = UDim2.new(1, -24, 0, 23),
        Text = customMessage or (configName .. " loaded!"),
        TextColor3 = colors.text,__ThemeRole_TextColor3="text",
        TextSize = 13,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 102
    }, toast)

    toast.Size = UDim2.fromOffset(0, 58)
    tween(toast, 0.28, {Size = UDim2.fromOffset(260, 58)})
    task.delay(3.2, function()
        if toast and toast.Parent then
            local out = tween(toast, 0.22, {Size = UDim2.fromOffset(0, 58), BackgroundTransparency = 1})
            out.Completed:Wait()
            if toast then toast:Destroy() end
        end
    end)
end

local function configFileName(name)
    name = tostring(name or "")
    name = name:gsub("[^%w%-%_ ]", "")
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    if #name > 32 then name = name:sub(1, 32) end
    return name
end

local function ensureConfigFolders()
    if type(isfolder) ~= "function" or type(makefolder) ~= "function" then
        return false, "Executor folder functions unavailable"
    end
    pcall(function() if not isfolder(CONFIG_ROOT) then makefolder(CONFIG_ROOT) end end)
    pcall(function() if not isfolder(CONFIG_FOLDER) then makefolder(CONFIG_FOLDER) end end)
    local ok = false
    pcall(function() ok = isfolder(CONFIG_FOLDER) end)
    return ok, ok and nil or "Could not create configs folder"
end

local function getConfigList()
    local list = {}
    if type(listfiles) ~= "function" then return list end
    local ok, files = pcall(listfiles, CONFIG_FOLDER)
    if not ok or type(files) ~= "table" then return list end
    for _, path in ipairs(files) do
        if type(path) == "string" and path:lower():sub(-5) == ".json"
            and not path:lower():match("autoload%.json$") then
            local name = path:match("([^/\\]+)%.json$")
            if name then table.insert(list, name) end
        end
    end
    table.sort(list, function(a, b) return a:lower() < b:lower() end)
    return list
end

local function configPath(name)
    return CONFIG_FOLDER .. "/" .. configFileName(name) .. ".json"
end

local function setConfigStatus(message, isError)
    if ConfigStatus and ConfigStatus.Parent then
        ConfigStatus.Text = message
        ConfigStatus.TextColor3 = isError and Color3.fromRGB(255, 175, 145) or colors.muted
    end
end

local function captureConfig()
    local binds = {}
    for feature, key in pairs(CharacterBinds) do
        if typeof(key) == "EnumItem" then binds[feature] = key.Name end
    end
    return {
        version = 1,
        AutoCookEnabled = AutoCookEnabled,
        RollControlsEnabled = RollControlsEnabled,
        RollSpeed = RollSpeed,
        RollRarity = RollRarity,
        PresentCollectorEnabled = PresentCollectorEnabled,
        FairyAutoEnabled = FairyAutoEnabled,
        FlyEnabled = FlyEnabled,
        NoclipEnabled = NoclipEnabled,
        SpeedEnabled = SpeedEnabled,
        FlySpeed = FlySpeed,
        NoclipSpeed = NoclipSpeed,
        CharacterWalkSpeed = CharacterWalkSpeed,
        CharacterBinds = binds
    }
end

local function applyConfig(data)
    if type(data) ~= "table" then return false, "Config file is invalid" end

    AutoCookEnabled = data.AutoCookEnabled == true
    RollControlsEnabled = data.RollControlsEnabled == true
    RollSpeed = math.clamp(tonumber(data.RollSpeed) or RollSpeed, 0, 10)
    local rarity = tostring(data.RollRarity or RollRarity)
    if table.find(Rarities, rarity) then RollRarity = rarity end
    PresentCollectorEnabled = data.PresentCollectorEnabled == true
    FairyAutoEnabled = data.FairyAutoEnabled == true

    local desiredFlyEnabled = data.FlyEnabled == true
    NoclipEnabled = data.NoclipEnabled == true
    SpeedEnabled = data.SpeedEnabled == true

    FlySpeed = math.clamp(math.floor(tonumber(data.FlySpeed) or FlySpeed), 1, 100)
    NoclipSpeed = math.clamp(math.floor(tonumber(data.NoclipSpeed) or NoclipSpeed), 1, 100)
    CharacterWalkSpeed = math.clamp(math.floor(tonumber(data.CharacterWalkSpeed) or CharacterWalkSpeed), 1, 100)

    if type(data.CharacterBinds) == "table" then
        CharacterBinds = {}
        for feature, keyName in pairs(data.CharacterBinds) do
            if (feature == "Fly" or feature == "Noclip" or feature == "Speed")
                and type(keyName) == "string" then
                local ok, key = pcall(function() return Enum.KeyCode[keyName] end)
                if ok and key and key ~= Enum.KeyCode.Unknown then
                    CharacterBinds[feature] = key
                end
            end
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

    -- Force the setter to reconcile runtime state with the saved value.
    FlyEnabled = not desiredFlyEnabled
    setFlyEnabled(desiredFlyEnabled)
    setNoclipEnabled(NoclipEnabled)
    setSpeedEnabled(SpeedEnabled)
    updatePresentCollectorUI(PresentCollectorEnabled and "Searching for presents..." or "Paused")
    updateFairyAutoStatus(FairyAutoEnabled and "Searching for wild fairies..." or "Paused")
    return true
end

local function saveAutoLoadSettings()
    if type(writefile) ~= "function" then return false end
    local payload = {enabled = autoLoadEnabled, config = selectedConfig}
    local ok = pcall(writefile, AUTOLOAD_FILE, HttpService:JSONEncode(payload))
    return ok
end

local function loadAutoLoadSettings()
    if type(readfile) ~= "function" or type(isfile) ~= "function" then return end
    local ok, exists = pcall(isfile, AUTOLOAD_FILE)
    if not ok or not exists then return end
    local readOk, raw = pcall(readfile, AUTOLOAD_FILE)
    if not readOk or type(raw) ~= "string" then return end
    local decodeOk, data = pcall(HttpService.JSONDecode, HttpService, raw)
    if decodeOk and type(data) == "table" then
        autoLoadEnabled = data.enabled == true
        selectedConfig = configFileName(data.config or "")
    end
end

local function saveSelectedConfig()
    local name = configFileName(ConfigNameBox and ConfigNameBox.Text or selectedConfig)
    if name == "" then setConfigStatus("Enter a config name first", true); return end
    local ok, err = ensureConfigFolders()
    if not ok then setConfigStatus(err, true); return end
    if type(writefile) ~= "function" then setConfigStatus("Executor writefile unavailable", true); return end
    local encodedOk, encoded = pcall(HttpService.JSONEncode, HttpService, captureConfig())
    if not encodedOk then setConfigStatus("Could not encode config", true); return end
    local writeOk, writeErr = pcall(writefile, configPath(name), encoded)
    if not writeOk then setConfigStatus("Save failed: " .. tostring(writeErr), true); return end
    selectedConfig = name
    if ConfigNameBox then ConfigNameBox.Text = name end
    setConfigStatus("Saved: " .. name)
    notifyConfigLoaded(name, "Saved config")
    if ConfigDropdown and ConfigDropdown.Parent then ConfigDropdown.Visible = false end
    ConfigDropdownOpen = false
end

local function loadSelectedConfig()
    local typedName = configFileName(ConfigNameBox and ConfigNameBox.Text or "")
    local name = typedName ~= "" and typedName or selectedConfig
    if name == "" then setConfigStatus("Select a config first", true); return end
    if type(readfile) ~= "function" or type(isfile) ~= "function" then
        setConfigStatus("Executor file functions unavailable", true); return
    end
    local path = configPath(name)
    local existsOk, exists = pcall(isfile, path)
    if not existsOk or not exists then setConfigStatus("Config not found: " .. name, true); return end
    local readOk, raw = pcall(readfile, path)
    if not readOk or type(raw) ~= "string" then setConfigStatus("Could not read config", true); return end
    local decodeOk, data = pcall(HttpService.JSONDecode, HttpService, raw)
    if not decodeOk then setConfigStatus("Config JSON is invalid", true); return end
    local applied, err = applyConfig(data)
    if not applied then setConfigStatus(err or "Could not apply config", true); return end
    selectedConfig = name
    if ConfigNameBox then ConfigNameBox.Text = name end
    setConfigStatus("Loaded: " .. name)
    notifyConfigLoaded(name)
end

local function refreshConfigDropdown()
    if not ConfigDropdown or not ConfigDropdown.Parent then return end
    for _, child in ipairs(ConfigDropdown:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    local configs = getConfigList()
    ConfigDropdown.Size = UDim2.new(1, -18, 0, math.min(#configs * 25, 125))
    for index, name in ipairs(configs) do
        local option = create("TextButton", {
            Size = UDim2.new(1, 0, 0, 24),
            BackgroundColor3 = colors.selected,__ThemeRole_BackgroundColor3="selected",
            BorderSizePixel = 0,
            Text = name,
            TextColor3 = colors.text,__ThemeRole_TextColor3="text",
            TextSize = 10,
            Font = Enum.Font.Gotham,
            AutoButtonColor = false,
            LayoutOrder = index,
            ZIndex = 31
        }, ConfigDropdown)
        option.Activated:Connect(function()
            selectedConfig = name
            if ConfigNameBox then ConfigNameBox.Text = name end
            ConfigDropdown.Visible = false
            ConfigDropdownOpen = false
            setConfigStatus("Selected: " .. name)
        end)
    end
    if #configs == 0 then
        setConfigStatus("No saved configs yet")
    end
end

local function addConfigTab()
    local card = makeCard("ConfigManagerCard", 285)
    makeCardTitle(card, "Configs", "Save and load configs")

    ConfigNameBox = create("TextBox", {
        Position = UDim2.fromOffset(9, 47),
        Size = UDim2.new(1, -18, 0, 30),
        BackgroundColor3 = colors.selected,__ThemeRole_BackgroundColor3="selected",
        BorderSizePixel = 0,
        Text = "",
        PlaceholderText = "Select or enter a config name...",
        PlaceholderColor3 = colors.muted,__ThemeRole_PlaceholderColor3="muted",
        TextColor3 = colors.text,__ThemeRole_TextColor3="text",
        TextSize = 10,
        Font = Enum.Font.Gotham,
        ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left
    }, card)
    corner(ConfigNameBox, 3)
    stroke(ConfigNameBox, colors.border, 1)
    ConfigNameBox.FocusLost:Connect(function()
        local cleaned = configFileName(ConfigNameBox.Text)
        ConfigNameBox.Text = cleaned
        selectedConfig = cleaned
    end)

    local dropdownButton = create("TextButton", {
        Position = UDim2.new(1, -34, 0, 50),
        Size = UDim2.fromOffset(22, 24),
        BackgroundColor3 = colors.panel,__ThemeRole_BackgroundColor3="panel",
        BorderSizePixel = 0,
        Text = "v",
        TextColor3 = colors.text,__ThemeRole_TextColor3="text",
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false,
        ZIndex = 4
    }, card)
    corner(dropdownButton, 3)
    dropdownButton.Activated:Connect(function()
        ConfigDropdownOpen = not ConfigDropdownOpen
        if ConfigDropdownOpen then
            refreshConfigDropdown()
            ConfigDropdown.Visible = true
        else
            ConfigDropdown.Visible = false
        end
    end)

    ConfigDropdown = create("Frame", {
        Position = UDim2.fromOffset(9, 81),
        Size = UDim2.new(1, -18, 0, 0),
        BackgroundColor3 = colors.panel,__ThemeRole_BackgroundColor3="panel",
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Visible = false,
        ZIndex = 30
    }, card)
    corner(ConfigDropdown, 3)
    stroke(ConfigDropdown, colors.border2, 1)
    create("UIListLayout", {Padding = UDim.new(0, 1), SortOrder = Enum.SortOrder.LayoutOrder}, ConfigDropdown)

    local function makeConfigButton(label, y, callback)
        local button = create("TextButton", {
            Position = UDim2.fromOffset(9, y),
            Size = UDim2.new(1, -18, 0, 30),
            BackgroundColor3 = colors.selected,__ThemeRole_BackgroundColor3="selected",
            BorderSizePixel = 0,
            Text = label,
            TextColor3 = colors.text,__ThemeRole_TextColor3="text",
            TextSize = 10,
            Font = Enum.Font.GothamBold,
            AutoButtonColor = false
        }, card)
        corner(button, 3)
        stroke(button, colors.border, 1)
        button.Activated:Connect(callback)
        return button
    end

    makeConfigButton("Save Config", 88, saveSelectedConfig)
    makeConfigButton("Load Config", 124, loadSelectedConfig)

    makeConfigButton("Auto-Load Config", 160, function()
        local typedName = configFileName(ConfigNameBox.Text)
        local name = typedName ~= "" and typedName or selectedConfig
        if name == "" then
            setConfigStatus("Select a config first", true)
            return
        end
        local existsOk, exists = pcall(isfile, configPath(name))
        if not existsOk or not exists then
            setConfigStatus("Config not found: " .. name, true)
            return
        end

        local previousEnabled, previousName = autoLoadEnabled, selectedConfig
        autoLoadEnabled = true
        selectedConfig = name
        if not saveAutoLoadSettings() then
            autoLoadEnabled, selectedConfig = previousEnabled, previousName
            setConfigStatus("Could not save auto-load setting", true)
            return
        end
        setConfigStatus(name .. " set to auto-load")
        notifyConfigLoaded(name, "Set as auto load")
    end)

    makeConfigButton("Refresh Config List", 238, function()
        -- Refresh silently; opening the dropdown displays the updated list.
        refreshConfigDropdown()
    end)
end

--==================================================
-- VISUAL THEME EDITOR
--==================================================

local render
local ThemeStatus
local ThemeSelectedLabel
local selectedColorKey = "bg"
local colorPickerFrame

local function setThemeStatus(message, isError)
    if ThemeStatus and ThemeStatus.Parent then
        ThemeStatus.Text = message
        ThemeStatus.TextColor3 = isError and Color3.fromRGB(255, 150, 130) or colors.muted
    end
end

local function getThemeList()
    local list = {}
    if type(listfiles) == "function" then
        local ok, files = pcall(listfiles, UI_FOLDER)
        if ok and type(files) == "table" then
            for _, path in ipairs(files) do
                if type(path) == "string" and path:lower():sub(-5) == ".json" and not path:lower():match("active_theme%.json$") then
                    local name = path:match("([^/\\]+)%.json$")
                    if name then table.insert(list, name) end
                end
            end
        end
    end
    if not table.find(list, DEFAULT_THEME_NAME) then table.insert(list, DEFAULT_THEME_NAME) end
    table.sort(list, function(a,b) return a:lower() < b:lower() end)
    return list
end

local function getImageList()
    local list = {}
    if type(listfiles) == "function" then
        local ok, files = pcall(listfiles, UI_FOLDER .. "/images")
        if ok and type(files) == "table" then
            for _, path in ipairs(files) do
                if type(path) == "string" then
                    local lower = path:lower()
                    if lower:sub(-4) == ".png" or lower:sub(-4) == ".jpg" or lower:sub(-5) == ".jpeg" or lower:sub(-5) == ".webp" then
                        local name = path:match("([^/\\]+)$")
                        if name then table.insert(list, name) end
                    end
                end
            end
        end
    end
    table.sort(list, function(a,b) return a:lower() < b:lower() end)
    return list
end

local function downloadUiIcon(url)
    if not ensureUiFolder() then
        return false, "Could not create 7sinsHub/ui/images"
    end
    if type(writefile) ~= "function" or type(isfile) ~= "function" then
        return false, "Executor filesystem functions unavailable"
    end

    url = tostring(url or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if url == "" or not url:match("^https://") then
        return false, "Paste a direct HTTPS image URL"
    end

    -- Executors expose different request aliases. Prefer the common UNC request,
    -- then fall back to the other common executor names.
    local requestFn
    if type(request) == "function" then
        requestFn = request
    elseif type(http_request) == "function" then
        requestFn = http_request
    elseif type(syn) == "table" and type(syn.request) == "function" then
        requestFn = syn.request
    elseif type(http) == "table" and type(http.request) == "function" then
        requestFn = http.request
    end
    if type(requestFn) ~= "function" then
        return false, "Your executor does not expose an HTTP request function"
    end

    local requestOk, response = pcall(requestFn, {
        Url = url,
        Method = "GET",
        Headers = { ["User-Agent"] = "Mozilla/5.0" }
    })
    if not requestOk or type(response) ~= "table" then
        return false, "Request failed: " .. tostring(response)
    end

    local statusCode = tonumber(response.StatusCode or response.Status)
    if response.Success == false or (statusCode and (statusCode < 200 or statusCode >= 300)) then
        return false, "Image server returned HTTP " .. tostring(statusCode or "error")
    end

    local bytes = response.Body or response.body
    if type(bytes) ~= "string" or #bytes < 12 then
        return false, "The URL returned no image data"
    end

    -- Detect the actual file type from its bytes instead of trusting the URL suffix.
    local extension
    if bytes:sub(1, 8) == "\137PNG\r\n\26\n" then
        extension = "png"
    elseif bytes:sub(1, 3) == "\255\216\255" then
        extension = "jpg"
    elseif bytes:sub(1, 4) == "RIFF" and bytes:sub(9, 12) == "WEBP" then
        extension = "webp"
    end

    if not extension then
        local beginning = bytes:sub(1, 512):lower()
        if beginning:find("<!doctype html", 1, true) or beginning:find("<html", 1, true)
            or beginning:find("<head", 1, true) then
            return false, "That link opened a webpage, not the raw image"
        end
        local headers = response.Headers or response.headers or {}
        local contentType = tostring(headers["Content-Type"] or headers["content-type"] or ""):lower()
        if contentType:find("image/png", 1, true) then extension = "png"
        elseif contentType:find("image/jpeg", 1, true) then extension = "jpg"
        elseif contentType:find("image/webp", 1, true) then extension = "webp"
        else return false, "Unsupported image response. Use a direct PNG, JPG, or WEBP link" end
    end

    local fileName = "icon." .. extension
    local path = UI_FOLDER .. "/images/" .. fileName
    local writeOk, writeErr = pcall(writefile, path, bytes)
    if not writeOk then
        return false, "Could not save image: " .. tostring(writeErr)
    end
    local verifyOk, exists = pcall(isfile, path)
    if not verifyOk or not exists then
        return false, "The image file was not created"
    end

    return true, fileName
end

-- Download the default icon automatically on first run (or if it was deleted).
-- Existing local icon files are kept, so users' custom replacements are not overwritten.
local DEFAULT_ICON_URL = "https://i.postimg.cc/K8Nj57jJ/pngaaa-com-1608116.png"
do
    local defaultIconPath = UI_FOLDER .. "/images/icon.png"
    local hasIcon = false
    if type(isfile) == "function" then
        local checkOk, exists = pcall(isfile, defaultIconPath)
        hasIcon = checkOk and exists == true
    end
    if not hasIcon then
        local downloaded, result = downloadUiIcon(DEFAULT_ICON_URL)
        if not downloaded then
        end
    end
end

local function colorToRGB(c)
    return {math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)}
end

local function buildThemeData(name)
    local palette = {}
    for _, key in ipairs(THEME_COLOR_KEYS) do palette[key] = colorToRGB(colors[key]) end
    local settings = {}
    for key, value in pairs(themeSettings) do settings[key] = value end
    return {name = name, version = 2, colors = palette, settings = settings}
end

local function saveTheme(name)
    name = themeFileName(name)
    if name == "" then setThemeStatus("Enter a theme name", true); return end
    if type(writefile) ~= "function" then setThemeStatus("Executor does not support writefile", true); return end
    local ok, err = pcall(writefile, UI_FOLDER .. "/" .. name .. ".json", HttpService:JSONEncode(buildThemeData(name)))
    if not ok then setThemeStatus("Could not save theme: " .. tostring(err), true); return end
    activeThemeName, selectedThemeName = name, name
    if type(writefile) == "function" then
        pcall(writefile, ACTIVE_THEME_FILE, HttpService:JSONEncode({theme = name}))
    end
    setThemeStatus("Saved theme: " .. name)
    notifyConfigLoaded(name, "Theme saved")
end

local function applyTheme(name)
    name = themeFileName(name)
    local data = readThemeData(name)
    local palette = themePaletteFromData(data)
    if not palette then setThemeStatus("Theme missing or invalid: " .. name, true); return end
    for key, value in pairs(palette) do colors[key] = value end
    for _, object in ipairs(gui:GetDescendants()) do
        for _, property in ipairs({"BackgroundColor3", "TextColor3", "PlaceholderColor3", "ScrollBarImageColor3", "Color"}) do
            local role = object:GetAttribute("7SinsThemeRole_" .. property)
            if role and colors[role] then pcall(function() object[property] = colors[role] end) end
        end
    end
    for key, defaultValue in pairs(DEFAULT_THEME_SETTINGS) do themeSettings[key] = defaultValue end
    if type(data.settings) == "table" then
        for key, defaultValue in pairs(DEFAULT_THEME_SETTINGS) do
            local value = data.settings[key]
            if value ~= nil and type(value) == type(defaultValue) then themeSettings[key] = value end
        end
    end
    activeThemeName, selectedThemeName = name, name
    if type(writefile) == "function" then pcall(writefile, ACTIVE_THEME_FILE, HttpService:JSONEncode({theme = name})) end
    refreshTabs()
    applyThemeVisuals()
    render()
    setThemeStatus("Applied theme: " .. name)
    notifyConfigLoaded(name, "Theme applied!")
end

local function addSettingsTab()
    local card = makeCard("ThemeEditorCard", 1150)
    makeCardTitle(card, "Settings", "Change your settings.")

    local function label(text, y, height)
        return create("TextLabel", {Position=UDim2.fromOffset(10,y), Size=UDim2.new(1,-20,0,height or 18), BackgroundTransparency=1, Text=text, TextColor3=colors.text,__ThemeRole_TextColor3="text", TextSize=10, Font=Enum.Font.GothamBold, TextXAlignment=Enum.TextXAlignment.Left}, card)
    end
    local function button(text, x, y, w, callback)
        local b=create("TextButton",{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,25),BackgroundColor3=colors.selected,__ThemeRole_BackgroundColor3="selected",BorderSizePixel=0,Text=text,TextColor3=colors.text,__ThemeRole_TextColor3="text",TextSize=9,Font=Enum.Font.GothamBold,AutoButtonColor=false},card)
        corner(b,4); stroke(b,colors.border,1); b.Activated:Connect(callback); return b
    end
    local function textbox(placeholder, x, y, w, initial)
        local t=create("TextBox",{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,25),BackgroundColor3=colors.searchBg,__ThemeRole_BackgroundColor3="searchBg",BorderSizePixel=0,Text=initial or "",PlaceholderText=placeholder,TextColor3=colors.text,__ThemeRole_TextColor3="text",PlaceholderColor3=colors.muted,__ThemeRole_PlaceholderColor3="muted",TextSize=9,Font=Enum.Font.Gotham,ClearTextOnFocus=false},card)
        corner(t,4); stroke(t,colors.border2,1); return t
    end

    label("LOAD EXISTING THEME",43)
    local themeBox = textbox("Theme name",10,62,180,selectedThemeName)
    button("Load",196,62,55,function() applyTheme(themeBox.Text) end)
    button("Refresh",257,62,65,function() setThemeStatus("Theme list refreshed. Enter a theme name to load it.") end)
    button("Next",328,62,55,function()
        local themes=getThemeList(); local index=table.find(themes,themeBox.Text) or 0
        themeBox.Text=themes[index%#themes+1] or DEFAULT_THEME_NAME
    end)

    label("COLORS · CLICK A SWATCH TO OPEN THE COLOR PICKER",100)
    local swatchY=122
    for i,key in ipairs(THEME_COLOR_KEYS) do
        local col=(i-1)%4; local row=math.floor((i-1)/4)
        local x=10+col*119; local y=swatchY+row*32
        local b=create("TextButton",{Name="ColorSwatch_"..key,Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(110,25),BackgroundColor3=colors[key],BorderSizePixel=0,Text=key,TextColor3=colors.text,__ThemeRole_TextColor3="text",TextSize=9,Font=Enum.Font.GothamBold,AutoButtonColor=false},card)
        corner(b,4); stroke(b,colors.border,1)
        b.Activated:Connect(function()
            selectedColorKey=key
            if colorPickerFrame then colorPickerFrame:Destroy() end
            colorPickerFrame=create("Frame",{Position=UDim2.fromOffset(10,swatchY+4*32+8),Size=UDim2.fromOffset(440,390),BackgroundColor3=colors.panel,__ThemeRole_BackgroundColor3="panel",BorderSizePixel=0,ClipsDescendants=false},card)
            corner(colorPickerFrame,5); stroke(colorPickerFrame,colors.border,1)
            create("TextLabel",{Position=UDim2.fromOffset(12,8),Size=UDim2.new(1,-24,0,20),BackgroundTransparency=1,Text="COLOR PICKER  ·  "..string.upper(key),TextColor3=colors.text,__ThemeRole_TextColor3="text",TextSize=11,Font=Enum.Font.GothamBold,TextXAlignment=Enum.TextXAlignment.Left},colorPickerFrame)
            local hue,sat,val=colors[key]:ToHSV()
            local square=create("ImageButton",{Name="ColorValueSquare",Position=UDim2.fromOffset(12,34),Size=UDim2.fromOffset(414,245),BackgroundColor3=Color3.fromHSV(hue,1,1),Image="",AutoButtonColor=false,BorderSizePixel=0,ClipsDescendants=true},colorPickerFrame)
            local white=create("Frame",{Name="ColorWhiteOverlay",Size=UDim2.fromScale(1,1),BackgroundColor3=Color3.new(1,1,1),BorderSizePixel=0,Active=false},square)
            create("UIGradient",{Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,0),NumberSequenceKeypoint.new(1,1)}),Rotation=0},white)
            local black=create("Frame",{Name="ColorBlackOverlay",Size=UDim2.fromScale(1,1),BackgroundColor3=Color3.new(0,0,0),BackgroundTransparency=0,BorderSizePixel=0,Active=false},square)
            create("UIGradient",{Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(1,0)}),Rotation=90},black)
            local selector=create("Frame",{Name="ColorSelector",Size=UDim2.fromOffset(12,12),AnchorPoint=Vector2.new(0.5,0.5),BackgroundColor3=Color3.new(1,1,1),BorderSizePixel=0,ZIndex=5},square)
            corner(selector,20); stroke(selector,Color3.fromRGB(35,35,35),2)
            local hueBar=create("TextButton",{Name="ColorHueBar",Position=UDim2.fromOffset(12,290),Size=UDim2.fromOffset(414,14),BackgroundColor3=Color3.new(1,1,1),Text="",BorderSizePixel=0,AutoButtonColor=false},colorPickerFrame)
            corner(hueBar,8)
            create("UIGradient",{Color=ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(255,0,0)),ColorSequenceKeypoint.new(.17,Color3.fromRGB(255,255,0)),ColorSequenceKeypoint.new(.33,Color3.fromRGB(0,255,0)),ColorSequenceKeypoint.new(.50,Color3.fromRGB(0,255,255)),ColorSequenceKeypoint.new(.67,Color3.fromRGB(0,0,255)),ColorSequenceKeypoint.new(.83,Color3.fromRGB(255,0,255)),ColorSequenceKeypoint.new(1,Color3.fromRGB(255,0,0))})},hueBar)
            local hueMarker=create("Frame",{Name="ColorHueMarker",Size=UDim2.fromOffset(10,20),AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.new(hue,0,0.5,0),BackgroundColor3=Color3.new(1,1,1),BorderSizePixel=0,ZIndex=4},hueBar)
            corner(hueMarker,8); stroke(hueMarker,Color3.fromRGB(40,40,40),1)
            local hexRow=create("Frame",{Position=UDim2.fromOffset(12,322),Size=UDim2.fromOffset(414,48),BackgroundColor3=colors.searchBg,__ThemeRole_BackgroundColor3="searchBg",BorderSizePixel=0},colorPickerFrame)
            corner(hexRow,7); stroke(hexRow,colors.border2,1)
            local swatch=create("Frame",{Name="ColorPreviewSwatch",Position=UDim2.fromOffset(9,8),Size=UDim2.fromOffset(30,30),BackgroundColor3=colors[key],BorderSizePixel=0},hexRow)
            corner(swatch,16)
            local function toHex(c) return string.format("#%02X%02X%02X",math.floor(c.R*255+0.5),math.floor(c.G*255+0.5),math.floor(c.B*255+0.5)) end
            local hexBox=create("TextBox",{Position=UDim2.fromOffset(48,6),Size=UDim2.fromOffset(270,36),BackgroundTransparency=1,Text=toHex(colors[key]),PlaceholderText="#RRGGBB",TextColor3=colors.text,__ThemeRole_TextColor3="text",PlaceholderColor3=colors.muted,__ThemeRole_PlaceholderColor3="muted",TextSize=16,Font=Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left,ClearTextOnFocus=false},hexRow)
            local copyButton=create("TextButton",{Position=UDim2.fromOffset(370,6),Size=UDim2.fromOffset(36,36),BackgroundColor3=colors.selected,__ThemeRole_BackgroundColor3="selected",Text="Copy",TextColor3=colors.text,__ThemeRole_TextColor3="text",TextSize=9,Font=Enum.Font.GothamBold,BorderSizePixel=0,AutoButtonColor=false},hexRow)
            corner(copyButton,5)
            local function applyColor(c)
                local previous=colors[key]; colors[key]=c; swatch.BackgroundColor3=c; hexBox.Text=toHex(c)
                if key == "iconOutline" then syncIconOutline() end
                square.BackgroundColor3=Color3.fromHSV(hue,1,1); selector.Position=UDim2.new(sat,0,1-val,0); hueMarker.Position=UDim2.new(hue,0,0.5,0)
                for _,object in ipairs(gui:GetDescendants()) do
                    for _,property in ipairs({"BackgroundColor3","TextColor3","PlaceholderColor3","ScrollBarImageColor3","Color"}) do
                        if object:GetAttribute("7SinsThemeRole_"..property)==key then
                            pcall(function() object[property]=c end)
                        end
                    end
                end
                for _,sw in ipairs(card:GetChildren()) do if sw:IsA("TextButton") and sw.Name=="ColorSwatch_"..key then sw.BackgroundColor3=c end end
                refreshTabs()
            end
            local function updateColor() applyColor(Color3.fromHSV(hue,sat,val)) end
            local function updateSquare(input)
                local p=input.Position; local a=square.AbsolutePosition; local z=square.AbsoluteSize
                if z.X<=0 or z.Y<=0 then return end
                sat=math.clamp((p.X-a.X)/z.X,0,1); val=1-math.clamp((p.Y-a.Y)/z.Y,0,1); updateColor()
            end
            local squareDown=false
            square.InputBegan:Connect(function(input) if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then squareDown=true; updateSquare(input) end end)
            square.InputEnded:Connect(function(input) if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then squareDown=false end end)
            local squareMoveConn=UIS.InputChanged:Connect(function(input) if squareDown and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then updateSquare(input) end end)
            local hueDown=false
            local function updateHue(input)
                local p=input.Position; local a=hueBar.AbsolutePosition; local z=hueBar.AbsoluteSize
                if z.X<=0 then return end
                hue=math.clamp((p.X-a.X)/z.X,0,1); updateColor()
            end
            hueBar.InputBegan:Connect(function(input) if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then hueDown=true; updateHue(input) end end)
            hueBar.InputEnded:Connect(function(input) if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then hueDown=false end end)
            local hueMoveConn=UIS.InputChanged:Connect(function(input) if hueDown and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then updateHue(input) end end)
            hexBox.FocusLost:Connect(function()
                local raw=hexBox.Text:gsub("#",""):gsub("%s","")
                if #raw==3 then raw=raw:sub(1,1):rep(2)..raw:sub(2,2):rep(2)..raw:sub(3,3):rep(2) end
                if #raw~=6 or not raw:match("^%x%x%x%x%x%x$") then hexBox.Text=toHex(colors[key]); return end
                local c=Color3.fromRGB(tonumber(raw:sub(1,2),16),tonumber(raw:sub(3,4),16),tonumber(raw:sub(5,6),16))
                hue,sat,val=c:ToHSV(); updateColor()
            end)
            copyButton.Activated:Connect(function()
                local copyFn=type(setclipboard)=="function" and setclipboard or (type(toclipboard)=="function" and toclipboard or nil)
                if copyFn then pcall(copyFn,toHex(colors[key])) end
                copyButton.Text="Copied"
                task.delay(1,function() if copyButton and copyButton.Parent then copyButton.Text="Copy" end end)
            end)
            selector.Position=UDim2.new(sat,0,1-val,0); square.BackgroundColor3=Color3.fromHSV(hue,1,1); hueMarker.Position=UDim2.new(hue,0,0.5,0)
            local close=create("TextButton",{Position=UDim2.fromOffset(365,8),Size=UDim2.fromOffset(61,20),BackgroundColor3=colors.selected,__ThemeRole_BackgroundColor3="selected",Text="Close",TextColor3=colors.text,__ThemeRole_TextColor3="text",TextSize=9,BorderSizePixel=0},colorPickerFrame)
            corner(close,4)
            close.Activated:Connect(function() squareMoveConn:Disconnect(); hueMoveConn:Disconnect(); colorPickerFrame:Destroy(); colorPickerFrame=nil end)
        end)
    end

    local y=swatchY+4*32+410
    label("ICON",y); y=y+22
    local iconUrlBox=textbox("Paste a direct HTTPS image URL",10,y,300,"")
    button("Apply Icon",316,y,100,function()
        local ok, result = downloadUiIcon(iconUrlBox.Text)
        if not ok then setThemeStatus(result, true); return end
        themeSettings.icon = result
        applyThemeVisuals()
        local loaded = loadLocalImage(UI_FOLDER .. "/images/" .. result)
        if not loaded then
            setThemeStatus("Downloaded, but this executor could not load the local image", true)
            return
        end
        setThemeStatus("Icon downloaded and applied")
    end)
    y=y+31
    label("Drag the image itself to place it anywhere",10,y); y=y+22
    button("←",10,y,30,function() themeSettings.iconX=themeSettings.iconX-1; applyThemeVisuals() end)
    button("→",44,y,30,function() themeSettings.iconX=themeSettings.iconX+1; applyThemeVisuals() end)
    button("↑",78,y,30,function() themeSettings.iconY=themeSettings.iconY-1; applyThemeVisuals() end)
    button("↓",112,y,30,function() themeSettings.iconY=themeSettings.iconY+1; applyThemeVisuals() end)
    local iconSizeBox=textbox("Size in pixels (1–3000)",150,y,120,tostring(themeSettings.iconSize))
    button("Set Size",278,y,75,function()
        local requested=tonumber(iconSizeBox.Text)
        if not requested then setThemeStatus("Enter a number for image size",true); return end
        themeSettings.iconSize=math.clamp(math.floor(requested),1,3000)
        iconSizeBox.Text=tostring(themeSettings.iconSize)
        applyThemeVisuals()
    end)
    y=y+31
    local iconOutlineButton
    iconOutlineButton=button(themeSettings.iconOutline and "Outline: ON" or "Outline: OFF",10,y,120,function()
        themeSettings.iconOutline=not themeSettings.iconOutline
        iconOutlineButton.Text=themeSettings.iconOutline and "Outline: ON" or "Outline: OFF"
        applyThemeVisuals()
        setThemeStatus(themeSettings.iconOutline and "Image outline enabled" or "Image outline disabled")
    end)
    button(themeSettings.iconLayer=="Behind Hub" and "Layer: Behind Hub" or "Layer: In Front",138,y,150,function() themeSettings.iconLayer=themeSettings.iconLayer=="Behind Hub" and "Front" or "Behind Hub"; applyThemeVisuals(); setThemeStatus("Icon layer: "..themeSettings.iconLayer) end)

    y=y+38; label("PANEL APPEARANCE",y); y=y+22
    button("Transparency −",10,y,105,function() themeSettings.panelTransparency=math.max(0,themeSettings.panelTransparency-0.1); applyThemeVisuals(); setThemeStatus("Panel transparency: "..math.floor(themeSettings.panelTransparency*100).."%") end)
    button("Transparency +",121,y,105,function() themeSettings.panelTransparency=math.min(0.85,themeSettings.panelTransparency+0.1); applyThemeVisuals(); setThemeStatus("Panel transparency: "..math.floor(themeSettings.panelTransparency*100).."%") end)
    y=y+31
    blurToggleButton = button(themeSettings.blur and "Blur: ON" or "Blur: OFF",10,y,100,function()
        themeSettings.blur = not themeSettings.blur
        applyThemeVisuals()
    end)
    roundedToggleButton = button(themeSettings.rounded and "Rounded: ON" or "Rounded: OFF",118,y,110,function()
        themeSettings.rounded = not themeSettings.rounded
        applyThemeVisuals()
    end)

    y=y+38; label("HUB TOGGLE KEYBIND",y); y=y+22
    local keyButton
    keyButton=button("Toggle key: "..themeSettings.toggleKey,10,y,180,function()
        keybindListening=true; keyButton.Text="Press a key..."; setThemeStatus("Press the key you want to toggle the hub")
    end)
    pendingKeyButton=keyButton

    y=y+39; label("SAVE THEME",y); y=y+22
    local saveName=textbox("Name your theme",10,y,190,"")
    button("Save Theme JSON",206,y,115,function() saveTheme(saveName.Text) end)
    y=y+33
    button("Refresh image list",10,y,130,function()
        local imgs=getImageList(); setThemeStatus(#imgs.." image(s) found in ui/images")
    end)
    button("Reset editor",148,y,100,function()
        for key,value in pairs(DEFAULT_THEME_DATA.colors) do colors[key]=Color3.fromRGB(value[1],value[2],value[3]) end
        for key,value in pairs(DEFAULT_THEME_SETTINGS) do themeSettings[key]=value end
        for _, child in ipairs(card:GetChildren()) do
            if child:IsA("TextButton") then
                local key=child.Name:match("^ColorSwatch_(.+)$")
                if key and colors[key] then child.BackgroundColor3=colors[key] end
            end
        end
        applyThemeVisuals(); refreshTabs(); setThemeStatus("Editor reset to defaults")
    end)
    ThemeStatus = nil
    card.Size=UDim2.new(1,-2,0,y+34)
end

-- Create only the folders the hub actually uses.
ensureConfigFolders()
ensureUiFolder()
loadAutoLoadSettings()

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
        addSettingsTab()
    elseif activeTab == "Config" then
        addConfigTab()
    else
        addPlaceholder("Settings will be added here.")
    end
    applyThemeVisuals()
end

for i, name in ipairs(mainTabs) do
    local button = create("TextButton", {
        Size = UDim2.new(1 / #mainTabs, -3, 1, 0),
        Position = UDim2.new((i - 1) / #mainTabs, 0, 0, 0),
        BackgroundColor3 = colors.panel,__ThemeRole_BackgroundColor3="panel",
        BorderSizePixel = 0,
        Text = name,
        TextColor3 = colors.muted,__ThemeRole_TextColor3="muted",
        TextSize = 11,
        Font = Enum.Font.Gotham,
        AutoButtonColor = false
    }, tabBar)
    corner(button, 2)

    create("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 0, 1, 0),
        Size = UDim2.new(1, 0, 0, 2),
        BackgroundColor3 = colors.border2,__ThemeRole_BackgroundColor3="border2",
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

-- Apply the selected profile before the first UI render when auto-load is enabled.
if autoLoadEnabled and selectedConfig ~= "" and type(readfile) == "function" and type(isfile) == "function" then
    local path = configPath(selectedConfig)
    local existsOk, exists = pcall(isfile, path)
    if existsOk and exists then
        local readOk, raw = pcall(readfile, path)
        if readOk and type(raw) == "string" then
            local decodeOk, data = pcall(HttpService.JSONDecode, HttpService, raw)
            if decodeOk then
                local applied, err = applyConfig(data)
                if applied then
                    notifyConfigLoaded(selectedConfig)
                else
                end
            else
            end
        else
        end
    else
    end
end

applyThemeVisuals()
refreshTabs()
render()


print("Welcome to 7sins Hub.")
