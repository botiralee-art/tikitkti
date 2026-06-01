-- Galaxy UI Library (SUNC/Potassium Compatible)
-- Fixed for Luau execution and modern executor environments

local InputService = game:GetService('UserInputService')
local TextService = game:GetService('TextService')
local CoreGui = game:GetService('CoreGui')
local Teams = game:GetService('Teams')
local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local Stats = game:GetService('Stats')
local RenderStepped = RunService.RenderStepped
local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer:GetMouse()

-- Protect GUI (SUNC compatible)
local ScreenGui = Instance.new('ScreenGui')
local gethui = gethui or function() return CoreGui end
local syn = syn or {}

if gethui and typeof(gethui()) == 'Instance' then
    ScreenGui.Parent = gethui()
elseif syn.protect_gui then
    syn.protect_gui(ScreenGui)
    ScreenGui.Parent = CoreGui
else
    ScreenGui.Parent = CoreGui
end

ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global

local Toggles = {}
local Options = {}

local genv = getgenv and getgenv() or _G
genv.Toggles = Toggles
genv.Options = Options

local Library = {
    Registry = {},
    RegistryMap = {},
    HudRegistry = {},
    FontColor = Color3.fromRGB(255, 255, 255),
    MainColor = Color3.fromRGB(28, 28, 28),
    BackgroundColor = Color3.fromRGB(20, 20, 20),
    AccentColor = Color3.fromRGB(170, 150, 255),
    OutlineColor = Color3.fromRGB(50, 50, 50),
    RiskColor = Color3.fromRGB(255, 50, 50),
    Black = Color3.new(0, 0, 0),
    Font = Enum.Font.Code,
    OpenedFrames = {},
    DependencyBoxes = {},
    Signals = {},
    ScreenGui = ScreenGui,
    WatermarkEnabled = false
}

-- Rainbow color cycle
local RainbowStep = 0
local Hue = 0

table.insert(Library.Signals, RenderStepped:Connect(function(Delta)
    RainbowStep = RainbowStep + Delta
    if RainbowStep >= (1 / 60) then
        RainbowStep = 0
        Hue = Hue + (1 / 400)
        if Hue > 1 then Hue = 0 end
        Library.CurrentRainbowHue = Hue
        Library.CurrentRainbowColor = Color3.fromHSV(Hue, 0.8, 1)
    end
end))

-- Utility Functions
local function GetPlayersString()
    local PlayerList = Players:GetPlayers()
    local Names = {}
    for i = 1, #PlayerList do
        table.insert(Names, PlayerList[i].Name)
    end
    table.sort(Names, function(str1, str2) return str1 < str2 end)
    return Names
end

local function GetTeamsString()
    local TeamList = Teams:GetTeams()
    local Names = {}
    for i = 1, #TeamList do
        table.insert(Names, TeamList[i].Name)
    end
    table.sort(Names, function(str1, str2) return str1 < str2 end)
    return Names
end

function Library:SafeCallback(f, ...)
    if not f then return end
    if not Library.NotifyOnError then return f(...) end
    local success, event = pcall(f, ...)
    if not success then
        local _, i = string.find(tostring(event), ":%d+: ")
        if not i then return Library:Notify(tostring(event)) end
        return Library:Notify(string.sub(tostring(event), i + 1), 3)
    end
end

function Library:AttemptSave()
    if Library.SaveManager then
        Library.SaveManager:Save()
    end
end

function Library:Create(Class, Properties)
    local _Instance = Class
    if type(Class) == 'string' then
        _Instance = Instance.new(Class)
    end
    for Property, Value in next, Properties do
        _Instance[Property] = Value
    end
    return _Instance
end

function Library:CreateLabel(Properties, IsHud)
    local _Instance = Library:Create('TextLabel', {
        BackgroundTransparency = 1,
        Font = Library.Font,
        TextColor3 = Library.FontColor,
        TextSize = 16,
        TextStrokeTransparency = 0
    })
    Library:AddToRegistry(_Instance, { TextColor3 = 'FontColor' }, IsHud)
    return Library:Create(_Instance, Properties)
end

function Library:MakeDraggable(Frame, Cutoff)
    Frame.Active = true
    Frame.InputBegan:Connect(function(Input)
        if Input.UserInputType == Enum.UserInputType.MouseButton1 then
            local ObjPos = Vector2.new(
                Mouse.X - Frame.AbsolutePosition.X,
                Mouse.Y - Frame.AbsolutePosition.Y
            )
            if ObjPos.Y > (Cutoff or 40) then return end
            while InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) do
                Frame.Position = UDim2.new(
                    0,
                    Mouse.X - ObjPos.X + (Frame.Size.X.Offset * Frame.AnchorPoint.X),
                    0,
                    Mouse.Y - ObjPos.Y + (Frame.Size.Y.Offset * Frame.AnchorPoint.Y)
                )
                RenderStepped:Wait()
            end
        end
    end)
