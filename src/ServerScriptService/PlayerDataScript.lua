-- PlayerDataScript
-- Place as Script inside ServerScriptService
-- Creates leaderstats, initialises per-player modules, and tears down on leave.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local InventoryModule = require(Modules:WaitForChild("InventoryModule"))
local UpgradeModule   = require(Modules:WaitForChild("UpgradeModule"))

-- ── Remote setup ──────────────────────────────────────────────────────────────
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local function getOrCreate(className, name, parent)
	local obj = parent:FindFirstChild(name)
	if not obj then
		obj = Instance.new(className)
		obj.Name = name
		obj.Parent = parent
	end
	return obj
end

-- Remotes used by other scripts; created here so load order doesn't matter.
getOrCreate("RemoteEvent",    "BuyItem",        Remotes)
getOrCreate("RemoteEvent",    "SellItem",        Remotes)
getOrCreate("RemoteEvent",    "UpgradeHideout",  Remotes)
getOrCreate("RemoteFunction", "GetInventory",    Remotes)
getOrCreate("RemoteFunction", "GetPrices",       Remotes)
getOrCreate("RemoteFunction", "GetUpgrades",     Remotes)

-- ── Player lifecycle ───────────────────────────────────────────────────────────
local function onPlayerAdded(player)
	-- Leaderstats folder (visible in the leaderboard)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local cash = Instance.new("IntValue")
	cash.Name = "Cash"
	cash.Value = 1000  -- starting cash
	cash.Parent = leaderstats

	local reputation = Instance.new("IntValue")
	reputation.Name = "Reputation"
	reputation.Value = 0
	reputation.Parent = leaderstats

	local wantedLevel = Instance.new("IntValue")
	wantedLevel.Name = "WantedLevel"
	wantedLevel.Value = 0
	wantedLevel.Parent = leaderstats

	InventoryModule.Init(player)
	UpgradeModule.Init(player)
end

local function onPlayerRemoving(player)
	InventoryModule.Remove(player)
	UpgradeModule.Remove(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

-- Handle players already in-game if script reloads during testing.
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

-- ── Remote function handlers ───────────────────────────────────────────────────
Remotes.GetInventory.OnServerInvoke = function(player)
	return InventoryModule.GetAll(player)
end

Remotes.GetUpgrades.OnServerInvoke = function(player)
	return UpgradeModule.GetAllLevels(player)
end
