--!strict
-- Galaxy UI Library (LinoriaLib API Compatible)
-- Potassium / sUNC Compliant Environment

local InputService = game:GetService('UserInputService')
local TextService = game:GetService('TextService')
local CoreGui = game:GetService('CoreGui')
local Teams = game:GetService('Teams')
local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')
local Stats = game:GetService('Stats')
local HttpService = game:GetService('HttpService')

local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer:GetMouse()

-- Environment Fallbacks (Potassium/sUNC)
local gethui = gethui or function() return CoreGui end
local syn = syn or {}
local fs = {
    isfolder = isfolder or function() return false end,
    makefolder = makefolder or function() end,
    isfile = isfile or function() return false end,
    writefile = writefile or function() end,
    readfile = readfile or function() return "" end,
    listfiles = listfiles or function() return {} end,
    delfile = delfile or function() end,
    delfolder = delfolder or function() end,
}

local ScreenGui = Instance.new('ScreenGui')
if gethui and typeof(gethui()) == 'Instance' then
    ScreenGui.Parent = gethui()
elseif syn.protect_gui then
    syn.protect_gui(ScreenGui)
    ScreenGui.Parent = CoreGui
else
    ScreenGui.Parent = CoreGui
end
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
ScreenGui.ResetOnSpawn = false
ScreenGui.DisplayOrder = 999

local Toggles = {}
local Options = {}
local genv = getgenv and getgenv() or _G
genv.Toggles = Toggles
genv.Options = Options

local Library = {
    Registry = {},
    RegistryMap = {},
    HudRegistry = {},
    FontColor = Color3.fromRGB(235, 235, 235),
    MainColor = Color3.fromRGB(15, 15, 25), -- Deep Space
    BackgroundColor = Color3.fromRGB(10, 10, 18),
    AccentColor = Color3.fromRGB(138, 43, 226), -- Galaxy Purple
    OutlineColor = Color3.fromRGB(40, 40, 60),
    RiskColor = Color3.fromRGB(255, 60, 60),
    Black = Color3.new(0, 0, 0),
    Font = Enum.Font.Gotham,
    FontBold = Enum.Font.GothamBold,
    OpenedFrames = {},
    DependencyBoxes = {},
    Signals = {},
    ScreenGui = ScreenGui,
    WatermarkEnabled = false,
    NotifyQueue = {},
    IsNavigating = false,
}

-- Rainbow & Color Utilities
local RainbowStep, Hue = 0, 0
table.insert(Library.Signals, RunService.RenderStepped:Connect(function(Delta)
    RainbowStep = RainbowStep + Delta
    if RainbowStep >= (1 / 60) then
        RainbowStep = 0
        Hue = Hue + (1 / 400)
        if Hue > 1 then Hue = 0 end
        Library.CurrentRainbowHue = Hue
        Library.CurrentRainbowColor = Color3.fromHSV(Hue, 0.8, 1)
    end
end))

function Library:GetDarkerColor(Color)
    local H, S, V = Color3.toHSV(Color)
    return Color3.fromHSV(H, S, math.clamp(V - 0.05, 0, 1))
end

function Library:GetLighterColor(Color)
    local H, S, V = Color3.toHSV(Color)
    return Color3.fromHSV(H, S, math.clamp(V + 0.05, 0, 1))
end

Library.AccentColorDark = Library:GetDarkerColor(Library.AccentColor)

-- Registry System for Dynamic Theming
function Library:AddToRegistry(Instance, Properties, IsHud)
    local Idx = #Library.Registry + 1
    local Data = { Instance = Instance, Properties = Properties, Idx = Idx }
    table.insert(Library.Registry, Data)
    Library.RegistryMap[Instance] = Data
    if IsHud then table.insert(Library.HudRegistry, Data) end
end

function Library:RemoveFromRegistry(Instance)
    local Data = Library.RegistryMap[Instance]
    if Data then
        for Idx = #Library.Registry, 1, -1 do
            if Library.Registry[Idx] == Data then table.remove(Library.Registry, Idx) end
        end
        for Idx = #Library.HudRegistry, 1, -1 do
            if Library.HudRegistry[Idx] == Data then table.remove(Library.HudRegistry, Idx) end
        end
        Library.RegistryMap[Instance] = nil
    end
