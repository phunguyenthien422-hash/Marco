local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")

local VIM = nil
pcall(function()
    VIM = game:GetService("VirtualInputManager")
end)

local LP = Players.LocalPlayer

local function GetParent()
    if type(gethui) == "function" then
        local ok, ui = pcall(gethui)
        if ok and ui then return ui end
    end
    local pg = LP and LP:FindFirstChildOfClass("PlayerGui")
    if not pg and LP then
        pg = LP:WaitForChild("PlayerGui", 5)
    end
    return pg or game:GetService("CoreGui")
end

local RootUi = GetParent()
for _, v in ipairs(RootUi:GetChildren()) do
    if v.Name == "AxiomHub" then
        pcall(function() v:Destroy() end)
    end
end

local S = {
    Open = true,
    Armed = true,
    Aim = true,
    Lag = true,
    NoKill = true,
    Running = false,
    RunId = 0,
    DefaultHold = 1.2,
    TapSec = 0.04,
    Settle = 0.06,
    Gap = 0.16,
    Range = 220,
    ScanRate = 0.08,
    LastScan = 0,
    Target = nil,
    Sel = nil,
    Queue = {},
    Btns = {},
    Conns = {}
}

local Cats = {
    { Name = "Melee", Label = "VO",   Keys = {"Z", "X", "C"} },
    { Name = "Fruit", Label = "TRAI", Keys = {"Z", "X", "C", "V", "F"} },
    { Name = "Sword", Label = "KIEM", Keys = {"Z", "X"} },
    { Name = "Gun",   Label = "SUNG", Keys = {"Z", "X"} }
}

local Hints = {
    Melee = {"Melee", "Combat", "Fighting"},
    Fruit = {"Blox Fruit", "Fruit"},
    Sword = {"Sword", "Katana", "Blade"},
    Gun   = {"Gun", "Rifle", "Pistol", "Bow"}
}

local function IsToolEquipped(tool)
    local char = LP.Character
    return char ~= nil and tool ~= nil and tool.Parent == char
end

local function FindCatTool(cat)
    local char = LP.Character
    local bp = LP:FindFirstChild("Backpack")
    local hs = Hints[cat] or {cat}

    local function match(t)
        if not t or not t:IsA("Tool") then return false end
        if string.find(t.Name, cat, 1, true) then return true end
        for _, k in ipairs(hs) do
            if t.ToolTip == k or string.find(t.Name, k, 1, true) then
                return true
            end
        end
        return false
    end

    if char then
        for _, i in ipairs(char:GetChildren()) do
            if match(i) then return i end
        end
    end
    if bp then
        for _, i in ipairs(bp:GetChildren()) do
            if match(i) then return i end
        end
    end
    return nil
end

local function EquipCatStrict(cat)
    local char = LP.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not char or not hum then return false end

    local tool = FindCatTool(cat)
    if not tool then return false end

    if IsToolEquipped(tool) then
        return true
    end

    for _ = 1, 3 do
        pcall(function() hum:EquipTool(tool) end)
        local t0 = os.clock()
        while (os.clock() - t0) < 0.28 do
            if IsToolEquipped(tool) then
                return true
            end
            task.wait(0.02)
        end
    end

    return IsToolEquipped(tool)
end

local function GetAimPart(model)
    if not model then return nil end
    return model:FindFirstChild("HumanoidRootPart")
        or model:FindFirstChild("UpperTorso")
        or model:FindFirstChild("Torso")
        or model:FindFirstChild("Head")
end

local function FindTarget(force)
    if not S.Aim then
        S.Target = nil
        return nil
    end

    local now = os.clock()
    if not force and (now - S.LastScan) < S.ScanRate then
        return S.Target
    end
    S.LastScan = now

    local c = LP.Character
    local r = c and GetAimPart(c)
    if not r then
        S.Target = nil
        return nil
    end

    local p0 = r.Position
    local best, bestSq = nil, S.Range * S.Range

    local function scan(m)
        if not m or m == c then return end
        local part = GetAimPart(m)
        local th = m:FindFirstChildOfClass("Humanoid")
        if part and th and th.Health > 0 then
            local d = part.Position - p0
            local sq = d.X * d.X + d.Y * d.Y + d.Z * d.Z
            if sq <= bestSq then
                bestSq = sq
                best = part
            end
        end
    end

    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LP then scan(pl.Character) end
    end

    local ef = workspace:FindFirstChild("Enemies")
    if ef then
        for _, e in ipairs(ef:GetChildren()) do scan(e) end
    end

    S.Target = best
    return best