end

function Library:AddToolTip(InfoStr, HoverInstance)
    local X, Y = Library:GetTextBounds(InfoStr, Library.Font, 14)
    local Tooltip = Library:Create('Frame', {
        BackgroundColor3 = Library.MainColor,
        BorderColor3 = Library.OutlineColor,
        Size = UDim2.fromOffset(X + 5, Y + 4),
        ZIndex = 100,
        Parent = Library.ScreenGui,
        Visible = false
    })
    local Label = Library:CreateLabel({
        Position = UDim2.fromOffset(3, 1),
        Size = UDim2.fromOffset(X, Y),
        TextSize = 14,
        Text = InfoStr,
        TextColor3 = Library.FontColor,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = Tooltip.ZIndex + 1,
        Parent = Tooltip
    })
    Library:AddToRegistry(Tooltip, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' })
    Library:AddToRegistry(Label, { TextColor3 = 'FontColor' })
    
    local IsHovering = false
    HoverInstance.MouseEnter:Connect(function()
        IsHovering = true
        Tooltip.Position = UDim2.fromOffset(Mouse.X + 15, Mouse.Y + 12)
        Tooltip.Visible = true
        while IsHovering do
            RunService.Heartbeat:Wait()
            Tooltip.Position = UDim2.fromOffset(Mouse.X + 15, Mouse.Y + 12)
        end
    end)
    HoverInstance.MouseLeave:Connect(function()
        IsHovering = false
        Tooltip.Visible = false
    end)
end

function Library:OnHighlight(HighlightInstance, TargetInstance, Properties, PropertiesDefault)
    HighlightInstance.MouseEnter:Connect(function()
        local Reg = Library.RegistryMap[TargetInstance]
        for Property, ColorIdx in next, Properties do
            TargetInstance[Property] = Library[ColorIdx] or ColorIdx
            if Reg and Reg.Properties[Property] then
                Reg.Properties[Property] = ColorIdx
            end
        end
    end)
    HighlightInstance.MouseLeave:Connect(function()
        local Reg = Library.RegistryMap[TargetInstance]
        for Property, ColorIdx in next, PropertiesDefault do
            TargetInstance[Property] = Library[ColorIdx] or ColorIdx
            if Reg and Reg.Properties[Property] then
                Reg.Properties[Property] = ColorIdx
            end
        end
    end)
end

function Library:MouseIsOverOpenedFrame()
    for Frame, _ in next, Library.OpenedFrames do
        local AbsPos, AbsSize = Frame.AbsolutePosition, Frame.AbsoluteSize
        if Mouse.X >= AbsPos.X and Mouse.X <= AbsPos.X + AbsSize.X
            and Mouse.Y >= AbsPos.Y and Mouse.Y <= AbsPos.Y + AbsSize.Y then
            return true
        end
    end
end

function Library:IsMouseOverFrame(Frame)
    local AbsPos, AbsSize = Frame.AbsolutePosition, Frame.AbsoluteSize
    if Mouse.X >= AbsPos.X and Mouse.X <= AbsPos.X + AbsSize.X
        and Mouse.Y >= AbsPos.Y and Mouse.Y <= AbsPos.Y + AbsSize.Y then
        return true
    end
end

function Library:UpdateDependencyBoxes()
    for _, Depbox in next, Library.DependencyBoxes do
        Depbox:Update()
    end
end

function Library:MapValue(Value, MinA, MaxA, MinB, MaxB)
    return (1 - ((Value - MinA) / (MaxA - MinA))) * MinB + ((Value - MinA) / (MaxA - MinA)) * MaxB
end

function Library:GetTextBounds(Text, Font, Size, Resolution)
    local Bounds = TextService:GetTextSize(Text, Size, Font, Resolution or Vector2.new(1920, 1080))
    return Bounds.X, Bounds.Y
end

function Library:GetDarkerColor(Color)
    local H, S, V = Color3.toHSV(Color)
    return Color3.fromHSV(H, S, V / 1.5)
end

Library.AccentColorDark = Library:GetDarkerColor(Library.AccentColor)

function Library:AddToRegistry(Obj, Properties, IsHud)
    local Idx = #Library.Registry + 1
    local Data = {
        Instance = Obj,
        Properties = Properties,
        Idx = Idx
    }
    table.insert(Library.Registry, Data)
    Library.RegistryMap[Obj] = Data
    if IsHud then
        table.insert(Library.HudRegistry, Data)
    end
end

function Library:RemoveFromRegistry(Obj)
    local Data = Library.RegistryMap[Obj]
    if Data then
        for Idx = #Library.Registry, 1, -1 do
            if Library.Registry[Idx] == Data then
                table.remove(Library.Registry, Idx)
            end
        end
        for Idx = #Library.HudRegistry, 1, -1 do
            if Library.HudRegistry[Idx] == Data then
                table.remove(Library.HudRegistry, Idx)
            end
        end
        Library.RegistryMap[Obj] = nil
    end
end

function Library:UpdateColorsUsingRegistry()
    for Idx, Object in next, Library.Registry do
        for Property, ColorIdx in next, Object.Properties do
            if type(ColorIdx) == 'string' then
                Object.Instance[Property] = Library[ColorIdx]
            elseif type(ColorIdx) == 'function' then
                Object.Instance[Property] = ColorIdx()
            end
        end
    end
end

function Library:GiveSignal(Signal)
    table.insert(Library.Signals, Signal)
end

function Library:Unload()
    for Idx = #Library.Signals, 1, -1 do
        local Connection = table.remove(Library.Signals, Idx)
        Connection:Disconnect()
    end
    if Library.OnUnload then
        Library.OnUnload()
    end
    ScreenGui:Destroy()
end

function Library:OnUnload(Callback)
    Library.OnUnload = Callback
end

Library:GiveSignal(ScreenGui.DescendantRemoving:Connect(function(Obj)
    if Library.RegistryMap[Obj] then
        Library:RemoveFromRegistry(Obj)
    end
end))

-- Notification Area
Library.NotificationArea = Library:Create('Frame', {
    BackgroundTransparency = 1,
    Position = UDim2.new(0, 0, 0, 40),
    Size = UDim2.new(0, 300, 0, 200),
    ZIndex = 100,
    Parent = ScreenGui
})

Library:Create('UIListLayout', {
    Padding = UDim.new(0, 4),
    FillDirection = Enum.FillDirection.Vertical,
    SortOrder = Enum.SortOrder.LayoutOrder,
    Parent = Library.NotificationArea
})

-- Watermark
local WatermarkOuter = Library:Create('Frame', {
    BorderColor3 = Color3.new(0, 0, 0),
    Position = UDim2.new(0.5, 0, 0, 5),
    AnchorPoint = Vector2.new(0.5, 0),
    Size = UDim2.new(0, 200, 0, 20),
    ZIndex = 200,
    Visible = false,
    Parent = ScreenGui
})

local WatermarkInner = Library:Create('Frame', {
    BackgroundColor3 = Library.MainColor,
    BorderColor3 = Library.AccentColor,
    BorderMode = Enum.BorderMode.Inset,
    Size = UDim2.new(1, 0, 1, 0),
    ZIndex = 201,
    Parent = WatermarkOuter
})

Library:AddToRegistry(WatermarkInner, { BorderColor3 = 'AccentColor' })

local InnerFrame = Library:Create('Frame', {
    BackgroundColor3 = Color3.new(1, 1, 1),
    BorderSizePixel = 0,
    Position = UDim2.new(0, 1, 0, 1),
    Size = UDim2.new(1, -2, 1, -2),
    ZIndex = 202,
    Parent = WatermarkInner
})

local Gradient = Library:Create('UIGradient', {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
        ColorSequenceKeypoint.new(1, Library.MainColor),
    }),
    Rotation = -90,
    Parent = InnerFrame
})

