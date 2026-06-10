-- HUDScript (LocalScript)
-- Place as LocalScript inside StarterPlayerScripts
-- The full HUD: stats bar with wanted stars, market/inventory panel, mission
-- tracker, market-event banner, scout/police-scanner readouts, toast
-- notifications, smoke bomb hotkey (G), and leaderboards (L).

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService      = game:GetService("TweenService")
local UserInputService  = game:GetService("UserInputService")
local Workspace         = game:GetService("Workspace")

local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Modules    = ReplicatedStorage:WaitForChild("Modules", 30)
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local WorldUtil  = require(Modules:WaitForChild("WorldUtil"))

local Remotes        = ReplicatedStorage:WaitForChild("Remotes", 30)
local GetState       = Remotes:WaitForChild("GetState", 10)
local GetPrices      = Remotes:WaitForChild("GetPrices", 10)
local GetLeaderboard = Remotes:WaitForChild("GetLeaderboard", 10)
local NotifyEvent    = Remotes:WaitForChild("Notify", 10)
local MarketEvent    = Remotes:WaitForChild("MarketEvent", 10)
local UseSmokeBomb   = Remotes:WaitForChild("UseSmokeBomb", 10)

-- ── ScreenGui ─────────────────────────────────────────────────────────────────
local screenGui = Instance.new("ScreenGui")
screenGui.Name           = "BlackMarketHUD"
screenGui.ResetOnSpawn   = false
screenGui.IgnoreGuiInset = true
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent         = playerGui

local function makeFrame(name, size, position, transparency)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = size
	frame.Position = position
	frame.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
	frame.BackgroundTransparency = transparency or 0.3
	frame.BorderSizePixel = 0
	frame.Parent = screenGui
	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)
	return frame
end

local function makeText(parent, name, size, position, textSize, color)
	local labelObj = Instance.new("TextLabel")
	labelObj.Name = name
	labelObj.Size = size
	labelObj.Position = position
	labelObj.BackgroundTransparency = 1
	labelObj.TextColor3 = color or Color3.fromRGB(215, 215, 215)
	labelObj.TextSize = textSize
	labelObj.Font = Enum.Font.Code
	labelObj.TextXAlignment = Enum.TextXAlignment.Left
	labelObj.TextYAlignment = Enum.TextYAlignment.Top
	labelObj.Text = ""
	labelObj.Parent = parent
	return labelObj
end

-- ── Top stats bar ─────────────────────────────────────────────────────────────
local statsBar = makeFrame("StatsBar", UDim2.new(0, 520, 0, 40), UDim2.new(0.5, -260, 0, 8))

local cashLabel = makeText(statsBar, "CashLabel", UDim2.new(0, 150, 1, 0), UDim2.new(0, 12, 0, 10), 18, Color3.fromRGB(120, 220, 120))
local repLabel  = makeText(statsBar, "RepLabel",  UDim2.new(0, 140, 1, 0), UDim2.new(0, 170, 0, 10), 18, Color3.fromRGB(220, 180, 80))
local starLabel = makeText(statsBar, "StarLabel", UDim2.new(0, 180, 1, 0), UDim2.new(0, 320, 0, 10), 18, Color3.fromRGB(255, 90, 90))

local function refreshStats()
	local ls = player:FindFirstChild("leaderstats")
	if not ls then return end
	local cash = ls:FindFirstChild("Cash")
	local rep  = ls:FindFirstChild("Reputation")
	local wl   = ls:FindFirstChild("WantedLevel")
	cashLabel.Text = "$" .. tostring(cash and cash.Value or 0)
	repLabel.Text  = "REP " .. tostring(rep and rep.Value or 0)
	local stars = wl and wl.Value or 0
	starLabel.Text = string.rep("★", stars) .. string.rep("☆", 5 - stars)
end

task.spawn(function()
	local ls = player:WaitForChild("leaderstats", 30)
	if not ls then return end
	for _, stat in ipairs(ls:GetChildren()) do
		stat.Changed:Connect(refreshStats)
	end
	ls.ChildAdded:Connect(function(stat)
		stat.Changed:Connect(refreshStats)
		refreshStats()
	end)
	refreshStats()
end)

-- ── Market event banner ───────────────────────────────────────────────────────
local banner = makeFrame("EventBanner", UDim2.new(0, 480, 0, 56), UDim2.new(0.5, -240, 0, 54), 0.15)
banner.BackgroundColor3 = Color3.fromRGB(120, 30, 30)
banner.Visible = false
local bannerTitle = makeText(banner, "Title", UDim2.new(1, -16, 0, 24), UDim2.new(0, 8, 0, 4), 18, Color3.new(1, 1, 1))
bannerTitle.Font = Enum.Font.GothamBold
local bannerDesc = makeText(banner, "Desc", UDim2.new(1, -16, 0, 22), UDim2.new(0, 8, 0, 30), 14)