end

RunService.RenderStepped:Connect(function()
    if not S.Running or not S.Aim then return end
    local part = FindTarget(false) or S.Target
    if part and part.Parent then
        S.Target = part
        local curCam = workspace.CurrentCamera
        if curCam then
            pcall(function()
                curCam.CFrame = CFrame.lookAt(curCam.CFrame.Position, part.Position)
            end)
        end
        local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        if root then
            pcall(function()
                local flat = Vector3.new(part.Position.X, root.Position.Y, part.Position.Z)
                if (flat - root.Position).Magnitude > 0.05 then
                    root.CFrame = CFrame.lookAt(root.Position, flat)
                end
            end)
        end
    end
end)

local function ReleaseKey(kc)
    if VIM and kc then
        pcall(function() VIM:SendKeyEvent(false, kc, false, game) end)
    end
end

local function PressKeyStrict(key, hold, holdSec, token)
    if not VIM then return end
    local kc = Enum.KeyCode[key]
    if not kc then return end

    ReleaseKey(kc)
    task.wait(0.03)

    local dur = hold and (holdSec or S.DefaultHold) or math.max(S.TapSec, 0.06)
    pcall(function() VIM:SendKeyEvent(true, kc, false, game) end)

    local t0 = os.clock()
    while (os.clock() - t0) < dur do
        if not S.Running or S.RunId ~= token or not S.Armed then
            ReleaseKey(kc)
            return
        end
        task.wait(0.02)
    end

    ReleaseKey(kc)
end