local WatermarkLabel = Library:CreateLabel({
    Position = UDim2.new(0, 5, 0, 0),
    Size = UDim2.new(1, -4, 1, 0),
    TextSize = 14,
    TextXAlignment = Enum.TextXAlignment.Center,
    ZIndex = 203,
    Parent = InnerFrame
})

Library.Watermark = WatermarkOuter
Library.WatermarkText = WatermarkLabel

-- FPS/Ping Update Loop
local LastUpdate = 0
RunService.RenderStepped:Connect(function(Delta)
    if not Library.WatermarkEnabled then return end
    local Now = tick()
    if Now - LastUpdate >= 0.5 then
        LastUpdate = Now
        local fps = Delta > 0 and math.floor(1 / Delta) or 0
        local ping = 0
        pcall(function()
            ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())
        end)
        WatermarkLabel.Text = string.format("Galaxy | %d fps | %d ms", fps, ping)
        local X = WatermarkLabel.TextBounds.X + 20
        WatermarkOuter.Size = UDim2.new(0, X, 0, 20)
    end
end)

function Library:SetWatermarkVisibility(Bool)
    Library.WatermarkEnabled = Bool
    Library.Watermark.Visible = Bool
end

function Library:SetWatermark(Text)
    Library.WatermarkText.Text = Text