MarketEvent.OnClientEvent:Connect(function(event)
	if event then
		bannerTitle.Text = event.name
		bannerDesc.Text = event.desc
		banner.Visible = true
		if event.duration then
			task.delay(event.duration, function()
				banner.Visible = false
			end)
		end
	else
		banner.Visible = false
	end
end)

-- ── Main info panel (right side) ──────────────────────────────────────────────
local panel = makeFrame("Panel", UDim2.new(0, 280, 0, 480), UDim2.new(1, -290, 0, 56))

local titleBar = Instance.new("Frame")
titleBar.Size = UDim2.new(1, 0, 0, 30)
titleBar.BackgroundColor3 = Color3.fromRGB(180, 30, 30)
titleBar.BorderSizePixel = 0
titleBar.Parent = panel
Instance.new("UICorner", titleBar).CornerRadius = UDim.new(0, 8)

local titleLabel = Instance.new("TextLabel")
titleLabel.Size = UDim2.new(1, 0, 1, 0)
titleLabel.BackgroundTransparency = 1
titleLabel.Text = "BLACK MARKET"
titleLabel.TextColor3 = Color3.new(1, 1, 1)
titleLabel.TextScaled = true
titleLabel.Font = Enum.Font.GothamBold
titleLabel.Parent = titleBar

local content = makeText(panel, "Content", UDim2.new(1, -16, 1, -38), UDim2.new(0, 8, 0, 34), 13)

-- ── Status line (district / scanner / scout) ──────────────────────────────────
local statusBar = makeFrame("StatusBar", UDim2.new(0, 320, 0, 30), UDim2.new(0, 10, 1, -76), 0.4)
local statusLabel = makeText(statusBar, "Status", UDim2.new(1, -12, 1, 0), UDim2.new(0, 8, 0, 7), 14, Color3.fromRGB(180, 200, 255))

-- ── Toast notifications ───────────────────────────────────────────────────────
local toastFrame = makeFrame("Toast", UDim2.new(0, 420, 0, 44), UDim2.new(0.5, -210, 1, 60), 0.15)
toastFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 30)

local toastLabel = Instance.new("TextLabel")
toastLabel.Size = UDim2.new(1, -16, 1, 0)
toastLabel.Position = UDim2.new(0, 8, 0, 0)
toastLabel.BackgroundTransparency = 1
toastLabel.TextColor3 = Color3.new(1, 1, 1)
toastLabel.TextScaled = true
toastLabel.Font = Enum.Font.Gotham
toastLabel.Text = ""
toastLabel.Parent = toastFrame

local SLIDE_IN  = UDim2.new(0.5, -210, 1, -60)
local SLIDE_OUT = UDim2.new(0.5, -210, 1, 60)
local tweenInfo = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local toastToken = 0

local function showToast(message)
	toastToken = toastToken + 1
	local token = toastToken
	toastLabel.Text = message
	TweenService:Create(toastFrame, tweenInfo, { Position = SLIDE_IN }):Play()
	task.delay(3.5, function()
		if toastToken == token then
			TweenService:Create(toastFrame, tweenInfo, { Position = SLIDE_OUT }):Play()
		end
	end)
end

NotifyEvent.OnClientEvent:Connect(showToast)

-- ── Leaderboard panel (toggle with L) ─────────────────────────────────────────
local boardPanel = makeFrame("Leaderboard", UDim2.new(0, 300, 0, 340), UDim2.new(0, 10, 0, 56), 0.2)
boardPanel.Visible = false
local boardText = makeText(boardPanel, "Content", UDim2.new(1, -16, 1, -12), UDim2.new(0, 8, 0, 6), 13, Color3.fromRGB(230, 230, 230))

local function refreshLeaderboard()
	local lines = { "── RICHEST PLAYERS ──" }
	local ok, rich = pcall(function() return GetLeaderboard:InvokeServer("Cash") end)
	if ok and rich then
		for i, entry in ipairs(rich) do
			table.insert(lines, string.format("%2d. %-18s $%d", i, entry.name, entry.value))
		end
	end
	table.insert(lines, "")
	table.insert(lines, "── TOP REPUTATION ──")
	local ok2, reps = pcall(function() return GetLeaderboard:InvokeServer("Rep") end)
	if ok2 and reps then
		for i, entry in ipairs(reps) do
			table.insert(lines, string.format("%2d. %-18s %d rep", i, entry.name, entry.value))
		end
	end
	if #lines <= 3 then
		table.insert(lines, "(no global data yet)")
	end
	boardText.Text = table.concat(lines, "\n")
end

-- ── Hotkeys ───────────────────────────────────────────────────────────────────
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.G then
		UseSmokeBomb:FireServer()
	elseif input.KeyCode == Enum.KeyCode.L then
		boardPanel.Visible = not boardPanel.Visible
		if boardPanel.Visible then
			task.spawn(refreshLeaderboard)
		end
	end
