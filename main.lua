-- ============================================================
-- chavixq Universal Hub | Vortex Style | English | Local Only
-- Added: RGB Toggle Button
-- ============================================================

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local HAS_DRAWING = (typeof(Drawing) == "table" and typeof(Drawing.new) == "function")

local State = {
    ESP = false, ESPColor = Color3.fromRGB(180, 60, 255), ESPDistance = true, ESPName = true, ESPHealth = true, ESPMaxDist = 500,
    SilentAim = false, SilentAimFOV = 120, SilentAimTarget = nil, SilentAimSmooth = 0.3,
    Speed = false, SpeedValue = 60,
    Jump = false, JumpValue = 80,
    Fly = false, FlySpeed = 50,
    Noclip = false, InfJump = false, Fullbright = false,
}

local espObjects = {} 
local flyConn, flyBody, flyGyro, noclipConn
local savedLighting = {}

local UserThumb = Players:GetUserThumbnailAsync(LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)

-- ESP Logic
local function clearESP()
    for _, obj in pairs(espObjects) do
        if obj.box and obj.box.Remove then obj.box:Remove() end
        if obj.lbl and obj.lbl.Remove then obj.lbl:Remove() end
        if obj.hpBar and obj.hpBar.Remove then obj.hpBar:Remove() end
        if obj.hl and obj.hl.Parent then obj.hl:Destroy() end
    end
    espObjects = {}
end

local function addESP(plr)
    if plr == LocalPlayer or not plr.Character then return end
    if HAS_DRAWING then
        local box = Drawing.new("Square")
        box.Thickness, box.Color, box.Filled, box.Visible = 1, State.ESPColor, false, false
        local lbl = Drawing.new("Text")
        lbl.Size, lbl.Center, lbl.Outline, lbl.Color, lbl.Visible = 14, true, true, Color3.new(1,1,1), false
        local hpBar = Drawing.new("Line")
        hpBar.Thickness, hpBar.Color, hpBar.Visible = 2, Color3.fromRGB(0, 255, 0), false
        espObjects[plr] = {box = box, lbl = lbl, hpBar = hpBar}
    else
        local hl = Instance.new("Highlight")
        hl.FillColor, hl.OutlineColor = State.ESPColor, State.ESPColor
        hl.FillTransparency, hl.OutlineTransparency = 0.5, 0
        hl.DepthMode, hl.Adornee, hl.Parent = Enum.HighlightDepthMode.AlwaysOnTop, plr.Character, plr.Character
        espObjects[plr] = {hl = hl}
    end
end

local function rebuildESP()
    clearESP()
    if not State.ESP then return end
    for _, p in pairs(Players:GetPlayers()) do addESP(p) end
end

RunService.RenderStepped:Connect(function()
    if not State.ESP or not HAS_DRAWING then return end
    for plr, obj in pairs(espObjects) do
        local char = plr.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local head = char and char:FindFirstChild("Head")
        
        if hrp and hum and head and hum.Health > 0 then
            local dist = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") and (LocalPlayer.Character.HumanoidRootPart.Position - hrp.Position).Magnitude or 0
            if dist <= State.ESPMaxDist then
                local hp, on = Camera:WorldToViewportPoint(head.Position + Vector3.new(0,0.5,0))
                local fp = Camera:WorldToViewportPoint(hrp.Position - Vector3.new(0,3,0))
                if on then
                    local h = math.abs(hp.Y - fp.Y)
                    local w = h * 0.55
                    obj.box.Size, obj.box.Position, obj.box.Visible = Vector2.new(w, h), Vector2.new(hp.X - w/2, hp.Y), true
                    if obj.lbl then
                        local txt = State.ESPName and plr.Name or ""
                        if State.ESPDistance then txt = txt .. " [" .. math.floor(dist) .. "]" end
                        obj.lbl.Text, obj.lbl.Position, obj.lbl.Visible = txt, Vector2.new(hp.X, hp.Y - 18), true
                    end
                    if obj.hpBar and State.ESPHealth then
                        local ratio = hum.Health / hum.MaxHealth
                        local barX = hp.X - w/2 - 5
                        obj.hpBar.From, obj.hpBar.To = Vector2.new(barX, hp.Y), Vector2.new(barX, hp.Y + h * ratio)
                        obj.hpBar.Color = Color3.fromRGB(math.floor(255 * (1 - ratio)), math.floor(255 * ratio), 0)
                        obj.hpBar.Visible = true
                    elseif obj.hpBar then
                        obj.hpBar.Visible = false
                    end
                else
                    obj.box.Visible = false
                    if obj.lbl then obj.lbl.Visible = false end
                    if obj.hpBar then obj.hpBar.Visible = false end
                end
            else
                obj.box.Visible = false
                if obj.lbl then obj.lbl.Visible = false end
                if obj.hpBar then obj.hpBar.Visible = false end
            end
        else
            obj.box.Visible = false
            if obj.lbl then obj.lbl.Visible = false end
            if obj.hpBar then obj.hpBar.Visible = false end
        end
    end
end)