end

function Library:Notify(Text, Time)
    local XSize, YSize = Library:GetTextBounds(Text, Library.Font, 14)
    YSize = YSize + 7
    local NotifyOuter = Library:Create('Frame', {
        BorderColor3 = Color3.new(0, 0, 0),
        Position = UDim2.new(0, 100, 0, 10),
        Size = UDim2.new(0, 0, 0, YSize),
        ClipsDescendants = true,
        ZIndex = 100,
        Parent = Library.NotificationArea
    })
    local NotifyInner = Library:Create('Frame', {
        BackgroundColor3 = Library.MainColor,
        BorderColor3 = Library.OutlineColor,
        BorderMode = Enum.BorderMode.Inset,
        Size = UDim2.new(1, 0, 1, 0),
        ZIndex = 101,
        Parent = NotifyOuter
    })
    Library:AddToRegistry(NotifyInner, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' }, true)
    local NotifyInnerFrame = Library:Create('Frame', {
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        Position = UDim2.new(0, 1, 0, 1),
        Size = UDim2.new(1, -2, 1, -2),
        ZIndex = 102,
        Parent = NotifyInner
    })
    local NotifyGradient = Library:Create('UIGradient', {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
            ColorSequenceKeypoint.new(1, Library.MainColor),
        }),
        Rotation = -90,
        Parent = NotifyInnerFrame
    })
    local NotifyLabel = Library:CreateLabel({
        Position = UDim2.new(0, 4, 0, 0),
        Size = UDim2.new(1, -4, 1, 0),
        Text = Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextSize = 14,
        ZIndex = 103,
        Parent = NotifyInnerFrame
    })
    local LeftColor = Library:Create('Frame', {
        BackgroundColor3 = Library.AccentColor,
        BorderSizePixel = 0,
        Position = UDim2.new(0, -1, 0, -1),
        Size = UDim2.new(0, 3, 1, 2),
        ZIndex = 104,
        Parent = NotifyOuter
    })
    Library:AddToRegistry(LeftColor, { BackgroundColor3 = 'AccentColor' }, true)
    pcall(NotifyOuter.TweenSize, NotifyOuter, UDim2.new(0, XSize + 8 + 4, 0, YSize), Enum.EasingDirection.Out, Enum.EasingStyle.Quad, 0.4, true)
    task.spawn(function()
        task.wait(Time or 5)
        pcall(NotifyOuter.TweenSize, NotifyOuter, UDim2.new(0, 0, 0, YSize), Enum.EasingDirection.Out, Enum.EasingStyle.Quad, 0.4, true)
        task.wait(0.4)
        NotifyOuter:Destroy()
    end)
end

-- CreateWindow function
function Library:CreateWindow(Config)
    Config = Config or {}
    if type(Config) ~= 'table' then
        Config = { Title = Config }
    end
    
    local Title = Config.Title or 'Galaxy'
    local Size = Config.Size or UDim2.fromOffset(500, 400)
    local Position = Config.Position or UDim2.fromOffset(175, 50)
    
    local Window = { Tabs = {} }
    
    local Outer = Library:Create('Frame', {
        BackgroundColor3 = Color3.new(0, 0, 0),
        BorderSizePixel = 0,
        Position = Position,
        Size = Size,
        Visible = false,
        ZIndex = 1,
        Parent = ScreenGui
    })
    
    Library:MakeDraggable(Outer, 25)
    
    local Inner = Library:Create('Frame', {
        BackgroundColor3 = Library.MainColor,
        BorderColor3 = Library.AccentColor,
        BorderMode = Enum.BorderMode.Inset,
        Position = UDim2.new(0, 1, 0, 1),
        Size = UDim2.new(1, -2, 1, -2),
        ZIndex = 1,
        Parent = Outer
    })
    
    Library:AddToRegistry(Inner, { BackgroundColor3 = 'MainColor', BorderColor3 = 'AccentColor' })
    
    local WindowLabel = Library:CreateLabel({
        Position = UDim2.new(0, 7, 0, 0),
        Size = UDim2.new(0, 0, 0, 25),
        Text = Title,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 1,
        Parent = Inner
    })
    
    function Window:AddTab(Name)
        local Tab = {}
        function Tab:AddLeftGroupbox(Name)
            local Groupbox = {}
            function Groupbox:AddToggle(Idx, Info)
                print("Toggle added:", Info.Text)
                return { Value = Info.Default or false }
            end
            return Groupbox
        end
        return Tab
    end
    
    function Library.Toggle()
        Outer.Visible = not Outer.Visible
    end
    
    if Config.AutoShow then
        Library.Toggle()
    end
    
    return Window
end

genv.Library = Library
return Library