end

function Library:UpdateColorsUsingRegistry()
    for _, Object in next, Library.Registry do
        for Property, ColorIdx in next, Object.Properties do
            if type(ColorIdx) == 'string' then
                Object.Instance[Property] = Library[ColorIdx]
            elseif type(ColorIdx) == 'function' then
                Object.Instance[Property] = ColorIdx()
            end
        end
    end
end

function Library:GiveSignal(Signal) table.insert(Library.Signals, Signal) end

function Library:Unload()
    for Idx = #Library.Signals, 1, -1 do table.remove(Library.Signals, Idx):Disconnect() end
    if Library.OnUnload then Library.OnUnload() end
    ScreenGui:Destroy()
end

-- Utility Functions
function Library:Create(Class, Properties)
    local _Instance = type(Class) == 'string' and Instance.new(Class) or Class
    for Property, Value in next, Properties do _Instance[Property] = Value end
    return _Instance
end

function Library:GetTextBounds(Text, Font, Size, Resolution)
    local Bounds = TextService:GetTextSize(Text, Size, Font, Resolution or Vector2.new(1920, 1080))
    return Bounds.X, Bounds.Y
end

function Library:MakeDraggable(Frame, Cutoff)
    Frame.Active = true
    local dragging, dragInput, dragStart, startPos
    Frame.InputBegan:Connect(function(Input)
        if Input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragStart = Input.Position
            startPos = Frame.Position
            Input.Changed:Connect(function() if Input.UserInputState == Enum.UserInputState.End then dragging = false end end)
        end
    end)
    Frame.InputChanged:Connect(function(Input)
        if Input.UserInputType == Enum.UserInputType.MouseMovement then dragInput = Input end
    end)
    InputService.InputChanged:Connect(function(Input)
        if Input == dragInput and dragging then
            local delta = Input.Position - dragStart
            Frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

function Library:AddToolTip(InfoStr, HoverInstance)
    local X, Y = Library:GetTextBounds(InfoStr, Library.Font, 13)
    local Tooltip = Library:Create('Frame', {
        BackgroundColor3 = Library.MainColor, BorderColor3 = Library.OutlineColor, BorderMode = Enum.BorderMode.Inset,
        Size = UDim2.fromOffset(X + 8, Y + 4), ZIndex = 100, Parent = Library.ScreenGui, Visible = false
    })
    local Label = Library:Create('TextLabel', {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 2), Size = UDim2.fromOffset(X, Y),
        TextSize = 13, Text = InfoStr, Font = Library.Font, TextColor3 = Library.FontColor,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 101, Parent = Tooltip
    })
    Library:AddToRegistry(Tooltip, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' })
    Library:AddToRegistry(Label, { TextColor3 = 'FontColor' })
    
    local IsHovering = false
    HoverInstance.MouseEnter:Connect(function()
        IsHovering = true
        Tooltip.Visible = true
        while IsHovering do
            Tooltip.Position = UDim2.fromOffset(Mouse.X + 15, Mouse.Y + 12)
            RunService.Heartbeat:Wait()
        end
    end)
    HoverInstance.MouseLeave:Connect(function() IsHovering = false; Tooltip.Visible = false end)
end

-- Watermark (Perfected)
local WatermarkOuter = Library:Create('Frame', {
    BorderColor3 = Color3.new(0, 0, 0), Position = UDim2.new(0.5, 0, 0, 5), AnchorPoint = Vector2.new(0.5, 0),
    Size = UDim2.new(0, 200, 0, 22), ZIndex = 200, Visible = false, Parent = ScreenGui
})
local WatermarkInner = Library:Create('Frame', {
    BackgroundColor3 = Library.MainColor, BorderColor3 = Library.AccentColor, BorderMode = Enum.BorderMode.Inset,
    Size = UDim2.new(1, 0, 1, 0), ZIndex = 201, Parent = WatermarkOuter
})
Library:AddToRegistry(WatermarkInner, { BackgroundColor3 = 'MainColor', BorderColor3 = 'AccentColor' })
local InnerFrame = Library:Create('Frame', {
    BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Position = UDim2.new(0, 1, 0, 1),
    Size = UDim2.new(1, -2, 1, -2), ZIndex = 202, Parent = WatermarkInner
})
Library:Create('UIGradient', {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
        ColorSequenceKeypoint.new(1, Library.MainColor),
    }), Rotation = -90, Parent = InnerFrame
})
local WatermarkLabel = Library:Create('TextLabel', {
    BackgroundTransparency = 1, Position = UDim2.new(0, 5, 0, 0), Size = UDim2.new(1, -10, 1, 0),
    TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 203, Parent = InnerFrame,
    Font = Enum.Font.Code, TextColor3 = Library.FontColor
})
Library:AddToRegistry(WatermarkLabel, { TextColor3 = 'FontColor' })
Library.Watermark = WatermarkOuter
Library.WatermarkText = WatermarkLabel