-- Silent Aim Logic
local function getClosestPlayer()
    local best, bestDist = nil, math.huge
    local myChar = LocalPlayer.Character
    if not myChar or not myChar:FindFirstChild("HumanoidRootPart") then return nil end
    for _, p in pairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character then
            local hrp = p.Character:FindFirstChild("HumanoidRootPart")
            local hum = p.Character:FindFirstChildOfClass("Humanoid")
            if hrp and hum and hum.Health > 0 then
                local sp, on = Camera:WorldToViewportPoint(hrp.Position)
                if on then
                    local dx, dy = sp.X - Camera.ViewportSize.X/2, sp.Y - Camera.ViewportSize.Y/2
                    local dist = math.sqrt(dx*dx + dy*dy)
                    if dist < State.SilentAimFOV and dist < bestDist then
                        best, bestDist = p, dist
                    end
                end
            end
        end
    end
    return best
end

RunService.RenderStepped:Connect(function()
    if not State.SilentAim then return end
    local target = getClosestPlayer()
    State.SilentAimTarget = target
    if target and target.Character then
        local hrp = target.Character:FindFirstChild("HumanoidRootPart")
        if hrp then
            local current = Camera.CFrame
            local goal = CFrame.new(current.Position, hrp.Position)
            Camera.CFrame = current:Lerp(goal, 1 - State.SilentAimSmooth)
        end
    end
end)

-- Movement Logic
RunService.Heartbeat:Connect(function()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum then return end

    if State.Speed and hum.WalkSpeed ~= State.SpeedValue then hum.WalkSpeed = State.SpeedValue end
    if State.Jump then
        hum.UseJumpPower = true
        if hum.JumpPower ~= State.JumpValue then hum.JumpPower = State.JumpValue end
    end

    if State.Fly and not flyConn then
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if hrp then
            flyBody = Instance.new("BodyVelocity")
            flyBody.MaxForce = Vector3.new(9e9, 9e9, 9e9)
            flyBody.Velocity = Vector3.zero
            flyBody.Parent = hrp
            flyGyro = Instance.new("BodyGyro")
            flyGyro.P = 9e4
            flyGyro.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
            flyGyro.CFrame = hrp.CFrame
            flyGyro.Parent = hrp
            flyConn = RunService.RenderStepped:Connect(function()
                local c = LocalPlayer.Character
                local h = c and c:FindFirstChildOfClass("Humanoid")
                if flyBody and flyGyro and h then
                    local move = h.MoveDirection
                    flyBody.Velocity = move.Magnitude > 0 and move * State.FlySpeed or Vector3.zero
                    flyGyro.CFrame = Camera.CFrame
                end
            end)
        end
    elseif not State.Fly and flyConn then
        flyConn:Disconnect() flyConn = nil
        if flyBody then flyBody:Destroy() flyBody = nil end
        if flyGyro then flyGyro:Destroy() flyGyro = nil end
    end

    if State.Noclip and not noclipConn then
        noclipConn = RunService.Stepped:Connect(function()
            local c = LocalPlayer.Character
            if c then
                for _, part in pairs(c:GetDescendants()) do
                    if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
                end
            end
        end)
    elseif not State.Noclip and noclipConn then
        noclipConn:Disconnect() noclipConn = nil
        local c = LocalPlayer.Character
        if c then
            for _, part in pairs(c:GetDescendants()) do
                if part:IsA("BasePart") then part.CanCollide = true end
            end
        end
    end
end)