end)

-- ── Main panel refresh ────────────────────────────────────────────────────────
local function refreshPanel()
	local ok, state = pcall(function() return GetState:InvokeServer() end)
	if not ok or not state then return end
	local ok2, prices = pcall(function() return GetPrices:InvokeServer() end)
	if not ok2 then return end

	local lines = {}

	local cap = state.capacity or {}
	table.insert(lines, ("── CARRYING (%d/%d) ──"):format(cap.carryUsed or 0, cap.carry or 0))
	for _, name in ipairs(GameConfig.ItemOrder) do
		local amt = state.inventory.carried[name] or 0
		if amt > 0 then
			table.insert(lines, ("  %-18s x%d"):format(GameConfig.Items[name].displayName, amt))
		end
	end
	if (cap.carryUsed or 0) == 0 then
		table.insert(lines, "  (empty — visit a dealer)")
	end

	if (cap.vault or 0) > 0 or (cap.vaultUsed or 0) > 0 then
		table.insert(lines, ("── VAULT (%d/%d) ──"):format(cap.vaultUsed or 0, cap.vault or 0))
		for _, name in ipairs(GameConfig.ItemOrder) do
			local amt = state.inventory.vault[name] or 0
			if amt > 0 then
				table.insert(lines, ("  %-18s x%d"):format(GameConfig.Items[name].displayName, amt))
			end
		end
	end

	table.insert(lines, "── MARKET (buy / sell) ──")
	for _, name in ipairs(GameConfig.ItemOrder) do
		local p = prices[name]
		if p then
			table.insert(lines, ("  %-18s $%-5d $%d"):format(GameConfig.Items[name].displayName, p.buy, p.sell))
		end
	end

	local mission = state.mission
	table.insert(lines, "── MISSION ──")
	if mission and mission.active then
		table.insert(lines, ("  %s (%d/%d)"):format(mission.active.name, mission.active.progress, mission.active.target))
		table.insert(lines, "  " .. mission.active.desc)
	elseif mission and mission.completedCount >= mission.totalCount then
		table.insert(lines, "  All jobs done. You run this city.")
	else
		table.insert(lines, "  Visit the mission board at your hideout")
	end

	if #state.workers > 0 then
		table.insert(lines, "── CREW ──")
		table.insert(lines, "  " .. table.concat(state.workers, ", "))
	end

	local gearLine = {}
	for _, name in ipairs(GameConfig.GearOrder) do
		local count = state.gear[name]
		if count and count > 0 then
			local cfg = GameConfig.Gear[name]
			table.insert(gearLine, cfg.consumable and (cfg.displayName .. " x" .. count) or cfg.displayName)
		end
	end
	if #gearLine > 0 then
		table.insert(lines, "── GEAR ──")
		table.insert(lines, "  " .. table.concat(gearLine, ", "))
	end

	if state.vehicles and state.vehicles.active then
		table.insert(lines, "── VEHICLE ──")
		table.insert(lines, "  " .. GameConfig.Vehicles[state.vehicles.active].displayName .. " deployed")
	end

	table.insert(lines, "")
	table.insert(lines, "[G] smoke bomb   [L] leaderboard")
	content.Text = table.concat(lines, "\n")
	return state
end

-- ── Status line refresh (fast loop, all client-side) ──────────────────────────
local hasScanner = false

local function nearestPoliceDistance()
	local npcFolder = Workspace:FindFirstChild("NPCs")
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not npcFolder or not hrp then return nil end
	local nearest = nil
	for _, npc in ipairs(npcFolder:GetChildren()) do
		if npc:IsA("Model") and npc.Name:sub(1, 6) == "Police" then
			local copHRP = npc:FindFirstChild("HumanoidRootPart")
			if copHRP then
				local dist = (copHRP.Position - hrp.Position).Magnitude
				if not nearest or dist < nearest then
					nearest = dist
				end
			end
		end
	end
	return nearest
end

task.spawn(function()
	while true do
		local parts = {}
		local character = player.Character
		if character and WorldUtil.IsInHideout(character) then
			table.insert(parts, "HIDEOUT — safe")
		else
			local district = character and WorldUtil.GetCharacterDistrict(character)
			if district and GameConfig.Districts[district] then
				table.insert(parts, GameConfig.Districts[district].displayName)
			else
				table.insert(parts, "Outskirts")
			end
		end
		if hasScanner then
			local dist = nearestPoliceDistance()
			if dist then
				table.insert(parts, ("SCANNER: patrol %dm"):format(math.floor(dist)))
			end
		end
		statusLabel.Text = table.concat(parts, "   |   ")
		task.wait(0.5)
	end
end)

-- Slow loop: full state + prices.
task.spawn(function()
	while true do
		local state = refreshPanel()
		if state then
			hasScanner = (state.gear.PoliceScanner or 0) > 0
		end
		task.wait(4)
	end
end)