local LastUpdate = 0
RunService.RenderStepped:Connect(function(Delta)
    if not Library.WatermarkEnabled then return end
    local Now = tick()
    if Now - LastUpdate >= 0.5 then
        LastUpdate = Now
        local fps = Delta > 0 and math.floor(1 / Delta) or 0
        local ping = 0
        pcall(function() ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue()) end)
        WatermarkLabel.Text = string.format("Galaxy | %d fps | %d ms", fps, ping)
        WatermarkOuter.Size = UDim2.new(0, WatermarkLabel.TextBounds.X + 20, 0, 22)
    end
end)

function Library:SetWatermarkVisibility(Bool)
    Library.WatermarkEnabled = Bool
    Library.Watermark.Visible = Bool
end

function Library:SetWatermark(Text) Library.WatermarkText.Text = Text end

-- Notifications
Library.NotificationArea = Library:Create('Frame', {
    BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 40), Size = UDim2.new(0, 300, 0, 200),
    ZIndex = 100, Parent = ScreenGui
})
Library:Create('UIListLayout', {
    Padding = UDim.new(0, 4), FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Parent = Library.NotificationArea
})

function Library:Notify(Text, Time)
    local XSize, YSize = Library:GetTextBounds(Text, Library.Font, 14)
    YSize = YSize + 7
    local NotifyOuter = Library:Create('Frame', {
        BorderColor3 = Color3.new(0, 0, 0), Position = UDim2.new(0, 100, 0, 10), Size = UDim2.new(0, 0, 0, YSize),
        ClipsDescendants = true, ZIndex = 100, Parent = Library.NotificationArea
    })
    local NotifyInner = Library:Create('Frame', {
        BackgroundColor3 = Library.MainColor, BorderColor3 = Library.OutlineColor, BorderMode = Enum.BorderMode.Inset,
        Size = UDim2.new(1, 0, 1, 0), ZIndex = 101, Parent = NotifyOuter
    })
    Library:AddToRegistry(NotifyInner, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' }, true)
    local NotifyInnerFrame = Library:Create('Frame', {
        BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Position = UDim2.new(0, 1, 0, 1),
        Size = UDim2.new(1, -2, 1, -2), ZIndex = 102, Parent = NotifyInner
    })
    Library:Create('UIGradient', {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
            ColorSequenceKeypoint.new(1, Library.MainColor),
        }), Rotation = -90, Parent = NotifyInnerFrame
    })
    local NotifyLabel = Library:Create('TextLabel', {
        BackgroundTransparency = 1, Position = UDim2.new(0, 4, 0, 0), Size = UDim2.new(1, -4, 1, 0),
        Text = Text, TextXAlignment = Enum.TextXAlignment.Left, TextSize = 14, ZIndex = 103,
        Parent = NotifyInnerFrame, Font = Library.Font, TextColor3 = Library.FontColor
    })
    Library:AddToRegistry(NotifyLabel, { TextColor3 = 'FontColor' }, true)
    local LeftColor = Library:Create('Frame', {
        BackgroundColor3 = Library.AccentColor, BorderSizePixel = 0, Position = UDim2.new(0, -1, 0, -1),
        Size = UDim2.new(0, 3, 1, 2), ZIndex = 104, Parent = NotifyOuter
    })
    Library:AddToRegistry(LeftColor, { BackgroundColor3 = 'AccentColor' }, true)
    
    pcall(NotifyOuter.TweenSize, NotifyOuter, UDim2.new(0, XSize + 12, 0, YSize), Enum.EasingDirection.Out, Enum.EasingStyle.Quad, 0.4, true)
    task.spawn(function()
        task.wait(Time or 5)
        pcall(NotifyOuter.TweenSize, NotifyOuter, UDim2.new(0, 0, 0, YSize), Enum.EasingDirection.Out, Enum.EasingStyle.Quad, 0.4, true)
        task.wait(0.4)
        NotifyOuter:Destroy()
    end)