UserInputService.JumpRequest:Connect(function()
    if not State.InfJump then return end
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
end)

-- Fullbright
local function setFullbright(v)
    if v then
        savedLighting = {Brightness = Lighting.Brightness, Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, FogEnd = Lighting.FogEnd, ClockTime = Lighting.ClockTime}
        Lighting.Brightness = 2; Lighting.Ambient = Color3.new(1,1,1); Lighting.OutdoorAmbient = Color3.new(1,1,1); Lighting.FogEnd = 100000; Lighting.ClockTime = 12
    else
        if savedLighting.Brightness then
            Lighting.Brightness = savedLighting.Brightness; Lighting.Ambient = savedLighting.Ambient; Lighting.OutdoorAmbient = savedLighting.OutdoorAmbient; Lighting.FogEnd = savedLighting.FogEnd; Lighting.ClockTime = savedLighting.ClockTime
        end
    end
end

-- GUI Helpers
local function makeCorner(parent, radius)
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, radius or 6); c.Parent = parent; return c
end
local function makeStroke(parent, color, thickness)
    local s = Instance.new("UIStroke"); s.Color = color or Color3.fromRGB(60,60,70); s.Thickness = thickness or 1; s.Parent = parent; return s
end

-- Splash Screen
local splash = Instance.new("ScreenGui")
splash.Name = "chavixqSplash"; splash.DisplayOrder = 999; splash.IgnoreGuiInset = true
splash.Parent = (gethui and gethui()) or LocalPlayer:WaitForChild("PlayerGui")

local splashBg = Instance.new("Frame")
splashBg.Size = UDim2.new(1,0,1,0); splashBg.BackgroundColor3 = Color3.fromRGB(12,12,18); splashBg.BorderSizePixel = 0; splashBg.Parent = splash

local logoFrame = Instance.new("Frame")
logoFrame.Size = UDim2.new(0,80,0,80); logoFrame.Position = UDim2.new(0.5,-40,0.5,-80); logoFrame.BackgroundColor3 = Color3.fromRGB(30,30,40); logoFrame.Parent = splash
makeCorner(logoFrame, 16)

local logoImg = Instance.new("ImageLabel")
logoImg.Size = UDim2.new(1,-10,1,-10); logoImg.Position = UDim2.new(0,5,0,5); logoImg.BackgroundTransparency = 1; logoImg.Image = UserThumb; logoImg.Parent = logoFrame
makeCorner(logoImg, 12)

local splashTitle = Instance.new("TextLabel")
splashTitle.Size = UDim2.new(1,0,0,50); splashTitle.Position = UDim2.new(0,0,0.5,10); splashTitle.BackgroundTransparency = 1
splashTitle.Text = "chavixq Universal"; splashTitle.TextColor3 = Color3.fromRGB(255,255,255); splashTitle.Font = Enum.Font.GothamBold; splashTitle.TextSize = 32; splashTitle.TextTransparency = 1; splashTitle.Parent = splash

local splashSub = Instance.new("TextLabel")
splashSub.Size = UDim2.new(1,0,0,20); splashSub.Position = UDim2.new(0,0,0.5,50); splashSub.BackgroundTransparency = 1
splashSub.Text = "Loading..."; splashSub.TextColor3 = Color3.fromRGB(150,150,160); splashSub.Font = Enum.Font.Gotham; splashSub.TextSize = 14; splashSub.TextTransparency = 1; splashSub.Parent = splash

TweenService:Create(splashTitle, TweenInfo.new(0.5), {TextTransparency = 0}):Play()
TweenService:Create(splashSub, TweenInfo.new(0.5), {TextTransparency = 0}):Play()

task.delay(2, function()
    TweenService:Create(splashBg, TweenInfo.new(0.4), {BackgroundTransparency = 1}):Play()
    TweenService:Create(logoFrame, TweenInfo.new(0.4), {BackgroundTransparency = 1}):Play()
    TweenService:Create(logoImg, TweenInfo.new(0.4), {ImageTransparency = 1}):Play()
    TweenService:Create(splashTitle, TweenInfo.new(0.4), {TextTransparency = 1}):Play()
    TweenService:Create(splashSub, TweenInfo.new(0.4), {TextTransparency = 1}):Play()
    task.wait(0.5); splash:Destroy()
end)