local function RunCombo()
    if S.Running or #S.Queue == 0 then return end
    S.Running = true
    S.RunId += 1
    local token = S.RunId

    local chain = table.create(#S.Queue)
    for i = 1, #S.Queue do
        local x = S.Queue[i]
        chain[i] = {
            Cat = x.Cat,
            Key = x.Key,
            Hold = x.Hold == true,
            HoldSec = x.HoldSec or S.DefaultHold
        }
    end

    S.Target = FindTarget(true)

    for i = 1, #chain do
        if not S.Armed or S.RunId ~= token then break end
        local step = chain[i]

        EquipCatStrict(step.Cat)
        task.wait(math.max(S.Settle, 0.16))

        PressKeyStrict(step.Key, step.Hold, step.HoldSec, token)

        if i < #chain then
            task.wait(math.max(S.Gap, 0.30))
        end
    end

    if S.RunId == token then
        S.Target = nil
        S.Running = false
    end
end

local function FixLag()
    pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
    pcall(function()
        Lighting.GlobalShadows = false
        Lighting.FogEnd = 9e9
        for _, e in ipairs(Lighting:GetChildren()) do
            if e:IsA("PostEffect") or e:IsA("Atmosphere") or e:IsA("Sky") then
                e.Enabled = false
            end
        end
    end)

    local function clean(o)
        if o:IsA("GuiObject") or o:IsA("ScreenGui") then return end
        pcall(function()
            if o:IsA("BasePart") then
                o.Material = Enum.Material.SmoothPlastic
                o.Reflectance = 0
                if o.Name ~= "HumanoidRootPart" then
                    o.CastShadow = false
                end
            elseif o:IsA("ParticleEmitter") or o:IsA("Trail") or o:IsA("Beam") or o:IsA("Fire") or o:IsA("Smoke") then
                o.Enabled = false
            elseif o:IsA("Decal") or o:IsA("Texture") then
                o.Transparency = 1
            end
        end)
    end

    for _, d in ipairs(workspace:GetDescendants()) do clean(d) end
    workspace.DescendantAdded:Connect(function(d)
        if S.Lag then clean(d) end
    end)
end
local Gui = Instance.new("ScreenGui")
Gui.Name = "AxiomHub"
Gui.ResetOnSpawn = false
Gui.IgnoreGuiInset = true
Gui.DisplayOrder = 999999
pcall(function()
    if syn and syn.protect_gui then syn.protect_gui(Gui) end
end)
Gui.Parent = RootUi

local function HideKillBanners()
    local pg = LP and LP:FindFirstChildOfClass("PlayerGui")
    if not pg then return end

    local function hide(o)
        if not o:IsA("GuiObject") or o:IsDescendantOf(Gui) then return end
        local n = string.lower(o.Name)
        if string.find(n, "skill", 1, true)
            or string.find(n, "ability", 1, true)
            or string.find(n, "hotbar", 1, true)
            or string.find(n, "tool", 1, true) then
            return
        end

        local hit = string.find(n, "kill", 1, true)
            or string.find(n, "ko", 1, true)
            or string.find(n, "defeat", 1, true)
            or string.find(n, "bounty", 1, true)

        if not hit and o:IsA("TextLabel") then
            local tx = string.lower(o.Text or "")
            hit = string.find(tx, "ha guc", 1, true)
                or string.find(tx, "tieu diet", 1, true)
                or string.find(tx, "defeated", 1, true)
        end

        if hit then
            pcall(function() o.Visible = false end)
            table.insert(S.Conns, o:GetPropertyChangedSignal("Visible"):Connect(function()
                if S.NoKill and o.Visible then
                    pcall(function() o.Visible = false end)
                end
            end))
        end
    end

    for _, d in ipairs(pg:GetDescendants()) do hide(d) end
    table.insert(S.Conns, pg.DescendantAdded:Connect(function(d)
        if S.NoKill then hide(d) end
    end))
end

local function BindFixedButton(btn, onTap)
    local activeInput, dragging, moved = nil, false, false
    local startScreen, startGui = Vector2.zero, btn.Position

    btn.InputBegan:Connect(function(inp)
        if activeInput ~= nil then return end
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            activeInput, dragging, moved = inp, true, false
            startScreen = Vector2.new(inp.Position.X, inp.Position.Y)
            startGui = btn.Position
        end
    end)

    UserInputService.InputChanged:Connect(function(inp)
        if not dragging or inp ~= activeInput then return end
        if inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch then
            local delta = Vector2.new(inp.Position.X, inp.Position.Y) - startScreen
            if delta.Magnitude > 10 then
                moved = true
                btn.Position = UDim2.new(
                    startGui.X.Scale,
                    startGui.X.Offset + delta.X,
                    startGui.Y.Scale,
                    startGui.Y.Offset + delta.Y
                )
            end
        end
    end)

    UserInputService.InputEnded:Connect(function(inp)
        if inp ~= activeInput then return end
        activeInput = nil
        if dragging then
            dragging = false
            if not moved and onTap then onTap() end
        end
    end)
end

local function MkBtn(parent, txt, size, pos, col, z)
    local b = Instance.new("TextButton")
    b.Text = txt
    b.Size = size
    b.Position = pos
    b.BackgroundColor3 = col
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 11
    b.ZIndex = z or 20
    b.Parent = parent
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    return b
end

local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"
Panel.Size = UDim2.new(0, 464, 0, 434)
Panel.Position = UDim2.new(0.5, -232, 0.5, -217)
Panel.BackgroundColor3 = Color3.fromRGB(18, 18, 23)
Panel.ZIndex = 10
Panel.Visible = true
Panel.Active = true
Panel.Parent = Gui
Instance.new("UICorner", Panel).CornerRadius = UDim.new(0, 10)
BindFixedButton(Panel, nil)

local ToggleHub = Instance.new("TextButton")
ToggleHub.Name = "MacroCircleBtn"
ToggleHub.Size = UDim2.new(0, 56, 0, 56)
ToggleHub.Position = UDim2.new(0.04, 0, 0.22, 0)
ToggleHub.BackgroundColor3 = Color3.fromRGB(0, 195, 115)
ToggleHub.Text = "MACRO"
ToggleHub.TextColor3 = Color3.fromRGB(12, 16, 14)
ToggleHub.Font = Enum.Font.GothamBlack
ToggleHub.TextSize = 11
ToggleHub.ZIndex = 100
ToggleHub.Active = true
ToggleHub.Visible = true
ToggleHub.Parent = Gui
Instance.new("UICorner", ToggleHub).CornerRadius = UDim.new(1, 0)

local AutoBtn = MkBtn(Gui, "COMBO", UDim2.new(0, 126, 0, 44), UDim2.new(0.76, 0, 0.45, 0), Color3.fromRGB(0, 195, 115), 100)
AutoBtn.TextColor3 = Color3.fromRGB(12, 16, 14)
AutoBtn.TextSize = 13
AutoBtn.Visible = true
AutoBtn.Active = true

local Info = Instance.new("TextLabel")
Info.Size = UDim2.new(1, -90, 0, 34)
Info.Position = UDim2.new(0, 10, 0, 8)
Info.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
Info.Text = "COMBO: [Chon skill -> Bam HOLD]"
Info.TextColor3 = Color3.new(1, 1, 1)
Info.Font = Enum.Font.Code
Info.TextSize = 11
Info.TextWrapped = true
Info.ZIndex = 15
Info.Parent = Panel
Instance.new("UICorner", Info).CornerRadius = UDim.new(0, 6)

local SliderBox = Instance.new("Frame")
SliderBox.Size = UDim2.new(1, -20, 0, 34)
SliderBox.Position = UDim2.new(0, 10, 1, -150)
SliderBox.BackgroundColor3 = Color3.fromRGB(26, 26, 33)
SliderBox.ZIndex = 15
SliderBox.Parent = Panel
Instance.new("UICorner", SliderBox).CornerRadius = UDim.new(0, 6)

local SliderLabel = Instance.new("TextLabel")
SliderLabel.Size = UDim2.new(0.46, 0, 1, 0)
SliderLabel.Position = UDim2.new(0, 8, 0, 0)
SliderLabel.BackgroundTransparency = 1
SliderLabel.Text = "GIAY HOLD CHIEU: 1.20s"
SliderLabel.TextColor3 = Color3.fromRGB(255, 205, 90)
SliderLabel.Font = Enum.Font.GothamBold
SliderLabel.TextSize = 11
SliderLabel.TextXAlignment = Enum.TextXAlignment.Left
SliderLabel.ZIndex = 16
SliderLabel.Parent = SliderBox

local Track = Instance.new("Frame")
Track.Size = UDim2.new(0.50, -10, 0, 10)
Track.Position = UDim2.new(0.48, 0, 0.5, -5)
Track.BackgroundColor3 = Color3.fromRGB(50, 50, 64)
Track.ZIndex = 16
Track.Parent = SliderBox
Instance.new("UICorner", Track).CornerRadius = UDim.new(0, 5)

local Fill = Instance.new("Frame")
Fill.Size = UDim2.new(0.38, 0, 1, 0)
Fill.BackgroundColor3 = Color3.fromRGB(220, 145, 20)
Fill.ZIndex = 17
Fill.Parent = Track
Instance.new("UICorner", Fill).CornerRadius = UDim.new(0, 5)

local ClearB = MkBtn(Panel, "XOA", UDim2.new(0, 64, 0, 34), UDim2.new(1, -74, 0, 8), Color3.fromRGB(170, 45, 55), 20)
local HoldB  = MkBtn(Panel, "HOLD: --", UDim2.new(0.48, -10, 0, 32), UDim2.new(0, 10, 1, -110), Color3.fromRGB(60, 60, 72), 20)
local AimB   = MkBtn(Panel, "AIM: ON", UDim2.new(0.48, -10, 0, 32), UDim2.new(0.52, 0, 1, -110), Color3.fromRGB(0, 145, 220), 20)
local LagB   = MkBtn(Panel, "FIX LAG: ON", UDim2.new(0.48, -10, 0, 32), UDim2.new(0, 10, 1, -72), Color3.fromRGB(105, 45, 200), 20)
local KillB  = MkBtn(Panel, "XOA KILL: ON", UDim2.new(0.48, -10, 0, 32), UDim2.new(0.52, 0, 1, -72), Color3.fromRGB(205, 90, 30), 20)
local ArmB   = MkBtn(Panel, "MACRO: ON", UDim2.new(1, -20, 0, 32), UDim2.new(0, 10, 1, -36), Color3.fromRGB(0, 185, 110), 20)

local function SetSelectedHoldSec(val)
    local clamped = math.clamp(math.floor(val * 20 + 0.5) / 20, 0.10, 3.00)
    Fill.Size = UDim2.new((clamped - 0.10) / 2.90, 0, 1, 0)
    if #S.Queue == 0 then
        S.DefaultHold = clamped
        SliderLabel.Text = string.format("GIAY HOLD MAC DINH: %.2fs", clamped)
        return
    end
    local step = S.Queue[S.Sel or #S.Queue]
    if step then
        step.HoldSec = clamped
        step.Hold = true
        SliderLabel.Text = string.format("HOLD #%d %s[%s]: %.2fs", S.Sel or #S.Queue, step.Cat, step.Key, clamped)
    end
end

local draggingSlider = false
local function UpdateSliderFromPos(px)
    local absX = Track.AbsolutePosition.X
    local absW = math.max(Track.AbsoluteSize.X, 1)
    SetSelectedHoldSec(0.10 + math.clamp((px - absX) / absW, 0, 1) * 2.90)
end

Track.InputBegan:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
        draggingSlider = true
        UpdateSliderFromPos(inp.Position.X)
    end
end)

UserInputService.InputChanged:Connect(function(inp)
    if draggingSlider and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
        UpdateSliderFromPos(inp.Position.X)
    end
end)

UserInputService.InputEnded:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
        draggingSlider = false
    end
end)

local function RefreshUI()
    for _, b in pairs(S.Btns) do
        b.obj.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
        b.obj.Text = b.key
    end
    if #S.Queue == 0 then
        S.Sel = nil
        Info.Text = "COMBO: [Chon skill -> Bam HOLD]"
        HoldB.Text = "HOLD: --"
        HoldB.BackgroundColor3 = Color3.fromRGB(60, 60, 72)
        SliderLabel.Text = string.format("GIAY HOLD MAC DINH: %.2fs", S.DefaultHold)
        return
    end
    if not S.Sel or S.Sel > #S.Queue then S.Sel = #S.Queue end
    local parts = {}
    for i = 1, #S.Queue do
        local x = S.Queue[i]
        local sec = x.HoldSec or S.DefaultHold
        parts[i] = string.format("%d.%s[%s]%s", i, x.Cat, x.Key, x.Hold and string.format("(%.1fs)", sec) or "")
        local ref = S.Btns[x.Id]
        if ref then
            ref.obj.BackgroundColor3 = x.Hold and Color3.fromRGB(215, 140, 20) or Color3.fromRGB(0, 180, 115)
            ref.obj.Text = string.format("%s#%d%s", x.Key, i, x.Hold and "H" or "")
        end
    end
    Info.Text = "COMBO: " .. table.concat(parts, " -> ")
    local cur = S.Queue[S.Sel]
    if cur then
        local sec = cur.HoldSec or S.DefaultHold
        HoldB.Text = string.format("HOLD #%d %s[%s]: %s", S.Sel, cur.Cat, cur.Key, cur.Hold and "ON" or "OFF")
        HoldB.BackgroundColor3 = cur.Hold and Color3.fromRGB(215, 140, 20) or Color3.fromRGB(65, 65, 80)
        SliderLabel.Text = string.format("HOLD #%d %s[%s]: %.2fs", S.Sel, cur.Cat, cur.Key, sec)
        Fill.Size = UDim2.new(math.clamp((sec - 0.10) / 2.90, 0, 1), 0, 1, 0)
    end
end

local List = Instance.new("Frame")
List.Size = UDim2.new(1, -20, 0, 196)
List.Position = UDim2.new(0, 10, 0, 50)
List.BackgroundTransparency = 1
List.ZIndex = 15
List.Parent = Panel
Instance.new("UIListLayout", List).Padding = UDim.new(0, 6)

for _, cat in ipairs(Cats) do
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 44)
    row.BackgroundColor3 = Color3.fromRGB(26, 26, 33)
    row.ZIndex = 15
    row.Parent = List
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 7)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(0, 76, 1, 0)
    lbl.Position = UDim2.new(0, 10, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = cat.Label
    lbl.TextColor3 = Color3.new(1, 1, 1)
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.ZIndex = 16
    lbl.Parent = row

    for idx, k in ipairs(cat.Keys) do
        local id = cat.Name .. "_" .. k
        local btn = MkBtn(row, k, UDim2.new(0, 54, 0, 28), UDim2.new(0, 88 + (idx - 1) * 60, 0.5, -14), Color3.fromRGB(40, 40, 50), 20)
        S.Btns[id] = { obj = btn, key = k }
        btn.Activated:Connect(function()
            local found
            for i = 1, #S.Queue do
                if S.Queue[i].Id == id then found = i break end
            end
            if found then
                table.remove(S.Queue, found)
                S.Sel = #S.Queue > 0 and #S.Queue or nil
            else
                table.insert(S.Queue, {
                    Id = id,
                    Cat = cat.Name,
                    Key = k,
                    Hold = false,
                    HoldSec = S.DefaultHold
                })
                S.Sel = #S.Queue
            end
            RefreshUI()
        end)
    end
end

local function SetOpen(v)
    S.Open = v
    Panel.Visible = v
end

BindFixedButton(ToggleHub, function()
    SetOpen(not S.Open)
end)

BindFixedButton(AutoBtn, function()
    if S.Armed and not S.Running then
        AutoBtn.Text = "DANG CHAY..."
        task.spawn(function()
            RunCombo()
            AutoBtn.Text = "COMBO"
        end)
    end
end)

ClearB.Activated:Connect(function()
    table.clear(S.Queue)
    RefreshUI()
end)

HoldB.Activated:Connect(function()
    if #S.Queue == 0 then return end
    local step = S.Queue[S.Sel or #S.Queue]
    if step then
        step.Hold = not step.Hold
        RefreshUI()
    end
end)

AimB.Activated:Connect(function()
    S.Aim = not S.Aim
    AimB.Text = S.Aim and "AIM: ON" or "AIM: OFF"
    AimB.BackgroundColor3 = S.Aim and Color3.fromRGB(0, 145, 220) or Color3.fromRGB(65, 65, 78)
end)

LagB.Activated:Connect(function()
    S.Lag = not S.Lag
    if S.Lag then FixLag() end
    LagB.Text = S.Lag and "FIX LAG: ON" or "FIX LAG: OFF"
    LagB.BackgroundColor3 = S.Lag and Color3.fromRGB(105, 45, 200) or Color3.fromRGB(65, 65, 78)
end)

KillB.Activated:Connect(function()
    S.NoKill = not S.NoKill
    if S.NoKill then HideKillBanners() end
    KillB.Text = S.NoKill and "XOA KILL: ON" or "XOA KILL: OFF"
    KillB.BackgroundColor3 = S.NoKill and Color3.fromRGB(205, 90, 30) or Color3.fromRGB(65, 65, 78)
end)

ArmB.Activated:Connect(function()
    S.Armed = not S.Armed
    ArmB.Text = S.Armed and "MACRO: ON" or "MACRO: OFF"
    ArmB.BackgroundColor3 = S.Armed and Color3.fromRGB(0, 185, 110) or Color3.fromRGB(200, 50, 60)
    AutoBtn.Visible = S.Armed
end)

UserInputService.InputBegan:Connect(function(inp, proc)
    if not proc and inp.KeyCode == Enum.KeyCode.RightControl then
        SetOpen(not S.Open)
    end
end)

task.spawn(FixLag)
task.spawn(HideKillBanners)