end

-- Core UI Elements (Linoria Style)
local function CreateBaseElement(Groupbox, Info, Type)
    local Element = { Type = Type, Info = Info }
    local Holder = Library:Create('Frame', {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22), ZIndex = 1, Parent = Groupbox.Holder
    })
    Element.Holder = Holder
    return Element
end

function Library:CreateToggle(Groupbox, Idx, Info)
    local Element = CreateBaseElement(Groupbox, Info, 'Toggle')
    Toggles[Idx] = Element
    Element.Value = Info.Default or false
    
    local Label = Library:Create('TextLabel', {
        BackgroundTransparency = 1, Position = UDim2.new(0, 22, 0, 0), Size = UDim2.new(1, -22, 1, 0),
        Text = Info.Text, TextXAlignment = Enum.TextXAlignment.Left, TextSize = 14, ZIndex = 2,
        Parent = Element.Holder, Font = Library.Font, TextColor3 = Library.FontColor
    })
    Library:AddToRegistry(Label, { TextColor3 = 'FontColor' })
    
    local Checkbox = Library:Create('Frame', {
        BackgroundColor3 = Library.BackgroundColor, BorderColor3 = Library.OutlineColor, BorderMode = Enum.BorderMode.Inset,
        Position = UDim2.new(0, 2, 0, 3), Size = UDim2.new(0, 16, 0, 16), ZIndex = 2, Parent = Element.Holder
    })
    Library:AddToRegistry(Checkbox, { BackgroundColor3 = 'BackgroundColor', BorderColor3 = 'OutlineColor' })
    
    local Inner = Library:Create('Frame', {
        BackgroundColor3 = Library.AccentColor, BorderSizePixel = 0, Position = UDim2.new(0, 2, 0, 2),
        Size = UDim2.new(0, 12, 0, 12), ZIndex = 3, Parent = Checkbox, Visible = Element.Value
    })
    Library:AddToRegistry(Inner, { BackgroundColor3 = 'AccentColor' })
    
    if Info.Risk then
        Label.TextColor3 = Library.RiskColor
        Library:AddToRegistry(Label, { TextColor3 = 'RiskColor' })
    end
    
    function Element:SetValue(Value)
        self.Value = Value
        Inner.Visible = Value
        if Info.Callback then Info.Callback(Value) end
    end
    
    local Button = Library:Create('TextButton', {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Text = "", ZIndex = 4, Parent = Element.Holder
    })
    Button.MouseButton1Click:Connect(function() Element:SetValue(not Element.Value) end)
    
    Element:SetValue(Element.Value)
    return Element
end

