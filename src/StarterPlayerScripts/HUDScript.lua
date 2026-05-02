-- HUDScript (LocalScript)
-- Place as LocalScript inside StarterPlayerScripts
-- Displays a basic HUD: inventory contents + current market prices.
-- Polls the server every 5 seconds. Replace with RemoteEvent pushes in v2.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player  = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local GetInventory = Remotes:WaitForChild("GetInventory")
local GetPrices    = Remotes:WaitForChild("GetPrices")

-- ── Build ScreenGui ───────────────────────────────────────────────────────────
local playerGui = player:WaitForChild("PlayerGui")

local screenGui = Instance.new("ScreenGui")
screenGui.Name            = "BlackMarketHUD"
screenGui.ResetOnSpawn    = false
screenGui.IgnoreGuiInset  = false
screenGui.Parent          = playerGui

-- Background panel (top-right corner)
local panel = Instance.new("Frame")
panel.Name            = "Panel"
panel.Size            = UDim2.new(0, 240, 0, 220)
panel.Position        = UDim2.new(1, -250, 0, 10)
panel.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
panel.BackgroundTransparency = 0.35
panel.BorderSizePixel  = 0
panel.Parent           = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = panel

local title = Instance.new("TextLabel")
title.Name            = "Title"
title.Size            = UDim2.new(1, 0, 0, 28)
title.Position        = UDim2.new(0, 0, 0, 0)
title.BackgroundColor3 = Color3.fromRGB(180, 30, 30)
title.BackgroundTransparency = 0
title.BorderSizePixel  = 0
title.Text             = "BLACK MARKET"
title.TextColor3       = Color3.new(1, 1, 1)
title.TextScaled       = true
title.Font             = Enum.Font.GothamBold
title.Parent           = panel

local titleCorner = Instance.new("UICorner")
titleCorner.CornerRadius = UDim.new(0, 8)
titleCorner.Parent = title

local content = Instance.new("TextLabel")
content.Name              = "Content"
content.Size              = UDim2.new(1, -10, 1, -36)
content.Position          = UDim2.new(0, 5, 0, 32)
content.BackgroundTransparency = 1
content.TextColor3        = Color3.fromRGB(220, 220, 220)
content.TextScaled        = false
content.TextSize          = 13
content.Font              = Enum.Font.Code
content.TextXAlignment    = Enum.TextXAlignment.Left
content.TextYAlignment    = Enum.TextYAlignment.Top
content.Text              = "Loading..."
content.Parent            = panel

-- ── Refresh loop ───────────────────────────────────────────────────────────────
local function refresh()
	local inv    = GetInventory:InvokeServer()
	local prices = GetPrices:InvokeServer()

	local lines = { "── Inventory ──" }
	for itemName, amount in pairs(inv) do
		table.insert(lines, string.format("  %-16s x%d", itemName, amount))
	end

	table.insert(lines, "")
	table.insert(lines, "── Prices ──")
	for itemName, p in pairs(prices) do
		table.insert(lines, string.format("  %-16s B:$%-5d S:$%d", itemName, p.buy, p.sell))
	end

	content.Text = table.concat(lines, "\n")
end

task.spawn(function()
	while true do
		pcall(refresh)
		task.wait(5)
	end
end)