-- Main GUI
task.wait(1.5)

local gui = Instance.new("ScreenGui")
gui.Name = "chavixqHub"; gui.ResetOnSpawn = false; gui.DisplayOrder = 100
gui.Parent = (gethui and gethui()) or LocalPlayer:WaitForChild("PlayerGui")

local main = Instance.new("Frame")
main.Size = UDim2.new(0,600,0,400); main.Position = UDim2.new(0.5,-300,0.5,-200); main.BackgroundColor3 = Color3.fromRGB(20,20,28); main.BorderSizePixel = 0; main.Active = true; main.Draggable = true; main.Parent = gui
makeCorner(main, 12); makeStroke(main, Color3.fromRGB(50,50,65))

-- Sidebar
local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0,160,1,0); sidebar.BackgroundColor3 = Color3.fromRGB(16,16,22); sidebar.BorderSizePixel = 0; sidebar.Parent = main
makeCorner(sidebar, 12)

-- Sidebar Clip (for corners)
local clip = Instance.new("Frame")
clip.Size = UDim2.new(1,0,1,0); clip.BackgroundTransparency = 1; clip.ClipsDescendants = true; clip.Parent = sidebar
makeCorner(clip, 12)

-- Profile Card
local profile = Instance.new("Frame")
profile.Size = UDim2.new(1,-20,0,70); profile.Position = UDim2.new(0,10,0,10); profile.BackgroundColor3 = Color3.fromRGB(25,25,35); profile.Parent = sidebar
makeCorner(profile, 8)

local avatar = Instance.new("ImageLabel")
avatar.Size = UDim2.new(0,50,0,50); avatar.Position = UDim2.new(0,10,0,10); avatar.BackgroundColor3 = Color3.fromRGB(40,40,50); avatar.Image = UserThumb; avatar.Parent = profile
makeCorner(avatar, 8)

local pName = Instance.new("TextLabel")
pName.Size = UDim2.new(1,-70,0,20); pName.Position = UDim2.new(0,70,0,12); pName.BackgroundTransparency = 1; pName.Text = LocalPlayer.DisplayName; pName.TextColor3 = Color3.fromRGB(255,255,255); pName.Font = Enum.Font.GothamBold; pName.TextSize = 14; pName.TextXAlignment = Enum.TextXAlignment.Left; pName.TextTruncate = Enum.TextTruncate.AtEnd; pName.Parent = profile

local pTag = Instance.new("TextLabel")
pTag.Size = UDim2.new(1,-70,0,15); pTag.Position = UDim2.new(0,70,0,32); pTag.BackgroundTransparency = 1; pTag.Text = "@" .. LocalPlayer.Name; pTag.TextColor3 = Color3.fromRGB(150,150,160); pTag.Font = Enum.Font.Gotham; pTag.TextSize = 11; pTag.TextXAlignment = Enum.TextXAlignment.Left; pTag.TextTruncate = Enum.TextTruncate.AtEnd; pTag.Parent = profile

-- Tab Container
local tabContainer = Instance.new("ScrollingFrame")
tabContainer.Size = UDim2.new(1,0,1,-90); tabContainer.Position = UDim2.new(0,0,0,90); tabContainer.BackgroundTransparency = 1; tabContainer.ScrollBarThickness = 0; tabContainer.CanvasSize = UDim2.new(0,0,0,400); tabContainer.Parent = sidebar
local tabLayout = Instance.new("UIListLayout"); tabLayout.Padding = UDim.new(0,4); tabLayout.Parent = tabContainer

local function createTabBtn(name)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1,-20,0,36); btn.BackgroundColor3 = Color3.fromRGB(25,25,35); btn.Text = name; btn.TextColor3 = Color3.fromRGB(180,180,190); btn.Font = Enum.Font.Gotham; btn.TextSize = 13; btn.TextXAlignment = Enum.TextXAlignment.Left; btn.Parent = tabContainer
    makeCorner(btn, 6)
    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0, 15)
    pad.Parent = btn
    return btn