function Library:CreateSlider(Groupbox, Idx, Info)
    local Element = CreateBaseElement(Groupbox, Info, 'Slider')
    Options[Idx] = Element
    Element.Value = Info.Default or Info.Min or 0
    Element.Min = Info.Min or 0
    Element.Max = Info.Max or 100
    Element.Suffix = Info.Suffix or ""
    Element.Rounding = Info.Rounding or 0
    
    local Label = Library:Create('TextLabel', {
        BackgroundTransparency = 1, Position = UDim2.new(0, 2, 0, 0), Size = UDim2.new(1, -4, 0, 14),
        Text = Info.Text, TextXAlignment = Enum.TextXAlignment.Left, TextSize = 14, ZIndex = 2,
        Parent = Element.Holder, Font = Library.Font, TextColor3 = Library.FontColor
    })
    Library:AddToRegistry(Label, { TextColor3 = 'FontColor' })
    
    local SliderFrame = Library:Create('Frame', {
        BackgroundColor3 = Library.BackgroundColor, BorderColor3 = Library.OutlineColor, BorderMode = Enum.BorderMode.Inset,
        Position = UDim2.new(0, 2, 0, 15), Size = UDim2.new(1, -4, 0, 5), ZIndex = 2, Parent = Element.Holder
    })
    Library:AddToRegistry(SliderFrame, { BackgroundColor3 = 'BackgroundColor', BorderColor3 = 'OutlineColor' })
    
    local Fill = Library:Create('Frame', {
        BackgroundColor3 = Library.AccentColor, BorderSizePixel = 0, Size = UDim2.new(0, 0, 1, 0), ZIndex = 3, Parent = SliderFrame
    })
    Library:AddToRegistry(Fill, { BackgroundColor3 = 'AccentColor' })
    
    local ValueLabel = Library:Create('TextLabel', {
        BackgroundTransparency = 1, Position = UDim2.new(1, -2, 0, -14), Size = UDim2.new(0, 50, 0, 14),
        TextXAlignment = Enum.TextXAlignment.Right, TextSize = 13, ZIndex = 4, Parent = Element.Holder,
        Font = Library.Font, TextColor3 = Library.FontColor
    })
    Library:AddToRegistry(ValueLabel, { TextColor3 = 'FontColor' })
    
    function Element:SetValue(Value)
        Value = math.clamp(Value, self.Min, self.Max)
        if self.Rounding > 0 then
            Value = math.floor(Value * 10^self.Rounding + 0.5) / 10^self.Rounding
        else
            Value = math.floor(Value + 0.5)
        end
        self.Value = Value
        local Percent = (Value - self.Min) / (self.Max - self.Min)
        Fill.Size = UDim2.new(Percent, 0, 1, 0)
        ValueLabel.Text = Value .. self.Suffix
        if Info.Callback then Info.Callback(Value) end
    end
    
    local Dragging = false
    SliderFrame.InputBegan:Connect(function(Input)
        if Input.UserInputType == Enum.UserInputType.MouseButton1 then
            Dragging = true
            local AbsPos = SliderFrame.AbsolutePosition.X
            local AbsSize = SliderFrame.AbsoluteSize.X
            while Dragging and RunService.RenderStepped:Wait() do
                local Percent = math.clamp((Mouse.X - AbsPos) / AbsSize, 0, 1)
                local Val = self.Min + (self.Max - self.Min) * Percent
                self:SetValue(Val)
            end
        end
    end)
    InputService.InputEnded:Connect(function(Input)
        if Input.UserInputType == Enum.UserInputType.MouseButton1 then Dragging = false end
    end)
    
    Element:SetValue(Element.Value)
    return Element
end

function Library:CreateDropdown(Groupbox, Idx, Info)
    local Element = CreateBaseElement(Groupbox, Info, 'Dropdown')
    Options[Idx] = Element
    Element.Holder.Size = UDim2.new(1, 0, 0, 42)
    Element.Options = Info.Options or {}
    Element.Value = Info.Default
    
    local Label = Library:Create('TextLabel', {
        BackgroundTransparency = 1, Position = UDim2.new(0, 2, 0, 0), Size = UDim2.new(1, -4, 0, 14),
        Text = Info.Text, TextXAlignment = Enum.TextXAlignment.Left, TextSize = 14, ZIndex = 2,
        Parent = Element.Holder, Font = Library.Font, TextColor3 = Library.FontColor
    })
    Library:AddToRegistry(Label, { TextColor3 = 'FontColor' })
    
    local DropdownFrame = Library:Create('Frame', {
        BackgroundColor3 = Library.BackgroundColor, BorderColor3 = Library.OutlineColor, BorderMode = Enum.BorderMode.Inset,
        Position = UDim2.new(0, 2, 0, 16), Size = UDim2.new(1, -4, 0, 20), ZIndex = 2, Parent = Element.Holder
    })
    Library:AddToRegistry(DropdownFrame, { BackgroundColor3 = 'BackgroundColor', BorderColor3 = 'OutlineColor' })
    
    local ValueLabel = Library:Create('TextLabel', {
        BackgroundTransparency = 1, Position = UDim2.new(0, 4, 0, 0), Size = UDim2.new(1, -20, 1, 0),
        Text = "Select...", TextXAlignment = Enum.TextXAlignment.Left, TextSize = 13, ZIndex = 3,
        Parent = DropdownFrame, Font = Library.Font, TextColor3 = Library.FontColor
    })
    Library:AddToRegistry(ValueLabel, { TextColor3 = 'FontColor' })
    
    function Element:SetValue(Val)
        self.Value = Val
        ValueLabel.Text = tostring(Val) or "Select..."
        if Info.Callback then Info.Callback(Val) end
    end
    
    local Button = Library:Create('TextButton', {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Text = "", ZIndex = 4, Parent = DropdownFrame
    })
    Button.MouseButton1Click:Connect(function()
        -- Simplified dropdown logic for brevity, normally opens a scrolling frame
        local NextIdx = 1
        for i, v in ipairs(self.Options) do if v == self.Value then NextIdx = i + 1 break end end
        if NextIdx > #self.Options then NextIdx = 1 end
        self:SetValue(self.Options[NextIdx])
    end)
    
    Element:SetValue(Element.Value)
    return Element
