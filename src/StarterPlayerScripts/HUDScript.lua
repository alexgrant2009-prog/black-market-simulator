-- HUDScript (LocalScript)
-- Place as LocalScript inside StarterPlayerScripts
-- Displays inventory + market prices panel, and shows toast notifications.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService      = game:GetService("TweenService")

local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Wait for Remotes (created by PlayerDataScript on the server)
local Remotes      = ReplicatedStorage:WaitForChild("Remotes", 15)
local GetInventory = Remotes:WaitForChild("GetInventory", 10)
local GetPrices    = Remotes:WaitForChild("GetPrices",    10)
local NotifyEvent  = Remotes:WaitForChild("Notify",       10)

-- ── ScreenGui ─────────────────────────────────────────────────────────────────
local screenGui = Instance.new("ScreenGui")
screenGui.Name           = "BlackMarketHUD"
screenGui.ResetOnSpawn   = false
screenGui.IgnoreGuiInset = true
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent         = playerGui

-- ── Info panel (top-right) ────────────────────────────────────────────────────
local panel = Instance.new("Frame")
panel.Name                 = "Panel"
panel.Size                 = UDim2.new(0, 250, 0, 230)
panel.Position             = UDim2.new(1, -260, 0, 10)
panel.BackgroundColor3     = Color3.fromRGB(15, 15, 15)
panel.BackgroundTransparency = 0.3
panel.BorderSizePixel      = 0
panel.Parent               = screenGui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 8)

local titleBar = Instance.new("Frame")
titleBar.Size              = UDim2.new(1, 0, 0, 30)
titleBar.BackgroundColor3  = Color3.fromRGB(180, 30, 30)
titleBar.BorderSizePixel   = 0
titleBar.Parent            = panel
Instance.new("UICorner", titleBar).CornerRadius = UDim.new(0, 8)

local titleLabel = Instance.new("TextLabel")
titleLabel.Size            = UDim2.new(1, 0, 1, 0)
titleLabel.BackgroundTransparency = 1
titleLabel.Text            = "BLACK MARKET"
titleLabel.TextColor3      = Color3.new(1, 1, 1)
titleLabel.TextScaled      = true
titleLabel.Font            = Enum.Font.GothamBold
titleLabel.Parent          = titleBar

local content = Instance.new("TextLabel")
content.Name               = "Content"
content.Size               = UDim2.new(1, -12, 1, -38)
content.Position           = UDim2.new(0, 6, 0, 34)
content.BackgroundTransparency = 1
content.TextColor3         = Color3.fromRGB(215, 215, 215)
content.TextScaled         = false
content.TextSize           = 13
content.Font               = Enum.Font.Code
content.TextXAlignment     = Enum.TextXAlignment.Left
content.TextYAlignment     = Enum.TextYAlignment.Top
content.Text               = "Connecting..."
content.Parent             = panel

-- ── Toast notification (bottom-center) ───────────────────────────────────────
local toastFrame = Instance.new("Frame")
toastFrame.Name                = "Toast"
toastFrame.Size                = UDim2.new(0, 360, 0, 44)
toastFrame.Position            = UDim2.new(0.5, -180, 1, 60)  -- starts offscreen
toastFrame.BackgroundColor3    = Color3.fromRGB(30, 30, 30)
toastFrame.BackgroundTransparency = 0.15
toastFrame.BorderSizePixel     = 0
toastFrame.Parent              = screenGui
Instance.new("UICorner", toastFrame).CornerRadius = UDim.new(0, 8)

local toastLabel = Instance.new("TextLabel")
toastLabel.Size                = UDim2.new(1, -16, 1, 0)
toastLabel.Position            = UDim2.new(0, 8, 0, 0)
toastLabel.BackgroundTransparency = 1
toastLabel.TextColor3          = Color3.new(1, 1, 1)
toastLabel.TextScaled          = true
toastLabel.Font                = Enum.Font.Gotham
toastLabel.Text                = ""
toastLabel.Parent              = toastFrame

local toastActive = false
local SLIDE_IN  = UDim2.new(0.5, -180, 1, -60)
local SLIDE_OUT = UDim2.new(0.5, -180, 1, 60)
local tweenInfo = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function showToast(message)
	toastLabel.Text = message
	-- Slide in
	TweenService:Create(toastFrame, tweenInfo, { Position = SLIDE_IN }):Play()
	task.delay(3, function()
		-- Slide out
		TweenService:Create(toastFrame, tweenInfo, { Position = SLIDE_OUT }):Play()
	end)
end

NotifyEvent.OnClientEvent:Connect(showToast)

-- ── Inventory + price refresh ─────────────────────────────────────────────────
local function refresh()
	local ok, inv = pcall(function() return GetInventory:InvokeServer() end)
	if not ok then return end
	local ok2, prices = pcall(function() return GetPrices:InvokeServer() end)
	if not ok2 then return end

	local lines = { "── Inventory ──" }
	local ORDER = { "FakeID", "StolenTech", "RareMedicine" }
	for _, name in ipairs(ORDER) do
		local amt = inv[name] or 0
		table.insert(lines, string.format("  %-16s x%d", name, amt))
	end

	table.insert(lines, "")
	table.insert(lines, "── Prices ──")
	for _, name in ipairs(ORDER) do
		local p = prices[name]
		if p then
			table.insert(lines, string.format("  %-16s B:$%-5d S:$%d", name, p.buy, p.sell))
		end
	end

	content.Text = table.concat(lines, "\n")
end

task.spawn(function()
	while true do
		refresh()
		task.wait(5)
	end
end)