end

-- Content
local content = Instance.new("Frame")
content.Size = UDim2.new(1,-160,1,0); content.Position = UDim2.new(0,160,0,0); content.BackgroundTransparency = 1; content.Parent = main

local pages = {}
local function createPage(name, title)
    local page = Instance.new("ScrollingFrame")
    page.Size = UDim2.new(1,-20,1,-60); page.Position = UDim2.new(0,10,0,50); page.BackgroundTransparency = 1; page.ScrollBarThickness = 2; page.CanvasSize = UDim2.new(0,0,0,600); page.Visible = false; page.Parent = content
    local titleLbl = Instance.new("TextLabel")
    titleLbl.Size = UDim2.new(1,-20,0,30); titleLbl.Position = UDim2.new(0,10,0,10); titleLbl.BackgroundTransparency = 1; titleLbl.Text = title; titleLbl.TextColor3 = Color3.fromRGB(255,255,255); titleLbl.Font = Enum.Font.GothamBold; titleLbl.TextSize = 18; titleLbl.TextXAlignment = Enum.TextXAlignment.Left; titleLbl.Parent = content
    local layout = Instance.new("UIListLayout"); layout.Padding = UDim.new(0,10); layout.Parent = page
    pages[name] = {frame = page, title = titleLbl}
    return page
end

-- Toggle
local function createToggle(parent, text, desc, default, callback)
    local bg = Instance.new("Frame")
    bg.Size = UDim2.new(1,0,0,50); bg.BackgroundColor3 = Color3.fromRGB(28,28,38); bg.Parent = parent
    makeCorner(bg, 8)
    local txtLbl = Instance.new("TextLabel")
    txtLbl.Size = UDim2.new(1,-70,0,20); txtLbl.Position = UDim2.new(0,15,0,8); txtLbl.BackgroundTransparency = 1; txtLbl.Text = text; txtLbl.TextColor3 = Color3.fromRGB(255,255,255); txtLbl.Font = Enum.Font.Gotham; txtLbl.TextSize = 13; txtLbl.TextXAlignment = Enum.TextXAlignment.Left; txtLbl.Parent = bg
    local descLbl = Instance.new("TextLabel")
    descLbl.Size = UDim2.new(1,-70,0,15); descLbl.Position = UDim2.new(0,15,0,26); descLbl.BackgroundTransparency = 1; descLbl.Text = desc or ""; descLbl.TextColor3 = Color3.fromRGB(120,120,130); descLbl.Font = Enum.Font.Gotham; descLbl.TextSize = 10; descLbl.TextXAlignment = Enum.TextXAlignment.Left; descLbl.Parent = bg
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0,40,0,20); btn.Position = UDim2.new(1,-55,0.5,-10); btn.BackgroundColor3 = default and Color3.fromRGB(60,180,255) or Color3.fromRGB(50,50,65); btn.Text = ""; btn.Parent = bg
    makeCorner(btn, 10)
    local circle = Instance.new("Frame")
    circle.Size = UDim2.new(0,16,0,16); circle.Position = UDim2.new(default and 1 or 0, default and -18 or 2, 0.5, -8); circle.BackgroundColor3 = Color3.fromRGB(255,255,255); circle.Parent = btn
    makeCorner(circle, 8)
    local state = default
    btn.MouseButton1Click:Connect(function()
        state = not state
        TweenService:Create(circle, TweenInfo.new(0.2), {Position = UDim2.new(state and 1 or 0, state and -18 or 2, 0.5, -8)}):Play()
        btn.BackgroundColor3 = state and Color3.fromRGB(60,180,255) or Color3.fromRGB(50,50,65)
        callback(state)
    end)
end