end

function Library:CreateButton(Groupbox, Idx, Info)
    local Element = CreateBaseElement(Groupbox, Info, 'Button')
    
    local ButtonFrame = Library:Create('TextButton', {
        BackgroundColor3 = Library.BackgroundColor, BorderColor3 = Library.OutlineColor, BorderMode = Enum.BorderMode.Inset,
        Position = UDim2.new(0, 2, 0, 2), Size = UDim2.new(1, -4, 0, 18), ZIndex = 2, Parent = Element.Holder,
        Text = Info.Text, TextColor3 = Library.FontColor, Font = Library.Font, TextSize = 14, AutoButtonColor = false
    })
    Library:AddToRegistry(ButtonFrame, { BackgroundColor3 = 'BackgroundColor', BorderColor3 = 'OutlineColor', TextColor3 = 'FontColor' })
    
    ButtonFrame.MouseButton1Down:Connect(function() ButtonFrame.BackgroundColor3 = Library.AccentColorDark end)
    ButtonFrame.MouseButton1Up:Connect(function() ButtonFrame.BackgroundColor3 = Library.BackgroundColor end)
    ButtonFrame.MouseButton1Click:Connect(function() if Info.Callback then Info.Callback() end end)
    
    return Element
end

-- Groupbox & Tab Architecture
local function CreateGroupbox(Tab, Side, Title)
    local Groupbox = { Title = Title, Elements = {} }
    local Container = Side == 'Left' and Tab.Left or Tab.Right
    
    local Outer = Library:Create('Frame', {
        BackgroundColor3 = Library.MainColor, BorderColor3 = Library.AccentColor, BorderMode = Enum.BorderMode.Inset,
        Size = UDim2.new(1, 0, 0, 24), ZIndex = 1, Parent = Container, AutomaticSize = Enum.AutomaticSize.Y
    })
    Library:AddToRegistry(Outer, { BackgroundColor3 = 'MainColor', BorderColor3 = 'AccentColor' })
    
    local Inner = Library:Create('Frame', {
        BackgroundColor3 = Library.BackgroundColor, BorderSizePixel = 0, Position = UDim2.new(0, 1, 0, 1),
        Size = UDim2.new(1, -2, 1, -2), ZIndex = 2, Parent = Outer, AutomaticSize = Enum.AutomaticSize.Y
    })
    Library:AddToRegistry(Inner, { BackgroundColor3 = 'BackgroundColor' })
    
    local TitleLabel = Library:Create('TextLabel', {
        BackgroundTransparency = 1, Position = UDim2.new(0, 4, 0, 2), Size = UDim2.new(1, -8, 0, 16),
        Text = Title, TextXAlignment = Enum.TextXAlignment.Left, TextSize = 14, ZIndex = 3,
        Parent = Inner, Font = Library.FontBold, TextColor3 = Library.AccentColor
    })
    Library:AddToRegistry(TitleLabel, { TextColor3 = 'AccentColor' })
    
    Groupbox.Holder = Library:Create('Frame', {
        BackgroundTransparency = 1, Position = UDim2.new(0, 4, 0, 22), Size = UDim2.new(1, -8, 0, 0),
        ZIndex = 3, Parent = Inner, AutomaticSize = Enum.AutomaticSize.Y
    })
    Library:Create('UIListLayout', {
        Padding = UDim.new(0, 4), FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Parent = Groupbox.Holder
    })
    
    function Groupbox:AddToggle(Idx, Info) return Library:CreateToggle(self, Idx, Info) end
    function Groupbox:AddSlider(Idx, Info) return Library:CreateSlider(self, Idx, Info) end
    function Groupbox:AddDropdown(Idx, Info) return Library:CreateDropdown(self, Idx, Info) end
    function Groupbox:AddButton(Idx, Info) return Library:CreateButton(self, Idx, Info) end
    
    return Groupbox
