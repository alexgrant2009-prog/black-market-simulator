-- UpgradeModule
-- Place as ModuleScript inside ReplicatedStorage/Modules
-- Tracks hideout upgrade levels per player and applies their effects.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))

local UpgradeModule = {}

-- { [player] = { upgradeName = level } }
local playerLevels = {}

local function ensure(player)
	if not playerLevels[player] then
		local levels = {}
		for name in pairs(GameConfig.Upgrades) do
			levels[name] = 0
		end
		playerLevels[player] = levels
	end
end

function UpgradeModule.Init(player)
	ensure(player)
end

function UpgradeModule.Remove(player)
	playerLevels[player] = nil
end

function UpgradeModule.GetLevel(player, upgradeName)
	ensure(player)
	return playerLevels[player][upgradeName] or 0
end

-- Returns the cash cost to buy the next level, or nil if maxed/unknown.
function UpgradeModule.GetUpgradeCost(player, upgradeName)
	ensure(player)
	local def = GameConfig.Upgrades[upgradeName]
	if not def then return nil end
	local level = playerLevels[player][upgradeName] or 0
	if level >= def.maxLevel then return nil end
	return math.floor(def.baseCost * (def.costMultiplier ^ level))
end

-- Attempts to purchase the next level. Returns true + new level, or false + reason.
function UpgradeModule.Purchase(player, upgradeName, cashStat)
	ensure(player)
	local def = GameConfig.Upgrades[upgradeName]
	if not def then
		return false, "Unknown upgrade"
	end
	local level = playerLevels[player][upgradeName] or 0
	if level >= def.maxLevel then
		return false, "Already maxed"
	end
	local cost = UpgradeModule.GetUpgradeCost(player, upgradeName)
	if cashStat.Value < cost then
		return false, "Not enough cash ($" .. cost .. ")"
	end
	cashStat.Value = cashStat.Value - cost
	playerLevels[player][upgradeName] = level + 1
	return true, level + 1
end

-- ── Effect getters ────────────────────────────────────────────────────────────

-- Max items the player can carry (before vehicle/gear bonuses).
function UpgradeModule.GetMaxStorage(player)
	return GameConfig.BASE_CARRY_SLOTS
		+ UpgradeModule.GetLevel(player, "Storage") * GameConfig.CARRY_PER_STORAGE
end

-- Raid-safe vault slots at the hideout.
function UpgradeModule.GetVaultCapacity(player)
	return UpgradeModule.GetLevel(player, "Vault") * GameConfig.VAULT_PER_LEVEL
end

-- How many workers the player can have hired at once.
function UpgradeModule.GetWorkerSlots(player)
	return UpgradeModule.GetLevel(player, "WorkerRoom")
end

-- Police detection multiplier from the Disguise Station (1.0 = full detection).
function UpgradeModule.GetDetectionMultiplier(player)
	return UpgradeModule.GetLevel(player, "DisguiseStation") > 0 and 0.7 or 1.0
end

-- Chance multiplier that a hideout raid actually happens (cameras deter them).
function UpgradeModule.GetRaidChanceMultiplier(player)
	return 1.0 - UpgradeModule.GetLevel(player, "Cameras") * 0.2
end

function UpgradeModule.HasSecretTunnel(player)
	return UpgradeModule.GetLevel(player, "SecretTunnel") > 0
end

function UpgradeModule.HasCraftingTable(player)
	return UpgradeModule.GetLevel(player, "CraftingTable") > 0
end

function UpgradeModule.GetGarageLevel(player)
	return UpgradeModule.GetLevel(player, "Garage")
end

-- ── Snapshots & persistence ───────────────────────────────────────────────────
function UpgradeModule.GetAllLevels(player)
	ensure(player)
	local copy = {}
	for k, v in pairs(playerLevels[player]) do
		copy[k] = v
	end
	return copy
end

function UpgradeModule.Serialize(player)
	return UpgradeModule.GetAllLevels(player)
end

function UpgradeModule.Load(player, data)
	ensure(player)
	if type(data) ~= "table" then return end
	for name, def in pairs(GameConfig.Upgrades) do
		local lvl = tonumber(data[name]) or 0
		playerLevels[player][name] = math.clamp(lvl, 0, def.maxLevel)
	end
end

return UpgradeModule
