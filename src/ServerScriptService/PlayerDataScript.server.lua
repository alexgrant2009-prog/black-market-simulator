-- PlayerDataScript
-- Place as Script inside ServerScriptService
-- Creates leaderstats, initialises per-player modules, creates all remotes,
-- and handles DataStore persistence (load on join, save on leave + autosave).

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService  = game:GetService("DataStoreService")
local RunService        = game:GetService("RunService")

-- ── Bootstrap folders (create them if they don't exist yet) ──────────────────
local function getOrCreate(className, name, parent)
	local obj = parent:FindFirstChild(name)
	if not obj then
		obj = Instance.new(className)
		obj.Name = name
		obj.Parent = parent
	end
	return obj
end

-- Remotes folder must exist BEFORE other scripts call WaitForChild("Remotes").
-- All remotes are created here, in one non-yielding stretch, so any script
-- that sees the folder can rely on its children existing too.
local Remotes = getOrCreate("Folder", "Remotes", ReplicatedStorage)
getOrCreate("RemoteEvent",    "Notify",         Remotes) -- server → client toast
getOrCreate("RemoteEvent",    "MarketEvent",    Remotes) -- server → all: economy event banner
getOrCreate("RemoteEvent",    "UseSmokeBomb",   Remotes) -- client → server (handled in PoliceScript)
getOrCreate("RemoteFunction", "GetState",       Remotes) -- full player snapshot for the HUD
getOrCreate("RemoteFunction", "GetPrices",      Remotes) -- handled in BuySellScript
getOrCreate("RemoteFunction", "GetLeaderboard", Remotes) -- handled in LeaderboardScript

local Modules = getOrCreate("Folder", "Modules", ReplicatedStorage)
local GameConfig      = require(Modules:WaitForChild("GameConfig"))
local InventoryModule = require(Modules:WaitForChild("InventoryModule"))
local UpgradeModule   = require(Modules:WaitForChild("UpgradeModule"))
local WorkerModule    = require(Modules:WaitForChild("WorkerModule"))
local VehicleModule   = require(Modules:WaitForChild("VehicleModule"))
local GearModule      = require(Modules:WaitForChild("GearModule"))
local MissionModule   = require(Modules:WaitForChild("MissionModule"))

-- ── DataStore ─────────────────────────────────────────────────────────────────
local DATA_VERSION = "bms_v2_"
local AUTOSAVE_INTERVAL = 120

local dataStore = nil
pcall(function()
	dataStore = DataStoreService:GetDataStore("BlackMarketSimulator")
end)

local function serialize(player)
	local ls = player:FindFirstChild("leaderstats")
	return {
		cash      = ls and ls.Cash.Value or GameConfig.STARTING_CASH,
		rep       = ls and ls.Reputation.Value or 0,
		inventory = InventoryModule.Serialize(player),
		upgrades  = UpgradeModule.Serialize(player),
		workers   = WorkerModule.Serialize(player),
		vehicles  = VehicleModule.Serialize(player),
		gear      = GearModule.Serialize(player),
		missions  = MissionModule.Serialize(player),
	}
end

local function saveData(player)
	if not dataStore then return end
	local data = serialize(player)
	pcall(function()
		dataStore:SetAsync(DATA_VERSION .. player.UserId, data)
	end)
end

local function loadData(player)
	if not dataStore then return nil end
	local ok, data = pcall(function()
		return dataStore:GetAsync(DATA_VERSION .. player.UserId)
	end)
	return ok and data or nil
end

-- ── Player lifecycle ──────────────────────────────────────────────────────────
local function onPlayerAdded(player)
	InventoryModule.Init(player)
	UpgradeModule.Init(player)
	WorkerModule.Init(player)
	VehicleModule.Init(player)
	GearModule.Init(player)
	MissionModule.Init(player)

	local data = loadData(player)
	if data then
		InventoryModule.Load(player, data.inventory)
		UpgradeModule.Load(player, data.upgrades)
		WorkerModule.Load(player, data.workers)
		VehicleModule.Load(player, data.vehicles)
		GearModule.Load(player, data.gear)
		MissionModule.Load(player, data.missions)
	end

	-- Leaderstats folder (visible in the in-game leaderboard)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"

	local cash = Instance.new("IntValue")
	cash.Name = "Cash"
	cash.Value = data and data.cash or GameConfig.STARTING_CASH
	cash.Parent = leaderstats

	local reputation = Instance.new("IntValue")
	reputation.Name = "Reputation"
	reputation.Value = data and data.rep or 0
	reputation.Parent = leaderstats

	local wantedLevel = Instance.new("IntValue")
	wantedLevel.Name = "WantedLevel"
	wantedLevel.Value = 0 -- wanted never persists across sessions
	wantedLevel.Parent = leaderstats

	leaderstats.Parent = player
end

local function onPlayerRemoving(player)
	saveData(player)
	InventoryModule.Remove(player)
	UpgradeModule.Remove(player)
	WorkerModule.Remove(player)
	VehicleModule.Remove(player)
	GearModule.Remove(player)
	MissionModule.Remove(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

-- Handle players already in-game if script reloads during testing.
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

-- Autosave loop
task.spawn(function()
	while true do
		task.wait(AUTOSAVE_INTERVAL)
		for _, player in ipairs(Players:GetPlayers()) do
			task.spawn(saveData, player)
		end
	end
end)

-- Save everyone on shutdown (skip in Studio solo-test to avoid hangs).
game:BindToClose(function()
	if RunService:IsStudio() then return end
	for _, player in ipairs(Players:GetPlayers()) do
		saveData(player)
	end
end)

-- ── GetState: one snapshot remote the HUD polls ───────────────────────────────
Remotes.GetState.OnServerInvoke = function(player)
	local carryCap = UpgradeModule.GetMaxStorage(player)
		+ VehicleModule.GetCarryBonus(player)
		+ GearModule.GetCarryBonus(player)
	return {
		inventory = InventoryModule.GetAll(player),
		upgrades  = UpgradeModule.GetAllLevels(player),
		workers   = WorkerModule.GetAll(player),
		vehicles  = VehicleModule.GetAll(player),
		gear      = GearModule.GetAll(player),
		mission   = MissionModule.GetState(player),
		capacity  = {
			carry      = carryCap,
			carryUsed  = InventoryModule.GetCarriedCount(player),
			vault      = UpgradeModule.GetVaultCapacity(player),
			vaultUsed  = InventoryModule.GetVaultCount(player),
		},
	}
end