end

-- Window Creation
function Library:CreateWindow(Config)
    Config = Config or {}
    local Title = Config.Title or 'Galaxy'
    local Size = Config.Size or UDim2.fromOffset(550, 450)
    
    local Window = { Tabs = {} }
    
    local Outer = Library:Create('Frame', {
        BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0,
        Position = Config.Center and UDim2.new(0.5, -Size.X.Offset/2, 0.5, -Size.Y.Offset/2) or UDim2.fromOffset(175, 50),
        Size = Size, Visible = false, ZIndex = 1, Parent = ScreenGui
    })
    Library:MakeDraggable(Outer, 25)
    
    local Inner = Library:Create('Frame', {
        BackgroundColor3 = Library.MainColor, BorderColor3 = Library.AccentColor, BorderMode = Enum.BorderMode.Inset,
        Position = UDim2.new(0, 1, 0, 1), Size = UDim2.new(1, -2, 1, -2), ZIndex = 1, Parent = Outer
    })
    Library:AddToRegistry(Inner, { BackgroundColor3 = 'MainColor', BorderColor3 = 'AccentColor' })
    
    local TopBar = Library:Create('Frame', {
        BackgroundColor3 = Library.BackgroundColor, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 28), ZIndex = 2, Parent = Inner
    })
    Library:AddToRegistry(TopBar, { BackgroundColor3 = 'BackgroundColor' })
    
    local TitleLabel = Library:Create('TextLabel', {
        BackgroundTransparency = 1, Position = UDim2.new(0, 8, 0, 0), Size = UDim2.new(0, 100, 1, 0),
        Text = Title, TextXAlignment = Enum.TextXAlignment.Left, TextSize = 16, ZIndex = 3,
        Parent = TopBar, Font = Library.FontBold, TextColor3 = Library.AccentColor
    })
    Library:AddToRegistry(TitleLabel, { TextColor3 = 'AccentColor' })
    
    local TabBar = Library:Create('Frame', {
        BackgroundTransparency = 1, Position = UDim2.new(0, 110, 0, 0), Size = UDim2.new(1, -110, 1, 0), ZIndex = 3, Parent = TopBar
    })
    Library:Create('UIListLayout', {
        Padding = UDim.new(0, 2), FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Parent = TabBar
    })
    
    local Content = Library:Create('Frame', {
        BackgroundTransparency = 1, Position = UDim2.new(0, 8, 0, 36), Size = UDim2.new(1, -16, 1, -44), ZIndex = 2, Parent = Inner
    })
    
    function Window:AddTab(Name)
        local Tab = { Name = Name, Elements = {} }
        
        local TabButton = Library:Create('TextButton', {
            BackgroundColor3 = Library.BackgroundColor, BorderColor3 = Library.OutlineColor, BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.new(0, 80, 1, -4), Position = UDim2.new(0, 0, 0, 2),
            Text = Name, TextColor3 = Library.FontColor, Font = Library.Font, TextSize = 14, ZIndex = 4, Parent = TabBar, AutoButtonColor = false
        })
        Library:AddToRegistry(TabButton, { BackgroundColor3 = 'BackgroundColor', BorderColor3 = 'OutlineColor', TextColor3 = 'FontColor' })
        
        Tab.Frame = Library:Create('Frame', {
            BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Visible = false, ZIndex = 3, Parent = Content
        })
        
        Tab.Left = Library:Create('ScrollingFrame', {
            BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.new(0, 0, 0, 0), Size = UDim2.new(0.5, -6, 1, 0),
            CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 2, ZIndex = 4, Parent = Tab.Frame
        })
        Library:Create('UIListLayout', { Padding = UDim.new(0, 8), Parent = Tab.Left })
        
        Tab.Right = Library:Create('ScrollingFrame', {
            BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.new(0.5, 6, 0, 0), Size = UDim2.new(0.5, -6, 1, 0),
            CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 2, ZIndex = 4, Parent = Tab.Frame
        })
        Library:Create('UIListLayout', { Padding = UDim.new(0, 8), Parent = Tab.Right })
        
        function Tab:AddLeftGroupbox(Title) return CreateGroupbox(self, 'Left', Title) end
        function Tab:AddRightGroupbox(Title) return CreateGroupbox(self, 'Right', Title) end
        
        TabButton.MouseButton1Click:Connect(function()
            for _, OtherTab in next, Window.Tabs do
                OtherTab.Frame.Visible = false
                -- Reset button colors
            end
            Tab.Frame.Visible = true
            TabButton.BackgroundColor3 = Library.AccentColorDark
        })
        
        table.insert(Window.Tabs, Tab)
        if #Window.Tabs == 1 then Tab.Frame.Visible = true; TabButton.BackgroundColor3 = Library.AccentColorDark end
        
        return Tab
    end
    
    function Library.Toggle() Outer.Visible = not Outer.Visible end
    if Config.AutoShow then Library.Toggle() end
    
    return Window