-- Slider
local function createSlider(parent, text, desc, min, max, default, callback)
    local bg = Instance.new("Frame")
    bg.Size = UDim2.new(1,0,0,60); bg.BackgroundColor3 = Color3.fromRGB(28,28,38); bg.Parent = parent
    makeCorner(bg, 8)
    local txtLbl = Instance.new("TextLabel")
    txtLbl.Size = UDim2.new(1,-50,0,20); txtLbl.Position = UDim2.new(0,15,0,8); txtLbl.BackgroundTransparency = 1; txtLbl.Text = text; txtLbl.TextColor3 = Color3.fromRGB(255,255,255); txtLbl.Font = Enum.Font.Gotham; txtLbl.TextSize = 13; txtLbl.TextXAlignment = Enum.TextXAlignment.Left; txtLbl.Parent = bg
    local valLbl = Instance.new("TextLabel")
    valLbl.Size = UDim2.new(0,40,0,20); valLbl.Position = UDim2.new(1,-55,0,8); valLbl.BackgroundTransparency = 1; valLbl.Text = tostring(default); valLbl.TextColor3 = Color3.fromRGB(180,180,190); valLbl.Font = Enum.Font.GothamBold; valLbl.TextSize = 12; valLbl.TextXAlignment = Enum.TextXAlignment.Right; valLbl.Parent = bg
    local descLbl = Instance.new("TextLabel")
    descLbl.Size = UDim2.new(1,-30,0,15); descLbl.Position = UDim2.new(0,15,0,25); descLbl.BackgroundTransparency = 1; descLbl.Text = desc or ""; descLbl.TextColor3 = Color3.fromRGB(120,120,130); descLbl.Font = Enum.Font.Gotham; descLbl.TextSize = 10; descLbl.TextXAlignment = Enum.TextXAlignment.Left; descLbl.Parent = bg
    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(1,-30,0,6); bar.Position = UDim2.new(0,15,0,44); bar.BackgroundColor3 = Color3.fromRGB(45,45,55); bar.Parent = bg
    makeCorner(bar, 3)
    local fill = Instance.new("Frame")
    fill.Size = UDim2.new((default - min) / (max - min), 0, 1, 0); fill.BackgroundColor3 = Color3.fromRGB(60,180,255); fill.BorderSizePixel = 0; fill.Parent = bar
    makeCorner(fill, 3)
    local dragging = false
    bar.InputBegan:Connect(function(input) if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = true end end)
    bar.InputEnded:Connect(function(input) if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end end)
    RunService.RenderStepped:Connect(function()
        if not dragging then return end
        local mouse = UserInputService:GetMouseLocation()
        local rel = math.clamp((mouse.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
        local val = math.floor(min + (max - min) * rel)
        fill.Size = UDim2.new(rel, 0, 1, 0); valLbl.Text = tostring(val); callback(val)
    end)
end

-- Tabs
local tabs = {
    {name = "Visuals", pageTitle = "Visuals"},
    {name = "Movement", pageTitle = "Movement"},
    {name = "Aim Assist", pageTitle = "Aim Assist"},
    {name = "Fun", pageTitle = "Fun"},
    {name = "Player Info", pageTitle = "Player Info"},
}

local tabButtons = {}
for _, tab in ipairs(tabs) do
    local btn = createTabBtn(tab.name)
    table.insert(tabButtons, btn)
    createPage(tab.name, tab.pageTitle)
    btn.MouseButton1Click:Connect(function()
        for _, pg in pairs(pages) do pg.frame.Visible = false; pg.title.Visible = false end
        for _, b in ipairs(tabButtons) do b.BackgroundColor3 = Color3.fromRGB(25,25,35); b.TextColor3 = Color3.fromRGB(180,180,190) end
        pages[tab.name].frame.Visible = true; pages[tab.name].title.Visible = true
        btn.BackgroundColor3 = Color3.fromRGB(35,35,45); btn.TextColor3 = Color3.fromRGB(255,255,255)
    end)
end
tabButtons[1].BackgroundColor3 = Color3.fromRGB(35,35,45); tabButtons[1].TextColor3 = Color3.fromRGB(255,255,255)
pages["Visuals"].frame.Visible = true; pages["Visuals"].title.Visible = true

-- Content
local visPage = pages["Visuals"].frame
createToggle(visPage, "ESP", "Show players through walls", false, function(v) State.ESP = v; rebuildESP() end)
createToggle(visPage, "Show Name", "Display player name", true, function(v) State.ESPName = v end)
createToggle(visPage, "Show Distance", "Display distance to player", true, function(v) State.ESPDistance = v end)
createToggle(visPage, "Health Bar", "Display player health", true, function(v) State.ESPHealth = v end)
createSlider(visPage, "Max ESP Distance", "Max render distance", 50, 2000, 500, function(v) State.ESPMaxDist = v end)
createToggle(visPage, "Fullbright", "Brighten the map", false, function(v) State.Fullbright = v; setFullbright(v) end)

local movPage = pages["Movement"].frame
createToggle(movPage, "Speed Hack", "Increase walk speed", false, function(v) State.Speed = v end)
createSlider(movPage, "Walk Speed", "Character walk speed", 16, 250, 60, function(v) State.SpeedValue = v end)
createToggle(movPage, "Jump Power", "Increase jump power", false, function(v) State.Jump = v end)
createSlider(movPage, "Jump Value", "Jump power value", 50, 300, 80, function(v) State.JumpValue = v end)
createToggle(movPage, "Fly", "Free fly through the air", false, function(v) State.Fly = v end)
createSlider(movPage, "Fly Speed", "Fly speed value", 20, 250, 50, function(v) State.FlySpeed = v end)
createToggle(movPage, "Noclip", "Walk through walls", false, function(v) State.Noclip = v end)
createToggle(movPage, "Infinite Jump", "Jump again mid-air", false, function(v) State.InfJump = v end)

local aimPage = pages["Aim Assist"].frame
createToggle(aimPage, "Silent Aim", "Aim towards closest player", false, function(v) State.SilentAim = v end)
createSlider(aimPage, "Aim FOV", "Field of view for aim", 50, 400, 120, function(v) State.SilentAimFOV = v end)
createSlider(aimPage, "Aim Smooth", "Smoothing factor", 0, 1, 0.3, function(v) State.SilentAimSmooth = v end)

local funPage = pages["Fun"].frame
createToggle(funPage, "Fullbright", "Brighten the world", false, function(v) State.Fullbright = v; setFullbright(v) end)

local infoPage = pages["Player Info"].frame
local infoLbl = Instance.new("TextLabel")
infoLbl.Size = UDim2.new(1,0,0,80); infoLbl.BackgroundTransparency = 1; infoLbl.Text = "Player: " .. LocalPlayer.Name .. "\nDisplay: " .. LocalPlayer.DisplayName .. "\nUserID: " .. LocalPlayer.UserId; infoLbl.TextColor3 = Color3.fromRGB(200,200,210); infoLbl.Font = Enum.Font.Gotham; infoLbl.TextSize = 13; infoLbl.TextXAlignment = Enum.TextXAlignment.Left; infoLbl.TextYAlignment = Enum.TextYAlignment.Top; infoLbl.Parent = infoPage

-- ============================================================
-- RGB TOGGLE BUTTON ("CHAVİ")
-- ============================================================
local toggleBtn = Instance.new("TextButton")
toggleBtn.Name = "ChaviRGBButton"
toggleBtn.Size = UDim2.new(0, 70, 0, 70)
toggleBtn.Position = UDim2.new(0, 20, 0.5, -35) -- Sol tarafta ortada başlar
toggleBtn.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
toggleBtn.Text = "CHAVİ"
toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.TextSize = 14
toggleBtn.Parent = gui
makeCorner(toggleBtn, 35) -- Tam yuvarlak
makeStroke(toggleBtn, Color3.fromRGB(255, 255, 255), 2)

-- RGB Döngüsü
local rgbTime = 0
RunService.RenderStepped:Connect(function()
    rgbTime = rgbTime + 0.005
    if rgbTime > 1 then rgbTime = 0 end
    local color = Color3.fromHSV(rgbTime, 1, 1)
    toggleBtn.BackgroundColor3 = color
end)

-- Sürükleme Mantığı (Butonu istediğin yere taşı)
local dragging = false
local dragStart, startPos
toggleBtn.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = toggleBtn.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        toggleBtn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

-- Tıklayınca GUI Aç/Kapat
toggleBtn.MouseButton1Click:Connect(function()
    main.Visible = not main.Visible
end)

print("[chavixq Universal] Loaded. RGB Button active.")