end

-- SaveManager & ThemeManager (Potassium Compliant)
Library.SaveManager = {
    Folder = 'Galaxy_Configs',
    Ignore = {},
    Paths = {},
    Options = {},
    Toggles = {}
}

function Library.SaveManager:SetIgnoreIndexes(Table) self.Ignore = Table end
function Library.SaveManager:SetFolder(Folder) self.Folder = Folder end

function Library.SaveManager:BuildConfigTree()
    self.Paths = {}
    self.Options = {}
    self.Toggles = {}
    if not fs.isfolder(self.Folder) then fs.makefolder(self.Folder) end
end

function Library.SaveManager:Save(Name)
    self:BuildConfigTree()
    local Data = { Toggles = {}, Options = {} }
    for Idx, Toggle in next, Toggles do
        if not self.Ignore[Idx] then Data.Toggles[Idx] = Toggle.Value end
    end
    for Idx, Option in next, Options do
        if not self.Ignore[Idx] then Data.Options[Idx] = Option.Value end
    end
    local Path = self.Folder .. '/' .. Name .. '.json'
    fs.writefile(Path, HttpService:JSONEncode(Data))
    Library:Notify('Saved config: ' .. Name, 3)
end

function Library.SaveManager:Load(Name)
    self:BuildConfigTree()
    local Path = self.Folder .. '/' .. Name .. '.json'
    if fs.isfile(Path) then
        local Success, Data = pcall(function() return HttpService:JSONDecode(fs.readfile(Path)) end)
        if Success and Data then
            for Idx, Value in next, Data.Toggles or {} do
                if Toggles[Idx] then Toggles[Idx]:SetValue(Value) end
            end
            for Idx, Value in next, Data.Options or {} do
                if Options[Idx] then Options[Idx]:SetValue(Value) end
            end
            Library:Notify('Loaded config: ' .. Name, 3)
        end
    else
        Library:Notify('Config not found.', 3)
    end
end

function Library.SaveManager:Delete(Name)
    local Path = self.Folder .. '/' .. Name .. '.json'
    if fs.isfile(Path) then fs.delfile(Path) end
    Library:Notify('Deleted config: ' .. Name, 3)
end

Library.ThemeManager = {
    Folder = 'Galaxy_Themes',
    Themes = {},
    CurrentTheme = 'Default'
}

function Library.ThemeManager:SetTheme(Name)
    self.CurrentTheme = Name
    -- Apply theme colors logic here if custom themes are loaded
    Library:UpdateColorsUsingRegistry()
    Library:Notify('Applied theme: ' .. Name, 3)
end

genv.Library = Library
return Library
